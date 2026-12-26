import QtQuick

// What happens around the logo in each mode: falling leaves in Eco, snow in
// Quiet, embers in Balanced, fire in Performance, lightning in Turbo. One copy
// goes behind the logo and one, with `front`, before it.
//
// All of them are shaders: the graphics card does the work, so they can have
// far more detail than items could.
Item {
  id: root
  property string mode: ""
  property bool front: false
  // Shared timer; without one the item runs its own.
  property Timer ticker: null
  property bool running: true
  property real time: 0
  readonly property string shader: ({ "low-power": "leaves", "quiet": "snow", "performance": "fire", "turbo": "lightning" })[mode] || "embers"

  readonly property bool moving: root.running && root.visible
  Timer { interval: 16; repeat: true; running: root.moving && !root.ticker; onTriggered: root.step() }
  Connections { target: root.ticker; enabled: root.moving; function onTriggered() { root.step() } }
  function step() { root.time += 0.016 }

  ShaderEffect {
    anchors.centerIn: parent
    width: Math.min(root.width, root.height) * 1.5; height: width
    property real time: root.time
    property real front: root.front ? 1 : 0
    blending: true
    fragmentShader: root.shader + ".frag.qsb"
  }
}
