.pragma library

var MAX_HABITS = 30
var MAX_TASKS = 200
var MAX_SESSIONS = 2000
var MAX_DAYS_LOGS = 400
var MAX_AREAS = 24
var HEATMAP_WEEKS = 14
var DEFAULT_AREAS = ["Focus", "Coding", "Study", "Reading"]

function pad2(n) {
  return n < 10 ? "0" + n : String(n)
}

function dateKeyFromMs(ms) {
  var d = new Date(ms || Date.now())
  return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate())
}

function addDaysToKey(key, deltaDays) {
  var parts = String(key || "").split("-")
  if (parts.length !== 3) return dateKeyFromMs(Date.now())
  var d = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]))
  d.setDate(d.getDate() + deltaDays)
  return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate())
}

function cleanText(value, maxLen) {
  var s = String(value || "").replace(/[\r\n\t]+/g, " ").replace(/\s+/g, " ").trim()
  if (maxLen && s.length > maxLen) s = s.substring(0, maxLen).trim()
  return s
}

function cleanTag(value) {
  var s = cleanText(value, 24).replace(/^#+/, "").replace(/\s+/g, "-").toLowerCase()
  s = s.replace(/[^a-z0-9_-]/g, "")
  return s.substring(0, 20)
}

function escapeMarkup(value, maxLen) {
  var s = String(value || "")
  if (maxLen && s.length > maxLen) s = s.substring(0, maxLen)
  return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
}

function makeId(prefix) {
  return prefix + Date.now() + "_" + Math.floor(Math.random() * 100000)
}

function emptyStore() {
  return {
    version: 1,
    habits: [],
    habitLogs: {},
    tasks: [],
    sessions: [],
    areas: DEFAULT_AREAS.slice(),
    prefs: {
      focusMinutes: 25,
      breakMinutes: 5,
      lastLabel: "Focus"
    }
  }
}

function normalizeStore(raw) {
  var src = (raw && typeof raw === "object" && !Array.isArray(raw)) ? raw : {}
  var out = emptyStore()

  if (Array.isArray(src.habits)) {
    var seenH = {}
    for (var i = 0; i < src.habits.length && out.habits.length < MAX_HABITS; i++) {
      var h = src.habits[i]
      if (!h || typeof h !== "object") continue
      var hid = cleanText(h.id, 48)
      var hname = cleanText(h.name, 60)
      if (!hid || !hname || seenH[hid]) continue
      seenH[hid] = true
      var createdDate = /^\d{4}-\d{2}-\d{2}$/.test(String(h.createdDate || ""))
        ? String(h.createdDate)
        : dateKeyFromMs(Number(h.createdAt) || Date.now())
      out.habits.push({
        id: hid,
        name: hname,
        createdDate: createdDate
      })
    }
  }

  if (src.habitLogs && typeof src.habitLogs === "object" && !Array.isArray(src.habitLogs)) {
    var keys = Object.keys(src.habitLogs).sort()
    if (keys.length > MAX_DAYS_LOGS) keys = keys.slice(keys.length - MAX_DAYS_LOGS)
    for (var k = 0; k < keys.length; k++) {
      var dk = keys[k]
      if (!/^\d{4}-\d{2}-\d{2}$/.test(dk)) continue
      var arr = src.habitLogs[dk]
      if (!Array.isArray(arr)) continue
      var dedup = []
      var seenIds = {}
      for (var j = 0; j < arr.length && dedup.length < MAX_HABITS; j++) {
        var id = cleanText(arr[j], 48)
        if (id && !seenIds[id]) {
          seenIds[id] = true
          dedup.push(id)
        }
      }
      if (dedup.length > 0) out.habitLogs[dk] = dedup
    }
  }

  if (Array.isArray(src.tasks)) {
    var seenT = {}
    for (var t = 0; t < src.tasks.length && out.tasks.length < MAX_TASKS; t++) {
      var task = src.tasks[t]
      if (!task || typeof task !== "object") continue
      var tid = cleanText(task.id, 48)
      var ttext = cleanText(task.text, 140)
      if (!tid || !ttext || seenT[tid]) continue
      seenT[tid] = true
      out.tasks.push({
        id: tid,
        text: ttext,
        tag: cleanTag(task.tag || ""),
        done: !!task.done,
        createdAt: Number(task.createdAt) || Date.now()
      })
    }
  }

  if (Array.isArray(src.sessions)) {
    var sStart = Math.max(0, src.sessions.length - MAX_SESSIONS)
    for (var s = sStart; s < src.sessions.length; s++) {
      var ses = src.sessions[s]
      if (!ses || typeof ses !== "object") continue
      var sec = Math.max(0, Math.min(86400, Math.round(Number(ses.seconds) || 0)))
      if (sec <= 0) continue
      var label = cleanText(ses.label || "Focus", 40) || "Focus"
      var endedAt = Number(ses.endedAt) || Date.now()
      var sdate = /^\d{4}-\d{2}-\d{2}$/.test(String(ses.date || ""))
        ? String(ses.date)
        : dateKeyFromMs(endedAt)
      out.sessions.push({
        id: cleanText(ses.id, 48) || makeId("s"),
        label: label,
        seconds: sec,
        endedAt: endedAt,
        date: sdate
      })
    }
  }

  if (Array.isArray(src.areas)) {
    var seenA = {}
    var areasOut = []
    for (var a = 0; a < src.areas.length && areasOut.length < MAX_AREAS; a++) {
      var areaName = cleanText(src.areas[a], 40)
      if (!areaName) continue
      var key = areaName.toLowerCase()
      if (seenA[key]) continue
      seenA[key] = true
      areasOut.push(areaName)
    }
    out.areas = areasOut
  }

  if (src.prefs && typeof src.prefs === "object") {
    var fm = Math.round(Number(src.prefs.focusMinutes) || 25)
    var bm = Math.round(Number(src.prefs.breakMinutes) || 5)
    out.prefs.focusMinutes = Math.max(1, Math.min(240, fm))
    out.prefs.breakMinutes = Math.max(1, Math.min(60, bm))
    out.prefs.lastLabel = cleanText(src.prefs.lastLabel || "Focus", 40) || "Focus"
  }

  return out
}

// Parse inline "#tag" tokens out of a task input string.
// e.g. "Review PR #work" -> { text: "Review PR", tag: "work" }
function parseTaskInput(rawText, explicitTag) {
  var raw = cleanText(rawText, 160)
  var tag = cleanTag(explicitTag || "")
  var match = raw.match(/(?:^|\s)#([A-Za-z0-9_-]{1,20})\b/)
  if (match) {
    if (!tag) tag = cleanTag(match[1])
    raw = cleanText(raw.replace(match[0], " "), 140)
  }
  return { text: cleanText(raw, 140), tag: tag }
}

function formatClock(totalSeconds) {
  var s = Math.max(0, Math.floor(Number(totalSeconds) || 0))
  var h = Math.floor(s / 3600)
  var m = Math.floor((s % 3600) / 60)
  var sec = s % 60
  if (h > 0) return h + ":" + pad2(m) + ":" + pad2(sec)
  return pad2(m) + ":" + pad2(sec)
}

function formatDuration(totalSeconds) {
  var s = Math.max(0, Math.round(Number(totalSeconds) || 0))
  if (s < 60) return s + "s"
  var totalM = Math.round(s / 60)
  if (totalM < 60) return totalM + "m"
  var h = Math.floor(totalM / 60)
  var m = totalM % 60
  return m > 0 ? (h + "h " + m + "m") : (h + "h")
}

function habitStreak(habitId, habitLogs, todayKey) {
  var streak = 0
  var logs = habitLogs || {}
  var todayDone = Array.isArray(logs[todayKey]) && logs[todayKey].indexOf(habitId) !== -1
  var cursor = todayDone ? todayKey : addDaysToKey(todayKey, -1)
  for (var i = 0; i < 400; i++) {
    var list = logs[cursor]
    if (!Array.isArray(list) || list.indexOf(habitId) === -1) break
    streak++
    cursor = addDaysToKey(cursor, -1)
  }
  return streak
}

function dayMinutesMap(sessions) {
  var map = {}
  var list = Array.isArray(sessions) ? sessions : []
  for (var i = 0; i < list.length; i++) {
    var d = list[i].date
    map[d] = (map[d] || 0) + (Number(list[i].seconds) || 0) / 60
  }
  return map
}

// Watch-time minutes per day: sessions the video backend filed (ids start
// with "mpv:"). Watching a course counts toward consistency on its own.
function dayStudyMinutesMap(sessions) {
  var map = {}
  var list = Array.isArray(sessions) ? sessions : []
  for (var i = 0; i < list.length; i++) {
    if (String(list[i].id || "").indexOf("mpv:") !== 0) continue
    var d = list[i].date
    map[d] = (map[d] || 0) + (Number(list[i].seconds) || 0) / 60
  }
  return map
}

function dayStats(dateKey, habits, habitLogs, minutesForDay, studyMins) {
  var allHabits = Array.isArray(habits) ? habits : []
  var logs = habitLogs || {}
  var doneIds = Array.isArray(logs[dateKey]) ? logs[dateKey] : []
  var validSet = {}
  var totalOnDay = 0
  for (var i = 0; i < allHabits.length; i++) {
    var h = allHabits[i]
    validSet[h.id] = true
    if (!h.createdDate || h.createdDate <= dateKey) totalOnDay++
  }
  var doneCount = 0
  for (var j = 0; j < doneIds.length; j++) {
    if (validSet[doneIds[j]]) doneCount++
  }
  // If user checked a habit on a day before its createdDate, include it in denominator
  totalOnDay = Math.max(totalOnDay, doneCount)
  var mins = Math.round(minutesForDay || 0)
  var study = Math.round(studyMins || 0)
  var ratio = totalOnDay > 0 ? Math.min(1, doneCount / totalOnDay) : 0

  var level = 0
  if (totalOnDay > 0) {
    if (ratio >= 1) level = 4
    else if (ratio >= 0.75) level = 3
    else if (ratio >= 0.45) level = 2
    else if (doneCount > 0) level = 1
    if (mins >= 60 && level < 3) level++
    else if (mins >= 15 && level === 0) level = 1
  } else {
    if (mins >= 120) level = 4
    else if (mins >= 60) level = 3
    else if (mins >= 25) level = 2
    else if (mins > 0) level = 1
  }

  // Any course watching counts: studying keeps the streak alive even below
  // the 15-minute bar, and always lights the cell.
  if (study > 0 && level === 0) level = 1
  return {
    date: dateKey,
    doneCount: doneCount,
    totalHabits: totalOnDay,
    minutes: mins,
    ratio: ratio,
    level: level,
    active: doneCount > 0 || mins >= 15 || study > 0
  }
}

function buildHeatmap(store, todayKey, weeks) {
  var w = weeks || HEATMAP_WEEKS
  var minMap = dayMinutesMap(store.sessions)
  var studyMap = dayStudyMinutesMap(store.sessions)
  var habits = store.habits || []
  var habitLogs = store.habitLogs || {}

  // Align grid so the rightmost column ends on the current week's Saturday (or Sunday-first week),
  // with today clearly marked. Sunday = 0 .. Saturday = 6.
  var parts = todayKey.split("-")
  var todayDate = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]))
  var todayDow = todayDate.getDay() // 0 = Sun .. 6 = Sat
  var totalCells = (w - 1) * 7 + todayDow + 1
  var startKey = addDaysToKey(todayKey, -(totalCells - 1))

  var cells = []
  for (var i = 0; i < w * 7; i++) {
    var key = addDaysToKey(startKey, i)
    if (key > todayKey) {
      cells.push({
        date: key,
        future: true,
        isToday: false,
        doneCount: 0,
        totalHabits: 0,
        minutes: 0,
        level: 0
      })
    } else {
      var st = dayStats(key, habits, habitLogs, minMap[key] || 0, studyMap[key] || 0)
      st.future = false
      st.isToday = (key === todayKey)
      cells.push(st)
    }
  }

  // Compute current & best overall consistency streaks
  var currentStreak = 0
  var todayStats = dayStats(todayKey, habits, habitLogs, minMap[todayKey] || 0, studyMap[todayKey] || 0)
  var cursor = todayStats.active ? todayKey : addDaysToKey(todayKey, -1)
  for (var s = 0; s < 365; s++) {
    var ds = dayStats(cursor, habits, habitLogs, minMap[cursor] || 0, studyMap[cursor] || 0)
    if (!ds.active) break
    currentStreak++
    cursor = addDaysToKey(cursor, -1)
  }

  var bestStreak = currentStreak
  var run = 0
  for (var b = 364; b >= 0; b--) {
    var bk = addDaysToKey(todayKey, -b)
    var bs = dayStats(bk, habits, habitLogs, minMap[bk] || 0, studyMap[bk] || 0)
    if (bs.active) {
      run++
      if (run > bestStreak) bestStreak = run
    } else {
      run = 0
    }
  }

  return {
    weeks: w,
    cells: cells,
    currentStreak: currentStreak,
    bestStreak: bestStreak
  }
}

function periodSummary(store, todayKey, period) {
  var days = period === "day" ? 1 : (period === "week" ? 7 : 30)
  var startKey = addDaysToKey(todayKey, -(days - 1))
  var sessions = Array.isArray(store.sessions) ? store.sessions : []

  var byLabel = {}
  var totalSeconds = 0
  var sessionCount = 0

  for (var i = 0; i < sessions.length; i++) {
    var ses = sessions[i]
    if (!ses.date || ses.date < startKey || ses.date > todayKey) continue
    var sec = Number(ses.seconds) || 0
    if (sec <= 0) continue
    var lbl = ses.label || "Focus"
    byLabel[lbl] = (byLabel[lbl] || 0) + sec
    totalSeconds += sec
    sessionCount++
  }

  var items = []
  var labels = Object.keys(byLabel)
  for (var j = 0; j < labels.length; j++) {
    var name = labels[j]
    var secs = byLabel[name]
    items.push({
      label: name,
      seconds: secs,
      share: totalSeconds > 0 ? secs / totalSeconds : 0
    })
  }
  items.sort(function(a, b) {
    if (b.seconds !== a.seconds) return b.seconds - a.seconds
    return a.label.localeCompare(b.label)
  })

  var maxSec = items.length > 0 ? items[0].seconds : 1
  for (var k = 0; k < items.length; k++) {
    items[k].barFraction = maxSec > 0 ? items[k].seconds / maxSec : 0
  }

  // Consistency % over the selected period (only counting days where habits existed or today)
  var habits = store.habits || []
  var habitLogs = store.habitLogs || {}
  var minMap = dayMinutesMap(sessions)
  var studyMap = dayStudyMinutesMap(sessions)
  var sumRatio = 0
  var countedDays = 0
  for (var d = 0; d < days; d++) {
    var dk = addDaysToKey(todayKey, -d)
    var st = dayStats(dk, habits, habitLogs, minMap[dk] || 0, studyMap[dk] || 0)
    if (st.totalHabits > 0) {
      sumRatio += st.ratio
      countedDays++
    } else if (st.minutes > 0) {
      sumRatio += Math.min(1, st.minutes / 60)
      countedDays++
    }
  }
  var consistencyPct = countedDays > 0 ? Math.round((sumRatio / countedDays) * 100) : 0

  return {
    totalSeconds: totalSeconds,
    sessionCount: sessionCount,
    consistencyPct: consistencyPct,
    items: items
  }
}

function sessionsInPeriod(store, todayKey, period) {
  var days = period === "day" ? 1 : (period === "week" ? 7 : 30)
  var startKey = addDaysToKey(todayKey, -(days - 1))
  var sessions = Array.isArray(store.sessions) ? store.sessions : []
  var out = []
  for (var i = sessions.length - 1; i >= 0; i--) {
    var ses = sessions[i]
    if (!ses.date || ses.date < startKey || ses.date > todayKey) continue
    out.push(ses)
  }
  return out
}
