import QtQuick
import QtTest
import "../../integrations/omarchy-plugin"

Item {
  width: 300; height: 300
  Logo3D { id: logo; anchors.fill: parent; running: false; depth: 3.5; points: [[-6.279, 13.079], [-6.1, -4.018], [-2.734, -7.185], [-2.722, 3.42], [2.9, -1.73], [2.745, -13.09], [6.1, -10.208], [6.346, 9.556], [3.071, 3.839]] }
  TestCase {
    name: "Logo"; when: windowShown
    function init() { logo.following = false; logo.sway = false; logo.angle = 0; logo.pace = 1; logo.spin = 1.9 }
    function pieces() { // how many bevels show on the front and on the back
      var shown = [0, 0]
      for (var i = 0; i < logo.points.length; i++) for (var side = 0; side < 2; side++) if (logo.outside[i] + logo.eye[2] * (side ? -1 : 1) - logo.rim > 0) shown[side]++
      return shown
    }
    function test_edge_on_shows_both_rims() {
      for (var angle of [88, 90, 92, 268, 270, 272]) {
        logo.angle = angle
        var shown = pieces()
        verify(shown[0] > 0 && shown[1] > 0, angle + ": " + shown)
      }
      logo.angle = 0
      compare(pieces()[1], 0)
    }
    // A bevel must be edge-on at the moment it comes into view. When it is not
    // flat, as on a sharp corner cut short, it pops up already some pixels wide.
    function test_bevels_turn_into_view() {
      var n = logo.points.length, wrong = 0
      for (var angle = 0; angle < 360; angle += 0.5) {
        logo.angle = angle
        for (var i = 0; i < n; i++) for (var side = -1; side <= 1; side += 2) {
          var j = (i + 1) % n, z = side * logo.depth / 2, low = side * logo.rim, sum = 0
          var p = [logo.project(logo.points[i][0], logo.points[i][1], low), logo.project(logo.points[j][0], logo.points[j][1], low),
                   logo.project(logo.face[j][0], logo.face[j][1], z), logo.project(logo.face[i][0], logo.face[i][1], z)]
          for (var k = 0; k < 4; k++) sum += p[k].x * p[(k + 1) % 4].y - p[(k + 1) % 4].x * p[k].y
          var shown = logo.outside[i] + logo.eye[2] * side - logo.rim > 0
          var faces = sum * side * (logo.clockwise ? 1 : -1) > 0
          if (shown !== faces && Math.abs(sum) > 20) wrong++
        }
      }
      compare(wrong, 0)
    }
    function test_never_jumps() {
      logo.angle = 178
      for (var i = 0; i < 700; i++) {
        var before = logo.angle
        logo.following = i > 100 && i < 300
        logo.sway = i > 500
        logo.step()
        verify(Math.abs(((logo.angle - before) % 360 + 540) % 360 - 180) <= 5.01)
      }
    }
  }
}
