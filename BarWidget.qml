import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "model/StudyModel.js" as Model

// Unified bar widget: displays the study/habits icon or live animated Hourglass
// + timer readout, opens the full Study + Study workspace panel on click,
// toggles the timer on right-click, and resumes the last course video on middle-click.
BarWidget {
  id: root
  moduleName: "unyxed.study"

  readonly property var service: bar && bar.shell && typeof bar.shell.serviceFor === "function"
    ? bar.shell.serviceFor(moduleName) : null

  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  function open() { if (panelLoader.item) panelLoader.item.open() }
  function close() { if (panelLoader.item) panelLoader.item.close() }
  function toggle() { if (panelLoader.item) panelLoader.item.toggle() }
  function closeForPopoutSwitch() {
    if (panelLoader.item && typeof panelLoader.item.closeForPopoutSwitch === "function")
      panelLoader.item.closeForPopoutSwitch()
  }

  // Preview overrides for `omarchy agent look plugin --set ...`
  property string previewClock: ""
  property bool previewActive: false

  readonly property string binPath: {
    var url = String(Qt.resolvedUrl("bin/study"))
    return url.indexOf("file://") === 0 ? decodeURIComponent(url.substring(7)) : url
  }

  readonly property var habits: service ? service.habits : []
  readonly property int habitsDoneToday: service ? service.habitsDoneToday : 0
  readonly property int openTaskCount: service ? service.openTaskCount : 0
  readonly property string timerMode: service ? service.timerMode : "focus"
  readonly property string timerPhase: service ? service.timerPhase : "idle"
  readonly property string completedMode: service ? service.completedMode : ""
  readonly property string timerLabel: service ? service.timerLabel : "Focus"
  readonly property string clockText: previewClock !== "" ? previewClock : (service ? service.clockText : "25:00")
  readonly property real remainingFraction: previewClock !== "" ? 0.62 : (service ? service.remainingFraction : 1.0)
  readonly property bool barRunningOrPaused: previewClock !== "" || timerPhase === "running" || timerPhase === "paused"
  readonly property bool barUrgent: previewActive || timerPhase === "done"

  property string courseSummary: ""

  readonly property string barTooltipRaw: {
    var base = ""
    if (timerPhase === "done") {
      base = strings.t("bar.tooltip.done").arg(completedMode === "break" ? strings.t("mini.break") : strings.t("mini.focus"))
    } else if (timerPhase === "running") {
      base = strings.t("bar.tooltip.running")
        .arg(timerMode === "break" ? strings.t("mini.break") : (timerLabel || strings.t("mini.focus")))
        .arg(clockText)
        .arg(strings.t("header.todayHabits").arg(Commons.I18n.formatNumber(habitsDoneToday)).arg(Commons.I18n.formatNumber(habits.length)))
    } else if (timerPhase === "paused") {
      base = strings.t("bar.tooltip.paused")
        .arg(timerMode === "break" ? strings.t("mini.break") : (timerLabel || strings.t("mini.focus")))
        .arg(clockText)
    } else {
      base = strings.t("bar.tooltip.idle")
        .arg(Commons.I18n.formatNumber(habitsDoneToday))
        .arg(Commons.I18n.formatNumber(habits.length))
        .arg(Commons.I18n.formatNumber(openTaskCount))
    }
    return courseSummary ? (base + "\n" + courseSummary) : base
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    target.bar = root.bar
    target.settings = root.settings
    target.anchorItem = button
    target.hostWidget = root
  }

  function pushSettings() {
    if (service && typeof service.applySettings === "function") service.applySettings(settings)
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onBarChanged: injectPanel()
  onSettingsChanged: {
    injectPanel()
    pushSettings()
  }
  onServiceChanged: pushSettings()
  Component.onCompleted: pushSettings()

  Loader {
    id: panelLoader
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.timerPhase === "done" ? "󰂜" : String.fromCodePoint(0xF16C9)
    iconComponent: (root.barRunningOrPaused || root.timerPhase === "done") ? barHourglassComponent : null
    labelText: root.vertical ? "" : (root.barRunningOrPaused ? root.clockText : "")
    active: root.barUrgent
    dimmed: root.timerPhase === "paused"
    tooltipText: Model.escapeMarkup(root.barTooltipRaw, 260)
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        if (root.service) root.service.toggleStartPause()
      } else if (mouseButton === Qt.MiddleButton) {
        Util.execArgv([root.binPath, "resume", "--notify"])
      } else {
        root.toggle()
      }
    }
    onTooltipHoveredChanged: {
      if (tooltipHovered && !summaryProc.running) summaryProc.running = true
    }
  }

  Component {
    id: barHourglassComponent
    HourglassVisual {
      size: Style.bar.iconSize
      remaining: root.remainingFraction
      pouring: root.timerPhase === "running"
      done: root.timerPhase === "done"
      foreground: button.active && button.useActiveColor ? button.activeColor : button.foreground
      accent: Commons.Color.accent
    }
  }

  Process {
    id: summaryProc
    command: [root.binPath, "summary"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var data = JSON.parse(String(text || ""))
          if (data.text) root.courseSummary = String(data.text)
        } catch (e) {}
      }
    }
  }
}
