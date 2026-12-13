import QtQuick
import qs.Commons
import qs.Commons as Commons

// Sleek dot-matrix hourglass: rounded glass bulbs that pinch fast at the
// neck, sand draining top-down and piling bottom-up in a pyramid, with
// accent-colored grains streaming while running.
// Geometry is built once; only the integer cell-state array updates on ticks.
Item {
  id: root

  // Share of sand remaining in the top bulb (1 = full, 0 = empty).
  property real remaining: 1.0
  // True while time is actively flowing.
  property bool pouring: false
  // Highlights completion state.
  property bool done: false
  // Overall widget height in px; <= 22 switches to compact bar-icon matrix.
  property real size: 68
  property color foreground: Commons.Color.popups.text
  property color accent: Commons.Color.accent
  // Incrementing this triggers a 180-degree flip animation.
  property int flipCount: 0

  readonly property bool compact: size <= 22
  readonly property int cols: compact ? 7 : 11
  readonly property int rows: compact ? 9 : 13
  readonly property real cellGap: compact ? Math.max(0.5, size * 0.03) : Math.max(1.5, Math.round(size * 0.035))
  readonly property real cellSize: Math.max(1, (size - (rows - 1) * cellGap) / rows)
  readonly property real matrixWidth: cols * cellSize + (cols - 1) * cellGap

  property real sandPhase: 0
  property real flipAngle: 0

  readonly property bool animating: pouring && visible && !compact && !Style.reduceMotion
  readonly property int sandStep: animating ? Math.floor((sandPhase % 1) * 3) : 0

  implicitWidth: Math.ceil(matrixWidth)
  implicitHeight: Math.ceil(size)
  width: implicitWidth
  height: implicitHeight

  onFlipCountChanged: {
    if (flipCount > 0 && visible && !compact && !Style.reduceMotion) {
      flipAnim.restart()
    }
  }

  NumberAnimation on sandPhase {
    from: 0
    to: 1
    duration: 850
    loops: Animation.Infinite
    running: root.animating
  }

  SequentialAnimation {
    id: flipAnim
    PropertyAction { target: root; property: "flipAngle"; value: -180 }
    NumberAnimation {
      target: root
      property: "flipAngle"
      to: 0
      duration: Style.duration(260)
      easing.type: Easing.Bezier
      easing.bezierCurve: Style.easeOut
    }
  }

  // Static glass geometry + ordered drain/fill cell indices.
  readonly property var layout: {
    var rCount = rows
    var cCount = cols
    var midC = Math.floor(cCount / 2)
    var midR = Math.floor(rCount / 2)

    function halfWidthForRow(r) {
      if (r === 0 || r === rCount - 1) return midC
      var dist = Math.abs(r - midR)
      if (dist === 0) return 0
      if (compact) {
        if (dist === 1) return 1
        if (dist === 2) return 2
        return 3
      }
      if (dist === 1) return 0
      if (dist === 2) return 2
      if (dist === 3) return 3
      // Full-width shoulders (dist 4+): the bulb stays round at the top and
      // pinches fast toward the neck instead of tapering like a triangle.
      return 4
    }

    var cells = []
    var indexGrid = []
    for (var r = 0; r < rCount; r++) {
      var rowIndices = []
      var hw = halfWidthForRow(r)
      for (var c = 0; c < cCount; c++) {
        if (r === 0 || r === rCount - 1 || Math.abs(c - midC) <= hw) {
          var idx = cells.length
          cells.push({
            x: c * (cellSize + cellGap),
            y: r * (cellSize + cellGap),
            isFrame: (r === 0 || r === rCount - 1),
            isLastCol: (c === cCount - 1)
          })
          rowIndices.push(idx)
        } else {
          rowIndices.push(-1)
        }
      }
      indexGrid.push(rowIndices)
    }

    // Top drain order: outer edges empty before center, upper rows before lower.
    var topOrder = []
    for (var tr = 1; tr < midR; tr++) {
      var thw = halfWidthForRow(tr)
      for (var dc = thw; dc >= 0; dc--) {
        if (dc === 0) topOrder.push(indexGrid[tr][midC])
        else {
          topOrder.push(indexGrid[tr][midC - dc])
          topOrder.push(indexGrid[tr][midC + dc])
        }
      }
    }

    // Bottom fill order: center piles up first, then widens into a pyramid.
    var bottomOrder = []
    for (var br = rCount - 2; br > midR; br--) {
      var bhw = halfWidthForRow(br)
      for (var bdc = 0; bdc <= bhw; bdc++) {
        if (bdc === 0) bottomOrder.push(indexGrid[br][midC])
        else {
          bottomOrder.push(indexGrid[br][midC - bdc])
          bottomOrder.push(indexGrid[br][midC + bdc])
        }
      }
    }

    var neckIndices = []
    for (var nr = midR; nr < rCount - 1; nr++) {
      neckIndices.push(indexGrid[nr][midC])
    }

    return {
      cells: cells,
      topOrder: topOrder,
      bottomOrder: bottomOrder,
      neckIndices: neckIndices
    }
  }

  // Cell states: 0 = empty glass, 1 = sand, 2 = accent falling/done sand, 3 = frame.
  readonly property var cellStates: {
    var l = layout
    var n = l.cells.length
    var states = new Array(n)
    for (var i = 0; i < n; i++) {
      states[i] = l.cells[i].isFrame ? 3 : 0
    }

    var rem = Math.max(0, Math.min(1, Number(remaining)))
    var topCount = Math.round(l.topOrder.length * rem)
    var botCount = Math.round(l.bottomOrder.length * (1 - rem))
    if (rem > 0.001 && topCount === 0 && l.topOrder.length > 0) topCount = 1
    if (rem < 0.999 && botCount === 0 && l.bottomOrder.length > 0) botCount = 1

    var sandState = root.done ? 2 : 1
    for (var ti = l.topOrder.length - 1; ti >= l.topOrder.length - topCount && ti >= 0; ti--) {
      states[l.topOrder[ti]] = sandState
    }
    for (var bi = 0; bi < botCount && bi < l.bottomOrder.length; bi++) {
      states[l.bottomOrder[bi]] = sandState
    }

    if (root.pouring && !root.done && l.neckIndices.length > 0) {
      var step = root.sandStep
      states[l.neckIndices[0]] = 2
      if (!compact) {
        if (l.neckIndices.length > 1 && (step === 0 || step === 2)) states[l.neckIndices[1]] = 2
        if (l.neckIndices.length > 2 && step === 1) states[l.neckIndices[2]] = 2
        if (l.neckIndices.length > 3 && step === 2 && botCount < l.bottomOrder.length - 3) states[l.neckIndices[3]] = 2
      } else {
        if (l.neckIndices.length > 1 && step % 2 === 0) states[l.neckIndices[1]] = 2
      }
    }

    return states
  }

  Item {
    anchors.fill: parent
    rotation: root.flipAngle

    Repeater {
      model: root.layout.cells

      Rectangle {
        required property var modelData
        required property int index
        readonly property int st: root.cellStates[index] || 0

        x: modelData.x
        y: modelData.y
        width: modelData.isFrame && !modelData.isLastCol ? root.cellSize + root.cellGap + 0.5 : root.cellSize
        height: root.cellSize
        radius: root.compact ? 0 : root.cellSize * 0.5
        antialiasing: !root.compact
        color: st === 2 ? root.accent : root.foreground
        opacity: st === 0 ? (root.compact ? 0.22 : 0.10) : (st === 3 ? (root.compact ? 0.85 : 0.62) : 1.0)
      }
    }
  }
}
