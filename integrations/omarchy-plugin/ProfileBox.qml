import QtQuick
import QtQuick.Shapes

// Looks like a drop-down: the profile in use, with a slanted arrow area.
Item {
  id: root
  property string text: ""
  signal clicked()
  width: 230; height: 32
  Rectangle { anchors.fill: parent; color: mouse.containsMouse ? "#381504" : "#1c0a03"; border.width: 1; border.color: "#7a2f0a" }
  Shape {
    anchors.fill: parent
    ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: "#632903"; startX: root.width - 34; startY: 1; PathLine { x: root.width - 1; y: 1 } PathLine { x: root.width - 1; y: 31 } PathLine { x: root.width - 48; y: 31 } }
    ShapePath { strokeWidth: 2; strokeColor: "#ffffff"; fillColor: "transparent"; startX: root.width - 27; startY: 13; PathLine { x: root.width - 21; y: 19 } PathLine { x: root.width - 15; y: 13 } }
  }
  Txt { x: 10; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 62; elide: Text.ElideRight; text: root.text; font.pixelSize: 14 }
  MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
