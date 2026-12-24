import QtQuick

// Card of the right column: title, content and a Details strip.
Rectangle {
  id: root
  property string title: ""
  property bool details: true
  default property alias content: body.data
  signal detailsClicked()
  width: 286
  height: 40 + body.childrenRect.height + 16 + (details ? 30 : 0)
  color: "#291000"
  Txt { x: 12; y: 10; text: root.title; color: "#e2622a"; font.pixelSize: 15 }
  Rectangle { x: 0; y: 36; width: parent.width; height: 1; color: "#6a2a08" }
  Item { id: body; x: 12; y: 46; width: parent.width - 24; height: childrenRect.height }
  Rectangle {
    visible: root.details
    anchors.bottom: parent.bottom
    width: parent.width; height: 30; color: "#632903"
    Rectangle { width: parent.width; height: 2; color: "#d8621f" }
    Txt { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: "Details  →"; font.pixelSize: 13 }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.detailsClicked() }
  }
}
