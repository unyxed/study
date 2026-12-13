import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "StudyModel.js" as Model
import "model/StudyModel.js" as Study

// Unified sidebar: live Hourglass timer strip, Daily/Focus pages, Continue
// course card, Roadmaps, Library topics, and combined today status.
Rectangle {
  id: root

  property var app
  property var service

  readonly property var cont: app.view ? app.view["continue"] : null
  readonly property var today: app.view ? app.view.today : null
  readonly property var topics: Model.topicCounts(app.courses)
  readonly property int offline: app.view ? app.view.roots.filter(function(r) { return !r.online }).length : 0

  readonly property int habitsCount: service ? service.habits.length : 0
  readonly property int habitsDone: service ? service.habitsDoneToday : 0
  readonly property int openTasks: service ? service.openTaskCount : 0
  readonly property int studyStreak: service ? service.currentStreak : 0
  readonly property string timerMode: service ? service.timerMode : "focus"
  readonly property string timerPhase: service ? service.timerPhase : "idle"
  readonly property string timerLabel: service ? service.timerLabel : "Focus"
  readonly property string clockText: service ? service.clockText : "25:00"
  readonly property real remainingFraction: service ? service.remainingFraction : 1.0
  readonly property int elapsedSeconds: service ? Math.floor(service.elapsedMs / 1000) : 0
  readonly property int flipCount: service ? service.flipCounter : 0

  readonly property int todayTotalSeconds: {
    if (service) {
      var sum = Study.periodSummary(service.store, service.todayKey, "day")
      return sum.totalSeconds
    }
    return today ? Number(today.seconds || 0) : 0
  }

  color: Util.alpha(Commons.Color.foreground, 0.03)

  function newRoadmap() {
    root.app.prompt("New roadmap", [{ key: "title", label: "Title", text: "", placeholder: "AI Engineering" }], "Create",
      function(values) {
        root.app.apply({ op: "roadmap.add", title: values.title }, function(result) { root.app.go("roadmap", result.id) })
      })
  }

  ColumnLayout {
    anchors.fill: parent
    anchors.margins: Style.spacing.xxl
    spacing: Style.spacing.lg

    // ── Compact Live Hourglass Timer Card ──────────────────────────────────
    Rectangle {
      Layout.fillWidth: true
      implicitHeight: timerRow.implicitHeight + 2 * Style.spacing.lg
      radius: Style.cornerRadius
      color: root.timerPhase === "done"
        ? Util.alpha(Commons.Color.accent, 0.18)
        : (root.timerPhase === "running"
          ? Util.alpha(Commons.Color.accent, 0.12)
          : (timerCardMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.07) : Util.alpha(Commons.Color.foreground, 0.04)))
      border.width: root.timerPhase === "running" || root.timerPhase === "done" ? 1 : 0
      border.color: Util.alpha(Commons.Color.accent, 0.45)

      MouseArea {
        id: timerCardMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.app.go("timer", "")
      }

      RowLayout {
        id: timerRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Style.spacing.lg
        spacing: Style.spacing.md

        HourglassVisual {
          size: Style.space(26)
          remaining: root.remainingFraction
          pouring: root.timerPhase === "running"
          done: root.timerPhase === "done"
          foreground: Commons.Color.popups.text
          accent: Commons.Color.accent
          flipCount: root.flipCount
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 1

          Text {
            textFormat: Text.PlainText
            text: root.clockText
            color: root.timerPhase === "done" ? Commons.Color.accent : Commons.Color.foreground
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }

          Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: root.timerPhase === "done"
              ? (root.service && root.service.completedMode === "break" ? "Break done!" : "Focus done · break?")
              : (root.timerMode === "break" ? "Break" : (root.timerLabel || "Focus"))
            color: Commons.Color.muted
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }

        Row {
          spacing: Style.space(3)

          Button {
            iconText: root.timerPhase === "running" ? String.fromCodePoint(0xF03E4) : Model.icon("play")
            tooltipText: root.timerPhase === "running" ? "Pause timer" : (root.timerPhase === "done" ? "Dismiss" : "Start timer")
            bordered: true
            onClicked: if (root.service) root.service.toggleStartPause()
          }

          Button {
            visible: (root.timerPhase === "running" || root.timerPhase === "paused")
              && root.timerMode !== "break" && root.elapsedSeconds >= 5
            iconText: Model.icon("check")
            tooltipText: "Log time"
            bordered: true
            onClicked: if (root.service) root.service.logCurrentAndReset()
          }
        }
      }
    }

    Flickable {
      id: flick
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      contentWidth: width
      contentHeight: lists.implicitHeight
      boundsBehavior: Flickable.StopAtBounds
      QQC.ScrollBar.vertical: QQC.ScrollBar {}

      Column {
        id: lists
        width: flick.width
        spacing: Style.spacing.xs

        Text {
          text: "DAILY"
          color: Commons.Color.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
        }

        NavRow {
          width: lists.width
          icon: Model.icon("boxChecked")
          label: "Today"
          detail: (root.habitsCount > 0 ? root.habitsDone + "/" + root.habitsCount : "")
            + (root.openTasks > 0 ? (root.habitsCount > 0 ? " · " : "") + root.openTasks : "")
          progress: root.habitsCount > 0 ? root.habitsDone / root.habitsCount : 0
          selected: root.app.page === "today"
          onClicked: root.app.go("today", "")
        }

        NavRow {
          width: lists.width
          icon: String.fromCodePoint(0xF051F)
          label: "Timer"
          detail: root.timerPhase === "running" || root.timerPhase === "paused" ? root.clockText : ""
          selected: root.app.page === "timer"
          onClicked: root.app.go("timer", "")
        }

        NavRow {
          width: lists.width
          icon: String.fromCodePoint(0xF0128)
          label: "Summary"
          detail: root.studyStreak > 0 ? root.studyStreak + "d" : ""
          selected: root.app.page === "summary"
          onClicked: root.app.go("summary", "")
        }

        Item { width: 1; height: Style.spacing.md }

        // ── Continue Course Card ───────────────────────────────────────────
        Rectangle {
          id: continueCard
          width: lists.width
          visible: root.cont !== null
          implicitHeight: continueColumn.implicitHeight + 2 * Style.spacing.lg
          radius: Style.cornerRadius
          color: continueMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.16) : Util.alpha(Commons.Color.accent, 0.10)

          MouseArea {
            id: continueMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.app.go("course", root.cont.courseId)
          }

          ColumnLayout {
            id: continueColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.spacing.lg
            spacing: Style.spacing.xs

            Text {
              text: "CONTINUE"
              color: Commons.Color.accent
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.bold: true
            }

            Text {
              Layout.fillWidth: true
              text: root.cont ? root.cont.courseTitle : ""
              wrapMode: Text.Wrap
              maximumLineCount: 2
              elide: Text.ElideRight
              color: Commons.Color.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              font.bold: true
            }

            Text {
              Layout.fillWidth: true
              text: root.cont ? root.cont.title : ""
              elide: Text.ElideRight
              color: Commons.Color.muted
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            ProgressLine {
              Layout.fillWidth: true
              value: root.cont ? Model.fraction(root.cont.pos, root.cont.duration) : 0
            }

            RowLayout {
              Layout.fillWidth: true

              Text {
                Layout.fillWidth: true
                text: !root.cont ? "" : (root.cont.online
                  ? Model.fmtClock(root.cont.pos) + " / " + Model.fmtClock(root.cont.duration)
                  : "Disk not mounted")
                color: Commons.Color.muted
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Button {
                visible: root.cont !== null && root.cont.online
                iconText: Model.icon("play")
                text: "Play"
                bordered: true
                onClicked: root.app.play(root.cont.lessonId)
              }
            }
          }
        }

        Item { width: 1; height: root.cont !== null ? Style.spacing.md : 0 }

        RowLayout {
          width: lists.width

          Text {
            Layout.fillWidth: true
            text: "ROADMAPS"
            color: Commons.Color.muted
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
          }

          Button {
            iconText: Model.icon("plus")
            tooltipText: "New roadmap"
            onClicked: root.newRoadmap()
          }
        }

        Repeater {
          model: root.app.roadmaps

          NavRow {
            width: lists.width
            icon: Model.icon("roadmap")
            label: modelData.title
            detail: Math.round(modelData.percent) + "%"
            progress: modelData.percent / 100
            selected: root.app.page === "roadmap" && root.app.selectedId === modelData.id
            onClicked: root.app.go("roadmap", modelData.id)
          }
        }

        Text {
          visible: root.app.roadmaps.length === 0
          leftPadding: Style.spacing.lg
          text: "No roadmaps yet"
          color: Commons.Color.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        Item { width: 1; height: Style.spacing.lg }

        Text {
          text: "COURSES"
          color: Commons.Color.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
        }

        NavRow {
          width: lists.width
          icon: Model.icon("library")
          label: "All courses"
          detail: String(root.app.courses.length)
          selected: root.app.page === "library" && root.app.topicFilter === ""
          onClicked: root.app.openLibrary("")
        }

        Repeater {
          model: root.topics

          NavRow {
            width: lists.width
            label: modelData.topic !== "" ? modelData.topic : "No topic"
            detail: String(modelData.count)
            selected: root.app.page === "library"
              && root.app.topicFilter === (modelData.topic !== "" ? modelData.topic : "__none__")
            onClicked: root.app.openLibrary(modelData.topic !== "" ? modelData.topic : "__none__")
          }
        }
      }
    }

    ColumnLayout {
      Layout.fillWidth: true
      spacing: Style.spacing.xs

      Text {
        Layout.fillWidth: true
        visible: root.offline > 0
        text: Model.icon("disk") + " " + (root.offline === 1 ? "Disk offline" : root.offline + " disks offline")
        elide: Text.ElideRight
        color: Commons.Color.urgent
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.spacing.md

        Text {
          Layout.fillWidth: true
          textFormat: Text.PlainText
          text: Model.icon("fire") + " " + Study.formatDuration(root.todayTotalSeconds) + " today · "
            + Model.daysLabel(root.studyStreak)
          elide: Text.ElideRight
          color: root.studyStreak > 0 ? Commons.Color.foreground : Commons.Color.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        Button {
          iconText: Model.icon(root.app.pinned ? "pin" : "pinOff")
          tooltipText: root.app.pinned ? "Pinned: stays open when you click outside" : "Pin: stay open when you click outside"
          selected: root.app.pinned
          onClicked: root.app.togglePin()
        }

        Button {
          iconText: Model.icon("cog")
          tooltipText: "Settings"
          selected: root.app.page === "settings"
          onClicked: root.app.go("settings", "")
        }
      }
    }
  }
}
