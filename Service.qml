import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "model/StudyModel.js" as Model

// Long-lived singleton service owning persistent Study data, drift-free
// focus/break/stopwatch timer state, and completion notifications.
Item {
  id: root

  property var shell: null
  property var manifest: null
  property string omarchyPath: ""

  readonly property string homeDir: Quickshell.env("HOME")
  readonly property string dataDir: homeDir + "/.local/share/omarchy/study"
  readonly property string dataPath: dataDir + "/data.json"

  property bool dirReady: false
  property bool loaded: false
  property string lastWrittenJson: ""
  property var store: Model.emptyStore()
  property string todayKey: Model.dateKeyFromMs(Date.now())

  // Live timer state (idle starts zero timers).
  property string timerMode: "focus"      // "focus" | "break" | "stopwatch"
  property string timerPhase: "idle"      // "idle" | "running" | "paused" | "done"
  property string completedMode: ""       // "focus" | "break"
  property string timerLabel: "Focus"
  property int focusMinutes: 25
  property int breakMinutes: 5
  property real targetMs: 25 * 60 * 1000
  property real accumulatedMs: 0
  property real startedAtMs: 0
  property real nowMs: Date.now()
  property int lastCompletedMinutes: 0
  property string lastCompletedLabel: ""
  property int flipCounter: 0

  readonly property real elapsedMs: {
    if (timerPhase === "idle") return 0
    if (timerPhase === "done") return targetMs
    var extra = timerPhase === "running" ? Math.max(0, nowMs - startedAtMs) : 0
    return accumulatedMs + extra
  }

  readonly property real remainingMs: timerMode === "stopwatch"
    ? 0
    : Math.max(0, targetMs - elapsedMs)

  readonly property real remainingFraction: {
    if (timerPhase === "idle") return 1.0
    if (timerPhase === "done") return 0.0
    if (timerMode === "stopwatch") {
      return 1.0 - ((elapsedMs % 60000) / 60000)
    }
    return targetMs > 0 ? Math.max(0, Math.min(1, remainingMs / targetMs)) : 0
  }

  readonly property int displaySeconds: timerMode === "stopwatch"
    ? Math.floor(elapsedMs / 1000)
    : Math.ceil(remainingMs / 1000)

  readonly property string clockText: Model.formatClock(displaySeconds)

  // Derived summaries reactively computed whenever `store` or `todayKey` changes.
  readonly property string yesterdayKey: Model.addDaysToKey(todayKey, -1)
  readonly property var habits: store.habits || []
  readonly property var habitLogs: store.habitLogs || ({})
  readonly property var tasks: store.tasks || []
  readonly property var sessions: store.sessions || []
  readonly property var areas: store.areas || Model.DEFAULT_AREAS
  readonly property var todayCompletedHabits: habitLogs[todayKey] || []
  readonly property var yesterdayCompletedHabits: habitLogs[yesterdayKey] || []

  readonly property int habitsDoneToday: {
    var done = 0
    var list = todayCompletedHabits
    var valid = {}
    for (var i = 0; i < habits.length; i++) valid[habits[i].id] = true
    for (var j = 0; j < list.length; j++) if (valid[list[j]]) done++
    return done
  }

  readonly property int openTaskCount: {
    var count = 0
    for (var i = 0; i < tasks.length; i++) if (!tasks[i].done) count++
    return count
  }

  readonly property var heatmapData: Model.buildHeatmap(store, todayKey, Model.HEATMAP_WEEKS)
  readonly property int currentStreak: heatmapData.currentStreak
  readonly property int bestStreak: heatmapData.bestStreak

  readonly property var recentLabels: {
    var out = []
    var seen = {}
    var list = Array.isArray(areas) ? areas : []
    for (var i = 0; i < list.length; i++) {
      var clean = Model.cleanText(list[i], 40)
      if (!clean || seen[clean.toLowerCase()]) continue
      seen[clean.toLowerCase()] = true
      out.push(clean)
    }
    return out
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function refreshDate() {
    var k = Model.dateKeyFromMs(Date.now())
    if (k !== todayKey) todayKey = k
  }

  function applySettings(next) {
    if (!next || typeof next !== "object") return
    // Only adopt bar settings defaults before user has customized prefs or if idle.
    if (!loaded && timerPhase === "idle") {
      if (next.focusMinutes !== undefined) {
        var fm = Math.max(1, Math.min(240, Math.round(Number(next.focusMinutes) || 25)))
        focusMinutes = fm
        if (timerMode === "focus") targetMs = fm * 60 * 1000
      }
      if (next.breakMinutes !== undefined) {
        var bm = Math.max(1, Math.min(60, Math.round(Number(next.breakMinutes) || 5)))
        breakMinutes = bm
        if (timerMode === "break") targetMs = bm * 60 * 1000
      }
    }
  }

  function saveStore(nextStore) {
    var normalized = Model.normalizeStore(nextStore)
    store = normalized
    if (dirReady && loaded) {
      var serialized = JSON.stringify(normalized, null, 2) + "\n"
      lastWrittenJson = serialized.trim()
      dataFile.setText(serialized)
    }
  }

  function cloneStore() {
    return JSON.parse(JSON.stringify(store))
  }

  // --- Habits ---

  function addHabit(rawName) {
    refreshDate()
    var name = Model.cleanText(rawName, 60)
    if (!name) return false
    var next = cloneStore()
    if (next.habits.length >= Model.MAX_HABITS) return false
    next.habits.push({
      id: Model.makeId("h"),
      name: name,
      createdDate: todayKey
    })
    saveStore(next)
    return true
  }

  function toggleHabit(habitId, dateKeyOpt) {
    refreshDate()
    var dk = dateKeyOpt || todayKey
    var next = cloneStore()
    var list = Array.isArray(next.habitLogs[dk]) ? next.habitLogs[dk].slice() : []
    var idx = list.indexOf(habitId)
    if (idx === -1) list.push(habitId)
    else list.splice(idx, 1)
    if (list.length > 0) next.habitLogs[dk] = list
    else delete next.habitLogs[dk]
    saveStore(next)
  }

  function renameHabit(habitId, rawName) {
    refreshDate()
    var name = Model.cleanText(rawName, 60)
    if (!name) return false
    var next = cloneStore()
    var changed = false
    for (var i = 0; i < next.habits.length; i++) {
      if (next.habits[i].id === habitId) {
        if (next.habits[i].name !== name) {
          next.habits[i].name = name
          changed = true
        }
        break
      }
    }
    if (changed) saveStore(next)
    return changed
  }

  function removeHabit(habitId) {
    refreshDate()
    var next = cloneStore()
    next.habits = next.habits.filter(function(h) { return h.id !== habitId })
    for (var dk in next.habitLogs) {
      next.habitLogs[dk] = next.habitLogs[dk].filter(function(id) { return id !== habitId })
      if (next.habitLogs[dk].length === 0) delete next.habitLogs[dk]
    }
    saveStore(next)
  }

  function isHabitDoneToday(habitId) {
    return todayCompletedHabits.indexOf(habitId) !== -1
  }

  function habitStreakFor(habitId) {
    return Model.habitStreak(habitId, habitLogs, todayKey)
  }

  // --- Tasks ---

  function addTask(rawText, explicitTag) {
    refreshDate()
    var parsed = Model.parseTaskInput(rawText, explicitTag)
    if (!parsed.text) return false
    var next = cloneStore()
    if (next.tasks.length >= Model.MAX_TASKS) return false
    next.tasks.unshift({
      id: Model.makeId("t"),
      text: parsed.text,
      tag: parsed.tag,
      done: false,
      createdAt: Date.now()
    })
    saveStore(next)
    return true
  }

  function toggleTask(taskId) {
    refreshDate()
    var next = cloneStore()
    for (var i = 0; i < next.tasks.length; i++) {
      if (next.tasks[i].id === taskId) {
        next.tasks[i].done = !next.tasks[i].done
        break
      }
    }
    saveStore(next)
  }

  function renameTask(taskId, rawText, rawTag) {
    refreshDate()
    var parsed = Model.parseTaskInput(rawText, rawTag)
    if (!parsed.text) return false
    var next = cloneStore()
    var changed = false
    for (var i = 0; i < next.tasks.length; i++) {
      if (next.tasks[i].id === taskId) {
        next.tasks[i].text = parsed.text
        next.tasks[i].tag = parsed.tag
        changed = true
        break
      }
    }
    if (changed) saveStore(next)
    return changed
  }

  function removeTask(taskId) {
    refreshDate()
    var next = cloneStore()
    next.tasks = next.tasks.filter(function(t) { return t.id !== taskId })
    saveStore(next)
  }

  function renameTag(oldTag, newRawTag) {
    refreshDate()
    var from = Model.cleanTag(oldTag)
    var to = Model.cleanTag(newRawTag)
    if (!from || !to || from === to) return false
    var next = cloneStore()
    var changed = false
    for (var i = 0; i < next.tasks.length; i++) {
      if (next.tasks[i].tag === from) {
        next.tasks[i].tag = to
        changed = true
      }
    }
    if (changed) saveStore(next)
    return changed
  }

  function removeTag(rawTag) {
    refreshDate()
    var target = Model.cleanTag(rawTag)
    if (!target) return false
    var next = cloneStore()
    var changed = false
    for (var i = 0; i < next.tasks.length; i++) {
      if (next.tasks[i].tag === target) {
        next.tasks[i].tag = ""
        changed = true
      }
    }
    if (changed) saveStore(next)
    return changed
  }

  function clearCompletedTasks() {
    refreshDate()
    var next = cloneStore()
    next.tasks = next.tasks.filter(function(t) { return !t.done })
    saveStore(next)
  }

  // --- Timer & Time Logging ---

  function setTimerMode(mode) {
    if (mode !== "focus" && mode !== "break" && mode !== "stopwatch") return
    if (timerPhase === "running" || timerPhase === "paused") return
    timerPhase = "idle"
    completedMode = ""
    timerMode = mode
    accumulatedMs = 0
    startedAtMs = 0
    if (mode === "focus") targetMs = focusMinutes * 60 * 1000
    else if (mode === "break") targetMs = breakMinutes * 60 * 1000
    else targetMs = 0
  }

  function setTimerLabel(rawLabel) {
    var clean = Model.cleanText(rawLabel, 40) || "Focus"
    timerLabel = clean
    var next = cloneStore()
    next.prefs.lastLabel = clean
    if (!Array.isArray(next.areas)) next.areas = Model.DEFAULT_AREAS.slice()
    var exists = false
    for (var i = 0; i < next.areas.length; i++) {
      if (next.areas[i].toLowerCase() === clean.toLowerCase()) {
        exists = true
        break
      }
    }
    if (!exists && next.areas.length < Model.MAX_AREAS) next.areas.push(clean)
    saveStore(next)
  }

  function addArea(rawLabel) {
    var clean = Model.cleanText(rawLabel, 40)
    if (!clean) return false
    setTimerLabel(clean)
    return true
  }

  function renameArea(oldLabel, newRawLabel) {
    var from = Model.cleanText(oldLabel, 40)
    var to = Model.cleanText(newRawLabel, 40)
    if (!from || !to) return false
    var next = cloneStore()
    if (!Array.isArray(next.areas)) next.areas = Model.DEFAULT_AREAS.slice()
    var fromLow = from.toLowerCase()
    var toLow = to.toLowerCase()
    var out = []
    var seen = {}
    for (var i = 0; i < next.areas.length; i++) {
      var item = next.areas[i].toLowerCase() === fromLow ? to : next.areas[i]
      var k = item.toLowerCase()
      if (!seen[k]) {
        seen[k] = true
        out.push(item)
      }
    }
    if (!seen[toLow] && out.length < Model.MAX_AREAS) out.push(to)
    next.areas = out
    for (var s = 0; s < next.sessions.length; s++) {
      if (String(next.sessions[s].label || "").toLowerCase() === fromLow) {
        next.sessions[s].label = to
      }
    }
    if (timerLabel.toLowerCase() === fromLow) {
      timerLabel = to
      next.prefs.lastLabel = to
    }
    saveStore(next)
    return true
  }

  function removeArea(rawLabel) {
    var target = Model.cleanText(rawLabel, 40)
    if (!target) return false
    var low = target.toLowerCase()
    var next = cloneStore()
    if (!Array.isArray(next.areas)) next.areas = Model.DEFAULT_AREAS.slice()
    next.areas = next.areas.filter(function(a) { return a.toLowerCase() !== low })
    if (timerLabel.toLowerCase() === low) {
      var fallback = next.areas.length > 0 ? next.areas[0] : "Focus"
      timerLabel = fallback
      next.prefs.lastLabel = fallback
    }
    saveStore(next)
    return true
  }

  function setFocusDuration(minutes) {
    var m = Math.max(1, Math.min(240, Math.round(Number(minutes) || 25)))
    focusMinutes = m
    if (timerMode === "focus" && timerPhase === "idle") {
      targetMs = m * 60 * 1000
    }
    var next = cloneStore()
    next.prefs.focusMinutes = m
    saveStore(next)
  }

  function setBreakDuration(minutes) {
    var m = Math.max(1, Math.min(60, Math.round(Number(minutes) || 5)))
    breakMinutes = m
    if (timerMode === "break" && timerPhase === "idle") {
      targetMs = m * 60 * 1000
    }
    var next = cloneStore()
    next.prefs.breakMinutes = m
    saveStore(next)
  }

  function startTimer() {
    refreshDate()
    if (timerPhase === "running") return
    if (timerPhase === "done") {
      accumulatedMs = 0
      completedMode = ""
    }
    if (timerPhase === "idle" || timerPhase === "done") {
      if (timerMode === "focus") targetMs = focusMinutes * 60 * 1000
      else if (timerMode === "break") targetMs = breakMinutes * 60 * 1000
      else targetMs = 0
      accumulatedMs = 0
      flipCounter++
    }
    nowMs = Date.now()
    startedAtMs = nowMs
    timerPhase = "running"
  }

  function pauseTimer() {
    if (timerPhase !== "running") return
    nowMs = Date.now()
    accumulatedMs = accumulatedMs + Math.max(0, nowMs - startedAtMs)
    startedAtMs = 0
    timerPhase = "paused"
  }

  function toggleStartPause() {
    if (timerPhase === "running") pauseTimer()
    else if (timerPhase === "done") dismissDone()
    else startTimer()
  }

  function resetTimer() {
    timerPhase = "idle"
    completedMode = ""
    accumulatedMs = 0
    startedAtMs = 0
    if (timerMode === "focus") targetMs = focusMinutes * 60 * 1000
    else if (timerMode === "break") targetMs = breakMinutes * 60 * 1000
    else targetMs = 0
  }

  function dismissDone() {
    if (timerPhase !== "done") return
    resetTimer()
  }

  function startBreakAfterFocus() {
    completedMode = ""
    timerPhase = "idle"
    timerMode = "break"
    targetMs = breakMinutes * 60 * 1000
    accumulatedMs = 0
    startTimer()
  }

  function startFocusAfterBreak() {
    completedMode = ""
    timerPhase = "idle"
    timerMode = "focus"
    targetMs = focusMinutes * 60 * 1000
    accumulatedMs = 0
    startTimer()
  }

  function recordSession(label, seconds) {
    var sec = Math.max(0, Math.min(86400, Math.round(Number(seconds) || 0)))
    if (sec < 5) return false
    refreshDate()
    var now = Date.now()
    var next = cloneStore()
    next.sessions.push({
      id: Model.makeId("s"),
      label: Model.cleanText(label || timerLabel || "Focus", 40) || "Focus",
      seconds: sec,
      endedAt: now,
      date: Model.dateKeyFromMs(now)
    })
    if (next.sessions.length > Model.MAX_SESSIONS) {
      next.sessions = next.sessions.slice(next.sessions.length - Model.MAX_SESSIONS)
    }
    saveStore(next)
    return true
  }

  // Manually finish & log current focus or stopwatch elapsed time.
  function logCurrentAndReset() {
    nowMs = Date.now()
    var secs = Math.round(elapsedMs / 1000)
    if (timerMode !== "break" && secs >= 5) {
      recordSession(timerLabel, secs)
    }
    resetTimer()
  }

  function completeCountdown() {
    if (timerPhase !== "running" || timerMode === "stopwatch") return
    nowMs = Date.now()
    if (remainingMs > 200) return

    var mode = timerMode
    var mins = Math.max(1, Math.round(targetMs / 60000))
    var lbl = Model.cleanText(timerLabel, 40) || "Focus"

    if (mode === "focus") {
      recordSession(lbl, Math.round(targetMs / 1000))
    }

    lastCompletedMinutes = mins
    lastCompletedLabel = lbl
    completedMode = mode
    timerPhase = "done"
    accumulatedMs = targetMs
    startedAtMs = 0
    sendCompletionNotification(mode, mins, lbl)
  }

  function sendCompletionNotification(mode, minutes, label) {
    var appName = strings.t("app.name")
    var minsFmt = Commons.I18n.formatNumber(minutes)
    var brkFmt = Commons.I18n.formatNumber(root.breakMinutes)
    var headline = mode === "break"
      ? strings.t("timer.notifyBreakTitle")
      : strings.t("timer.notifyFocusTitle")
    var body = mode === "break"
      ? strings.t("timer.notifyBreakBody").arg(minsFmt)
      : strings.t("timer.notifyFocusBody").arg(minsFmt).arg(label).arg(brkFmt)

    Util.execArgv([
      "omarchy-notification-send",
      "--app-name", appName,
      "-g", mode === "break" ? "󰅶" : "󰔟",
      "-u", "critical",
      headline,
      body
    ])
  }

  function addManualSession(rawLabel, minutes, dateKeyOpt) {
    var mins = Math.max(1, Math.min(1440, Math.round(Number(minutes) || 0)))
    if (mins <= 0) return false
    var lbl = Model.cleanText(rawLabel || timerLabel || "Focus", 40) || "Focus"
    refreshDate()
    var dk = /^\d{4}-\d{2}-\d{2}$/.test(String(dateKeyOpt || "")) ? String(dateKeyOpt) : todayKey
    var now = Date.now()
    var next = cloneStore()
    next.sessions.push({
      id: Model.makeId("s"),
      label: lbl,
      seconds: mins * 60,
      endedAt: now,
      date: dk
    })
    if (next.sessions.length > Model.MAX_SESSIONS) {
      next.sessions = next.sessions.slice(next.sessions.length - Model.MAX_SESSIONS)
    }
    saveStore(next)
    return true
  }

  function updateSession(sessionId, rawLabel, minutes) {
    var mins = Math.max(1, Math.min(1440, Math.round(Number(minutes) || 0)))
    if (mins <= 0) return false
    var lbl = Model.cleanText(rawLabel, 40) || "Focus"
    refreshDate()
    var next = cloneStore()
    var changed = false
    for (var i = 0; i < next.sessions.length; i++) {
      if (next.sessions[i].id === sessionId) {
        next.sessions[i].label = lbl
        next.sessions[i].seconds = mins * 60
        changed = true
        break
      }
    }
    if (changed) saveStore(next)
    return changed
  }

  function removeSession(sessionId) {
    refreshDate()
    var next = cloneStore()
    next.sessions = next.sessions.filter(function(s) { return s.id !== sessionId })
    saveStore(next)
  }

  function summaryFor(period) {
    return Model.periodSummary(store, todayKey, period)
  }

  // Runs only while timer is actively counting.
  Timer {
    id: tickTimer
    interval: 500
    running: root.timerPhase === "running"
    repeat: true
    onTriggered: {
      root.nowMs = Date.now()
      root.refreshDate()
      if (root.timerMode !== "stopwatch" && root.remainingMs <= 0) {
        root.completeCountdown()
      }
    }
  }

  // Exact alarm so countdown completes on the dot even between tick boundaries.
  Timer {
    id: alarmTimer
    interval: Math.max(50, root.remainingMs + 40)
    running: root.timerPhase === "running" && root.timerMode !== "stopwatch"
    repeat: false
    onTriggered: root.completeCountdown()
  }

  Process {
    id: ensureDirProc
    command: ["mkdir", "-p", "--", root.dataDir]
    onExited: root.dirReady = true
  }

  Timer {
    id: externalReloadTimer
    interval: 250
    onTriggered: if (root.dirReady) dataFile.reload()
  }

  FileView {
    id: dataFile
    path: root.dirReady ? root.dataPath : ""
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onFileChanged: externalReloadTimer.restart()
    onLoaded: {
      var rawText = text()
      if (root.loaded && root.lastWrittenJson !== "" && String(rawText || "").trim() === root.lastWrittenJson) {
        return
      }
      var parsed = Model.emptyStore()
      try {
        if (rawText && rawText.trim() !== "") parsed = JSON.parse(rawText)
      } catch (e) {
        parsed = Model.emptyStore()
      }
      var norm = Model.normalizeStore(parsed)
      root.store = norm
      root.focusMinutes = norm.prefs.focusMinutes
      root.breakMinutes = norm.prefs.breakMinutes
      root.timerLabel = norm.prefs.lastLabel || "Focus"
      if (root.timerPhase === "idle") {
        root.targetMs = (root.timerMode === "break" ? root.breakMinutes : root.focusMinutes) * 60 * 1000
      }
      root.loaded = true
    }
    onLoadFailed: {
      var initial = Model.emptyStore()
      root.store = initial
      root.loaded = true
      if (root.dirReady) {
        dataFile.setText(JSON.stringify(initial, null, 2) + "\n")
      }
    }
  }

  Component.onCompleted: {
    ensureDirProc.running = true
  }
}
