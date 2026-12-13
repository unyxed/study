import QtQuick
import qs.Commons
import qs.Commons as Commons

// Compact 20-week contribution heatmap for daily habits + focus consistency.
Column {
  id: root

  property var heatmap: ({ weeks: 20, cells: [], currentStreak: 0, bestStreak: 0 })
  property color foreground: Commons.Color.popups.text
  property color accent: Commons.Color.accent
  property string fontFamily: Style.font.family
  property var strings: null

  property int hoveredIndex: -1

  readonly property int cols: heatmap && heatmap.weeks ? heatmap.weeks : 20
  readonly property var cells: heatmap && Array.isArray(heatmap.cells) ? heatmap.cells : []
  readonly property int cellGap: Style.space(3)
  readonly property int cellSize: Math.max(8, Math.floor((width - (cols - 1) * cellGap) / cols))
  readonly property int gridWidth: cols * cellSize + (cols - 1) * cellGap

  function t(key) {
    return strings ? strings.t(key) : key
  }

  function levelColor(cell) {
    if (!cell || cell.future) return "transparent"
    switch (cell.level) {
      case 4: return root.accent
      case 3: return Util.alpha(root.accent, 0.74)
      case 2: return Util.alpha(root.accent, 0.50)
      case 1: return Util.alpha(root.accent, 0.28)
      default: return Util.alpha(root.foreground, 0.08)
    }
  }

  function formatHover(cell) {
    if (!cell || cell.future) return root.t("summary.hoverEmpty")
    var parts = String(cell.date || "").split("-")
    var dateLabel = cell.date
    if (parts.length === 3) {
      var d = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]))
      dateLabel = d.toLocaleDateString(Qt.locale(Commons.I18n.formatLocale), "MMM d")
    }
    var mins = Number(cell.minutes) || 0
    var minsText = mins >= 60
      ? (Math.floor(mins / 60) + "h " + (mins % 60) + "m")
      : (mins + "m")
    return root.t("summary.hoverDay")
      .arg(dateLabel)
      .arg(Commons.I18n.formatNumber(cell.doneCount || 0))
      .arg(Commons.I18n.formatNumber(cell.totalHabits || 0))
      .arg(minsText)
  }

  spacing: Style.space(6)

  Row {
    width: parent.width

    Text {
      textFormat: Text.PlainText
      text: root.t("summary.heatmapTitle")
      color: Util.alpha(root.foreground, 0.62)
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
      anchors.verticalCenter: parent.verticalCenter
    }

    Item {
      width: Math.max(0, parent.width - metaLabel.implicitWidth - titleWidth)
      height: 1
      readonly property real titleWidth: parent.children[0].implicitWidth
    }

    Text {
      id: metaLabel
      textFormat: Text.PlainText
      text: root.t("summary.heatmapMeta")
        .arg(Commons.I18n.formatNumber(root.heatmap.bestStreak || 0))
        .arg(Commons.I18n.formatNumber(root.heatmap.currentStreak || 0))
      color: Util.alpha(root.foreground, 0.62)
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      anchors.verticalCenter: parent.verticalCenter
    }
  }

  Grid {
    id: grid
    width: root.gridWidth
    anchors.horizontalCenter: parent.horizontalCenter
    rows: 7
    columns: root.cols
    flow: Grid.TopToBottom
    rowSpacing: root.cellGap
    columnSpacing: root.cellGap

    Repeater {
      model: root.cells

      Rectangle {
        required property var modelData
        required property int index

        readonly property bool isHovered: root.hoveredIndex === index && !modelData.future

        width: root.cellSize
        height: root.cellSize
        radius: Math.min(Style.space(3), Math.max(2, Math.floor(Style.cornerRadius / 3)))
        color: root.levelColor(modelData)
        border.width: (modelData.isToday || isHovered) && !modelData.future ? 1 : 0
        border.color: isHovered ? root.foreground : Util.alpha(root.foreground, 0.65)
        opacity: modelData.future ? 0 : 1

        MouseArea {
          anchors.fill: parent
          enabled: !modelData.future
          hoverEnabled: true
          onEntered: root.hoveredIndex = index
          onExited: if (root.hoveredIndex === index) root.hoveredIndex = -1
        }
      }
    }
  }

  Row {
    width: parent.width
    spacing: Style.space(4)

    Text {
      id: inspectText
      textFormat: Text.PlainText
      width: parent.width - legendRow.implicitWidth - Style.space(6)
      elide: Text.ElideRight
      text: root.hoveredIndex >= 0 && root.hoveredIndex < root.cells.length
        ? root.formatHover(root.cells[root.hoveredIndex])
        : root.t("summary.hoverEmpty")
      color: root.hoveredIndex >= 0 ? root.foreground : Util.alpha(root.foreground, 0.62)
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      anchors.verticalCenter: parent.verticalCenter
    }

    Row {
      id: legendRow
      spacing: Style.space(3)
      anchors.verticalCenter: parent.verticalCenter

      Text {
        textFormat: Text.PlainText
        text: root.t("summary.less")
        color: Util.alpha(root.foreground, 0.62)
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        anchors.verticalCenter: parent.verticalCenter
      }

      Repeater {
        model: [0, 1, 2, 3, 4]
        Rectangle {
          required property int modelData
          width: Style.space(8)
          height: Style.space(8)
          radius: Style.space(2)
          anchors.verticalCenter: parent.verticalCenter
          color: root.levelColor({ level: modelData, future: false })
        }
      }

      Text {
        textFormat: Text.PlainText
        text: root.t("summary.more")
        color: Util.alpha(root.foreground, 0.62)
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        anchors.verticalCenter: parent.verticalCenter
      }
    }
  }
}
