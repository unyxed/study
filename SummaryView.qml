import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "model/StudyModel.js" as Model

// Consistency heatmap + Day / Week / Month tracked-time summary + editable entries.
Column {
  id: root

  property var heatmap: ({ weeks: 20, cells: [], currentStreak: 0, bestStreak: 0 })
  property var store: Model.emptyStore()
  property string todayKey: ""
  property string defaultArea: "Focus"
  property color foreground: Commons.Color.popups.text
  property color accent: Commons.Color.accent
  property color urgent: Commons.Color.urgent
  property string fontFamily: Style.font.family
  property var strings: null

  property string period: "day" // "day" | "week" | "month"
  property bool addingEntry: false
  property string editingSessionId: ""
  property bool rowInputFocused: false

  readonly property var summary: Model.periodSummary(store, todayKey, period)
  readonly property var periodSessions: Model.sessionsInPeriod(store, todayKey, period)
  readonly property bool inputActive: addAreaInput.activeFocus || addMinsInput.activeFocus || rowInputFocused

  signal sessionAdded(string label, int minutes)
  signal sessionUpdated(string id, string label, int minutes)
  signal sessionRemoved(string id)

  function t(key) { return strings ? strings.t(key) : key }
  function tn(key, count) { return strings ? strings.tn(key, count) : key }

  function releaseInputs() {
    addAreaInput.focus = false
    addMinsInput.focus = false
    addingEntry = false
    editingSessionId = ""
    rowInputFocused = false
  }

  function submitNewEntry() {
    var lbl = Model.cleanText(addAreaInput.text || root.defaultArea, 40) || "Focus"
    var mins = Math.round(Number(addMinsInput.text) || 0)
    if (mins <= 0) return
    root.sessionAdded(lbl, mins)
    addAreaInput.text = ""
    addMinsInput.text = ""
    addingEntry = false
  }

  function formatEntryDate(dk) {
    var parts = String(dk || "").split("-")
    if (parts.length !== 3) return dk
    var d = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]))
    return d.toLocaleDateString(Qt.locale(Commons.I18n.formatLocale), "MMM d")
  }

  spacing: Style.space(10)

  Heatmap {
    width: parent.width
    heatmap: root.heatmap
    foreground: root.foreground
    accent: root.accent
    fontFamily: root.fontFamily
    strings: root.strings
  }

  PanelSeparator {
    width: parent.width
    foreground: root.foreground
  }

  // Period switch + subtitle
  Item {
    width: parent.width
    height: periodGroup.implicitHeight

    ButtonGroup {
      id: periodGroup
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      focusable: false
      foreground: root.foreground
      accent: root.accent
      fontFamily: root.fontFamily
      fontSize: Style.font.caption
      value: root.period
      options: [
        { value: "day", label: root.t("summary.period.day") },
        { value: "week", label: root.t("summary.period.week") },
        { value: "month", label: root.t("summary.period.month") }
      ]
      onChanged: function(val) {
        root.editingSessionId = ""
        root.rowInputFocused = false
        root.period = val
      }
    }

    Text {
      textFormat: Text.PlainText
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      text: root.t("summary.subtitle." + root.period)
      color: Util.alpha(root.foreground, 0.62)
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
    }
  }

  // 3 concise KPI tiles
  Row {
    width: parent.width
    spacing: Style.space(6)

    readonly property real tileWidth: Math.floor((width - spacing * 2) / 3)

    BorderSurface {
      width: parent.tileWidth
      implicitHeight: kpi1.implicitHeight + Style.space(12)
      radius: Style.cornerRadius
      color: Style.normalFillFor(root.foreground, root.accent)
      borderSpec: Border.controlSpec("normal", root.foreground, root.accent)

      Column {
        id: kpi1
        anchors.centerIn: parent
        spacing: Style.space(2)

        Text {
          textFormat: Text.PlainText
          anchors.horizontalCenter: parent.horizontalCenter
          text: Model.formatDuration(root.summary.totalSeconds)
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }
        Text {
          textFormat: Text.PlainText
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.t("summary.totalTime")
          color: Util.alpha(root.foreground, 0.62)
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }
      }
    }

    BorderSurface {
      width: parent.tileWidth
      implicitHeight: kpi2.implicitHeight + Style.space(12)
      radius: Style.cornerRadius
      color: Style.normalFillFor(root.foreground, root.accent)
      borderSpec: Border.controlSpec("normal", root.foreground, root.accent)

      Column {
        id: kpi2
        anchors.centerIn: parent
        spacing: Style.space(2)

        Text {
          textFormat: Text.PlainText
          anchors.horizontalCenter: parent.horizontalCenter
          text: Commons.I18n.formatNumber(root.summary.sessionCount)
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }
        Text {
          textFormat: Text.PlainText
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.tn("summary.sessionsLabel", root.summary.sessionCount)
          color: Util.alpha(root.foreground, 0.62)
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }
      }
    }

    BorderSurface {
      width: parent.tileWidth
      implicitHeight: kpi3.implicitHeight + Style.space(12)
      radius: Style.cornerRadius
      color: Style.normalFillFor(root.foreground, root.accent)
      borderSpec: Border.controlSpec("normal", root.foreground, root.accent)

      Column {
        id: kpi3
        anchors.centerIn: parent
        spacing: Style.space(2)

        Text {
          textFormat: Text.PlainText
          anchors.horizontalCenter: parent.horizontalCenter
          text: Commons.I18n.formatNumber(root.summary.consistencyPct) + "%"
          color: root.accent
          font.family: root.fontFamily
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }
        Text {
          textFormat: Text.PlainText
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.t("summary.consistency")
          color: Util.alpha(root.foreground, 0.62)
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }
      }
    }
  }

  Text {
    visible: root.summary.items.length === 0
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    text: root.t("summary.empty")
    color: Util.alpha(root.foreground, 0.62)
    font.family: root.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  // Tracked-time breakdown bars
  Column {
    visible: root.summary.items.length > 0
    width: parent.width
    spacing: Style.space(6)

    Repeater {
      model: root.summary.items

      Column {
        required property var modelData
        width: parent.width
        spacing: Style.space(3)

        Row {
          width: parent.width

          Text {
            textFormat: Text.PlainText
            width: parent.width - durText.implicitWidth - Style.space(8)
            elide: Text.ElideRight
            text: modelData.label
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }

          Text {
            id: durText
            textFormat: Text.PlainText
            text: Model.formatDuration(modelData.seconds)
            color: Util.alpha(root.foreground, 0.62)
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }
        }

        Rectangle {
          width: parent.width
          height: Style.space(5)
          radius: Style.space(2)
          color: Util.alpha(root.foreground, 0.10)

          Rectangle {
            height: parent.height
            radius: parent.radius
            width: Math.max(Style.space(4), Math.round(parent.width * modelData.barFraction))
            color: root.accent

            Behavior on width {
              NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic }
            }
          }
        }
      }
    }
  }

  PanelSeparator {
    width: parent.width
    foreground: root.foreground
  }

  // ── Time Entries (add / edit / delete) ────────────────────────────────────
  Item {
    width: parent.width
    height: Math.max(entriesHeader.implicitHeight, addEntryBtn.implicitHeight)

    PanelSectionHeader {
      id: entriesHeader
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      text: root.t("summary.entriesTitle")
      foreground: root.foreground
      fontFamily: root.fontFamily
    }

    PanelActionButton {
      id: addEntryBtn
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      iconText: root.addingEntry ? "󰅖" : "󰐕"
      tooltipText: Model.escapeMarkup(root.t("summary.addEntryTooltip"), 80)
      foreground: root.foreground
      fontFamily: root.fontFamily
      bordered: root.addingEntry
      onClicked: {
        root.editingSessionId = ""
        root.addingEntry = !root.addingEntry
        if (root.addingEntry) {
          addAreaInput.text = root.defaultArea
          addMinsInput.text = "25"
          Qt.callLater(function() {
            addAreaInput.forceActiveFocus()
            addAreaInput.selectAll()
          })
        }
      }
    }
  }

  Row {
    visible: root.addingEntry
    width: parent.width
    spacing: Style.space(5)

    TextField {
      id: addAreaInput
      width: parent.width - addMinsInput.width - confirmAddEntryBtn.width - parent.spacing * 2
      placeholderText: root.t("summary.entryLabelPlaceholder")
      foreground: root.foreground
      accent: root.accent
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      verticalPadding: Style.space(4)
      onAccepted: root.submitNewEntry()
      Keys.onEscapePressed: root.addingEntry = false
    }

    TextField {
      id: addMinsInput
      width: Style.space(54)
      placeholderText: root.t("summary.entryMinutesPlaceholder")
      validator: IntValidator { bottom: 1; top: 1440 }
      foreground: root.foreground
      accent: root.accent
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      verticalPadding: Style.space(4)
      onAccepted: root.submitNewEntry()
      Keys.onEscapePressed: root.addingEntry = false
    }

    PanelActionButton {
      id: confirmAddEntryBtn
      anchors.verticalCenter: parent.verticalCenter
      iconText: "󰄬"
      foreground: root.accent
      fontFamily: root.fontFamily
      bordered: true
      size: addAreaInput.height
      onClicked: root.submitNewEntry()
    }
  }

  Column {
    visible: root.periodSessions.length > 0
    width: parent.width
    spacing: Style.space(4)

    Repeater {
      model: root.periodSessions

      BorderSurface {
        id: sessionRow
        required property var modelData

        readonly property bool isEditing: root.editingSessionId === modelData.id
        readonly property bool rowHovered: rowHover.hovered || editSessionBtn.hovered || deleteSessionBtn.hovered

        width: parent.width
        height: isEditing ? Math.max(Style.space(32), sessionEditRow.implicitHeight + Style.space(6)) : Style.space(28)
        radius: Style.cornerRadius
        color: rowHovered && !isEditing
          ? Style.hoverFillFor(root.foreground, root.accent)
          : Style.normalFillFor(root.foreground, root.accent)
        borderSpec: (rowHovered || isEditing)
          ? Border.controlSpec("hover-cursor", root.foreground, root.accent)
          : Border.controlSpec("normal", root.foreground, root.accent)

        HoverHandler { id: rowHover }

        Row {
          visible: !sessionRow.isEditing
          anchors.fill: parent
          anchors.leftMargin: Style.space(8)
          anchors.rightMargin: Style.space(6)
          spacing: Style.space(6)

          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
              - entryMeta.implicitWidth
              - (editSessionBtn.visible ? editSessionBtn.width + deleteSessionBtn.width + Style.space(8) : 0)
              - Style.space(8)
            elide: Text.ElideRight
            text: sessionRow.modelData.label
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }

          Text {
            id: entryMeta
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: (root.period !== "day" ? (root.formatEntryDate(sessionRow.modelData.date) + " · ") : "")
              + Model.formatDuration(sessionRow.modelData.seconds)
            color: Util.alpha(root.foreground, 0.62)
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }

          PanelActionButton {
            id: editSessionBtn
            anchors.verticalCenter: parent.verticalCenter
            property bool hovered: false
            visible: sessionRow.rowHovered
            iconText: "󰏫"
            tooltipText: Model.escapeMarkup(root.t("summary.editEntryTooltip"), 80)
            foreground: Util.alpha(root.foreground, 0.62)
            hoverColor: root.accent
            fontFamily: root.fontFamily
            size: Style.space(20)
            onHoveredChanged: function(h) { hovered = h }
            onClicked: {
              root.addingEntry = false
              root.editingSessionId = sessionRow.modelData.id
              editEntryArea.text = sessionRow.modelData.label
              editEntryMins.text = String(Math.max(1, Math.round((Number(sessionRow.modelData.seconds) || 60) / 60)))
              Qt.callLater(function() {
                editEntryArea.forceActiveFocus()
                editEntryArea.selectAll()
              })
            }
          }

          PanelActionButton {
            id: deleteSessionBtn
            anchors.verticalCenter: parent.verticalCenter
            property bool hovered: false
            visible: sessionRow.rowHovered
            iconText: "󰆴"
            tooltipText: Model.escapeMarkup(root.t("summary.deleteEntryTooltip"), 80)
            foreground: Util.alpha(root.foreground, 0.62)
            hoverColor: root.urgent
            fontFamily: root.fontFamily
            size: Style.space(20)
            onHoveredChanged: function(h) { hovered = h }
            onClicked: root.sessionRemoved(sessionRow.modelData.id)
          }
        }

        Row {
          id: sessionEditRow
          visible: sessionRow.isEditing
          anchors.verticalCenter: parent.verticalCenter
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: Style.space(4)
          anchors.rightMargin: Style.space(4)
          spacing: Style.space(4)

          function commitSessionEdit() {
            var lbl = Model.cleanText(editEntryArea.text, 40) || "Focus"
            var mins = Math.round(Number(editEntryMins.text) || 0)
            if (mins > 0) root.sessionUpdated(sessionRow.modelData.id, lbl, mins)
            root.editingSessionId = ""
            root.rowInputFocused = false
          }

          TextField {
            id: editEntryArea
            width: parent.width - editEntryMins.width - saveEntryBtn.width - cancelEntryBtn.width - parent.spacing * 3
            foreground: root.foreground
            accent: root.accent
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            verticalPadding: Style.space(3)
            onActiveFocusChanged: root.rowInputFocused = editEntryArea.activeFocus || editEntryMins.activeFocus
            onAccepted: sessionEditRow.commitSessionEdit()
            Keys.onEscapePressed: {
              root.editingSessionId = ""
              root.rowInputFocused = false
            }
          }

          TextField {
            id: editEntryMins
            width: Style.space(46)
            validator: IntValidator { bottom: 1; top: 1440 }
            foreground: root.foreground
            accent: root.accent
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            verticalPadding: Style.space(3)
            onActiveFocusChanged: root.rowInputFocused = editEntryArea.activeFocus || editEntryMins.activeFocus
            onAccepted: sessionEditRow.commitSessionEdit()
            Keys.onEscapePressed: {
              root.editingSessionId = ""
              root.rowInputFocused = false
            }
          }

          PanelActionButton {
            id: saveEntryBtn
            anchors.verticalCenter: parent.verticalCenter
            iconText: "󰄬"
            foreground: root.accent
            fontFamily: root.fontFamily
            bordered: true
            size: Style.space(22)
            onClicked: sessionEditRow.commitSessionEdit()
          }

          PanelActionButton {
            id: cancelEntryBtn
            anchors.verticalCenter: parent.verticalCenter
            iconText: "󰅖"
            foreground: root.foreground
            fontFamily: root.fontFamily
            size: Style.space(22)
            onClicked: {
              root.editingSessionId = ""
              root.rowInputFocused = false
            }
          }
        }
      }
    }
  }
}
