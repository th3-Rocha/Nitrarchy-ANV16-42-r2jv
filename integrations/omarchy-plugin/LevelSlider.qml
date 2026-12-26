import QtQuick

// Slider from 0 to 100. It tells the value once, when let go.
Item {
  id: root
  property int value: 0
  property real dragged: -1
  readonly property real level: dragged >= 0 ? dragged : value
  signal picked(int value)
  height: 18
  Rectangle { y: 8; width: parent.width; height: 3; color: "#2b1a12" }
  Rectangle { y: 8; width: knob.x + 7; height: 3; color: "#c54d1a" }
  Rectangle { id: knob; x: (root.width - 14) * root.level / 100; y: 2; width: 14; height: 14; rotation: 45; color: "#e2622a" }
  MouseArea {
    anchors.fill: parent; anchors.topMargin: -4; anchors.bottomMargin: -4
    cursorShape: Qt.PointingHandCursor; preventStealing: true
    function at(x) { return Math.round(100 * Math.max(0, Math.min(1, (x - 7) / (root.width - 14)))) }
    onPressed: function(mouse) { root.dragged = at(mouse.x) }
    onPositionChanged: function(mouse) { root.dragged = at(mouse.x) }
    onReleased: { var value = root.dragged; root.dragged = -1; root.picked(value) }
    onCanceled: root.dragged = -1
  }
}
