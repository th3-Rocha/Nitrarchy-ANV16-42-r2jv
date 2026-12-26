import QtQuick
import QtQuick.Shapes

// Card of the right column: title, content and a Details strip.
Item {
  id: root
  property string title: ""
  property bool details: true
  default property alias content: body.data
  signal detailsClicked()
  width: 286
  height: 42 + body.childrenRect.height + 14 + (details ? 30 : 0)
  Rectangle { width: parent.width; height: parent.height - (root.details ? 30 : 0); color: "#291000" }
  Txt { x: 12; y: 9; text: root.title; color: "#e2622a"; font.pixelSize: 14 }
  Rectangle { y: 34; width: parent.width; height: 1; color: "#5a2408" }
  Row {
    x: root.width - 60; y: 28; spacing: 1
    Repeater {
      model: 5
      Shape { width: 10; height: 6; ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: "#5a2408"; startX: 6; startY: 0; PathLine { x: 10; y: 0 } PathLine { x: 4; y: 6 } PathLine { x: 0; y: 6 } } }
    }
  }
  Item { id: body; x: 12; y: 46; width: parent.width - 24; height: childrenRect.height }
  Item {
    visible: root.details
    anchors.bottom: parent.bottom
    width: parent.width; height: 30
    Shape {
      anchors.fill: parent
      ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: strip.containsMouse ? "#7a3406" : "#632903"; startX: 0; startY: 0; PathLine { x: root.width; y: 0 } PathLine { x: root.width; y: 30 } PathLine { x: 80; y: 30 } PathLine { x: 70; y: 24 } PathLine { x: 0; y: 24 } }
    }
    Rectangle { width: parent.width; height: 2; color: "#d8621f" }
    Txt { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: "Details  →"; font.pixelSize: 13 }
    MouseArea { id: strip; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.detailsClicked() }
  }
}
