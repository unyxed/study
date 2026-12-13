import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "model/StudyModel.js" as Model

// Focus / Break / Stopwatch timer with presets, activity label, and log-on-demand.
Column {
  id: root

  property string timerMode: "focus"
  property string timerPhase: "idle"
  property string completedMode: ""
  property string timerLabel: "Focus"
  property int focusMinutes: 25
  property int breakMinutes: 5
  property int displaySeconds: 1500
  property int elapsedSeconds: 0
  property string clockText: "25:00"
  property int lastCompletedMinutes: 0
  property string lastCompletedLabel: ""
  property real remainingFraction: 1.0
  property int flipCount: 0
  property var recentLabels: ["Focus", "Coding", "Study"]
  property string areaEditorMode: "" // "" | "add" | "rename"
  property color foreground: Commons.Color.popups.text
  property color accent: Commons.Color.accent
  property color urgent: Commons.Color.urgent
  property string fontFamily: Style.font.family
  property var strings: null

  readonly property bool inputActive: labelInput.activeFocus
  readonly property bool isIdleOrDone: timerPhase === "idle" || timerPhase === "done"
  readonly property bool canLogNow: timerMode !== "break" && elapsedSeconds >= 5

  signal modeSelected(string mode)
  signal labelChangedRequested(string label)
  signal areaAddedRequested(string label)
  signal areaRenamedRequested(string oldLabel, string newLabel)
  signal areaRemovedRequested(string label)
  signal focusMinutesSelected(int minutes)
  signal breakMinutesSelected(int minutes)
  signal toggleStartPauseRequested()
  signal logNowRequested()
  signal resetRequested()
  signal startBreakRequested()
  signal startFocusRequested()
  signal dismissDoneRequested()

  function t(key) { return strings ? strings.t(key) : key }

  function releaseInputs() {
    labelInput.focus = false
    areaEditorMode = ""
  }

  function commitLabel() {
    var clean = Model.cleanText(labelInput.text, 40)
    if (clean) {
      if (areaEditorMode === "rename") root.areaRenamedRequested(root.timerLabel, clean)
      else root.areaAddedRequested(clean)
    }
    areaEditorMode = ""
    labelInput.focus = false
  }

  spacing: Style.space(12)

  // Mode selector
  ButtonGroup {
    id: modeGroup
    anchors.horizontalCenter: parent.horizontalCenter
    focusable: false
    enabled: root.isIdleOrDone
    opacity: enabled ? 1 : 0.6
    foreground: root.foreground
    accent: root.accent
    fontFamily: root.fontFamily
    fontSize: Style.font.bodySmall
    value: root.timerMode
    options: [
      { value: "focus", label: root.t("timer.mode.focus") },
      { value: "break", label: root.t("timer.mode.break") },
      { value: "stopwatch", label: root.t("timer.mode.stopwatch") }
    ]
    onChanged: function(val) { root.modeSelected(val) }
  }

  // Clock + animated Hourglass readout card
  BorderSurface {
    width: parent.width
    implicitHeight: clockColumn.implicitHeight + Style.space(32)
    radius: Style.cornerRadius
    color: root.timerPhase === "done"
      ? Util.alpha(root.accent, 0.14)
      : (root.timerPhase === "running"
        ? Util.alpha(root.accent, 0.08)
        : Style.normalFillFor(root.foreground, root.accent))
    borderSpec: root.timerPhase === "running" || root.timerPhase === "done"
      ? Border.controlSpec("selected", root.foreground, root.accent)
      : Border.controlSpec("normal", root.foreground, root.accent)

    Column {
      id: clockColumn
      width: parent.width - Style.space(24)
      anchors.centerIn: parent
      spacing: Style.space(12)

      Row {
        id: heroRow
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(20)

        HourglassVisual {
          id: heroHourglass
          anchors.verticalCenter: parent.verticalCenter
          size: Style.space(110)
          remaining: root.remainingFraction
          pouring: root.timerPhase === "running"
          done: root.timerPhase === "done"
          foreground: root.foreground
          accent: root.accent
          flipCount: root.flipCount
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(3)
          width: Math.min(Style.space(200), clockColumn.width - heroHourglass.width - heroRow.spacing)

          Text {
            textFormat: Text.PlainText
            text: root.clockText
            color: root.timerPhase === "done" ? root.accent : root.foreground
            font.family: root.fontFamily
            font.pixelSize: Math.round(Style.font.displayLarge * 1.5)
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            elide: Text.ElideRight
            text: {
              if (root.timerPhase === "done") {
                return root.completedMode === "break"
                  ? root.t("timer.donePromptBreak").arg(Commons.I18n.formatNumber(root.lastCompletedMinutes))
                  : root.t("timer.donePromptFocus")
                      .arg(Commons.I18n.formatNumber(root.lastCompletedMinutes))
                      .arg(root.lastCompletedLabel || "Focus")
              }
              if (root.timerMode === "break") return root.t("timer.mode.break")
              var modeLabel = root.timerMode === "stopwatch"
                ? root.t("timer.mode.stopwatch")
                : root.t("timer.mode.focus")
              return modeLabel + " · " + (root.timerLabel || "Focus")
            }
            color: Util.alpha(root.foreground, 0.62)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
        }
      }

      Row {
        visible: root.timerPhase === "done"
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(6)

        Button {
          text: root.completedMode === "break"
            ? root.t("timer.startFocusBtn").arg(Commons.I18n.formatNumber(root.focusMinutes))
            : root.t("timer.startBreakBtn").arg(Commons.I18n.formatNumber(root.breakMinutes))
          iconText: root.completedMode === "break" ? "󰐊" : "󰅶"
          selected: true
          bordered: true
          foreground: root.foreground
          accent: root.accent
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall
          onClicked: root.completedMode === "break" ? root.startFocusRequested() : root.startBreakRequested()
        }

        Button {
          text: root.t("mini.dismiss")
          bordered: true
          foreground: root.foreground
          accent: root.accent
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall
          onClicked: root.dismissDoneRequested()
        }
      }
    }
  }

  // Duration presets + nudge when idle on countdown modes
  Row {
    visible: root.timerPhase === "idle" && root.timerMode !== "stopwatch"
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: Style.space(4)

    PanelActionButton {
      anchors.verticalCenter: parent.verticalCenter
      iconText: "−"
      bordered: true
      foreground: root.foreground
      fontFamily: root.fontFamily
      size: Style.space(30)
      onClicked: {
        if (root.timerMode === "break") root.breakMinutesSelected(Math.max(1, root.breakMinutes - 1))
        else root.focusMinutesSelected(Math.max(5, root.focusMinutes - 5))
      }
    }

    Repeater {
      model: root.timerMode === "break" ? [5, 10, 15] : [15, 25, 45, 60]

      Button {
        required property int modelData
        readonly property int currentMins: root.timerMode === "break" ? root.breakMinutes : root.focusMinutes
        text: root.t("timer.minutes").arg(Commons.I18n.formatNumber(modelData))
        selected: currentMins === modelData
        bordered: true
        foreground: root.foreground
        accent: root.accent
        fontFamily: root.fontFamily
        fontSize: Style.font.bodySmall
        horizontalPadding: Style.space(12)
        verticalPadding: Style.space(8)
        onClicked: {
          if (root.timerMode === "break") root.breakMinutesSelected(modelData)
          else root.focusMinutesSelected(modelData)
        }
      }
    }

    PanelActionButton {
      anchors.verticalCenter: parent.verticalCenter
      iconText: "+"
      bordered: true
      foreground: root.foreground
      fontFamily: root.fontFamily
      size: Style.space(30)
      onClicked: {
        if (root.timerMode === "break") root.breakMinutesSelected(Math.min(60, root.breakMinutes + 1))
        else root.focusMinutesSelected(Math.min(240, root.focusMinutes + 5))
      }
    }
  }

  // Focus areas: 1-click selection + add / rename / remove
  Column {
    visible: root.timerMode !== "break"
    width: parent.width
    spacing: Style.space(6)

    Flow {
      width: parent.width
      spacing: Style.space(6)

      Repeater {
        model: root.recentLabels

        Button {
          required property string modelData
          text: modelData
          selected: root.timerLabel.toLowerCase() === modelData.toLowerCase()
          bordered: true
          foreground: root.foreground
          accent: root.accent
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall
          horizontalPadding: Style.space(11)
          verticalPadding: Style.space(5)
          onClicked: root.labelChangedRequested(modelData)
        }
      }

      PanelActionButton {
        iconText: root.areaEditorMode === "add" ? "󰅖" : "󰐕"
        tooltipText: Model.escapeMarkup(root.t("timer.addAreaTooltip"), 80)
        foreground: root.foreground
        hoverColor: root.accent
        fontFamily: root.fontFamily
        bordered: root.areaEditorMode === "add"
        size: Style.space(26)
        onClicked: {
          if (root.areaEditorMode === "add") {
            root.areaEditorMode = ""
            labelInput.focus = false
          } else {
            root.areaEditorMode = "add"
            labelInput.text = ""
            Qt.callLater(function() { labelInput.forceActiveFocus() })
          }
        }
      }

      PanelActionButton {
        visible: root.recentLabels.length > 0
        iconText: "󰏫"
        tooltipText: Model.escapeMarkup(root.t("timer.editAreaTooltip"), 80)
        foreground: Util.alpha(root.foreground, 0.62)
        hoverColor: root.accent
        fontFamily: root.fontFamily
        bordered: root.areaEditorMode === "rename"
        size: Style.space(26)
        onClicked: {
          if (root.areaEditorMode === "rename") {
            root.areaEditorMode = ""
            labelInput.focus = false
          } else {
            root.areaEditorMode = "rename"
            labelInput.text = root.timerLabel
            Qt.callLater(function() {
              labelInput.forceActiveFocus()
              labelInput.selectAll()
            })
          }
        }
      }

      PanelActionButton {
        visible: root.recentLabels.length > 1
        iconText: "󰆴"
        tooltipText: Model.escapeMarkup(root.t("timer.deleteAreaTooltip"), 80)
        foreground: Util.alpha(root.foreground, 0.62)
        hoverColor: root.urgent
        fontFamily: root.fontFamily
        size: Style.space(26)
        onClicked: {
          root.areaEditorMode = ""
          root.areaRemovedRequested(root.timerLabel)
        }
      }
    }

    Row {
      visible: root.areaEditorMode !== ""
      width: parent.width
      spacing: Style.space(6)

      TextField {
        id: labelInput
        width: parent.width - confirmAreaBtn.width - parent.spacing
        placeholderText: root.t("timer.labelPlaceholder")
        foreground: root.foreground
        accent: root.accent
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        verticalPadding: Style.space(5)
        onAccepted: root.commitLabel()
        Keys.onEscapePressed: {
          root.areaEditorMode = ""
          labelInput.focus = false
        }
      }

      PanelActionButton {
        id: confirmAreaBtn
        anchors.verticalCenter: parent.verticalCenter
        iconText: "󰄬"
        foreground: root.accent
        fontFamily: root.fontFamily
        bordered: true
        size: labelInput.height
        onClicked: root.commitLabel()
      }
    }
  }

  // Primary action controls
  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: Style.space(8)

    Button {
      text: root.timerPhase === "running"
        ? root.t("timer.pause")
        : (root.timerPhase === "paused" ? root.t("timer.resume") : root.t("timer.start"))
      iconText: root.timerPhase === "running" ? "󰏤" : "󰐊"
      selected: root.timerPhase === "running"
      bordered: true
      foreground: root.foreground
      accent: root.accent
      fontFamily: root.fontFamily
      fontSize: Style.font.body
      horizontalPadding: Style.space(14)
      verticalPadding: Style.space(8)
      onClicked: root.toggleStartPauseRequested()
    }

    Button {
      visible: root.timerMode !== "break"
      enabled: root.canLogNow
      opacity: enabled ? 1 : 0.45
      text: root.t("timer.saveLog")
      iconText: "󰄬"
      bordered: true
      foreground: root.foreground
      accent: root.accent
      fontFamily: root.fontFamily
      fontSize: Style.font.body
      horizontalPadding: Style.space(14)
      verticalPadding: Style.space(8)
      onClicked: root.logNowRequested()
    }

    Button {
      visible: root.timerPhase !== "idle"
      text: root.t("timer.reset")
      iconText: "󰜉"
      bordered: true
      foreground: root.foreground
      accent: root.accent
      fontFamily: root.fontFamily
      fontSize: Style.font.body
      horizontalPadding: Style.space(14)
      verticalPadding: Style.space(8)
      onClicked: root.resetRequested()
    }
  }
}
