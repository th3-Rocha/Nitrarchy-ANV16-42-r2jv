import QtQuick
import QtQuick.Shapes

// A flat outline pushed into 3D: a front, a back and one wall per edge, drawn
// with plain Qt Quick. Swap the logo by editing logo.json, or put a private
// one in logo.local.json.
Item {
  id: root
  property var points: []
  property real depth: 4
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
    var out = []
    for (var i = 0; i <= p.length; i++) out.push(Qt.point(p[i % p.length].x, p[i % p.length].y))
    return out
  }
  readonly property bool frontVisible: area([project(0, 0, depth / 2), project(1, 0, depth / 2), project(0, 1, depth / 2)]) < 0
  readonly property var cap: {
    var z = (frontVisible ? 1 : -1) * depth / 2, out = []
    for (var i = 0; i < points.length; i++) out.push(project(points[i][0], points[i][1], z))
    return out
  }

  Item {
    anchors.fill: parent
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
          root.project(a[0], a[1], root.depth / 2), root.project(b[0], b[1], root.depth / 2),
          root.project(b[0], b[1], -root.depth / 2), root.project(a[0], a[1], -root.depth / 2)]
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
    Shape {
      anchors.fill: parent
      z: 1000
      visible: root.points.length > 2
      ShapePath {
        strokeWidth: 1.4; strokeColor: Qt.lighter(root.bottomColor, 1.25)
        fillGradient: LinearGradient {
          x1: 0; y1: root.height * 0.1; x2: 0; y2: root.height * 0.9
          GradientStop { position: 0; color: root.topColor }
          GradientStop { position: 1; color: root.bottomColor }
        }
        PathPolyline { path: root.polyline(root.cap) }
      }
    }
  }
  // A timer, not a FrameAnimation: that one would redraw at the monitor's full
  // 180 Hz, and 60 steps a second already look smooth.
  Timer {
    interval: 16; repeat: true
    running: root.running && root.visible && root.points.length > 2
    onTriggered: {
      var toTilt = (root.following ? root.aimY * 32 : 10) - root.tilt
      if (Math.abs(toTilt) > 0.05) root.tilt += toTilt * 0.12
      if (!root.following) { root.angle = (root.angle + 0.576) % 360; return }
      // Shortest way round. Once it faces the pointer nothing changes, so
      // nothing is redrawn either.
      var toAngle = ((root.aimX * 60 - root.angle) % 360 + 540) % 360 - 180
      if (Math.abs(toAngle) > 0.05) root.angle += toAngle * 0.12
    }
  }
}
