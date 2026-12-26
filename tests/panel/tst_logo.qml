import QtQuick
import QtTest
import "../../integrations/omarchy-plugin"

Item {
  width: 300; height: 300
  Logo3D { id: logo; anchors.fill: parent; running: false; depth: 4; points: [[-6, 10], [-6, -10], [-3, -10], [-3, 4], [3, -10], [6, -10], [6, 10], [3, 10], [3, -4], [-3, 10]] }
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
