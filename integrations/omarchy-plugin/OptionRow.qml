import QtQuick

// A setting with its explanation and a switch. When it isn't `known`, the
// laptop can't answer for it: the row is dim and a click only says why.
Item {
  id: root
  property string title: ""
  property string note: ""
  property bool known: true
  property bool on: false
  signal toggled(bool on)
  signal refused()
  height: words.height
  opacity: known ? 1 : 0.5
  Column {
    id: words
    width: parent.width - 70; spacing: 4
    Txt { width: parent.width; elide: Text.ElideRight; text: root.title }
    Txt { width: parent.width; wrapMode: Text.WordWrap; text: root.note; color: "#a19a95"; font.pixelSize: 13 }
  }
  HexToggle { anchors.right: parent.right; y: 4; on: root.known && root.on; onToggled: function(on) { root.known ? root.toggled(on) : root.refused() } }
}
