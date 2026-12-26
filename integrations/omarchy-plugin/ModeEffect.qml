import QtQuick
import QtQuick.Shapes

// What happens around the logo in each mode: falling leaves in Eco, snow in
// Quiet, embers in Balanced, fire and sparks in Performance, lightning in
// Turbo. One copy goes behind the logo and one, with `front`, before it.
Item {
  id: root
  property string mode: ""
  property bool front: false
  // Shared timer; without one the item runs its own.
  property Timer ticker: null
  property bool running: true
  property color color: "#ff8a2a"
  property color deep: "#e8590c"
  property real time: 0
  readonly property real size: Math.min(width, height)

  // Same numbers every time for the same particle, no two alike.
  function pick(i, n) { var v = Math.sin((i + (front ? 57 : 1)) * 127.1 + n * 311.7) * 43758.5453; return v - Math.floor(v) }

  readonly property var kinds: ({
    "low-power": { count: 11, life: 7.5, component: leaf },
    "quiet": { count: 24, life: 10, component: flake },
    "balanced": { count: 18, life: 5, component: ember },
    "performance": { count: 9, life: 1.7, component: streak },
    "turbo": { count: 12, life: 1.1, component: spark }
  })
  readonly property var kind: kinds[mode] || kinds["balanced"]

  readonly property bool moving: root.running && root.visible
  Timer { interval: 16; repeat: true; running: root.moving && !root.ticker; onTriggered: root.step() }
  Connections { target: root.ticker; enabled: root.moving; function onTriggered() { root.step() } }
  function step() { root.time += 0.016 }

  // Light behind the logo
  Shape {
    id: halo
    visible: !root.front
    anchors.centerIn: parent
    width: root.size * 1.25; height: width
    readonly property real beat: root.mode === "turbo" ? 0.32 + 0.5 * bolts.flash
      : root.mode === "performance" ? 0.36 + 0.07 * Math.sin(root.time * 9) + 0.05 * Math.sin(root.time * 23)
      : root.mode === "balanced" ? 0.28 + 0.06 * Math.sin(root.time * 2) : 0.2 + 0.05 * Math.sin(root.time * 0.9)
    opacity: beat
    ShapePath {
      strokeWidth: 0; strokeColor: "transparent"
      fillGradient: RadialGradient {
        centerX: halo.width / 2; centerY: halo.width / 2; focalX: centerX; focalY: centerY; centerRadius: halo.width / 2
        GradientStop { position: 0; color: root.color }
        GradientStop { position: 0.45; color: Qt.alpha(root.deep, 0.35) }
        GradientStop { position: 1; color: Qt.alpha(root.deep, 0) }
      }
      PathAngleArc { centerX: halo.width / 2; centerY: halo.width / 2; radiusX: halo.width / 2; radiusY: halo.width / 2; startAngle: 0; sweepAngle: 360 }
    }
  }

  Repeater {
    model: root.kind.count
    Loader {
      id: slot
      required property int index
      readonly property int i: index
      readonly property real age: (root.time / (root.kind.life * (0.75 + 0.5 * root.pick(i, 9))) + root.pick(i, 0) + 1) % 1
      sourceComponent: root.kind.component
    }
  }

  Component {
    id: leaf
    Shape {
      readonly property real s: root.size * (0.035 + 0.035 * root.pick(parent.i, 2))
      readonly property real t: parent.age
      readonly property real sway: Math.sin(t * 9 + parent.i * 2)
      width: s; height: s * 1.5
      x: root.width * (0.02 + 0.96 * root.pick(parent.i, 1)) + sway * root.size * 0.07; y: root.height * (-0.08 + 1.12 * t)
      opacity: Math.min(1, t * 8, (1 - t) * 6) * 0.95
      transform: [
        Rotation { origin.x: s / 2; origin.y: s * 0.75; angle: sway * 45 + root.pick(parent.i, 4) * 180 },
        Rotation { origin.x: s / 2; origin.y: s * 0.75; axis { x: 0.4; y: 1; z: 0 } angle: t * 540 }
      ]
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeWidth: 0; strokeColor: "transparent"; fillColor: ["#2fe36b", "#1fb653", "#8fdc4a", "#0f8f45"][parent.i % 4]
        startX: s / 2; startY: 0
        PathCubic { x: s / 2; y: s * 1.3; control1X: s * 1.25; control1Y: s * 0.35; control2X: s * 0.95; control2Y: s * 1.1 }
        PathCubic { x: s / 2; y: 0; control1X: s * 0.05; control1Y: s * 1.1; control2X: -s * 0.25; control2Y: s * 0.35 }
      }
      ShapePath { strokeWidth: Math.max(1, s * 0.05); strokeColor: "#0b5a2c"; fillColor: "transparent"; startX: s / 2; startY: s * 0.15; PathLine { x: s / 2; y: s * 1.5 } }
    }
  }
  Component {
    id: flake
    Rectangle {
      readonly property real s: root.size * (0.006 + 0.012 * root.pick(parent.i, 2))
      readonly property real t: parent.age
      width: s; height: s; radius: s / 2; color: "#ffffff"; antialiasing: true
      x: root.width * root.pick(parent.i, 1) + Math.sin(t * 5 + parent.i) * root.size * 0.05; y: root.height * t
      opacity: Math.min(1, t * 6, (1 - t) * 5) * (0.35 + 0.5 * root.pick(parent.i, 3))
    }
  }
  Component {
    id: ember
    Rectangle {
      readonly property real s: root.size * (0.007 + 0.012 * root.pick(parent.i, 2))
      readonly property real t: parent.age
      width: s; height: s; radius: s / 2; antialiasing: true; color: t < 0.5 ? "#ffb347" : "#ff7a1a"
      x: root.width * (0.08 + 0.84 * root.pick(parent.i, 1)) + Math.sin(t * 7 + parent.i) * root.size * 0.05; y: root.height * (1 - t)
      opacity: Math.min(1, t * 6, (1 - t) * 2.5) * (0.65 + 0.35 * Math.sin(root.time * 6 + parent.i * 3))
      Rectangle { anchors.centerIn: parent; width: parent.s * 2.8; height: width; radius: width / 2; antialiasing: true; color: "#ff6a1a"; opacity: 0.2 }
    }
  }
  Component {
    id: streak
    Rectangle {
      readonly property real t: parent.age
      readonly property real side: root.pick(parent.i, 1) - 0.5
      width: Math.max(1.5, root.size * 0.004); height: root.size * 0.045 * (1 - t * 0.6); radius: width / 2; color: "#ffd27a"; antialiasing: true
      x: root.width / 2 + side * root.size * (0.5 + 0.8 * t); y: root.height * (0.9 - 1.05 * t + 0.35 * t * t)
      opacity: Math.min(1, t * 7, (1 - t) * 1.8); rotation: side * 70
    }
  }
  Component {
    id: spark
    Rectangle {
      readonly property real t: parent.age
      readonly property real a: root.pick(parent.i, 1) * 2 * Math.PI
      readonly property real far: root.size * (0.18 + 0.4 * t)
      width: root.size * 0.03 * (1 - t); height: Math.max(1.2, root.size * 0.004); radius: height / 2; color: "#ffd0ee"; antialiasing: true
      x: root.width / 2 + Math.cos(a) * far; y: root.height / 2 + Math.sin(a) * far + root.size * 0.12 * t * t
      rotation: a * 180 / Math.PI; opacity: 1 - t
    }
  }

  // Fire: soft round puffs that rise, shrink and cool from yellow to red.
  Repeater {
    model: root.mode === "performance" ? (root.front ? 16 : 54) : 0
    Shape {
      id: puff
      required property int index
      readonly property real t: (root.time / (0.7 + 0.6 * root.pick(index, 5)) + root.pick(index, 6)) % 1
      readonly property real side: (root.pick(index, 7) + root.pick(index, 8)) - 1 // most in the middle
      readonly property real tall: 1 - 0.75 * Math.abs(side)
      readonly property real hot: Math.max(0, 1 - t * 1.7)
      width: 64; height: 64
      x: root.width / 2 + side * root.size * 0.42 * (1 - 0.45 * t) + Math.sin(root.time * 5 + index) * root.size * 0.022 * t - 32
      y: root.height * (root.front ? 0.95 : 0.92) - root.size * (root.front ? 0.3 : 0.62) * tall * t - 32
      scale: root.size / 64 * (root.front ? 0.17 : 0.27) * (1 - 0.72 * t)
      opacity: Math.min(1, t * 9) * (1 - t) * (root.front ? 0.5 : 0.8)
      transform: Scale { origin.x: 32; origin.y: 32; yScale: 1.6 }
      ShapePath {
        strokeWidth: 0; strokeColor: "transparent"
        fillGradient: RadialGradient {
          centerX: 32; centerY: 32; focalX: 32; focalY: 32; centerRadius: 32
          GradientStop { position: 0; color: Qt.rgba(1, 0.18 + 0.66 * puff.hot, 0.04 + 0.3 * puff.hot, 1) }
          GradientStop { position: 0.4; color: Qt.rgba(1, 0.12 + 0.36 * puff.hot, 0.03, 0.55) }
          GradientStop { position: 1; color: "#00ff2000" }
        }
        PathRectangle { width: 64; height: 64 }
      }
    }
  }

  // Lightning: a few forked bolts, drawn again at random moments.
  Item {
    id: bolts
    anchors.fill: parent
    visible: root.mode === "turbo"
    property real flash: 0
    property var paths: []
    function jagged(x1, y1, x2, y2, rough) {
      var points = [Qt.point(x1, y1)], steps = 9, length = Math.hypot(x2 - x1, y2 - y1)
      for (var i = 1; i < steps; i++) {
        var off = (Math.random() - 0.5) * rough * length
        points.push(Qt.point(x1 + (x2 - x1) * i / steps - (y2 - y1) / length * off, y1 + (y2 - y1) * i / steps + (x2 - x1) / length * off))
      }
      points.push(Qt.point(x2, y2))
      return points
    }
    function strike() {
      var out = [], w = root.width, h = root.height, r = root.size
      for (var i = 0; i < 2; i++) {
        var a = Math.random() * 2 * Math.PI, b = a + Math.PI * (0.55 + Math.random() * 0.9), near = root.front ? 0.16 : 0.1
        var bolt = jagged(w / 2 + Math.cos(a) * r * 0.52, h / 2 + Math.sin(a) * r * 0.52, w / 2 + Math.cos(b) * r * (root.front ? near : 0.5), h / 2 + Math.sin(b) * r * (root.front ? near : 0.5), 0.26)
        out.push(bolt)
        var from = bolt[3 + Math.floor(Math.random() * 3)], c = a + (Math.random() - 0.5) * 2.2
        out.push(jagged(from.x, from.y, from.x + Math.cos(c) * r * 0.2, from.y + Math.sin(c) * r * 0.2, 0.35))
      }
      paths = out
      flash = 1
    }
    Timer {
      running: root.running && root.visible && root.mode === "turbo"
      interval: 120; repeat: true
      onRunningChanged: if (running) bolts.strike()
      onTriggered: {
        bolts.flash = bolts.flash > 0.12 ? bolts.flash * 0.55 : 0
        if (Math.random() < (bolts.flash > 0.3 ? 0.3 : 0.22)) bolts.strike()
      }
    }
    Repeater {
      model: bolts.paths.length
      Shape {
        id: bolt
        required property int index
        readonly property var path: bolts.paths[index] || []
        readonly property real k: root.size / 460 * (index % 2 ? 0.55 : 1)
        anchors.fill: parent
        opacity: bolts.flash
        preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeWidth: 20 * bolt.k; strokeColor: "#2cff3fb4"; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: bolt.path } }
        ShapePath { strokeWidth: 9 * bolt.k; strokeColor: "#80ff5fc0"; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: bolt.path } }
        ShapePath { strokeWidth: 3.2 * bolt.k; strokeColor: "#fff2fb"; fillColor: "transparent"; joinStyle: ShapePath.MiterJoin; PathPolyline { path: bolt.path } }
      }
    }
  }
}
