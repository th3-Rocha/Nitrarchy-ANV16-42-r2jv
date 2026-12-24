import QtQuick
import QtQuick.Shapes

// Dark panel with chamfered corners, hatch marks and thin orange lines.
Item {
  id: root
  property real cut: 16
  property color fill: "#ee060200"
  property color line: "#5a2408"
  property bool hatch: true
  default property alias content: inner.data

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: 1.2; strokeColor: root.line; fillColor: root.fill
      startX: 0; startY: root.cut
      PathLine { x: root.cut; y: 0 }
      PathLine { x: root.width; y: 0 }
      PathLine { x: root.width; y: root.height - root.cut }
      PathLine { x: root.width - root.cut; y: root.height }
      PathLine { x: 0; y: root.height }
      PathLine { x: 0; y: root.cut }
    }
    ShapePath {
      strokeWidth: 2; strokeColor: "#a8430f"; fillColor: "transparent"
      startX: root.width - 24; startY: 6
      PathLine { x: root.width - 6; y: 6 }
      PathLine { x: root.width - 6; y: 24 }
      PathMove { x: 6; y: root.height - 22 }
      PathLine { x: 6; y: root.height - 6 }
      PathLine { x: 70; y: root.height - 6 }
    }
  }
  Row {
    visible: root.hatch
    x: root.cut + 6; y: 5; spacing: 5
    Repeater {
      model: 16
      Rectangle { required property int index; width: 2; height: 8; rotation: 35; color: "#d8621f"; opacity: 0.25 + index * 0.04; antialiasing: true }
    }
  }
  Item { id: inner; anchors.fill: parent }
}
