import QtQuick
import QtQuick.Shapes

// Ring of curved blades that turns all the time, at a speed that follows the
// RPM. Real speed would only flicker on screen, so it is slowed down evenly.
Item {
  id: root
  property var rpm: null
  property bool running: true
  property color color: "#b8480f"
  property real speed: rpm > 0 ? rpm * 0.12 : 0 // degrees per second
  Behavior on speed { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }

  Item {
    id: wheel
    anchors.fill: parent
    Repeater {
      model: 24
      Shape {
        required property int index
        anchors.fill: parent
        rotation: index * 15
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          strokeWidth: 0; strokeColor: "transparent"; fillColor: root.color
          startX: root.width * 0.5; startY: root.height * 0.24
          PathQuad { x: root.width * 0.60; y: root.height * 0.01; controlX: root.width * 0.51; controlY: root.height * 0.10 }
          PathQuad { x: root.width * 0.5; y: root.height * 0.24; controlX: root.width * 0.555; controlY: root.height * 0.12 }
        }
      }
    }
    layer.enabled: true
    layer.smooth: true
  }
  Timer {
    interval: 16; repeat: true
    running: root.running && root.visible && root.speed > 0
    onTriggered: wheel.rotation = (wheel.rotation + root.speed * 0.016) % 360
  }
}
