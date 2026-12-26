import QtQuick
import QtQuick.Shapes

// Speed of one fan in Custom: a slider from 30 to 100% and an Auto button.
Item {
  id: root
  property var value: "auto" // "auto", "max" or a percentage
  readonly property int least: 30
  readonly property bool isAuto: value === "auto"
  property real dragged: -1
  readonly property real level: dragged >= 0 ? dragged : value === "max" ? 100 : isAuto ? least : value
  signal picked(var value)
  height: 66

  Rectangle { y: 9; width: parent.width; height: 3; color: "#2b1a12" }
  Rectangle { y: 9; width: knob.x + 8; height: 3; color: "#c54d1a"; opacity: root.isAuto && root.dragged < 0 ? 0.4 : 1 }
  Shape {
    id: knob
    x: (root.width - 16) * (root.level - root.least) / (100 - root.least); y: 3; width: 16; height: 15
    opacity: root.isAuto && root.dragged < 0 ? 0.5 : 1
    ShapePath {
      strokeWidth: 0; strokeColor: "transparent"; fillColor: "#e2622a"
      startX: 4; startY: 0
      PathLine { x: 12; y: 0 }
      PathLine { x: 16; y: 7.5 }
      PathLine { x: 12; y: 15 }
      PathLine { x: 4; y: 15 }
      PathLine { x: 0; y: 7.5 }
      PathLine { x: 4; y: 0 }
    }
  }
  MouseArea {
    width: parent.width; height: 24; cursorShape: Qt.PointingHandCursor
    preventStealing: true
    function at(x) { return Math.round(root.least + (100 - root.least) * Math.max(0, Math.min(1, (x - 8) / (root.width - 16)))) }
    onPressed: function(mouse) { root.dragged = at(mouse.x) }
    onPositionChanged: function(mouse) { root.dragged = at(mouse.x) }
    onReleased: { var value = root.dragged; root.picked(value); root.dragged = -1 }
    onCanceled: root.dragged = -1
  }
  Rectangle {
    y: 32; width: 62; height: 24; radius: 3
    color: root.isAuto ? "#c54d1a" : "#151311"
    border.width: 1; border.color: root.isAuto ? "#ff9666" : "#4a2a1a"
    Txt { anchors.centerIn: parent; text: "Auto"; font.pixelSize: 13; color: root.isAuto ? "#ffffff" : "#b0a49c" }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.picked("auto") }
  }
  Txt { anchors.right: parent.right; y: 36; font.pixelSize: 13; color: "#cfc6c0"; text: root.isAuto && root.dragged < 0 ? "" : Math.round(root.level) + "%" }
}
