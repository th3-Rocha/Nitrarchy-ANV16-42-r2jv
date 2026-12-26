import QtQuick
import QtTest
import "../../integrations/omarchy-plugin"

// QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/panel
Item {
  width: 1440; height: 810
  NitroView {
    id: view
    anchors.fill: parent
    tab: 1
    status: ({ profile: "performance", profiles: ["low-power", "balanced", "performance"], ac: true })
  }
  SignalSpy { id: asked; target: view; signalName: "modeRequested" }
  TestCase {
    name: "ModeButtons"; when: windowShown
    function button(item, label) {
      if (item.label === label && item.glyph) return item
      for (var i = 0; i < item.children.length; i++) {
        var found = button(item.children[i], label)
        if (found) return found
      }
      return null
    }
    readonly property var basic: ({ profile: "performance", profiles: ["low-power", "balanced", "performance"], ac: true })
    readonly property var acer: ({ profile: "performance", profiles: ["low-power", "quiet", "balanced", "balanced-performance", "performance"], ac: true })
    function show(status) { view.status = status; wait(50) } // the row lays out its new buttons
    function init() { show(basic) }
    function test_buttons_survive_a_new_reading() {
      var before = button(view, "Balanced")
      show(Object.assign({}, basic, { cpu: { temp: 50 } }))
      verify(button(view, "Balanced") === before)
    }
    function test_acer_driver_performance_is_turbo() {
      compare(view.modeName, "Performance")
      show(acer)
      compare(view.modeName, "Turbo")
      compare(view.modeColors[0], "#ff5fc0")
      compare(button(view, "Quiet"), null)
      asked.clear()
      mouseClick(button(view, "Eco"))
      compare(asked.signalArguments[0][0], "low-power")
      show(Object.assign({}, acer, { profile: "low-power" }))
      compare(view.modeName, "Eco")
      compare(view.modeColors[0], "#2fe36b")
      asked.clear()
      mouseClick(button(view, "Turbo"))
      compare(asked.signalArguments[0][0], "turbo")
      compare(button(view, "Performance"), null)
      show(Object.assign({}, acer, { profile: "balanced", profileWritable: true }))
      compare(button(view, "Eco"), null)
      for (var pair of [["Quiet", "quiet"], ["Performance", "performance"], ["Turbo", "turbo"]]) {
        asked.clear()
        mouseClick(button(view, pair[0]))
        compare(asked.signalArguments[0][0], pair[1])
      }
      show(Object.assign({}, acer, { profile: "quiet", profileWritable: true, battery: { level: 40 } }))
      compare(view.modeName, "Quiet")
      compare(view.modeColors[0], "#ffffff")
      asked.clear()
      mouseClick(button(view, "Turbo"))
      compare(asked.count, 0)
      show(Object.assign({}, acer, { profile: "balanced-performance" }))
      compare(view.modeName, "Performance")
    }
    function test_turbo_leaves_on_battery_and_returns() {
      show(acer)
      verify(button(view, "Turbo") !== null)
      show(Object.assign({}, acer, { ac: false, profile: "balanced" }))
      compare(button(view, "Turbo"), null)
      verify(button(view, "Eco") !== null)
      show(acer)
      verify(button(view, "Turbo") !== null)
    }
    function test_available_modes_are_requested() {
      var modes = [["Quiet", "low-power"], ["Balanced", "balanced"], ["Performance", "performance"]]
      for (var i = 0; i < modes.length; i++) {
        asked.clear()
        mouseClick(button(view, modes[i][0]))
        compare(asked.count, 1)
        compare(asked.signalArguments[0][0], modes[i][1])
      }
    }
    function test_unavailable_mode_only_explains() {
      asked.clear()
      mouseClick(button(view, "Turbo"))
      compare(asked.count, 0)
      verify(view.notice.indexOf("Turbo") === 0)
    }
  }
}
