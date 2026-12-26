import QtQuick
import QtQuick.Shapes

// A flat outline pushed into 3D: a front, a back and one wall per edge, drawn
// with plain Qt Quick. Swap the logo by editing logo.json, or put a private
// one in logo.local.json.
Item {
  id: root
  property var points: []
  property real depth: 4
  // Shared timer; without one the item runs its own.
  property Timer ticker: null
  property bool running: true
  property real angle: -28
  property real tilt: 10
  property color topColor: "#ff3a1c"
  property color bottomColor: "#f79426"
  // While following, the logo turns to face the pointer: aim is -1..1 from the
  // logo's centre. Otherwise it spins.
  property bool following: false
  property real aimX: 0
  property real aimY: 0
  // How it moves by itself: degrees per step, a gentle swing instead of a
  // full turn, and a tremble in pixels.
  property real spin: 0.576
  property bool sway: false
  property real tremble: 0
  property real clock: 0
  Behavior on spin { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
  Behavior on topColor { ColorAnimation { duration: 400 } }
  Behavior on bottomColor { ColorAnimation { duration: 400 } }

  readonly property real extent: {
    var most = 1
    for (var i = 0; i < points.length; i++) most = Math.max(most, Math.hypot(points[i][0], points[i][1]))
    return most
  }
  readonly property real zoom: Math.min(width, height) / (extent * 2.35)
  readonly property bool clockwise: {
    var sum = 0
    for (var i = 0; i < points.length; i++) {
      var a = points[i], b = points[(i + 1) % points.length]
      sum += a[0] * b[1] - b[0] * a[1]
    }
    return sum < 0
  }

  function project(x, y, z) {
    var a = angle * Math.PI / 180, t = tilt * Math.PI / 180
    var rx = x * Math.cos(a) + z * Math.sin(a), rz = -x * Math.sin(a) + z * Math.cos(a)
    var ry = y * Math.cos(t) - rz * Math.sin(t)
    rz = y * Math.sin(t) + rz * Math.cos(t)
    var scale = zoom * extent * 5 / (extent * 5 - rz)
    return { x: width / 2 + rx * scale, y: height / 2 - ry * scale, z: rz }
  }
  function area(p) {
    var sum = 0
    for (var i = 0; i < p.length; i++) {
      var b = p[(i + 1) % p.length]
      sum += p[i].x * b.y - b.x * p[i].y
    }
    return sum
  }
  // Closed list of points for PathPolyline.
  function polyline(p) {
    if (!p.length) return []
    var out = []
    for (var i = 0; i <= p.length; i++) out.push(Qt.point(p[i % p.length].x, p[i % p.length].y))
    return out
  }
  // The face is smaller than the outline, so its border slopes like cut metal.
  readonly property real bevel: Math.min(depth * 0.3, extent * 0.075)
  readonly property var face: {
    var out = [], n = points.length, side = clockwise ? 1 : -1
    for (var i = 0; i < n; i++) {
      var a = points[(i + n - 1) % n], b = points[i], c = points[(i + 1) % n]
      var u = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1, v = Math.hypot(c[0] - b[0], c[1] - b[1]) || 1
      var n1 = [side * (b[1] - a[1]) / u, -side * (b[0] - a[0]) / u], n2 = [side * (c[1] - b[1]) / v, -side * (c[0] - b[0]) / v]
      var k = bevel / Math.max(0.35, 1 + n1[0] * n2[0] + n1[1] * n2[1])
      out.push([b[0] + (n1[0] + n2[0]) * k, b[1] + (n1[1] + n2[1]) * k])
    }
    return out
  }
  function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
  readonly property bool frontVisible: area([project(0, 0, depth / 2), project(1, 0, depth / 2), project(0, 1, depth / 2)]) < 0
  readonly property var cap: {
    var z = (frontVisible ? 1 : -1) * depth / 2, out = []
    for (var i = 0; i < face.length; i++) out.push(project(face[i][0], face[i][1], z))
    return out
  }

  Item {
    width: parent.width; height: parent.height
    x: root.tremble ? Math.sin(root.clock * 61) * root.tremble : 0
    y: root.tremble ? Math.sin(root.clock * 47 + 1) * root.tremble : 0
    layer.enabled: true
    layer.samples: 4
    layer.smooth: true
    layer.textureSize: Qt.size(width * 2, height * 2)

    Repeater {
      model: root.points.length
      Shape {
        id: wall
        required property int index
        anchors.fill: parent
        readonly property var a: root.points[index]
        readonly property var b: root.points[(index + 1) % root.points.length]
        readonly property var quad: [
          root.project(a[0], a[1], wide), root.project(b[0], b[1], wide),
          root.project(b[0], b[1], -wide), root.project(a[0], a[1], -wide)]
        readonly property real wide: root.depth / 2 - root.bevel
        readonly property real facing: {
          var length = Math.hypot(b[0] - a[0], b[1] - a[1]), side = root.clockwise ? -1 : 1
          var nx = side * (b[1] - a[1]) / length, t = root.angle * Math.PI / 180
          return nx * Math.cos(t) // -1 lit from the left, 1 from the right
        }
        visible: root.clockwise ? root.area(quad) < 0 : root.area(quad) > 0
        z: (quad[0].z + quad[1].z + quad[2].z + quad[3].z) / 4
        ShapePath {
          strokeWidth: 0.6; strokeColor: "#0a0301"
          fillColor: wall.facing > 0 ? Qt.tint("#1d100b", Qt.rgba(root.topColor.r * 0.75, root.topColor.g * 0.75, root.topColor.b * 0.75, 0.45 * wall.facing))
                                     : Qt.tint("#1d100b", Qt.rgba(root.bottomColor.r, root.bottomColor.g, root.bottomColor.b, 0.22 * -wall.facing))
          PathPolyline { path: root.polyline(wall.quad) }
        }
      }
    }
    Repeater {
      model: root.points.length
      Shape {
        id: slope
        required property int index
        readonly property int next: (index + 1) % root.points.length
        readonly property real front: root.frontVisible ? 1 : -1
        readonly property real shade: {
          var a = root.points[index], b = root.points[next], length = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1, side = root.clockwise ? -1 : 1
          var nx = side * (b[1] - a[1]) / length, ny = -side * (b[0] - a[0]) / length, t = root.angle * Math.PI / 180
          return Math.max(0, Math.min(1, 0.42 - 0.38 * nx * Math.cos(t) + 0.42 * ny))
        }
        anchors.fill: parent
        z: 999
        ShapePath {
          strokeWidth: 0.6; strokeColor: "#50000000"
          fillColor: root.mix(root.mix(Qt.color("#120806"), root.bottomColor, 0.35), root.mix(root.topColor, Qt.color("#ffffff"), 0.35), slope.shade)
          PathPolyline {
            path: {
              var a = root.points[slope.index], b = root.points[slope.next], c = root.face[slope.next], d = root.face[slope.index], z = slope.front * root.depth / 2, low = z - slope.front * root.bevel
              return root.polyline([root.project(a[0], a[1], low), root.project(b[0], b[1], low), root.project(c[0], c[1], z), root.project(d[0], d[1], z)])
            }
          }
        }
      }
    }
    Shape {
      anchors.fill: parent
      z: 1000
      visible: root.points.length > 2
      ShapePath {
        strokeWidth: 0.8; strokeColor: Qt.alpha(Qt.lighter(root.topColor, 1.4), 0.6)
        fillGradient: LinearGradient {
          // The light slides over the face as it turns.
          readonly property real slide: Math.sin(root.angle * Math.PI / 180) * root.width * 0.35
          x1: root.width * 0.2 + slide; y1: root.height * 0.08; x2: root.width * 0.7 + slide; y2: root.height * 0.92
          GradientStop { position: 0; color: root.topColor }
          GradientStop { position: 0.36; color: root.mix(Qt.color("#160907"), root.bottomColor, 0.75) }
          GradientStop { position: 0.47; color: root.mix(root.topColor, Qt.color("#ffffff"), 0.3) }
          GradientStop { position: 0.6; color: root.bottomColor }
          GradientStop { position: 1; color: root.mix(Qt.color("#160907"), root.bottomColor, 0.4) }
        }
        PathPolyline { path: root.polyline(root.cap) }
      }
    }
  }
  // A timer, not a FrameAnimation: that one would redraw at the monitor's full
  // 180 Hz, and 60 steps a second already look smooth.
  readonly property bool moving: root.running && root.visible && root.points.length > 2
  Timer { interval: 16; repeat: true; running: root.moving && !root.ticker; onTriggered: root.step() }
  Connections { target: root.ticker; enabled: root.moving; function onTriggered() { root.step() } }
  function step() {
      root.clock += 0.016
      var toTilt = (root.following ? root.aimY * 32 : 10) - root.tilt
      if (Math.abs(toTilt) > 0.05) root.tilt += toTilt * 0.12
      if (!root.following && !root.sway) { root.angle = (root.angle + root.spin) % 360; return }
      // Shortest way round. Once it faces the pointer nothing changes, so
      // nothing is redrawn either.
      var goal = root.following ? root.aimX * 60 : Math.sin(root.clock * 0.5) * 24
      var toAngle = ((goal - root.angle) % 360 + 540) % 360 - 180
      if (Math.abs(toAngle) > 0.05) root.angle += toAngle * (root.following ? 0.12 : 0.03)
  }
}
