import QtQuick
import QtQuick.Shapes

// Switch with a hexagonal knob: orange on the right is on.
Item {
  id: root
  property bool on: false
  signal toggled(bool on)
  width: 50; height: 22
  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: 1.4; strokeColor: root.on ? "#ff7a2a" : "#6a625c"; fillColor: root.on ? "#6a2608" : "#1a1715"
      startX: 7; startY: 1
      PathLine { x: 43; y: 1 } PathLine { x: 49; y: 11 } PathLine { x: 43; y: 21 } PathLine { x: 7; y: 21 } PathLine { x: 1; y: 11 } PathLine { x: 7; y: 1 }
    }
  }
  Shape {
    x: root.on ? 30 : 4; y: 4; width: 16; height: 14
    Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    ShapePath {
      strokeWidth: 0; strokeColor: "transparent"; fillColor: root.on ? "#ff7a2a" : "#8a8079"
      startX: 4; startY: 0
      PathLine { x: 12; y: 0 } PathLine { x: 16; y: 7 } PathLine { x: 12; y: 14 } PathLine { x: 4; y: 14 } PathLine { x: 0; y: 7 }
    }
  }
  MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled(!root.on) }
}
