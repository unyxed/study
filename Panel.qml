import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "StudyModel.js" as Model
import "model/StudyModel.js" as Study

// Unified Study + Study workspace panel: Daily habits/tasks, Hourglass
// focus/break timer, Consistency heatmap & Day/Week/Month summary, plus
// ~/Learning/courses library, YouTube/Vimeo web courses, roadmaps, and mpv playback.
Panel {
  id: study
  moduleName: "unyxed.study"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  readonly property bool focused: opened && keys.Window.active

  readonly property var service: bar && bar.shell && typeof bar.shell.serviceFor === "function"
    ? bar.shell.serviceFor("unyxed.study") : null

  // ---- the panel's size and pin, kept in state.json (window.set)
  property bool pinned: false
  property int pinPending: 0
  property int viewWidth: 1100
  property int viewHeight: 720
  property bool resizing: false

  // ---- what bin/study last said
  property var view: null
  property string viewText: ""
  property var courseMap: ({})
  property var roadmapMap: ({})
  readonly property var courses: view ? view.courses : []
  readonly property var roadmaps: view ? view.roadmaps : []
  readonly property var config: view ? view.config : null
  readonly property bool readilyOn: false

  // ---- navigation
  property string page: "today" // today | timer | summary | library | course | roadmap | settings
  property string selectedId: ""
  property var trail: []
  property string topicFilter: ""
  property string query: ""
  readonly property var selectedCourse: page === "course" ? (courseMap[selectedId] || null) : null
  readonly property var selectedRoadmap: page === "roadmap" ? (roadmapMap[selectedId] || null) : null

  property string notice: ""
  property bool noticeUrgent: false
  property bool scanning: false
  property bool autoScanDue: false
  property var pendingConfirm: null

  readonly property var rescanOps: ["folder.layout", "web.remove", "web.removeVideo"]

  // Study bindings (with safe fallback when isolated in preview)
  readonly property var store: service ? service.store : Study.emptyStore()
  readonly property string todayKey: service ? service.todayKey : Study.dateKeyFromMs(Date.now())
  readonly property string yesterdayKey: service ? service.yesterdayKey : Study.addDaysToKey(todayKey, -1)
  readonly property var habits: service ? service.habits : []
  readonly property var habitLogs: service ? service.habitLogs : ({})
  readonly property var todayCompletedHabits: service ? service.todayCompletedHabits : []
  readonly property var yesterdayCompletedHabits: service ? service.yesterdayCompletedHabits : []
  readonly property var tasks: service ? service.tasks : []
  readonly property var heatmapData: service ? service.heatmapData : Study.buildHeatmap(Study.emptyStore(), todayKey, Study.HEATMAP_WEEKS)
  readonly property var recentLabels: service ? service.recentLabels : ["Focus", "Coding", "Study", "Reading"]
  readonly property string timerMode: service ? service.timerMode : "focus"
  readonly property string timerPhase: service ? service.timerPhase : "idle"
  readonly property string completedMode: service ? service.completedMode : ""
  readonly property string timerLabel: service ? service.timerLabel : "Focus"
  readonly property int focusMinutes: service ? service.focusMinutes : 25
  readonly property int breakMinutes: service ? service.breakMinutes : 5
  readonly property int displaySeconds: service ? service.displaySeconds : 1500
  readonly property int elapsedSeconds: service ? Math.floor(service.elapsedMs / 1000) : 0
  readonly property string clockText: service ? service.clockText : "25:00"
  readonly property int lastCompletedMinutes: service ? service.lastCompletedMinutes : 0
  readonly property string lastCompletedLabel: service ? service.lastCompletedLabel : ""
  readonly property real remainingFraction: service ? service.remainingFraction : 1.0
  readonly property int flipCount: service ? service.flipCounter : 0

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function pluginPath(relative) {
    var url = String(Qt.resolvedUrl(relative))
    return url.indexOf("file://") === 0 ? decodeURIComponent(url.substring(7)) : url
  }

  onOpenedChanged: {
    if (opened) {
      if (service) service.refreshDate()
      autoScanDue = true
      refresh()
    } else {
      todayView.releaseInputs()
      timerView.releaseInputs()
      summaryView.releaseInputs()
    }
  }

  function focusKeys() {
    Qt.callLater(function() { keys.forceActiveFocus() })
  }

  // ---- bin/study
  function call(args, stdinObj, onDone) {
    engine.call(args, stdinObj, onDone)
  }

  function refresh() {
    engine.call(["view"], undefined, function(payload) {
      if (payload.error !== undefined) { study.showNotice(payload.error, true); return }
      study.setView(payload)
      study.maybeScan()
    })
  }

  function setView(payload) {
    var text = JSON.stringify(payload)
    if (text === viewText) return
    viewText = text
    var courseIndex = {}
    var roadmapIndex = {}
    payload.courses.forEach(function(c) { courseIndex[c.id] = c })
    payload.roadmaps.forEach(function(r) { roadmapIndex[r.id] = r })
    courseMap = courseIndex
    roadmapMap = roadmapIndex
    view = payload
    if (pinPending === 0) pinned = payload.window.pinned === true
    if (!resizing) {
      viewWidth = payload.window.width
      viewHeight = payload.window.height
    }
    if ((page === "course" && !courseIndex[selectedId]) || (page === "roadmap" && !roadmapIndex[selectedId])) {
      page = "library"
      selectedId = ""
    }
  }

  function apply(op, onDone, onError) {
    var target = rescanOps.indexOf(op.op) >= 0 ? scanEngine : engine
    target.call(["apply"], op, function(payload) {
      if (payload.error !== undefined) {
        study.showNotice(payload.error, true)
        if (onError) onError(payload)
        return
      }
      study.setView(payload.view)
      if (payload.result && payload.result.scan) study.showScanResult(payload.result.scan)
      if (onDone) onDone(payload.result || {})
    })
  }

  function play(lessonId, at) {
    var args = ["play", lessonId]
    if (at !== undefined && at !== null) args = args.concat(["--at", String(at)])
    engine.call(args, undefined, study.afterPlay)
  }

  function resume(courseId) {
    engine.call(courseId ? ["resume", courseId] : ["resume"], undefined, study.afterPlay)
  }

  function afterPlay(payload) {
    if (payload.error !== undefined) study.showNotice(payload.error, true)
    else if (!study.pinned) study.close()
  }

  function togglePin() {
    var next = !pinned
    pinned = next
    pinPending++
    apply({ op: "window.set", pinned: next },
      function() { study.pinPending-- },
      function() { study.pinPending--; study.pinned = !next })
  }

  function setViewSize(width, height) {
    viewWidth = Math.max(760, Math.round(width))
    viewHeight = Math.max(480, Math.round(height))
  }

  function commitView() {
    apply({ op: "window.set", width: viewWidth, height: viewHeight },
      function() { study.resizing = false },
      function() { study.resizing = false })
  }

  function resumeRoadmap(roadmap) {
    var id = Model.nextCourse(roadmap, courseMap)
    if (id === "") showNotice("Every course in this roadmap is done", false)
    else resume(id)
  }

  function scan(force) {
    if (scanning) return
    scanning = true
    autoScanDue = false
    scanEngine.call(force ? ["scan", "--force"] : ["scan"], undefined, function(payload) {
      study.scanning = false
      if (payload.error !== undefined) { study.showNotice(payload.error, true); return }
      study.showScanResult(payload)
      study.refresh()
    })
  }

  function showScanResult(result) {
    var text = result.courses + " courses · " + result.lessons + " videos · " + Math.round(result.hours) + " h"
    if (result.moved > 0) text += " · " + result.moved + " moved"
    if (result.errors.length > 0) text += " · " + result.errors.length + " unreadable"
    showNotice(text, false)
  }

  function maybeScan() {
    if (!autoScanDue || scanning || !view) return
    var stale = view.roots.some(function(r) {
      return r.online && (!r.scannedAt || Date.now() - Date.parse(r.scannedAt) > 3600 * 1000)
    })
    if (stale) scan(false)
  }

  // ---- navigation
  function go(nextPage, id) {
    var nextId = id || ""
    if (nextPage === page && nextId === selectedId) return
    trail = trail.concat([{ page: page, id: selectedId }]).slice(-20)
    page = nextPage
    selectedId = nextId
  }

  function openLibrary(topic) {
    topicFilter = topic || ""
    go("library", "")
  }

  function back() {
    while (trail.length > 0) {
      var last = trail[trail.length - 1]
      trail = trail.slice(0, trail.length - 1)
      if ((last.page === "course" && !courseMap[last.id]) || (last.page === "roadmap" && !roadmapMap[last.id])) continue
      page = last.page
      selectedId = last.id
      return
    }
    if (page === "today") close()
    else {
      page = "today"
      selectedId = ""
    }
  }

  // ---- dialogs and small helpers
  function ask(message, confirmText, action) {
    pendingConfirm = action
    confirm.message = message
    confirm.confirmText = confirmText
    confirm.selectedIndex = 1
    confirm.opened = true
  }

  function prompt(title, fields, confirmText, action) {
    promptDialog.show(title, fields, confirmText, action)
  }

  function editCourse(course) {
    courseEdit.show(course)
  }

  function webAdd(values, onDone) {
    var args = ["web-add", values.url]
    if (values.course) args = args.concat(["--course", values.course])
    if (values.title) args = args.concat(["--title", values.title])
    if (values.topic) args = args.concat(["--topic", values.topic])
    if (values.password) args = args.concat(["--password", values.password])
    scanEngine.call(args, undefined, function(payload) {
      if (payload.error === undefined) {
        if (payload.scan) study.showScanResult(payload.scan)
        study.refresh()
      }
      if (onDone) onDone(payload)
    })
  }

  function openWebAdd(courseId) { webAddDialog.show(courseId || "") }

  function webRefresh(courseId) {
    scanEngine.call(["web-refresh", courseId], undefined, function(payload) {
      if (payload.error !== undefined) { study.showNotice(payload.error, true); return }
      study.showScanResult(payload)
      study.refresh()
    })
  }

  function download(courseId, stop) {
    engine.call(stop ? ["download", courseId, "--stop"] : ["download", courseId], undefined, function(payload) {
      if (payload.error !== undefined) { study.showNotice(payload.error, true); return }
      study.showNotice(stop ? (payload.stopped ? "Download stopped" : "That download was not running")
                                : "Downloading " + payload.pending + " videos", false)
      study.refresh()
    })
  }

  function deleteDownloads(courseId) {
    engine.call(["downloads-delete", courseId], undefined, function(payload) {
      if (payload.error !== undefined) { study.showNotice(payload.error, true); return }
      study.showNotice(payload.removed + " files deleted", false)
      study.refresh()
    })
  }

  function copyText(text) {
    Quickshell.execDetached(["wl-copy", "--", String(text)])
    showNotice("Copied", false)
  }

  function openExternal(target) {
    Util.execArgv(["xdg-open", String(target)])
  }

  function showNotice(text, urgent) {
    notice = String(text || "")
    noticeUrgent = urgent === true
    noticeTimer.restart()
  }

  StudyEngine {
    id: engine
    program: study.pluginPath("bin/study")
    timeoutMs: 20000
  }

  StudyEngine {
    id: scanEngine
    program: study.pluginPath("bin/study")
    timeoutMs: 600000
  }

  FileView {
    path: study.view ? study.view.paths.state : ""
    watchChanges: true
    printErrors: false
    onFileChanged: refreshDebounce.restart()
  }

  FileView {
    path: study.view ? study.view.paths.library : ""
    watchChanges: true
    printErrors: false
    onFileChanged: refreshDebounce.restart()
  }

  Timer {
    id: refreshDebounce
    interval: 400
    onTriggered: if (study.opened) study.refresh()
  }

  Timer {
    interval: 15000
    repeat: true
    running: study.opened
    onTriggered: study.refresh()
  }

  Timer {
    id: noticeTimer
    interval: 5000
    onTriggered: study.notice = ""
  }

  QtObject {
    id: dismissOwner
    readonly property bool popoutSwitchClosing: study.popoutSwitchClosing
    function close() { if (!study.pinned) study.close() }
    function closeForPopoutSwitch() { if (!study.pinned) study.closeForPopoutSwitch() }
  }

  KeyboardPanel {
    id: panel
    anchorItem: study.anchorItem
    owner: dismissOwner
    bar: study.bar
    open: study.opened
    focusTarget: keys
    contentWidth: panel.fittedContentWidth(study.viewWidth)
    contentHeight: panel.cappedContentHeight(study.viewHeight)
    mask: Region {
      x: study.pinned ? panel.cardOrigin.x : 0
      y: study.pinned ? panel.cardOrigin.y : 0
      width: study.pinned ? panel.contentWidth : panel.screenW
      height: study.pinned ? panel.contentHeight : panel.screenH
    }

    FocusScope {
      id: keys
      anchors.fill: parent
      focus: true

      Keys.onPressed: function(event) {
        if (confirm.opened) {
          if (confirm.handleKey(event)) event.accepted = true
          return
        }
        if (todayView.inputActive || timerView.inputActive || summaryView.inputActive) {
          return
        }
        if (event.key === Qt.Key_Escape) {
          event.accepted = true
          if (promptDialog.opened) promptDialog.cancel()
          else if (courseEdit.opened) courseEdit.cancel()
          else if (webAddDialog.opened) { webAddDialog.cancel(); return }
          else study.back()
        } else if (event.text === "1" && !promptDialog.opened && !courseEdit.opened && !webAddDialog.opened) {
          study.go("today", ""); event.accepted = true
        } else if (event.text === "2" && !promptDialog.opened && !courseEdit.opened && !webAddDialog.opened) {
          study.go("timer", ""); event.accepted = true
        } else if (event.text === "3" && !promptDialog.opened && !courseEdit.opened && !webAddDialog.opened) {
          study.go("summary", ""); event.accepted = true
        }
      }

      RowLayout {
        anchors.fill: parent
        spacing: 0

        Sidebar {
          Layout.fillHeight: true
          Layout.preferredWidth: 278
          app: study
          service: study.service
        }

        Rectangle {
          Layout.fillHeight: true
          Layout.preferredWidth: 1
          color: Util.alpha(Commons.Color.foreground, 0.12)
        }

        StackLayout {
          Layout.fillWidth: true
          Layout.fillHeight: true
          // Hard containment: KeyboardPanel only clips while morphing/growing,
          // so an over-wide child (e.g. the library header) could otherwise
          // paint past the card border. Kept together with the header's own
          // elision/bounds so controls shrink instead of hiding.
          clip: true
          currentIndex: ["today", "timer", "summary", "library", "course", "roadmap", "settings"].indexOf(study.page)

          // ── Today (Habits + Tagged Tasks) ─────────────────────────────────
          Item {
            Flickable {
              id: todayFlick
              anchors.fill: parent
              anchors.margins: Style.spacing.panelPadding
              clip: true
              contentWidth: width
              contentHeight: todayHolder.implicitHeight
              boundsBehavior: Flickable.StopAtBounds
              QQC.ScrollBar.vertical: QQC.ScrollBar {}

              Item {
                id: todayHolder
                width: todayFlick.width
                implicitHeight: todayView.implicitHeight

                TodayView {
                  id: todayView
                  width: Math.min(parent.width, Style.space(620))
                  anchors.horizontalCenter: parent.horizontalCenter
                  habits: study.habits
                  todayCompletedIds: study.todayCompletedHabits
                  yesterdayCompletedIds: study.yesterdayCompletedHabits
                  habitLogs: study.habitLogs
                  todayKey: study.todayKey
                  yesterdayKey: study.yesterdayKey
                  tasks: study.tasks
                  foreground: Commons.Color.popups.text
                  accent: Commons.Color.accent
                  urgent: Commons.Color.urgent
                  warning: Commons.Color.warning
                  fontFamily: Style.font.family
                  strings: strings
                  onHabitToggled: function(id, dk) { if (study.service) study.service.toggleHabit(id, dk) }
                  onHabitAdded: function(name) { if (study.service) study.service.addHabit(name) }
                  onHabitRenamed: function(id, name) { if (study.service) study.service.renameHabit(id, name) }
                  onHabitRemoved: function(id) { if (study.service) study.service.removeHabit(id) }
                  onTaskToggled: function(id) { if (study.service) study.service.toggleTask(id) }
                  onTaskAdded: function(text, tag) { if (study.service) study.service.addTask(text, tag) }
                  onTaskRenamed: function(id, text, tag) { if (study.service) study.service.renameTask(id, text, tag) }
                  onTaskRemoved: function(id) { if (study.service) study.service.removeTask(id) }
                  onClearDoneRequested: { if (study.service) study.service.clearCompletedTasks() }
                  onTagRenamed: function(oldTag, newTag) { if (study.service) study.service.renameTag(oldTag, newTag) }
                  onTagRemoved: function(tag) { if (study.service) study.service.removeTag(tag) }
                }
              }
            }
          }

          // ── Timer (Hourglass + Focus Areas) ───────────────────────────────
          Item {
            Flickable {
              id: timerFlick
              anchors.fill: parent
              anchors.margins: Style.spacing.panelPadding
              clip: true
              contentWidth: width
              contentHeight: timerHolder.implicitHeight
              boundsBehavior: Flickable.StopAtBounds
              QQC.ScrollBar.vertical: QQC.ScrollBar {}

              Item {
                id: timerHolder
                width: timerFlick.width
                implicitHeight: Math.max(timerView.implicitHeight, timerFlick.height)
                  height: implicitHeight

                TimerView {
                  id: timerView
                  width: Math.min(parent.width, Style.space(560))
                  anchors.horizontalCenter: parent.horizontalCenter
                  anchors.verticalCenter: parent.verticalCenter
                  timerMode: study.timerMode
                  timerPhase: study.timerPhase
                  completedMode: study.completedMode
                  timerLabel: study.timerLabel
                  focusMinutes: study.focusMinutes
                  breakMinutes: study.breakMinutes
                  displaySeconds: study.displaySeconds
                  elapsedSeconds: study.elapsedSeconds
                  clockText: study.clockText
                  lastCompletedMinutes: study.lastCompletedMinutes
                  lastCompletedLabel: study.lastCompletedLabel
                  remainingFraction: study.remainingFraction
                  flipCount: study.flipCount
                  recentLabels: study.recentLabels
                  foreground: Commons.Color.popups.text
                  accent: Commons.Color.accent
                  urgent: Commons.Color.urgent
                  fontFamily: Style.font.family
                  strings: strings
                  onModeSelected: function(m) { if (study.service) study.service.setTimerMode(m) }
                  onLabelChangedRequested: function(l) { if (study.service) study.service.setTimerLabel(l) }
                  onAreaAddedRequested: function(l) { if (study.service) study.service.addArea(l) }
                  onAreaRenamedRequested: function(oldL, newL) { if (study.service) study.service.renameArea(oldL, newL) }
                  onAreaRemovedRequested: function(l) { if (study.service) study.service.removeArea(l) }
                  onFocusMinutesSelected: function(m) { if (study.service) study.service.setFocusDuration(m) }
                  onBreakMinutesSelected: function(m) { if (study.service) study.service.setBreakDuration(m) }
                  onToggleStartPauseRequested: { if (study.service) study.service.toggleStartPause() }
                  onLogNowRequested: { if (study.service) study.service.logCurrentAndReset() }
                  onResetRequested: { if (study.service) study.service.resetTimer() }
                  onStartBreakRequested: { if (study.service) study.service.startBreakAfterFocus() }
                  onStartFocusRequested: { if (study.service) study.service.startFocusAfterBreak() }
                  onDismissDoneRequested: { if (study.service) study.service.dismissDone() }
                }
              }
            }
          }

          // ── Summary (Heatmap + Day/Week/Month + Editable Entries) ─────────
          Item {
            Flickable {
              id: summaryFlick
              anchors.fill: parent
              anchors.margins: Style.spacing.panelPadding
              clip: true
              contentWidth: width
              contentHeight: summaryHolder.implicitHeight
              boundsBehavior: Flickable.StopAtBounds
              QQC.ScrollBar.vertical: QQC.ScrollBar {}

              Item {
                id: summaryHolder
                width: summaryFlick.width
                implicitHeight: summaryView.implicitHeight

                SummaryView {
                  id: summaryView
                  width: Math.min(parent.width, Style.space(620))
                  anchors.horizontalCenter: parent.horizontalCenter
                  heatmap: study.heatmapData
                  store: study.store
                  todayKey: study.todayKey
                  defaultArea: study.timerLabel
                  foreground: Commons.Color.popups.text
                  accent: Commons.Color.accent
                  urgent: Commons.Color.urgent
                  fontFamily: Style.font.family
                  strings: strings
                  onSessionAdded: function(lbl, mins) { if (study.service) study.service.addManualSession(lbl, mins, study.todayKey) }
                  onSessionUpdated: function(id, lbl, mins) { if (study.service) study.service.updateSession(id, lbl, mins) }
                  onSessionRemoved: function(id) { if (study.service) study.service.removeSession(id) }
                }
              }
            }
          }

          LibraryView { app: study }
          CourseView {
            app: study
            course: study.selectedCourse
          }
          RoadmapView {
            app: study
            roadmap: study.selectedRoadmap
          }
          SettingsView { app: study }
        }
      }

      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.spacing.huge
        z: 40
        visible: study.notice !== ""
        width: Math.min(noticeText.implicitWidth + 2 * Style.spacing.xxl, parent.width - 64)
        height: noticeText.contentHeight + 2 * Style.spacing.lg
        radius: Style.cornerRadius
        color: Commons.Color.popups.background
        border.width: Style.normalBorderWidth
        border.color: study.noticeUrgent ? Commons.Color.urgent : Commons.Color.accent

        Text {
          id: noticeText
          textFormat: Text.PlainText
          anchors.fill: parent
          anchors.leftMargin: Style.spacing.xxl
          anchors.rightMargin: Style.spacing.xxl
          verticalAlignment: Text.AlignVCenter
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.Wrap
          text: study.notice
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        MouseArea {
          anchors.fill: parent
          onClicked: study.notice = ""
        }
      }

      PromptDialog {
        id: promptDialog
        anchors.fill: parent
        z: 20
        onClosed: study.focusKeys()
      }

      CourseEditDialog {
        id: courseEdit
        anchors.fill: parent
        z: 20
        app: study
        onClosed: study.focusKeys()
      }

      WebAddDialog {
        id: webAddDialog
        anchors.fill: parent
        z: 20
        app: study
        onClosed: study.focusKeys()
      }

      ConfirmDialog {
        id: confirm
        anchors.fill: parent
        z: 30
        background: Commons.Color.popups.background
        onConfirmed: {
          var action = study.pendingConfirm
          study.pendingConfirm = null
          opened = false
          study.focusKeys()
          if (action) action()
        }
        onCanceled: {
          study.pendingConfirm = null
          opened = false
          study.focusKeys()
        }
      }

      MouseArea {
        id: grip
        width: panel.padding + Style.space(4)
        height: panel.padding + Style.space(4)
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: -(panel.padding + 2)
        anchors.bottomMargin: -(panel.padding + 2)
        z: 50
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.SizeFDiagCursor
        acceptedButtons: Qt.LeftButton
        property point dragStart
        property int startWidth: 0
        property int startHeight: 0
        onPressed: function(mouse) {
          dragStart = mapToItem(null, mouse.x, mouse.y)
          startWidth = study.viewWidth
          startHeight = study.viewHeight
          study.resizing = true
        }
        onPositionChanged: function(mouse) {
          if (!pressed) return
          var point = mapToItem(null, mouse.x, mouse.y)
          study.setViewSize(startWidth + (point.x - dragStart.x), startHeight + (point.y - dragStart.y))
        }
        onReleased: study.commitView()

        Text {
          textFormat: Text.PlainText
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          text: "\u25E2"
          color: grip.containsMouse || grip.pressed ? Commons.Color.accent : Commons.Color.muted
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}
