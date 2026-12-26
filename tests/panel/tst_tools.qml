import QtQuick
import QtTest
import "../../integrations/omarchy-plugin"

Item {
  width: 1600; height: 1000
  NitroView {
    id: view
    anchors.fill: parent
    apps: [{ id: "a", name: "Alpha", icon: "" }, { id: "b", name: "Beta", icon: "" }]
  }
  SignalSpy { id: tool; target: view; signalName: "toolRequested" }
  SignalSpy { id: mode; target: view; signalName: "modeRequested" }
  SignalSpy { id: fans; target: view; signalName: "fansRequested" }
  SignalSpy { id: app; target: view; signalName: "appRequested" }
  SignalSpy { id: update; target: view; signalName: "updateRequested" }
  TestCase {
    name: "Tools"; when: windowShown
    readonly property var saved: ({ modeKey: "cycle", night: false, nightNow: false, nightLevel: 60, powerSaver: false,
      profiles: [{ name: "Daily Use", mode: "balanced", cpu: "auto", gpu: "auto" }, { name: "Game", mode: "turbo", cpu: 70, gpu: "max" }], apps: ["a", "", "", ""] })
    function find(item, test) {
      if (item.visible && test(item)) return item
      for (var i = 0; i < item.children.length; i++) { var found = find(item.children[i], test); if (found) return found }
      return null
    }
    function named(name) { var found = find(view, function(i) { return i.objectName === name }); verify(found, name); return found }
    function text(label) { var found = find(view, function(i) { return i.text === label }); verify(found, label); return found }
    function last(spy) { return JSON.stringify(Array.prototype.slice.call(spy.signalArguments[spy.count - 1])) }
    function init() {
      view.status = { profile: "balanced", profileWritable: true, profiles: ["low-power", "quiet", "balanced", "balanced-performance", "performance"], ac: true, battery: { level: 80 },
        fans: { control: true, set: { cpu: "auto", gpu: "auto" } } }
      view.fanWanted = null; view.fanCustom = false; view.tab = 0; view.sheet = ""; view.updateState = ""; view.updateCount = 0; view.cleanupItems = []; view.cleaning = false
      view.toolDone(["settings"], saved)
      wait(60)
      ;[tool, mode, fans, app, update].forEach(function(spy) { spy.clear() })
    }
    function test_mode_key_choice() {
      view.tab = 1; view.scenarioTab = 0; wait(60)
      mouseClick(text("Turbo On/Off"))
      compare(last(tool), '[["set","modeKey","\\"turbo\\""]]')
      compare(view.settings.modeKey, "turbo")
    }
    function test_screen_settings() {
      view.tab = 2; wait(60)

      named("night").toggled(true)
      compare(last(tool), '[["night","60"]]')
      named("nightLevel").picked(25)
      compare(last(tool), '[["night","25"]]')
      named("night").toggled(false)
      compare(last(tool), '[["night","off"]]')
      named("powerSaver").toggled(true)
      compare(last(tool), '[["set","powerSaver","true"]]')
    }
    function hardware(values) { view.toolDone(["settings"], Object.assign({}, saved, values)); view.tab = 2; wait(60); tool.clear() }
    function test_battery_limit() {
      hardware({ limit: "on" })
      mouseClick(text("Full Battery Charging"))
      compare(last(tool), '[["limit","off"]]')
      view.toolDone(["limit", "off"], { ok: true })
      compare(last(tool), '[["settings"]]')
      hardware({ limit: "unsupported" })
      mouseClick(text("Full Battery Charging"))
      compare(tool.count, 0)
      hardware({ limit: "off", calibration: "drain" })
      mouseClick(text("Optimized Battery Charging"))
      compare(tool.count, 0)
    }
    function test_calibration_starts_only_from_its_window() {
      hardware({ limit: "on", calibration: "" })
      view.openSheet("calibration"); wait(60)
      compare(tool.count, 0)
      mouseClick(named("calibrate"))
      compare(last(tool), '[["calibrate","start"]]')
      hardware({ limit: "off", calibration: "drain" })
      mouseClick(named("calibrate"))
      compare(last(tool), '[["calibrate","stop"]]')
      hardware({ limit: "unsupported", calibration: "" })
      mouseClick(named("calibrate"))
      compare(tool.count, 0)
    }
    function test_keyboard_and_usb() {
      hardware({ sticky: false, usb: null, light: null })
      named("sticky").toggled(true)
      compare(last(tool), '[["sticky","on"]]')
      verify(!named("usb").known && !named("light").known)
      hardware({ usb: 30, light: 1 })
      verify(named("usb").on && named("light").on)
      mouseClick(text("10%"))
      compare(last(tool), '[["usb","10"]]')
      named("light").toggled(false)
      compare(last(tool), '[["light","off"]]')
    }
    function test_profile_in_use_and_switch() {
      compare(view.profileName, "Daily Use")
      view.openSheet("profiles"); wait(60)
      mouseClick(text("Game"))
      compare(last(mode), '["turbo"]')
      compare(last(fans), '["70","max"]')
      compare(view.sheet, "")
    }
    function test_profile_not_available_on_battery() {
      view.status = Object.assign({}, view.status, { ac: false, profile: "low-power" }); wait(60)
      view.applyProfile(saved.profiles[1])
      compare(mode.count + fans.count, 0)
      verify(view.notice.indexOf("on battery") > 0)
    }
    function test_save_and_delete_profile() {
      view.status = Object.assign({}, view.status, { profile: "quiet" })
      verify(view.saveProfile(" Night "))
      compare(view.settings.profiles[2].name, "Night")
      compare(view.settings.profiles[2].mode, "quiet")
      compare(view.profileName, "Night")
      verify(!view.saveProfile("  "))
      view.removeProfile(2)
      compare(view.settings.profiles.length, 2)
    }
    function test_cleanup_asks_first() {
      view.openSheet("cleanup"); view.toolDone(["cleanup"], { items: [{ id: "x", name: "X", size: 5e6, busy: false }, { id: "y", name: "Y", size: 7e6, busy: true }, { id: "z", name: "Z", size: 9e6, busy: false }] })
      wait(60); tool.clear()
      mouseClick(text("Z"))
      compare(tool.count, 0)
      mouseClick(named("confirmCleanup"))
      compare(last(tool), '[["cleanup","x"]]')
      mouseClick(named("confirmCleanup"))
      compare(tool.count, 1)
      view.toolDone(["cleanup", "x"], { freed: 5e6, skipped: [], items: [] })
      compare(view.notice, "5 MB freed.")
    }
    function test_live_update() {
      mouseClick(named("liveUpdate"))
      compare(last(tool), '[["updates"]]')
      view.toolDone(["updates"], { ok: true, count: 3, names: [] })
      compare(update.count, 0)
      mouseClick(named("liveUpdate"))
      compare(update.count, 1)
      view.toolDone(["updates"], null)
      compare(view.updateState, "failed")
    }
    function test_app_shortcuts() {
      view.openApp(0)
      compare(last(app), '["a"]')
      view.openApp(1); wait(60)
      compare(view.sheet, "apps")
      mouseClick(text("Beta"))
      compare(last(tool), '[["set","apps","[\\"a\\",\\"b\\",\\"\\",\\"\\"]"]]')
      compare(view.sheet, "")
    }
    function test_checkup() {
      view.tab = 3; wait(60)
      mouseClick(named("checkupAll"))
      compare(last(tool), '[["checkup"]]')
      view.toolDone(["checkup"], { battery: { health: 70, temp: 30 }, storage: { usage: 40, temp: 30 }, ram: { usage: 50 }, system: [] }); wait(30)
      text("Needs attention"); text("Good")
    }
    function test_escape_closes_the_window_inside_first() {
      view.openSheet("system"); wait(30)
      keyClick(Qt.Key_Escape)
      compare(view.sheet, "")
    }
  }
}
