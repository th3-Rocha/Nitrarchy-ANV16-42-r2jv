import QtQuick
import QtTest
import "../../integrations/omarchy-plugin"

Item {
  width: 1440; height: 810
  NitroView { id: view; anchors.fill: parent; tab: 1; scenarioTab: 1 }
  SignalSpy { id: asked; target: view; signalName: "fansRequested" }
  TestCase {
    name: "Fans"; when: windowShown
    function find(item, test) {
      if (item.visible && test(item)) return item
      for (var i = 0; i < item.children.length; i++) {
        var found = find(item.children[i], test)
        if (found) return found
      }
      return null
    }
    function button(label) { return find(view, function(item) { return item.label === label && item.glyph }) }
    function slider(fan) { return find(view, function(item) { return item.objectName === fan + "Fan" }) }
    function show(set, control) {
      view.fanWanted = null
      view.status = { fans: { cpu: 2000, gpu: 2100, control: control !== false, set: set } }
      wait(50)
      asked.clear()
    }
    function last() { return asked.count ? asked.signalArguments[asked.count - 1][0] + " " + asked.signalArguments[asked.count - 1][1] : "" }
    function init() { view.fanCustom = false; show({ cpu: "auto", gpu: "auto" }) }

    function test_max_and_auto() {
      compare(view.fanName, "Auto")
      verify(!slider("cpu"))
      mouseClick(button("Max"))
      compare(last(), "max max")
      compare(view.fanName, "Max")
      show({ cpu: "max", gpu: "max" })
      mouseClick(button("Auto"))
      compare(last(), "auto auto")
    }
    function test_custom() {
      mouseClick(button("Custom"))
      compare(asked.count, 0)
      compare(view.fanName, "Custom")
      wait(50)
      var cpu = slider("cpu")
      mouseClick(cpu, cpu.width - 1, 10)
      compare(last(), "100 auto")
      show({ cpu: 100, gpu: "auto" })
      var gpu = slider("gpu")
      mouseClick(gpu, 1, 10)
      compare(last(), "100 10")
      show({ cpu: 100, gpu: 10 })
      mouseClick(slider("cpu"), 10, 44)
      compare(last(), "auto 10")
    }
    function test_custom_from_max_starts_quiet() {
      show({ cpu: "max", gpu: "max" })
      mouseClick(button("Custom"))
      compare(last(), "auto auto")
      compare(view.fanName, "Custom")
    }
    function test_without_control_only_explains() {
      show({}, false)
      for (var name of ["Max", "Custom"]) mouseClick(button(name))
      compare(asked.count, 0)
      compare(view.fanName, "Auto")
      verify(view.notice.indexOf("Fan control") === 0)
    }
  }
}
