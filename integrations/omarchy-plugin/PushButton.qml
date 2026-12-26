import QtQuick
import QtQuick.Shapes

// Outlined button with cut corners.
Item {
  id: root
  property string text: ""
  property bool strong: false
  signal clicked()
  width: 170; height: 34
  opacity: enabled ? 1 : 0.45
  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: 1.4; strokeColor: mouse.containsMouse || root.strong ? "#ff7a2a" : "#a8430f"
      fillColor: root.strong ? (mouse.containsMouse ? "#c54d1a" : "#983b0c") : mouse.containsMouse ? "#5a2408" : "#2e1204"
      startX: 10; startY: 1
      PathLine { x: root.width - 10; y: 1 }
      PathLine { x: root.width - 1; y: 10 }
      PathLine { x: root.width - 1; y: root.height - 10 }
      PathLine { x: root.width - 10; y: root.height - 1 }
      PathLine { x: 10; y: root.height - 1 }
      PathLine { x: 1; y: root.height - 10 }
      PathLine { x: 1; y: 10 }
      PathLine { x: 10; y: 1 }
    }
  }
  Txt { anchors.centerIn: parent; text: root.text; font.pixelSize: 14 }
  MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
