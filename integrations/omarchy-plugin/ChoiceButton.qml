import QtQuick
import QtQuick.Shapes

// Big icon button of the Mode and Fan Control screens.
Item {
  id: root
  property string glyph: ""
  property string label: ""
  property bool selected: false
  property bool available: true
  signal clicked()
  width: 176; height: 120
  opacity: available || selected ? 1 : 0.45

  Rectangle {
    anchors.fill: parent
    border.width: root.selected ? 2 : 1
    border.color: root.selected ? "#ff9666" : mouse.containsMouse ? "#7a3a1a" : "#2b2623"
    gradient: Gradient {
      GradientStop { position: 0; color: root.selected ? "#c54d1a" : "#151311" }
      GradientStop { position: 1; color: root.selected ? "#832e05" : "#080707" }
    }
  }
  Shape {
    anchors.fill: parent
    ShapePath {
      strokeWidth: 0; strokeColor: "transparent"; fillColor: root.selected ? "#ffb48e" : "#3a332f"
      startX: 2; startY: 2
      PathLine { x: 16; y: 2 }
      PathLine { x: 2; y: 16 }
    }
    ShapePath {
      strokeWidth: 0; strokeColor: "transparent"; fillColor: "#14ffffff"
      startX: root.width * 0.55; startY: root.height - 2
      PathLine { x: root.width - 2; y: root.height * 0.42 }
      PathLine { x: root.width - 2; y: root.height - 2 }
    }
  }
  Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 20; text: root.glyph; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 44; color: root.selected ? "#ffffff" : "#8a8079" }
  Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 82; text: root.label; color: root.selected ? "#ffffff" : "#8a8079"; font.weight: root.selected ? Font.DemiBold : Font.Normal }
  MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
