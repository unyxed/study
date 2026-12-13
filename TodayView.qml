import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "model/StudyModel.js" as Model

// Habits checklist (Today / Yesterday) + tagged task queue with inline edit/delete and tag management.
Column {
  id: root

  property var habits: []
  property var todayCompletedIds: []
  property var yesterdayCompletedIds: []
  property var habitLogs: ({})
  property string todayKey: ""
  property string yesterdayKey: ""
  property var tasks: []
  property color foreground: Commons.Color.popups.text
  property color accent: Commons.Color.accent
  property color urgent: Commons.Color.urgent
  property color warning: Commons.Color.warning
  property string fontFamily: Style.font.family
  property var strings: null

  property string habitDay: "today" // "today" | "yesterday"
  property bool addingHabit: false
  property string editingHabitId: ""
  property bool addingTask: false
  property string editingTaskId: ""
  property string selectedTag: ""
  property bool renamingTag: false

  readonly property string activeHabitDateKey: habitDay === "yesterday" ? yesterdayKey : todayKey
  readonly property var activeCompletedIds: habitDay === "yesterday" ? yesterdayCompletedIds : todayCompletedIds

  // Any open inline editor sets this true so PanelKeyCatcher yields keys.
  property bool rowInputFocused: false
  readonly property bool inputActive: habitInput.activeFocus || taskInput.activeFocus
    || tagInput.activeFocus || tagRenameInput.activeFocus || rowInputFocused

  signal habitToggled(string id, string dateKey)
  signal habitAdded(string name)
  signal habitRenamed(string id, string name)
  signal habitRemoved(string id)
  signal taskToggled(string id)
  signal taskAdded(string text, string tag)
  signal taskRenamed(string id, string text, string tag)
  signal taskRemoved(string id)
  signal clearDoneRequested()
  signal tagRenamed(string oldTag, string newTag)
  signal tagRemoved(string tag)

  function t(key) { return strings ? strings.t(key) : key }

  function releaseInputs() {
    habitInput.focus = false
    taskInput.focus = false
    tagInput.focus = false
    tagRenameInput.focus = false
    editingHabitId = ""
    editingTaskId = ""
    renamingTag = false
    rowInputFocused = false
  }

  function submitHabit() {
    var clean = Model.cleanText(habitInput.text, 60)
    if (!clean) return
    root.habitAdded(clean)
    habitInput.text = ""
    root.addingHabit = false
  }

  function submitTask() {
    var raw = taskInput.text
    var tag = tagInput.text || root.selectedTag
    if (!Model.parseTaskInput(raw, tag).text) return
    root.taskAdded(raw, tag)
    taskInput.text = ""
    tagInput.text = ""
    taskInput.forceActiveFocus()
  }

  function submitTagRename() {
    var next = Model.cleanTag(tagRenameInput.text)
    if (next && root.selectedTag && next !== root.selectedTag) {
      root.tagRenamed(root.selectedTag, next)
      root.selectedTag = next
    }
    tagRenameInput.text = ""
    root.renamingTag = false
  }

  readonly property var availableTags: {
    var out = []
    var seen = {}
    for (var i = 0; i < tasks.length; i++) {
      var tg = tasks[i].tag
      if (tg && !seen[tg]) {
        seen[tg] = true
        out.push(tg)
      }
    }
    out.sort()
    return out
  }

  readonly property var visibleTasks: {
    var open = []
    var done = []
    for (var i = 0; i < tasks.length; i++) {
      var item = tasks[i]
      if (selectedTag !== "" && item.tag !== selectedTag) continue
      if (item.done) done.push(item)
      else open.push(item)
    }
    return open.concat(done)
  }

  readonly property bool hasDoneTasks: {
    for (var i = 0; i < tasks.length; i++) if (tasks[i].done) return true
    return false
  }

  onAvailableTagsChanged: {
    if (selectedTag !== "" && availableTags.indexOf(selectedTag) === -1) {
      selectedTag = ""
      renamingTag = false
    }
  }

  spacing: Style.space(8)

  // ── Habits ────────────────────────────────────────────────────────────────
  Item {
    width: parent.width
    height: Math.max(habitsHeader.implicitHeight, habitsToolbar.implicitHeight)

    PanelSectionHeader {
      id: habitsHeader
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      text: root.t("habits.title")
      foreground: root.foreground
      fontFamily: root.fontFamily
    }

    Row {
      id: habitsToolbar
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(4)

      Button {
        text: root.t("habits.dayToday")
        selected: root.habitDay === "today"
        bordered: true
        foreground: root.foreground
        accent: root.accent
        fontFamily: root.fontFamily
        fontSize: Style.font.caption
        horizontalPadding: Style.space(6)
        verticalPadding: Style.space(2)
        onClicked: root.habitDay = "today"
      }

      Button {
        text: root.t("habits.dayYesterday")
        selected: root.habitDay === "yesterday"
        bordered: true
        foreground: root.foreground
        accent: root.accent
        fontFamily: root.fontFamily
        fontSize: Style.font.caption
        horizontalPadding: Style.space(6)
        verticalPadding: Style.space(2)
        onClicked: root.habitDay = "yesterday"
      }

      PanelActionButton {
        anchors.verticalCenter: parent.verticalCenter
        iconText: root.addingHabit ? "󰅖" : "󰐕"
        tooltipText: Model.escapeMarkup(root.t("habits.addTooltip"), 80)
        foreground: root.foreground
        fontFamily: root.fontFamily
        bordered: root.addingHabit
        onClicked: {
          root.editingHabitId = ""
          root.addingHabit = !root.addingHabit
          if (root.addingHabit) Qt.callLater(function() { habitInput.forceActiveFocus() })
        }
      }
    }
  }

  Row {
    visible: root.addingHabit
    width: parent.width
    spacing: Style.space(6)

    TextField {
      id: habitInput
      width: parent.width - confirmHabitBtn.width - parent.spacing
      placeholderText: root.t("habits.placeholder")
      foreground: root.foreground
      accent: root.accent
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      verticalPadding: Style.space(5)
      onAccepted: root.submitHabit()
      Keys.onEscapePressed: {
        habitInput.text = ""
        root.addingHabit = false
      }
    }

    PanelActionButton {
      id: confirmHabitBtn
      anchors.verticalCenter: parent.verticalCenter
      iconText: "󰄬"
      foreground: root.accent
      fontFamily: root.fontFamily
      bordered: true
      size: habitInput.height
      onClicked: root.submitHabit()
    }
  }

  Text {
    visible: root.habits.length === 0 && !root.addingHabit
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    text: root.t("habits.empty")
    color: Util.alpha(root.foreground, 0.62)
    font.family: root.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  Column {
    visible: root.habits.length > 0
    width: parent.width
    spacing: Style.space(4)

    Repeater {
      model: root.habits

      BorderSurface {
        id: habitRow
        required property var modelData

        readonly property bool isEditing: root.editingHabitId === modelData.id
        readonly property bool isDone: root.activeCompletedIds.indexOf(modelData.id) !== -1
        readonly property int streak: Model.habitStreak(modelData.id, root.habitLogs, root.todayKey)
        readonly property bool rowHovered: habitMouse.containsMouse || editHabitBtn.hovered || deleteHabitBtn.hovered

        width: parent.width
        height: isEditing ? Math.max(Style.space(32), habitEditRow.implicitHeight + Style.space(6)) : Style.space(30)
        radius: Style.cornerRadius
        color: rowHovered && !isEditing
          ? Style.hoverFillFor(root.foreground, root.accent)
          : (isDone ? Util.alpha(root.accent, 0.10) : Style.normalFillFor(root.foreground, root.accent))
        borderSpec: (rowHovered || isEditing)
          ? Border.controlSpec("hover-cursor", root.foreground, root.accent)
          : Border.controlSpec("normal", root.foreground, root.accent)

        MouseArea {
          id: habitMouse
          anchors.fill: parent
          enabled: !habitRow.isEditing
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.habitToggled(habitRow.modelData.id, root.activeHabitDateKey)
        }

        Row {
          visible: !habitRow.isEditing
          anchors.fill: parent
          anchors.leftMargin: Style.space(8)
          anchors.rightMargin: Style.space(6)
          spacing: Style.space(6)

          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: habitRow.isDone ? "󰄵" : "󰄱"
            color: habitRow.isDone ? root.accent : Util.alpha(root.foreground, 0.62)
            font.family: root.fontFamily
            font.pixelSize: Style.font.icon
          }

          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - Style.space(22)
              - (streakPill.visible ? streakPill.width + Style.space(4) : 0)
              - (editHabitBtn.visible ? editHabitBtn.width + deleteHabitBtn.width + Style.space(8) : 0)
              - Style.space(6)
            elide: Text.ElideRight
            text: habitRow.modelData.name
            color: habitRow.isDone ? Util.alpha(root.foreground, 0.62) : root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }

          Row {
            id: streakPill
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)
            visible: habitRow.streak > 0

            Text {
              textFormat: Text.PlainText
              anchors.verticalCenter: parent.verticalCenter
              text: "󰈸"
              color: habitRow.isDone ? root.warning : Qt.darker(root.warning, 1.3)
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }

            Text {
              textFormat: Text.PlainText
              anchors.verticalCenter: parent.verticalCenter
              text: root.t("habits.streakBadge").arg(Commons.I18n.formatNumber(habitRow.streak))
              color: Util.alpha(root.foreground, 0.62)
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }
          }

          PanelActionButton {
            id: editHabitBtn
            anchors.verticalCenter: parent.verticalCenter
            property bool hovered: false
            visible: habitRow.rowHovered
            iconText: "󰏫"
            tooltipText: Model.escapeMarkup(root.t("habits.editTooltip"), 80)
            foreground: Util.alpha(root.foreground, 0.62)
            hoverColor: root.accent
            fontFamily: root.fontFamily
            size: Style.space(20)
            onHoveredChanged: function(h) { hovered = h }
            onClicked: {
              root.addingHabit = false
              root.editingHabitId = habitRow.modelData.id
              habitEditField.text = habitRow.modelData.name
              Qt.callLater(function() {
                habitEditField.forceActiveFocus()
                habitEditField.selectAll()
              })
            }
          }

          PanelActionButton {
            id: deleteHabitBtn
            anchors.verticalCenter: parent.verticalCenter
            property bool hovered: false
            visible: habitRow.rowHovered
            iconText: "󰆴"
            tooltipText: Model.escapeMarkup(root.t("habits.deleteTooltip"), 80)
            foreground: Util.alpha(root.foreground, 0.62)
            hoverColor: root.urgent
            fontFamily: root.fontFamily
            size: Style.space(20)
            onHoveredChanged: function(h) { hovered = h }
            onClicked: root.habitRemoved(habitRow.modelData.id)
          }
        }

        Row {
          id: habitEditRow
          visible: habitRow.isEditing
          anchors.verticalCenter: parent.verticalCenter
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: Style.space(4)
          anchors.rightMargin: Style.space(4)
          spacing: Style.space(4)

          TextField {
            id: habitEditField
            width: parent.width - saveHabitBtn.width - cancelHabitBtn.width - parent.spacing * 2
            foreground: root.foreground
            accent: root.accent
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            verticalPadding: Style.space(3)
            onActiveFocusChanged: root.rowInputFocused = activeFocus
            onAccepted: {
              var clean = Model.cleanText(text, 60)
              if (clean) root.habitRenamed(habitRow.modelData.id, clean)
              root.editingHabitId = ""
              root.rowInputFocused = false
            }
            Keys.onEscapePressed: {
              root.editingHabitId = ""
              root.rowInputFocused = false
            }
          }

          PanelActionButton {
            id: saveHabitBtn
            anchors.verticalCenter: parent.verticalCenter
            iconText: "󰄬"
            foreground: root.accent
            fontFamily: root.fontFamily
            bordered: true
            size: Style.space(22)
            onClicked: {
              var clean = Model.cleanText(habitEditField.text, 60)
              if (clean) root.habitRenamed(habitRow.modelData.id, clean)
              root.editingHabitId = ""
              root.rowInputFocused = false
            }
          }

          PanelActionButton {
            id: cancelHabitBtn
            anchors.verticalCenter: parent.verticalCenter
            iconText: "󰅖"
            foreground: root.foreground
            fontFamily: root.fontFamily
            size: Style.space(22)
            onClicked: {
              root.editingHabitId = ""
              root.rowInputFocused = false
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

  // ── Tasks ─────────────────────────────────────────────────────────────────
  Item {
    width: parent.width
    height: Math.max(tasksHeader.implicitHeight, addTaskBtn.implicitHeight)

    PanelSectionHeader {
      id: tasksHeader
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      text: root.t("tasks.title")
      foreground: root.foreground
      fontFamily: root.fontFamily
    }

    Row {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(4)

      Button {
        visible: root.hasDoneTasks
        anchors.verticalCenter: parent.verticalCenter
        text: root.t("tasks.clearDone")
        foreground: Util.alpha(root.foreground, 0.62)
        accent: root.accent
        fontFamily: root.fontFamily
        fontSize: Style.font.caption
        horizontalPadding: Style.space(6)
        verticalPadding: Style.space(2)
        onClicked: root.clearDoneRequested()
      }

      PanelActionButton {
        id: addTaskBtn
        anchors.verticalCenter: parent.verticalCenter
        iconText: root.addingTask ? "󰅖" : "󰐕"
        tooltipText: Model.escapeMarkup(root.t("tasks.addTooltip"), 80)
        foreground: root.foreground
        fontFamily: root.fontFamily
        bordered: root.addingTask
        onClicked: {
          root.editingTaskId = ""
          root.addingTask = !root.addingTask
          if (root.addingTask) Qt.callLater(function() { taskInput.forceActiveFocus() })
        }
      }
    }
  }

  // Tag filter bar + rename/delete active tag
  Flow {
    visible: root.availableTags.length > 0
    width: parent.width
    spacing: Style.space(4)

    Button {
      text: root.t("tasks.allTags")
      selected: root.selectedTag === ""
      bordered: true
      foreground: root.foreground
      accent: root.accent
      fontFamily: root.fontFamily
      fontSize: Style.font.caption
      horizontalPadding: Style.space(7)
      verticalPadding: Style.space(2)
      onClicked: {
        root.selectedTag = ""
        root.renamingTag = false
      }
    }

    Repeater {
      model: root.availableTags

      Button {
        required property string modelData
        text: "#" + modelData
        selected: root.selectedTag === modelData
        bordered: true
        foreground: root.foreground
        accent: root.accent
        fontFamily: root.fontFamily
        fontSize: Style.font.caption
        horizontalPadding: Style.space(7)
        verticalPadding: Style.space(2)
        onClicked: {
          root.renamingTag = false
          root.selectedTag = (root.selectedTag === modelData ? "" : modelData)
        }
      }
    }

    PanelActionButton {
      visible: root.selectedTag !== ""
      iconText: "󰏫"
      tooltipText: Model.escapeMarkup(root.t("tasks.editTagTooltip"), 80)
      foreground: Util.alpha(root.foreground, 0.62)
      hoverColor: root.accent
      fontFamily: root.fontFamily
      size: Style.space(20)
      onClicked: {
        root.renamingTag = !root.renamingTag
        if (root.renamingTag) {
          tagRenameInput.text = root.selectedTag
          Qt.callLater(function() {
            tagRenameInput.forceActiveFocus()
            tagRenameInput.selectAll()
          })
        }
      }
    }

    PanelActionButton {
      visible: root.selectedTag !== ""
      iconText: "󰆴"
      tooltipText: Model.escapeMarkup(root.t("tasks.deleteTagTooltip"), 80)
      foreground: Util.alpha(root.foreground, 0.62)
      hoverColor: root.urgent
      fontFamily: root.fontFamily
      size: Style.space(20)
      onClicked: {
        var tg = root.selectedTag
        root.renamingTag = false
        root.selectedTag = ""
        root.tagRemoved(tg)
      }
    }
  }

  // Inline tag rename bar
  Row {
    visible: root.renamingTag && root.selectedTag !== ""
    width: parent.width
    spacing: Style.space(6)

    TextField {
      id: tagRenameInput
      width: parent.width - confirmTagRenameBtn.width - cancelTagRenameBtn.width - parent.spacing * 2
      placeholderText: root.t("tasks.renameTagPlaceholder")
      foreground: root.foreground
      accent: root.accent
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      verticalPadding: Style.space(4)
      onAccepted: root.submitTagRename()
      Keys.onEscapePressed: {
        tagRenameInput.text = ""
        root.renamingTag = false
      }
    }

    PanelActionButton {
      id: confirmTagRenameBtn
      anchors.verticalCenter: parent.verticalCenter
      iconText: "󰄬"
      foreground: root.accent
      fontFamily: root.fontFamily
      bordered: true
      size: tagRenameInput.height
      onClicked: root.submitTagRename()
    }

    PanelActionButton {
      id: cancelTagRenameBtn
      anchors.verticalCenter: parent.verticalCenter
      iconText: "󰅖"
      foreground: root.foreground
      fontFamily: root.fontFamily
      size: tagRenameInput.height
      onClicked: root.renamingTag = false
    }
  }

  Row {
    visible: root.addingTask
    width: parent.width
    spacing: Style.space(5)

    TextField {
      id: taskInput
      width: parent.width - tagInput.width - confirmTaskBtn.width - parent.spacing * 2
      placeholderText: root.t("tasks.placeholder")
      foreground: root.foreground
      accent: root.accent
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      verticalPadding: Style.space(5)
      onAccepted: root.submitTask()
      Keys.onEscapePressed: {
        taskInput.text = ""
        tagInput.text = ""
        root.addingTask = false
      }
    }

    TextField {
      id: tagInput
      width: Style.space(72)
      placeholderText: root.selectedTag !== "" ? ("#" + root.selectedTag) : root.t("tasks.tagPlaceholder")
      foreground: root.foreground
      accent: root.accent
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      verticalPadding: Style.space(5)
      onAccepted: root.submitTask()
      Keys.onEscapePressed: {
        taskInput.text = ""
        tagInput.text = ""
        root.addingTask = false
      }
    }

    PanelActionButton {
      id: confirmTaskBtn
      anchors.verticalCenter: parent.verticalCenter
      iconText: "󰄬"
      foreground: root.accent
      fontFamily: root.fontFamily
      bordered: true
      size: taskInput.height
      onClicked: root.submitTask()
    }
  }

  Text {
    visible: root.visibleTasks.length === 0 && !root.addingTask
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    text: root.selectedTag !== ""
      ? root.t("tasks.emptyFilter").arg(root.selectedTag)
      : root.t("tasks.empty")
    color: Util.alpha(root.foreground, 0.62)
    font.family: root.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  Column {
    visible: root.visibleTasks.length > 0
    width: parent.width
    spacing: Style.space(4)

    Repeater {
      model: root.visibleTasks

      BorderSurface {
        id: taskRow
        required property var modelData

        readonly property bool isEditing: root.editingTaskId === modelData.id
        readonly property bool rowHovered: taskMouse.containsMouse || editTaskBtn.hovered || deleteTaskBtn.hovered

        width: parent.width
        height: isEditing ? Math.max(Style.space(32), taskEditRow.implicitHeight + Style.space(6)) : Style.space(30)
        radius: Style.cornerRadius
        color: rowHovered && !isEditing
          ? Style.hoverFillFor(root.foreground, root.accent)
          : Style.normalFillFor(root.foreground, root.accent)
        borderSpec: (rowHovered || isEditing)
          ? Border.controlSpec("hover-cursor", root.foreground, root.accent)
          : Border.controlSpec("normal", root.foreground, root.accent)
        opacity: modelData.done && !isEditing ? 0.65 : 1.0

        MouseArea {
          id: taskMouse
          anchors.fill: parent
          enabled: !taskRow.isEditing
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.taskToggled(taskRow.modelData.id)
        }

        Row {
          visible: !taskRow.isEditing
          anchors.fill: parent
          anchors.leftMargin: Style.space(8)
          anchors.rightMargin: Style.space(6)
          spacing: Style.space(6)

          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: taskRow.modelData.done ? "󰄵" : "󰄱"
            color: taskRow.modelData.done ? root.accent : Util.alpha(root.foreground, 0.62)
            font.family: root.fontFamily
            font.pixelSize: Style.font.icon
          }

          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
              - Style.space(22)
              - (tagChip.visible ? tagChip.width + Style.space(5) : 0)
              - (editTaskBtn.visible ? editTaskBtn.width + deleteTaskBtn.width + Style.space(8) : 0)
              - Style.space(8)
            elide: Text.ElideRight
            text: taskRow.modelData.text
            color: taskRow.modelData.done ? Util.alpha(root.foreground, 0.62) : root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            font.strikeout: taskRow.modelData.done
          }

          BorderSurface {
            id: tagChip
            visible: (taskRow.modelData.tag || "") !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: tagLabel.implicitWidth + Style.space(10)
            height: Style.space(18)
            radius: Style.cornerRadius
            color: Util.alpha(root.accent, 0.14)
            borderSpec: Border.none()

            Text {
              id: tagLabel
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: "#" + (taskRow.modelData.tag || "")
              color: root.accent
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }
          }

          PanelActionButton {
            id: editTaskBtn
            anchors.verticalCenter: parent.verticalCenter
            property bool hovered: false
            visible: taskRow.rowHovered
            iconText: "󰏫"
            tooltipText: Model.escapeMarkup(root.t("tasks.editTooltip"), 80)
            foreground: Util.alpha(root.foreground, 0.62)
            hoverColor: root.accent
            fontFamily: root.fontFamily
            size: Style.space(20)
            onHoveredChanged: function(h) { hovered = h }
            onClicked: {
              root.addingTask = false
              root.editingTaskId = taskRow.modelData.id
              taskEditText.text = taskRow.modelData.text
              taskEditTag.text = taskRow.modelData.tag || ""
              Qt.callLater(function() {
                taskEditText.forceActiveFocus()
                taskEditText.selectAll()
              })
            }
          }

          PanelActionButton {
            id: deleteTaskBtn
            anchors.verticalCenter: parent.verticalCenter
            property bool hovered: false
            visible: taskRow.rowHovered
            iconText: "󰆴"
            tooltipText: Model.escapeMarkup(root.t("tasks.deleteTooltip"), 80)
            foreground: Util.alpha(root.foreground, 0.62)
            hoverColor: root.urgent
            fontFamily: root.fontFamily
            size: Style.space(20)
            onHoveredChanged: function(h) { hovered = h }
            onClicked: root.taskRemoved(taskRow.modelData.id)
          }
        }

        Row {
          id: taskEditRow
          visible: taskRow.isEditing
          anchors.verticalCenter: parent.verticalCenter
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: Style.space(4)
          anchors.rightMargin: Style.space(4)
          spacing: Style.space(4)

          function commitTaskEdit() {
            if (Model.parseTaskInput(taskEditText.text, taskEditTag.text).text) {
              root.taskRenamed(taskRow.modelData.id, taskEditText.text, taskEditTag.text)
            }
            root.editingTaskId = ""
            root.rowInputFocused = false
          }

          TextField {
            id: taskEditText
            width: parent.width - taskEditTag.width - saveTaskBtn.width - cancelTaskBtn.width - parent.spacing * 3
            foreground: root.foreground
            accent: root.accent
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            verticalPadding: Style.space(3)
            onActiveFocusChanged: root.rowInputFocused = taskEditText.activeFocus || taskEditTag.activeFocus
            onAccepted: taskEditRow.commitTaskEdit()
            Keys.onEscapePressed: {
              root.editingTaskId = ""
              root.rowInputFocused = false
            }
          }

          TextField {
            id: taskEditTag
            width: Style.space(62)
            placeholderText: root.t("tasks.tagPlaceholder")
            foreground: root.foreground
            accent: root.accent
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            verticalPadding: Style.space(3)
            onActiveFocusChanged: root.rowInputFocused = taskEditText.activeFocus || taskEditTag.activeFocus
            onAccepted: taskEditRow.commitTaskEdit()
            Keys.onEscapePressed: {
              root.editingTaskId = ""
              root.rowInputFocused = false
            }
          }

          PanelActionButton {
            id: saveTaskBtn
            anchors.verticalCenter: parent.verticalCenter
            iconText: "󰄬"
            foreground: root.accent
            fontFamily: root.fontFamily
            bordered: true
            size: Style.space(22)
            onClicked: taskEditRow.commitTaskEdit()
          }

          PanelActionButton {
            id: cancelTaskBtn
            anchors.verticalCenter: parent.verticalCenter
            iconText: "󰅖"
            foreground: root.foreground
            fontFamily: root.fontFamily
            size: Style.space(22)
            onClicked: {
              root.editingTaskId = ""
              root.rowInputFocused = false
            }
          }
        }
      }
    }
  }
}
