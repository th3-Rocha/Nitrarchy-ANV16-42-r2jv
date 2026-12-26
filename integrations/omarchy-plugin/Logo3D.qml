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
  property real pace: 1 // 0 while it is held by the pointer, then back to full speed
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
      // The full length even on sharp corners: cut short, the bevels there would
      // not be flat, and would pop into view instead of turning into it.
      var k = bevel / Math.max(0.12, 1 + n1[0] * n2[0] + n1[1] * n2[1])
      out.push([b[0] + (n1[0] + n2[0]) * k, b[1] + (n1[1] + n2[1]) * k])
    }
    return out
  }
  function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
  // Where the viewer is, seen from the logo. A piece shows when the viewer is
  // on its outer side, so each one comes and goes edge-on, without a jump.
  readonly property var eye: {
    var a = angle * Math.PI / 180, t = tilt * Math.PI / 180, far = extent * 5
    return [-far * Math.cos(t) * Math.sin(a), far * Math.sin(t), far * Math.cos(t) * Math.cos(a)]
  }
  readonly property real rim: depth / 2 - bevel // where the walls end and the bevels start
  // Outward direction of every edge of the outline.
  readonly property var normals: points.map(function(a, i) {
    var b = points[(i + 1) % points.length], length = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1, side = clockwise ? -1 : 1
    return [side * (b[1] - a[1]) / length, -side * (b[0] - a[0]) / length]
  })
  // How far the viewer is outside each edge.
  readonly property var outside: normals.map(function(n, i) { return i >= points.length ? 0 : (eye[0] - points[i][0]) * n[0] + (eye[1] - points[i][1]) * n[1] })
  // One metal under one fixed light, from the upper left. side: 1 and -1 are
  // the front and back bevels, 0 is the wall between them.
  function light(edge, side) {
    var n = normals[edge] || [0, 0], t = angle * Math.PI / 180
    return Math.max(0, Math.min(1, 0.42 - 0.38 * (n[0] * Math.cos(t) + side * Math.sin(t) * 0.6) + 0.42 * n[1]))
  }
  function metal(shade) { return mix(mix(Qt.color("#120806"), bottomColor, 0.35), mix(topColor, Qt.color("#ffffff"), 0.35), shade) }
  // Outlines fade in as a piece turns into view: a line has a width even when
  // the piece itself is still edge-on.
  function outline(color, alpha, distance) { return Qt.alpha(color, alpha * Math.max(0, Math.min(1, distance / extent))) }
  // Edges from the farthest to the nearest: one is behind another when it lies
  // beyond the other's line, as the viewer sees it.
  readonly property var rank: {
    var n = points.length, behind = [], out = [], placed = 0
    function beyond(i, j) { // is edge i completely beyond edge j?
      var side = outside[j] > 0 ? 1 : -1, apart = false
      for (var k = 0; k < 2; k++) {
        var p = points[(i + k) % n], d = side * ((p[0] - points[j][0]) * normals[j][0] + (p[1] - points[j][1]) * normals[j][1])
        if (d > 0.001) return false
        if (d < -0.001) apart = true
      }
      return apart
    }
    function near(i, j) { // is edge i completely on the viewer's side of edge j?
      var side = outside[j] > 0 ? 1 : -1, apart = false
      for (var k = 0; k < 2; k++) {
        var p = points[(i + k) % n], d = side * ((p[0] - points[j][0]) * normals[j][0] + (p[1] - points[j][1]) * normals[j][1])
        if (d < -0.001) return false
        if (d > 0.001) apart = true
      }
      return apart
    }
    for (var i = 0; i < n; i++) {
      out.push(0)
      behind.push([])
      for (var j = 0; j < n; j++) if (i !== j && !(beyond(i, j) || near(j, i)) && (beyond(j, i) || near(i, j))) behind[i].push(j)
    }
    // behind[i] holds what has to be drawn before i.
    var done = []
    while (placed < n) {
      var pick = -1
      for (var c = 0; c < n && pick < 0; c++) if (!done[c] && behind[c].every(function(k) { return done[k] })) pick = c
      if (pick < 0) for (c = 0; c < n && pick < 0; c++) if (!done[c]) pick = c
      done[pick] = true
      out[pick] = placed++
    }
    return out
  }
  readonly property var cap: {
    var z = (eye[2] > 0 ? 1 : -1) * depth / 2, out = []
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
          root.project(a[0], a[1], root.rim), root.project(b[0], b[1], root.rim),
          root.project(b[0], b[1], -root.rim), root.project(a[0], a[1], -root.rim)]
        visible: (root.outside[index] ?? 0) > 0
        z: root.rank[index] ?? 0
        ShapePath {
          strokeWidth: 0.6; strokeColor: root.outline("#0a0301", 1, root.outside[wall.index] ?? 0)
          fillColor: root.metal(root.light(wall.index, 0) * 0.62)
          PathPolyline { path: root.polyline(wall.quad) }
        }
      }
    }
    // The bevels of the front, then those of the back.
    Repeater {
      model: root.points.length * 2
      Shape {
        id: slope
        required property int index
        readonly property int edge: index % root.points.length
        readonly property int next: (edge + 1) % root.points.length
        readonly property int front: index < root.points.length ? 1 : -1
        readonly property real over: root.eye[2] * front - root.rim // is the viewer past the rim on this side?
        visible: (root.outside[edge] ?? 0) + over > 0
        anchors.fill: parent
        // Seen from past the rim they cover the walls; otherwise the walls cover them.
        z: (over > 0 ? 1000 : -1000) + (root.rank[edge] ?? 0)
        ShapePath {
          strokeWidth: 0.6; strokeColor: root.outline("#000000", 0.31, (root.outside[slope.edge] ?? 0) + slope.over)
          fillColor: root.metal(root.light(slope.edge, slope.front))
          PathPolyline {
            path: {
              var a = root.points[slope.edge], b = root.points[slope.next], c = root.face[slope.next], d = root.face[slope.edge], z = slope.front * root.depth / 2, low = slope.front * root.rim
              return root.polyline([root.project(a[0], a[1], low), root.project(b[0], b[1], low), root.project(c[0], c[1], z), root.project(d[0], d[1], z)])
            }
          }
        }
      }
    }
    Shape {
      anchors.fill: parent
      z: 2000
      visible: root.points.length > 2 && Math.abs(root.eye[2]) > root.depth / 2
      ShapePath {
        strokeWidth: 0.8; strokeColor: root.outline(Qt.lighter(root.topColor, 1.4), 0.6, Math.abs(root.eye[2]) - root.depth / 2)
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
      root.pace = root.following ? 0 : root.pace + (1 - root.pace) * 0.03
      if (!root.following && !root.sway) { root.angle = (root.angle + root.spin * root.pace) % 360; return }
      // Shortest way round. Once it faces the pointer nothing changes, so
      // nothing is redrawn either.
      var goal = root.following ? root.aimX * 60 : Math.sin(root.clock * 0.5) * 24
      var toAngle = ((goal - root.angle) % 360 + 540) % 360 - 180
      if (Math.abs(toAngle) > 0.05) root.angle += Math.max(-5, Math.min(5, toAngle * (root.following ? 0.12 : 0.03)))
  }
}
