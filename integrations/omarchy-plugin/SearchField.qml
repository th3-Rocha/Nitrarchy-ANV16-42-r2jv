import QtQuick

Rectangle {
  id: root
  property alias text: input.text
  property string hint: ""
  property alias limit: input.maximumLength
  signal accepted()
  signal escaped()
  function grab() { input.forceActiveFocus() }
  height: 36; color: "#120703"; border.width: 1; border.color: input.activeFocus ? "#ff7a2a" : "#5a2408"
  Txt { id: like; visible: input.text === ""; x: 12; anchors.verticalCenter: parent.verticalCenter; text: root.hint; color: "#8a8079"; font.pixelSize: 14 }
  TextInput {
    id: input
    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
    verticalAlignment: TextInput.AlignVCenter
    color: "#ffffff"; selectionColor: "#a8430f"; clip: true
    font: like.font
    onAccepted: root.accepted()
    Keys.onEscapePressed: root.escaped()
  }
}
