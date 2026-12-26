import QtQuick
import QtQuick.Shapes

// The whole panel. It rearranges itself to the shape of the window. It only shows
// what it gets in `status` and asks for changes through signals.
Item {
  id: root
  property var status: ({})
  property var logo: ({ depth: 4, points: [] })
  property bool live: true
  property int tab: 0
  property int scenarioTab: 0
  property bool sidebar: true
  property bool homeGpu: true
  property string notice: ""
  // A private font wins over the one that ships with the panel; without
  // either, Txt falls back to the desktop's.
  readonly property string nitroFont: localFont.status === FontLoader.Ready ? localFont.name : publicFont.status === FontLoader.Ready ? publicFont.name : ""
  FontLoader { id: localFont; source: Qt.resolvedUrl("font.local.otf") }
  FontLoader { source: Qt.resolvedUrl("font-bold.local.otf") }
  FontLoader { id: publicFont; source: Qt.resolvedUrl("font.ttf") }
  // One clock for everything that moves. Separate timers drift apart, and
  // each one that fires makes the whole window draw again.
  Timer { id: pulse; interval: 16; repeat: true; running: root.live && root.visible && root.tab < 2 }
  signal closeRequested()
  signal modeRequested(string profile)
  signal fansRequested(string cpu, string gpu)
  signal toolRequested(var args) // nitro-tools.py; the answer comes to toolDone
  signal appRequested(string id)
  signal updateRequested()

  // What nitro-tools.py last answered
  property var settings: ({ modeKey: "cycle", night: false, nightLevel: 60, powerSaver: false, profiles: [], apps: ["", "", "", ""] })
  property var checkup: ({})
  property var cleanupItems: []
  property bool cleaning: false
  property string updateState: "" // "", "checking", "failed" or "done"
  property int updateCount: 0
  property var apps: [] // installed apps: { id, name, icon }
  function askTools() { ["settings", "checkup", "cleanup"].forEach(function(name) { toolRequested([name]) }) }
  function toolDone(args, answer) {
    var failed = !answer || answer.ok === false
    switch (args[0]) {
    case "settings": if (!failed) settings = Object.assign({}, answer, { night: answer.nightNow === true }); break
    case "checkup": if (!failed) checkup = answer; break
    case "cleanup":
      cleaning = false
      if (args.length > 1) say(failed ? "Could not clean up." : bytes(answer.freed) + " freed." + (answer.skipped.length ? " Still open: " + answer.skipped.join(", ") + "." : ""))
      if (!failed) cleanupItems = answer.items
      if (args.length > 1) toolRequested(["checkup"])
      break
    case "updates":
      updateState = failed ? "failed" : "done"
      updateCount = failed ? 0 : answer.count
      break
    default:
      if (failed) say("Could not apply that setting.")
      if (failed || ["limit", "calibrate", "sticky", "usb", "light"].indexOf(args[0]) >= 0) toolRequested(["settings"])
    }
  }
  function setSetting(key, value) {
    var change = {}
    change[key] = value
    settings = Object.assign({}, settings, change)
    toolRequested(["set", key, JSON.stringify(value)])
  }
  function setNight(on, level) {
    settings = Object.assign({}, settings, { night: on, nightLevel: level })
    toolRequested(["night", on ? String(level) : "off"])
  }
  // Settings kept by the hardware: shown at once, then read back.
  function ask(name, value, word) {
    var change = {}
    change[name] = value
    settings = Object.assign({}, settings, change)
    toolRequested([name, word])
  }
  readonly property bool limitKnown: ["on", "off", "once"].indexOf(settings.limit) >= 0
  function setLimit(word) {
    if (!limitKnown) say("The 80% limit needs a setup step first. See the Nitrarchy guide.")
    else if (settings.calibration) say("Battery Calibration is running. Stop it first.")
    else ask("limit", word, word)
  }
  readonly property string needsDriver: "Change this one in NitroSense on Windows. Secure Boot does not let the extra driver it needs load here."
  function extraNote(value, note) { return typeof value === "number" ? note : note + " Change it in NitroSense on Windows: the laptop remembers it." }
  function bytes(size) { return size >= 1e9 ? (size / 1e9).toFixed(1) + " GB" : Math.round(size / 1e6) + " MB" }

  // Windows inside the panel, see Sheet.qml
  property string sheet: ""
  property int appSlot: 0
  function openSheet(name) { if (name === "cleanup" || name === "system") toolRequested([name === "system" ? "checkup" : name]); sheet = name }
  function closeSheet() { sheet = ""; forceActiveFocus() }
  function clean(ids) { cleaning = true; toolRequested(["cleanup"].concat(ids)) }
  function openApp(slot) {
    var id = settings.apps[slot]
    if (id) appRequested(id)
    else { appSlot = slot; openSheet("apps") }
  }
  function setApp(id) {
    var next = settings.apps.slice()
    next[appSlot] = id
    setSetting("apps", next)
    closeSheet()
  }
  function appOf(id) { for (var i = 0; i < apps.length; i++) if (apps[i].id === id) return apps[i]; return null }

  // Scenario profiles: a mode and the fans, under a name. The profile in use
  // is the one that matches what the laptop is doing.
  readonly property string modeKey: mode === "low-power" ? "eco" : mode
  function sameAsNow(p) { return p.mode === modeKey && p.cpu === (fanSet.cpu ?? "auto") && p.gpu === (fanSet.gpu ?? "auto") }
  readonly property string profileName: { var found = settings.profiles.filter(sameAsNow); return found.length ? found[0].name : "" }
  function describe(p) {
    var fan = function(v) { return v === "auto" ? "Auto" : v === "max" ? "Max" : v + "%" }
    return p.mode.charAt(0).toUpperCase() + p.mode.slice(1) + "  |  Fan " + (p.cpu === p.gpu ? fan(p.cpu) : "GPU " + fan(p.gpu) + ", CPU " + fan(p.cpu))
  }
  function saveProfile(name) {
    name = name.trim()
    if (!name) return false
    var next = settings.profiles.filter(function(p) { return p.name !== name })
    if (next.length >= 12) { say("There is room for 12 profiles. Delete one first."); return false }
    setSetting("profiles", next.concat([{ name: name, mode: modeKey, cpu: fanSet.cpu ?? "auto", gpu: fanSet.gpu ?? "auto" }]))
    return true
  }
  function removeProfile(index) { setSetting("profiles", settings.profiles.filter(function(p, i) { return i !== index })) }
  function applyProfile(p) {
    var id = p.mode === "eco" ? "low-power" : p.mode
    if (!modes.some(function(m) { return m.id === id }) || !modeAvailable(id)) { say(p.name + " uses " + describe(p).split("  ")[0] + ", which is not available " + (unplugged ? "on battery." : "now.")); return }
    modeRequested(id)
    if (fanControl) { fanCustom = typeof p.cpu === "number" || typeof p.gpu === "number"; setFans(p.cpu, p.gpu) }
    closeSheet()
  }

  readonly property var tabs: ["Home", "Scenario", "Personal Settings", "Checkup", "Monitoring"]
  readonly property var cpu: status.cpu || ({})
  readonly property var gpu: status.gpu || ({})
  readonly property var fans: status.fans || ({})
  readonly property var ram: status.ram || ({})
  readonly property var sys: status.system || ({})
  readonly property var battery: status.battery || ({})
  readonly property var net: status.net || ({})
  readonly property bool gpuAsleep: gpu.state === "asleep"
  // With Acer's own driver, the kernel's "low-power" is Eco (green LED),
  // "performance" is Turbo (pink) and "balanced-performance" is Performance.
  // Acer's Quiet (white) is "quiet". `mode` is always the Acer name.
  readonly property bool acerModes: (status.profiles || []).indexOf("balanced-performance") >= 0
  readonly property string mode: {
    var profile = String(status.profile || "")
    if (!acerModes) return profile
    return ({ "performance": "turbo", "balanced-performance": "performance" })[profile] || profile
  }
  // Omarchy's power profiles can't reach Quiet and Performance there: they need
  // the udev rule in integrations/power. Without it, Eco stands in for Quiet.
  // Turbo follows NitroSense: plugged in and above 40% of battery.
  function modeAvailable(id) {
    if (acerModes) {
      if (id === "turbo") return !(battery.level <= 40)
      return (id !== "performance" && id !== "quiet") || status.profileWritable === true
    }
    return (status.profiles || []).indexOf(id) >= 0
  }
  // Plain booleans, so the buttons are rebuilt only when one of them changes
  // and not on every reading, which could swallow a click.
  // Not "onBattery": QML takes on-something names for signal handlers and
  // stopped updating what depended on it.
  readonly property bool unplugged: status.ac === false
  readonly property bool allModes: acerModes && status.profileWritable === true
  readonly property bool isEco: unplugged || acerModes
  readonly property var modes: {
    var eco = { id: "low-power", name: isEco ? "Eco" : "Quiet", glyph: isEco ? "eco" : "quiet" }
    var quiet = { id: "quiet", name: "Quiet", glyph: "quiet" }
    var balanced = { id: "balanced", name: "Balanced", glyph: "balanced" }
    var performance = { id: "performance", name: "Performance", glyph: "performance" }
    var turbo = { id: "turbo", name: "Turbo", glyph: "turbo" }
    // The laptop refuses Turbo on battery.
    if (unplugged) return [eco, balanced]
    if (allModes) return [quiet, balanced, performance, turbo]
    return acerModes ? [eco, balanced, turbo] : [eco, balanced, performance, turbo]
  }
  readonly property string modeName: {
    for (var i = 0; i < modes.length; i++) if (modes[i].id === mode) return modes[i].name
    return mode === "turbo" ? "Turbo" : mode === "low-power" ? "Eco" : mode === "quiet" ? "Quiet" : mode === "performance" ? "Performance" : mode || "–"
  }
  readonly property var modeText: ({
    "low-power": "Less noise and heat. Good for studying, reading and coding.",
    "quiet": "Less noise and heat. Good for studying, reading and coding.",
    "balanced": "Balances performance, heat and noise.",
    "performance": "For gaming or rendering. More power for the CPU and GPU.",
    "turbo": "Maximum power, high fan speed."
  })

  // What each fan was told: "auto", "max" or a percentage. A change shows at
  // once and holds until a reading made after it arrives.
  property var fanWanted: null
  property bool fanCustom: false
  readonly property bool fanControl: fans.control === true
  readonly property var fanSet: fanWanted || fans.set || ({})
  readonly property string fanName: {
    var cpu = fanSet.cpu, gpu = fanSet.gpu
    if (cpu === "max" && gpu === "max") return "Max"
    return fanCustom || cpu === "max" || gpu === "max" || typeof cpu === "number" || typeof gpu === "number" ? "Custom" : "Auto"
  }
  function setFans(cpu, gpu) {
    if (!fanControl) { say("Fan control is not available on Omarchy yet."); return }
    fanWanted = { cpu: cpu, gpu: gpu }
    fanHold.restart()
    fansRequested(String(cpu), String(gpu))
  }
  function setFan(fan, value) {
    fanCustom = true
    setFans(fan === "cpu" ? value : fanSet.cpu ?? "auto", fan === "gpu" ? value : fanSet.gpu ?? "auto")
  }
  function pickFans(name) {
    fanCustom = name === "Custom" && fanControl
    // Custom starts from auto on both, like NitroSense, until a slider moves.
    if (name !== "Custom" || fanSet.cpu === "max" || fanSet.gpu === "max" || !fanControl) setFans(name === "Max" ? "max" : "auto", name === "Max" ? "max" : "auto")
  }
  Timer { id: fanHold; interval: 6000; onTriggered: root.fanWanted = null }

  // Which effect plays around the logo. Without Acer's driver "low-power" is
  // the only quiet mode there is, and it shows as Quiet when plugged in.
  readonly property string effect: mode === "low-power" && !isEco ? "quiet" : mode
  // Same colours as the laptop's mode LED: [top, bottom] of the logo.
  readonly property var modeColors: {
    if (isEco && mode === "low-power") return ["#2fe36b", "#0c9a4a"]
    switch (mode) {
    case "low-power":
    case "quiet": return ["#ffffff", "#b9c2cc"]
    case "performance": return ["#ff2a2a", "#b80a14"]
    case "turbo": return ["#ff5fc0", "#d4148a"]
    }
    return ["#ff8a2a", "#e8590c"]
  }

  // The pointer steers the logo; after a few still seconds it spins again.
  property bool pointerActive: false
  HoverHandler {
    id: pointer
    onPointChanged: if (hovered) { root.pointerActive = true; pointerRest.restart() }
    onHoveredChanged: if (!hovered) root.pointerActive = false
  }
  Timer { id: pointerRest; interval: 4000; onTriggered: root.pointerActive = false }

  property var history: ({ cpuT: [], cpuU: [], gpuT: [], gpuU: [], sysT: [] })
  onStatusChanged: {
    var next = {}, add = { cpuT: cpu.temp, cpuU: cpu.usage, gpuT: gpu.temp, gpuU: gpu.usage, sysT: sys.temp }
    for (var key in add) next[key] = typeof add[key] === "number" ? history[key].concat([add[key]]).slice(-60) : history[key]
    history = next
  }

  function show(value, digits) { return typeof value === "number" ? value.toFixed(digits || 0) : "–" }
  function part(value, whole) { return typeof value === "number" ? value / whole : 0 }
  function range(values) { return values.length ? "Min : " + Math.min.apply(null, values) + "°    Max : " + Math.max.apply(null, values) + "°" : "" }
  function speed(kbps) { return typeof kbps !== "number" ? "–" : kbps >= 1000 ? (kbps / 1000).toFixed(1) + " Mbps" : kbps.toFixed(1) + " Kbps" }
  function say(text) { notice = text; noticeTimer.restart() }
  function readOnly(what) { notice = what + ": this version is view-only. Control comes in the next step."; noticeTimer.restart() }
  Timer { id: noticeTimer; interval: 4000; onTriggered: root.notice = "" }

  focus: true
  Keys.onEscapePressed: sheet !== "" ? closeSheet() : closeRequested()
  Keys.onPressed: function(event) {
    if (event.key >= Qt.Key_1 && event.key < Qt.Key_1 + tabs.length) { tab = event.key - Qt.Key_1; event.accepted = true }
    else if (event.key === Qt.Key_Tab) { tab = (tab + 1) % tabs.length; event.accepted = true }
  }

  Rectangle { anchors.fill: parent; color: "#0a0301" }

  // One zoom for text and shapes, from the window's area. The rest of the
  // room goes to the layout, which moves or hides things to fit.
  readonly property real zoom: Math.max(0.72, Math.min(1.5, Math.sqrt(width * height / (1720 * 960))))

  Item {
    id: stage
    width: root.width / root.zoom; height: root.height / root.zoom
    transformOrigin: Item.TopLeft
    scale: root.zoom
    clip: true

    readonly property bool roomForSidebar: width >= 1250
    onRoomForSidebarChanged: root.sidebar = roomForSidebar
    Component.onCompleted: root.sidebar = roomForSidebar
    readonly property bool compact: width < 860

    // Background: an original render, see art/background.py
    Image { anchors.fill: parent; source: "background.jpg"; fillMode: Image.PreserveAspectCrop; asynchronous: true }
    Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: "#66100401" } GradientStop { position: 0.5; color: "#00100401" } GradientStop { position: 1; color: "#40100401" } } }

    // Top bar
    Rectangle {
      width: parent.width; height: 48; color: "#000000"
      Logo3D { x: 14; y: 4; width: 40; height: 40; points: root.logo.points; depth: root.logo.depth; running: false; angle: 0; tilt: 0; topColor: root.modeColors[0]; bottomColor: root.modeColors[1] }
      Row {
        x: 62
        Repeater {
          model: stage.compact ? ["Home", "Scenario", "Settings", "Checkup", "Monitor"] : root.tabs
          Item {
            id: tabItem
            required property int index
            required property string modelData
            width: tabText.implicitWidth + (stage.compact ? 20 : 36); height: 48
            Txt { id: tabText; anchors.centerIn: parent; text: tabItem.modelData; font.pixelSize: stage.compact ? 15 : 17; font.weight: root.tab === tabItem.index ? Font.DemiBold : Font.Normal; color: root.tab === tabItem.index ? "#ffffff" : "#a19a95" }
            Rectangle { visible: root.tab === tabItem.index; anchors.bottom: parent.bottom; width: parent.width; height: 4; color: "#ff6624" }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.tab = tabItem.index }
          }
        }
      }
      Txt {
        anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
        text: "✕"; font.pixelSize: 18; color: closeMouse.containsMouse ? "#ff6624" : "#cfc6c0"
        MouseArea { id: closeMouse; anchors.fill: parent; anchors.margins: -12; hoverEnabled: true; onClicked: root.closeRequested() }
      }
    }

    Item {
      id: page
      // Room for the side panel's handle, where it would cover what is at the right
      readonly property real handle: margin < 40 ? 36 : 0
      y: 48; height: parent.height - 48
      width: parent.width - (root.sidebar ? 318 : 0)
      readonly property real margin: Math.max(width < 700 ? 16 : 40, (width - 1140) / 2)
      readonly property real inner: width - 2 * margin

      // ---------------------------------------------------------------- Home
      // Wide: side panels around the logo. Otherwise: logo, then gauges in a
      // row, then the clock and fans when the window is tall enough.
      Item {
        id: home
        anchors.fill: parent
        visible: root.tab === 0
        readonly property bool wide: width >= 1080 && width >= height * 1.2
        readonly property real gaugeSize: wide ? Math.min(190, (tempHeight - 96) / 3)
          : Math.max(84, Math.min(190, (page.inner - 90) / 3, height * 0.27))
        readonly property real tempHeight: Math.min(690, height - bodyTop - 24)
        readonly property real bodyTop: height < 520 ? 72 : 90
        readonly property bool roomBelow: !wide && page.inner >= 720 && height >= 960
        readonly property bool fansBelow: !wide && !roomBelow && page.inner >= 370 && height >= 760

        Column {
          anchors.horizontalCenter: parent.horizontalCenter; y: home.height < 520 ? 10 : 16; spacing: 4
          Row {
            visible: home.height >= 520
            anchors.horizontalCenter: parent.horizontalCenter
            Txt { text: "NITR"; color: "#ff3a1c"; font.pixelSize: 30; font.weight: Font.Black; font.letterSpacing: 3 }
            Txt { text: "ARCHY"; color: "#ff7a2a"; font.pixelSize: 30; font.weight: Font.Light; font.letterSpacing: 3 }
          }
          Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "System Mode"; font.pixelSize: 13; color: "#cfc6c0" }
          Item {
            anchors.horizontalCenter: parent.horizontalCenter; width: 300; height: 26
            Rectangle { width: parent.width; height: 1; opacity: 0.7; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#007a2f0a" } GradientStop { position: 0.5; color: "#7a2f0a" } GradientStop { position: 1; color: "#007a2f0a" } } }
            Repeater {
              model: 16
              Rectangle {
                required property int index
                readonly property int step: index % 8
                x: index < 8 ? 8 + step * 10 : parent.width - 16 - step * 10; y: 6; width: 5; height: 15; antialiasing: true
                rotation: index < 8 ? -35 : 35; color: "#5a2408"; opacity: 0.15 + step * 0.07
              }
            }
            Txt { anchors.centerIn: parent; text: root.modeName; font.pixelSize: 21; font.weight: Font.DemiBold }
          }
        }

        Frame {
          id: clockFrame
          kind: home.wide ? "left" : "flat"
          visible: home.wide ? home.height >= 470 : home.roomBelow
          x: page.margin; width: 350; height: 350
          y: home.wide ? home.bodyTop : home.height - height - 24
          Item {
            anchors.centerIn: parent; width: 270; height: 270
            Shape {
              anchors.fill: parent
              preferredRendererType: Shape.CurveRenderer
              ShapePath { strokeWidth: 2; strokeColor: "#ff7a2a"; fillColor: "transparent"; PathAngleArc { centerX: 135; centerY: 135; radiusX: 104; radiusY: 104; startAngle: 0; sweepAngle: 360 } }
              ShapePath { strokeWidth: 14; strokeColor: "#7a2f0a"; fillColor: "transparent"; capStyle: ShapePath.FlatCap; PathAngleArc { centerX: 135; centerY: 135; radiusX: 118; radiusY: 118; startAngle: 200; sweepAngle: 130 } }
              ShapePath { strokeWidth: 8; strokeColor: "#5a2408"; fillColor: "transparent"; capStyle: ShapePath.FlatCap; PathAngleArc { centerX: 135; centerY: 135; radiusX: 118; radiusY: 118; startAngle: 20; sweepAngle: 100 } }
              ShapePath { strokeWidth: 5; strokeColor: "#b8480f"; fillColor: "transparent"; strokeStyle: ShapePath.DashLine; dashPattern: [0.5, 1.6]; PathAngleArc { centerX: 135; centerY: 135; radiusX: 131; radiusY: 131; startAngle: 0; sweepAngle: 360 } }
            }
            Column {
              anchors.centerIn: parent; spacing: 5
              Row {
                anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
                Txt { text: "GPU"; font.pixelSize: 21; color: root.homeGpu ? "#ffffff" : "#8a8079"; MouseArea { anchors.fill: parent; onClicked: root.homeGpu = true } }
                Txt { text: "|"; font.pixelSize: 21; color: "#5a4a42" }
                Txt { text: "CPU"; font.pixelSize: 21; color: root.homeGpu ? "#8a8079" : "#ffffff"; MouseArea { anchors.fill: parent; onClicked: root.homeGpu = false } }
              }
              Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "Frequency"; font.pixelSize: 13; color: "#cfc6c0" }
              Row {
                anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
                Txt { id: clock; text: root.show(root.homeGpu ? root.gpu.mhz : root.cpu.mhz); font.pixelSize: 34; font.weight: Font.DemiBold }
                Txt { anchors.baseline: clock.baseline; text: "MHz"; font.pixelSize: 13; color: "#9a8a80" }
              }
              Txt { anchors.horizontalCenter: parent.horizontalCenter; text: root.homeGpu && root.gpuAsleep ? "asleep" : root.show(root.homeGpu ? root.gpu.usage : root.cpu.usage) + "%"; font.pixelSize: 18 }
            }
          }
        }

        Frame {
          id: fanFrame
          visible: home.wide ? home.height >= 676 : home.roomBelow || home.fansBelow
          width: 350; height: 190
          x: home.wide ? page.margin : home.roomBelow ? page.width - page.margin - width : (page.width - width) / 2
          y: home.wide ? home.bodyTop + 372 : home.height - height - 24
          Txt { x: 24; y: 26; text: "FAN"; color: "#e2622a" }
          Repeater {
            model: [["GPU", "gpu"], ["CPU", "cpu"]]
            Item {
              required property var modelData
              required property int index
              x: 24 + index * 160; y: 52; width: 150; height: 120
              FanArt { ticker: pulse; width: 80; height: 80; rpm: root.fans[parent.modelData[1]] ?? null; running: root.live }
              Txt { x: 88; y: 14; text: parent.modelData[0]; color: "#cfc6c0"; font.pixelSize: 13 }
              Txt { x: 88; y: 32; text: root.show(root.fans[parent.modelData[1]]); font.pixelSize: 20; font.weight: Font.DemiBold }
              Txt { x: 88; y: 58; text: "RPM"; color: "#9a8a80"; font.pixelSize: 11 }
            }
          }
        }

        Frame {
          id: tempFrame
          kind: home.wide ? "right" : "flat"
          hatch: home.wide || page.inner > 400
          width: home.wide ? 350 : page.inner
          height: home.wide ? home.tempHeight : home.gaugeSize + 44
          x: page.width - page.margin - width
          y: home.wide ? home.bodyTop
            : home.height - height - 24 - (home.roomBelow ? 370 : home.fansBelow ? 210 : 0)
          Txt { visible: home.wide && home.height >= 600; x: 28; y: 18; text: "TEMPERATURE"; color: "#5a2a14"; font.pixelSize: 11; font.letterSpacing: 3; rotation: 90; transformOrigin: Item.TopLeft }
          Grid {
            anchors.centerIn: parent
            columns: home.wide ? 1 : 3
            spacing: home.wide ? 20 : Math.max(16, (page.inner - 60 - 3 * home.gaugeSize) / 3)
            Repeater {
              model: [["GPU", root.gpu.temp], ["CPU", root.cpu.temp], ["System", root.sys.temp]]
              Gauge {
                required property var modelData
                width: home.gaugeSize; height: home.gaugeSize
                value: root.show(modelData[1]); unit: "°C"; label: modelData[0]; fraction: root.part(modelData[1], 105)
              }
            }
          }
        }

        ModeEffect { ticker: pulse; anchors.fill: heroLogo; visible: heroLogo.visible; mode: root.effect; running: heroLogo.running }
        Logo3D {
          id: heroLogo
          ticker: pulse
          spin: ({ "low-power": 0.22, "performance": 1.25, "turbo": 1.9 })[root.effect] ?? 0.576
          sway: root.effect === "quiet"
          tremble: root.effect === "turbo" ? 1.6 : 0
          readonly property point aim: {
            var p = pointer.point.position, c = heroLogo.mapToItem(root, width / 2, height / 2)
            return Qt.point((p.x - c.x) / (root.width * 0.45), (p.y - c.y) / (root.height * 0.5))
          }
          readonly property real topEdge: home.height < 520 ? 64 : 112
          readonly property real bottomEdge: home.wide ? home.height - 40 : tempFrame.y - 12
          visible: height >= 90
          following: root.pointerActive
          aimX: Math.max(-1, Math.min(1, aim.x)); aimY: Math.max(-1, Math.min(1, aim.y))
          topColor: root.modeColors[0]; bottomColor: root.modeColors[1]
          width: Math.min(460, home.wide ? page.width - 2 * page.margin - 740 : page.inner)
          height: Math.min(460, bottomEdge - topEdge)
          x: (page.width - width) / 2
          y: topEdge + (bottomEdge - topEdge - height) / 2
          points: root.logo.points; depth: root.logo.depth
          running: root.live && root.tab === 0
        }
        ModeEffect { ticker: pulse; anchors.fill: heroLogo; visible: heroLogo.visible; front: true; mode: root.effect; running: heroLogo.running }
      }

      // ------------------------------------------------------------ Scenario
      Flickable {
        id: scenario
        anchors.fill: parent
        visible: root.tab === 1
        contentHeight: scenarioBody.y + scenarioBody.height + 24
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Row {
          x: page.margin + 20; y: 24; spacing: 26
          Repeater {
            model: ["Mode", "Fan Control"]
            Txt {
              id: sub
              required property int index
              required property string modelData
              text: modelData; color: root.scenarioTab === index ? "#ffffff" : "#a19a95"
              Rectangle { visible: root.scenarioTab === sub.index; y: 28; width: parent.width; height: 3; color: "#ff6624" }
              MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: root.scenarioTab = sub.index }
            }
          }
        }
        Rectangle { x: page.margin; y: 56; width: page.inner; height: 1; color: "#a8330f" }
        ProfileBox { visible: page.inner >= 480; x: page.margin + page.inner - width - page.handle; y: 12; width: 230; text: root.profileName || "Unsaved"; onClicked: root.openSheet("profiles") }

        Flow {
          id: scenarioBody
          x: page.margin; y: 78; width: page.inner; spacing: 20

          Frame {
            id: modeFrame
            visible: root.scenarioTab === 0
            readonly property int columns: width >= 520 ? 4 : 2
            readonly property real buttonWidth: Math.min(176, (width - 40 - (columns - 1) * 14) / columns)
            readonly property real dialsTop: modeButtons.y + modeButtons.height + 22
            width: page.inner >= 1100 ? Math.min(850, page.inner - 320) : page.inner
            height: dialsTop + (dials.visible ? 250 : 0) + 100
            Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 26; color: "#e2622a"; text: root.status.ac === false ? "On Battery" : "AC Plugged In" }
            Grid {
              id: modeButtons
              anchors.horizontalCenter: parent.horizontalCenter; y: 58; spacing: 14; columns: modeFrame.columns
              Repeater {
                model: root.modes
                ChoiceButton {
                  required property var modelData
                  width: modeFrame.buttonWidth
                  glyph: modelData.glyph; label: modelData.name
                  selected: root.mode === modelData.id
                  available: root.modeAvailable(modelData.id)
                  onClicked: available ? root.modeRequested(modelData.id) : root.say(modelData.name + (root.acerModes ? " needs more than 40% of battery." : " needs the Acer driver, which is not active."))
                }
              }
            }
            Rectangle { x: 28; y: modeFrame.dialsTop; width: parent.width - 56; height: 1; color: "#7a2a0c" }
            Item {
              id: dials
              visible: modeFrame.width >= 420
              y: modeFrame.dialsTop; width: parent.width; height: 250
              Rectangle { x: parent.width / 2; y: 16; width: 1; height: 218; color: "#7a2a0c" }
              Repeater {
                model: ["GPU", "CPU"]
                Item {
                  id: dial
                  required property int index
                  required property string modelData
                  readonly property var data_: index === 0 ? root.gpu : root.cpu
                  x: 28 + index * dials.width / 2; y: 20; width: dials.width / 2 - 56; height: 220
                  Gauge { visible: dial.width >= 280; y: 14; width: Math.min(190, dial.width - 130); height: width; needle: true; fraction: root.part(dial.data_.temp, 105) }
                  Column {
                    anchors.right: parent.right; y: 14; spacing: 4
                    Txt { anchors.right: parent.right; text: dial.modelData; font.pixelSize: 21 }
                    Txt { anchors.right: parent.right; text: "Core Clock"; font.pixelSize: 13; color: "#cfc6c0" }
                    Txt { anchors.right: parent.right; text: root.show(dial.data_.mhz); font.pixelSize: 34; font.weight: Font.DemiBold }
                    Txt { anchors.right: parent.right; text: "MHz"; font.pixelSize: 12; color: "#9a8a80" }
                    Txt { anchors.right: parent.right; text: "Usage"; font.pixelSize: 13; color: "#cfc6c0" }
                    Txt { anchors.right: parent.right; text: dial.index === 0 && root.gpuAsleep ? "asleep" : root.show(dial.data_.usage) + "%"; font.pixelSize: 18 }
                  }
                }
              }
              Rectangle { x: 28; y: 250; width: parent.width - 56; height: 1; color: "#7a2a0c" }
            }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 78; text: root.modeName; font.weight: Font.DemiBold }
            Txt { x: 20; width: parent.width - 40; y: parent.height - 52; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: root.modeText[root.mode] || ""; color: "#a19a95"; font.pixelSize: 13 }
          }
          Frame {
            visible: root.scenarioTab === 0
            width: Math.min(300, page.inner); height: 150
            Txt { x: 24; y: 28; text: "Mode switch key behavior"; font.pixelSize: 14 }
            Repeater {
              model: ["Mode Cycle Switching", "Turbo On/Off"]
              Row {
                required property int index
                required property string modelData
                x: 24; y: 60 + index * 30; spacing: 10
                readonly property bool on: (root.settings.modeKey === "turbo") === (index === 1)
                Rectangle { width: 16; height: 16; radius: 5; rotation: 45; color: "transparent"; border.color: "#b8480f"; border.width: 2; Rectangle { visible: parent.parent.on; anchors.centerIn: parent; width: 7; height: 7; color: "#ff7a2a" } }
                Txt { text: parent.modelData; font.pixelSize: 14; color: parent.on ? "#ffffff" : "#a19a95" }
                TapHandler { onTapped: root.setSetting("modeKey", parent.index === 1 ? "turbo" : "cycle") }
              }
            }
          }

          Frame {
            id: fanPage
            visible: root.scenarioTab === 1
            width: page.inner; height: 470
            Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 26; color: "#e2622a"; text: "Fan Control" }
            Row {
              anchors.horizontalCenter: parent.horizontalCenter; y: 58; spacing: 14
              Repeater {
                model: [["Auto", "fan-auto"], ["Max", "fan-max"], ["Custom", "fan-custom"]]
                ChoiceButton {
                  required property int index
                  required property var modelData
                  width: Math.min(176, (fanPage.width - 68) / 3)
                  label: modelData[0]; glyph: modelData[1]
                  selected: root.fanName === label
                  available: root.fanControl
                  onClicked: root.pickFans(label)
                }
              }
            }
            Rectangle { x: 28; y: 204; width: parent.width - 56; height: 1; color: "#7a2a0c" }
            Rectangle { x: parent.width / 2; y: 222; width: 1; height: 220; color: "#7a2a0c" }
            Repeater {
              model: [["GPU", "gpu"], ["CPU", "cpu"]]
              Item {
                id: fanBlock
                required property int index
                required property var modelData
                readonly property var rpm: root.fans[modelData[1]] ?? null
                readonly property real art: Math.min(160, width - 170)
                x: 24 + index * fanPage.width / 2; y: 250; width: fanPage.width / 2 - 48; height: 170
                Row {
                  anchors.centerIn: parent; spacing: 24
                  FanArt { ticker: pulse; visible: fanBlock.art >= 60; width: fanBlock.art; height: width; anchors.verticalCenter: parent.verticalCenter; rpm: fanBlock.rpm; running: root.live && root.tab === 1 }
                  Column {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Txt { text: fanBlock.modelData[0]; font.pixelSize: 21 }
                    Txt { text: root.show(fanBlock.rpm); font.pixelSize: 40; font.weight: Font.DemiBold }
                    Txt { width: 130; wrapMode: Text.WordWrap; text: fanBlock.rpm === null ? "RPM not available yet" : "RPM"; font.pixelSize: 13; color: "#9a8a80" }
                    FanSlider {
                      visible: root.fanName === "Custom"
                      objectName: fanBlock.modelData[1] + "Fan"
                      width: 130; value: root.fanSet[fanBlock.modelData[1]] ?? "auto"
                      onPicked: function(value) { root.setFan(fanBlock.modelData[1], value) }
                    }
                  }
                }
              }
            }
          }
        }
      }

      // --------------------------------------------------- Personal Settings
      Flickable {
        anchors.fill: parent
        visible: root.tab === 2
        contentHeight: settingsBody.y + settingsBody.height + 24
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Txt { x: page.margin; y: 24; text: "Personal Settings"; font.weight: Font.DemiBold }
        Column {
          id: settingsBody
          x: page.margin; y: 60; width: page.inner; spacing: 20
          Frame {
            width: parent.width; height: gpuNote.y + gpuNote.height + 32
            Txt { x: 28; y: 30; text: "GPU Operating"; color: "#e2622a"; font.pixelSize: 17 }
            Rectangle { x: 28; y: 60; width: parent.width - 56; height: 1; color: "#7a2a0c" }
            Txt { x: 28; y: 78; text: "Optimus"; font.weight: Font.DemiBold }
            Txt { id: gpuNote; x: 28; y: 106; width: parent.width - 56; wrapMode: Text.WordWrap; color: "#a19a95"; font.pixelSize: 13; text: "The laptop screen and USB-C use the Radeon, and HDMI uses the NVIDIA. For now, switching is only possible in NitroSense on Windows." }
          }
          Frame {
            width: parent.width; height: charging.y + charging.height + 28
            Txt { x: 28; y: 30; text: "Battery & Charge"; color: "#e2622a"; font.pixelSize: 17 }
            Rectangle { x: 28; y: 60; width: parent.width - 56; height: 1; color: "#7a2a0c" }
            Flow {
              id: batteryFacts
              x: 28; y: 80; width: parent.width - 56; spacing: parent.width >= 600 ? 60 : 28
              Repeater {
                model: [["Charge", root.show(root.battery.level) + "%"], ["Health", root.show(root.battery.health) + "%"], ["Cycles", root.show(root.battery.cycles)], ["Power", root.status.ac === false ? "Battery" : "AC"]]
                Column {
                  required property var modelData
                  spacing: 4
                  Txt { text: parent.modelData[0]; color: "#a19a95"; font.pixelSize: 13 }
                  Txt { text: parent.modelData[1]; font.pixelSize: 24; font.weight: Font.DemiBold }
                }
              }
            }
            Column {
              id: charging
              x: 28; y: batteryFacts.y + batteryFacts.height + 24; spacing: 8
              Repeater {
                model: [["Optimized Battery Charging", "Stops at 80% to extend battery life.", "on"], ["Full Battery Charging", "Charges to 100%.", "off"]]
                Item {
                  id: charge
                  required property var modelData
                  readonly property bool on: root.limitKnown && (root.settings.limit === "on") === (modelData[2] === "on")
                  objectName: "limit-" + modelData[2]
                  width: settingsBody.width - 56; height: 50
                  opacity: root.limitKnown ? 1 : 0.5
                  Rectangle { y: 4; width: 16; height: 16; radius: 5; rotation: 45; color: "transparent"; border.color: "#b8480f"; border.width: 2; Rectangle { visible: charge.on; anchors.centerIn: parent; width: 7; height: 7; color: "#ff7a2a" } }
                  Txt { x: 34; text: charge.modelData[0] }
                  Txt { x: 34; y: 24; text: charge.modelData[1]; color: "#a19a95"; font.pixelSize: 13 }
                  MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.setLimit(charge.modelData[2]) }
                }
              }
              TextLink { objectName: "calibration"; text: (root.settings.calibration ? "Battery Calibration is running" : "Battery Calibration") + "  ›"; onClicked: root.openSheet("calibration") }
              Item { width: 1; height: 8 }
              OptionRow {
                objectName: "usb"
                width: settingsBody.width - 56
                title: "Power-off USB Charger"; note: root.extraNote(root.settings.usb, "Charge devices from the USB port while the laptop is off.")
                known: typeof root.settings.usb === "number"; on: root.settings.usb > 0
                onToggled: function(on) { root.ask("usb", on ? 30 : 0, String(on ? 30 : 0)) }
                onRefused: root.say(root.needsDriver)
              }
              Row {
                visible: root.settings.usb > 0; spacing: 10
                Txt { anchors.verticalCenter: parent.verticalCenter; text: "Stop when the battery is at"; color: "#a19a95"; font.pixelSize: 13 }
                Repeater {
                  model: [10, 20, 30]
                  PushButton { required property int modelData; width: 64; height: 28; strong: root.settings.usb === modelData; text: modelData + "%"; onClicked: root.ask("usb", modelData, String(modelData)) }
                }
              }
            }
          }
          Frame {
            width: parent.width; height: screenRows.y + screenRows.height + 28
            Txt { x: 28; y: 30; text: "Screen"; color: "#e2622a"; font.pixelSize: 17 }
            Rectangle { x: 28; y: 60; width: parent.width - 56; height: 1; color: "#7a2a0c" }
            Column {
              id: screenRows
              x: 28; y: 78; width: parent.width - 56; spacing: 18
              Repeater {
                model: [["Display Power Saver", "On battery, the laptop screen drops to 60 Hz.", "powerSaver"], ["Bluelight Shield", "Warmer colors on every screen, easier on the eyes at night.", "night"]]
                Item {
                  id: option
                  required property var modelData
                  width: screenRows.width; height: optionText.height
                  Column {
                    id: optionText
                    width: parent.width - 70; spacing: 4
                    Txt { text: option.modelData[0] }
                    Txt { width: parent.width; wrapMode: Text.WordWrap; text: option.modelData[1]; color: "#a19a95"; font.pixelSize: 13 }
                  }
                  HexToggle {
                    objectName: option.modelData[2]
                    anchors.right: parent.right; y: 4
                    on: root.settings[option.modelData[2]] === true
                    onToggled: function(on) { option.modelData[2] === "night" ? root.setNight(on, root.settings.nightLevel) : root.setSetting("powerSaver", on) }
                  }
                }
              }
              Item {
                width: screenRows.width; height: 44
                opacity: root.settings.night ? 1 : 0.5
                Txt { text: "Bluelight Reduction"; font.pixelSize: 14 }
                Txt { anchors.right: parent.right; text: Math.round(nightSlider.level) + "%"; color: "#a19a95"; font.pixelSize: 14 }
                LevelSlider { id: nightSlider; objectName: "nightLevel"; y: 26; width: Math.min(420, parent.width); value: root.settings.nightLevel; onPicked: function(value) { root.setNight(true, value) } }
              }
            }
          }
          Frame {
            width: parent.width; height: keyboardRows.y + keyboardRows.height + 28
            Txt { x: 28; y: 30; text: "Keyboard"; color: "#e2622a"; font.pixelSize: 17 }
            Rectangle { x: 28; y: 60; width: parent.width - 56; height: 1; color: "#7a2a0c" }
            Column {
              id: keyboardRows
              x: 28; y: 78; width: parent.width - 56; spacing: 18
              OptionRow {
                objectName: "sticky"
                width: parent.width
                title: "Sticky Keys"; note: "Tap Shift, Ctrl, Alt or Super and it holds for the next key. Tap it twice to lock it, and once more to let go."
                on: root.settings.sticky === true
                onToggled: function(on) { root.ask("sticky", on, on ? "on" : "off") }
              }
              OptionRow {
                objectName: "light"
                width: parent.width
                title: "Backlight Off After 30 Seconds"; note: root.extraNote(root.settings.light, "The keyboard light goes out when nobody is typing.")
                known: typeof root.settings.light === "number"; on: root.settings.light === 1
                onToggled: function(on) { root.ask("light", on ? 1 : 0, on ? "on" : "off") }
                onRefused: root.say(root.needsDriver)
              }
            }
          }
        }
      }

      // ------------------------------------------------------------ Checkup
      CheckupPage { anchors.fill: parent; visible: root.tab === 3; view: root; margin: page.margin; inner: page.inner; handle: page.handle }

      // --------------------------------------------------------- Monitoring
      Flickable {
        id: monitoring
        anchors.fill: parent
        visible: root.tab === 4
        readonly property bool wide: page.inner >= 1000
        readonly property real chipWidth: wide ? (page.inner - 20) * 0.52 : page.inner
        contentHeight: (wide ? 660 : 1260) + 24
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Txt { x: page.margin; y: 24; text: "Monitoring"; font.weight: Font.DemiBold }
        Repeater {
          model: ["GPU", "CPU"]
          Frame {
            id: chip
            required property int index
            required property string modelData
            readonly property var data_: index === 0 ? root.gpu : root.cpu
            x: page.margin; y: 60 + index * 300; width: monitoring.chipWidth; height: 280
            Txt { x: 28; y: 28; width: parent.width - 170; elide: Text.ElideRight; color: "#a19a95"; font.pixelSize: 13; text: chip.data_.name || (chip.index === 0 && root.gpuAsleep ? "NVIDIA asleep" : "") }
            Txt { x: 28; y: 48; text: "Temperature / Usage"; font.pixelSize: 13 }
            Graph { id: chipGraph; x: 28; y: 74; width: parent.width - 150; height: 100; temps: chip.index === 0 ? root.history.gpuT : root.history.cpuT; usages: chip.index === 0 ? root.history.gpuU : root.history.cpuU }
            Txt { x: 28; width: chipGraph.width; y: 178; horizontalAlignment: Text.AlignRight; font.pixelSize: 12; color: "#8a8079"; text: root.range(chip.index === 0 ? root.history.gpuT : root.history.cpuT) }
            Row {
              x: 28; y: 206; spacing: chip.width >= 520 ? 60 : 24
              Repeater {
                model: [["Fan speed", root.show(root.fans[chip.index === 0 ? "gpu" : "cpu"]) + " RPM"], ["Frequency", root.show(chip.data_.mhz) + " MHz"]].concat(chip.index === 0 && chip.width >= 440 ? [["Power", root.show(chip.data_.watts) + " W"]] : [])
                Column { required property var modelData; Txt { text: parent.modelData[0]; font.pixelSize: 13; color: "#cfc6c0" } Txt { text: parent.modelData[1]; font.pixelSize: 19; font.weight: Font.DemiBold } }
              }
            }
            Column {
              anchors.right: parent.right; anchors.rightMargin: 28; y: 28; spacing: 2
              Txt { anchors.right: parent.right; text: chip.modelData; font.pixelSize: 21 }
              Txt { anchors.right: parent.right; text: root.show(chip.data_.temp) + "°"; color: "#ff1a2b"; font.pixelSize: 34; font.weight: Font.DemiBold }
              Txt { anchors.right: parent.right; text: root.show(chip.data_.usage) + "%"; color: "#ffa000"; font.pixelSize: 34; font.weight: Font.DemiBold }
            }
          }
        }
        Frame {
          id: systemFrame
          x: monitoring.wide ? page.margin + monitoring.chipWidth + 20 : page.margin
          y: monitoring.wide ? 60 : 660
          width: monitoring.wide ? page.inner - monitoring.chipWidth - 20 : page.inner; height: 580
          Txt { x: 28; y: 48; text: "Temperature"; font.pixelSize: 13 }
          Graph { id: systemGraph; x: 28; y: 74; width: parent.width - 150; height: 100; temps: root.history.sysT }
          Txt { x: 28; width: systemGraph.width; y: 178; horizontalAlignment: Text.AlignRight; font.pixelSize: 12; color: "#8a8079"; text: root.range(root.history.sysT) }
          Column {
            anchors.right: parent.right; anchors.rightMargin: 28; y: 28; spacing: 2
            Txt { anchors.right: parent.right; text: "System"; font.pixelSize: 21 }
            Txt { anchors.right: parent.right; text: root.show(root.sys.temp) + "°"; color: "#ff1a2b"; font.pixelSize: 34; font.weight: Font.DemiBold }
          }
          Column {
            x: 28; y: 220; spacing: 22
            Repeater {
              model: [["RAM", "Usage", root.show(root.ram.used, 1) + " GB", "Total", root.show(root.ram.total, 1) + " GB", "Speed", root.show((root.checkup.ram || {}).speed) + " MHz"],
                ["Ethernet", "Download", root.speed((root.net.ethernet || {}).down), "Upload", root.speed((root.net.ethernet || {}).up)],
                ["Wi-Fi", "Download", root.speed((root.net.wifi || {}).down), "Upload", root.speed((root.net.wifi || {}).up)]]
              Item {
                id: line
                required property var modelData
                width: systemFrame.width - 56; height: 84
                Txt { text: line.modelData[0]; color: "#e2622a"; font.pixelSize: 14 }
                Rectangle { y: 22; width: parent.width; height: 1; color: "#7a2a0c" }
                Txt { y: 28; text: line.modelData[1]; font.pixelSize: 13; color: "#cfc6c0" }
                Txt { y: 48; text: line.modelData[2]; font.pixelSize: 19; font.weight: Font.DemiBold }
                Repeater {
                  model: (line.modelData.length - 3) / 2
                  Column {
                    required property int index
                    x: (index + 1) * Math.min(line.modelData.length > 5 ? 150 : 200, line.width / (line.modelData.length > 5 ? 3 : 2)); y: 28; spacing: 2
                    Txt { text: line.modelData[3 + parent.index * 2]; font.pixelSize: 13; color: "#cfc6c0" }
                    Txt { text: line.modelData[4 + parent.index * 2]; font.pixelSize: 19; font.weight: Font.DemiBold }
                  }
                }
              }
            }
          }
        }
      }
    }

    // Right column, the same on every tab. Hides itself when there's no room.
    Rectangle {
      visible: root.sidebar
      x: parent.width - width; y: 48; width: 318; height: parent.height - 48
      gradient: Gradient { GradientStop { position: 0; color: "#532100" } GradientStop { position: 1; color: "#390f00" } }
      Flickable {
        anchors.fill: parent
        contentHeight: cards.height + 36
        boundsBehavior: Flickable.StopAtBounds
        clip: true
      Column {
        id: cards
        x: 16; y: 18; spacing: 18
        SideCard {
          title: "Scenario Profile"
          onDetailsClicked: { root.tab = 1; root.scenarioTab = 0 }
          Column {
            width: 262; spacing: 12
            ProfileBox { width: 262; text: root.profileName || "Unsaved"; onClicked: root.openSheet("profiles") }
            Repeater {
              model: [["Mode", root.modeName, 0], ["Fan", root.fanName, 1]]
              Item {
                id: entry
                required property var modelData
                width: 262; height: 20
                Txt { text: entry.modelData[0]; color: "#cfc6c0"; font.pixelSize: 14 }
                Txt { anchors.right: parent.right; text: entry.modelData[1] + "  ›"; font.pixelSize: 14; font.weight: Font.DemiBold }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.tab = 1; root.scenarioTab = entry.modelData[2] } }
              }
            }
          }
        }
        SideCard {
          title: "Monitoring"
          onDetailsClicked: root.tab = 4
          Grid {
            columns: 3; spacing: 10
            Repeater {
              model: [["GPU", root.show(root.gpu.usage), "%"], ["GPU", root.show(root.gpu.temp), "°C"], ["CPU", root.show(root.cpu.usage), "%"],
                ["CPU", root.show(root.cpu.temp), "°C"], ["System", root.show(root.sys.temp), "°C"], ["RAM", root.show(root.ram.usage), "%"]]
              Rectangle {
                id: tile
                required property var modelData
                width: 80; height: 66; color: "#381504"
                Txt { x: 6; y: 4; text: tile.modelData[0]; font.pixelSize: 12 }
                Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 20; text: tile.modelData[1]; font.pixelSize: 21; font.weight: Font.DemiBold }
                Txt { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 4; text: tile.modelData[2]; font.pixelSize: 11; color: "#9a8a80" }
              }
            }
          }
        }
        SideCard {
          title: "Live Update"
          details: false
          Item {
            width: 262; height: 72
            Txt {
              width: 262; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 13; color: "#cfc6c0"
              text: root.updateState === "checking" ? "Checking..." : root.updateState === "failed" ? "Could not check. Is there internet?"
                : root.updateState === "" ? "Omarchy and its packages" : root.updateCount === 0 ? "No items to update" : root.updateCount + (root.updateCount === 1 ? " item to update" : " items to update")
            }
            PushButton {
              objectName: "liveUpdate"
              anchors.horizontalCenter: parent.horizontalCenter; y: 32; width: 200
              enabled: root.updateState !== "checking"
              strong: root.updateCount > 0
              text: root.updateCount > 0 ? "Update" : "Check Now"
              onClicked: {
                if (root.updateCount > 0) { root.updateRequested(); root.updateCount = 0; root.updateState = ""; return }
                root.updateState = "checking"
                root.toolRequested(["updates"])
              }
            }
          }
        }
        SideCard {
          title: "App Shortcut"
          details: false
          Row {
            spacing: 14
            Repeater {
              model: 4
              Rectangle {
                id: shortcut
                required property int index
                readonly property string app: root.settings.apps[index] || ""
                readonly property var known: root.appOf(app)
                width: 55; height: 55; color: shortcutMouse.containsMouse ? "#5a2408" : "#381504"
                Txt { visible: !shortcutIcon.visible; anchors.centerIn: parent; text: shortcut.app === "" ? "+" : shortcut.known ? shortcut.known.name.charAt(0) : "?"; font.pixelSize: 24; color: "#cfc6c0" }
                Image { id: shortcutIcon; visible: status === Image.Ready; anchors.centerIn: parent; width: 38; height: 38; sourceSize: Qt.size(76, 76); source: shortcut.known ? shortcut.known.icon : ""; asynchronous: true }
                MouseArea {
                  id: shortcutMouse
                  anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                  acceptedButtons: Qt.LeftButton | Qt.RightButton
                  // The right button changes what is there.
                  onClicked: function(mouse) { if (mouse.button === Qt.RightButton) { root.appSlot = shortcut.index; root.openSheet("apps") } else root.openApp(shortcut.index) }
                }
              }
            }
          }
        }
        SideCard {
          title: "Battery"
          onDetailsClicked: root.tab = 2
          Item {
            width: 262; height: 44
            Txt { text: root.show(root.battery.level) + "%"; font.pixelSize: 21; font.weight: Font.DemiBold }
            Txt { anchors.right: parent.right; y: 6; font.pixelSize: 13; color: "#cfc6c0"; text: root.status.ac === false ? "On battery" : "Plugged in" }
            Rectangle { y: 34; width: 262; height: 6; color: "#4a1b05"; Rectangle { height: 6; width: 262 * root.part(root.battery.level, 100); color: "#ff7a2a" } }
          }
        }
      }
      }
    }
    Item {
      visible: stage.width >= 860
      x: root.sidebar ? parent.width - 318 - width : parent.width - width; y: 48; width: 52; height: 38
      Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: sideMouse.containsMouse ? "#a8430f" : "#8a3410"; startX: 14; startY: 0; PathLine { x: 52; y: 0 } PathLine { x: 52; y: 38 } PathLine { x: 0; y: 38 } PathLine { x: 0; y: 14 } }
        ShapePath {
          strokeWidth: 2; strokeColor: "#ffffff"; fillColor: "transparent"; startX: 17; startY: 11
          PathLine { x: 27; y: 11 } PathMove { x: 17; y: 19 } PathLine { x: 27; y: 19 } PathMove { x: 17; y: 27 } PathLine { x: 27; y: 27 }
          PathMove { x: 30; y: 9 } PathLine { x: 32; y: 9 } PathLine { x: 32; y: 29 } PathLine { x: 30; y: 29 }
        }
        ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: "#ffffff"; startX: root.sidebar ? 36 : 41; startY: 14; PathLine { x: root.sidebar ? 41 : 36; y: 19 } PathLine { x: root.sidebar ? 36 : 41; y: 24 } }
      }
      MouseArea { id: sideMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.sidebar = !root.sidebar }
    }

    Sheet { anchors.fill: parent; view: root }

    Rectangle {
      visible: root.notice !== ""
      anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - height - 20
      width: Math.min(noticeText.implicitWidth + 48, parent.width - 24); height: noticeText.height + 24; color: "#632903"; border.color: "#ff7a2a"
      Txt { id: noticeText; anchors.centerIn: parent; width: Math.min(implicitWidth, stage.width - 72); wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; text: root.notice; font.pixelSize: 14 }
    }
  }
}
