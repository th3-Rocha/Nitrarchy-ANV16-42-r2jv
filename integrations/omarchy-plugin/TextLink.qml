import QtQuick

Txt {
  id: root
  signal clicked()
  color: mouse.containsMouse ? "#ff9666" : "#e2622a"; font.pixelSize: 14
  MouseArea { id: mouse; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
