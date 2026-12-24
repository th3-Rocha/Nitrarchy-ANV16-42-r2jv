import QtQuick
import QtQuick.Shapes

// The whole panel, drawn at 1600x900 and scaled to the window. It only shows
// what it gets in `status`; it doesn't read or write anything itself.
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
  signal closeRequested()

  readonly property var tabs: ["Home", "Scenario", "Personal Settings", "Monitoring"]
  readonly property var cpu: status.cpu || ({})
  readonly property var gpu: status.gpu || ({})
  readonly property var fans: status.fans || ({})
  readonly property var ram: status.ram || ({})
  readonly property var sys: status.system || ({})
  readonly property var battery: status.battery || ({})
  readonly property var net: status.net || ({})
  readonly property bool gpuAsleep: gpu.state === "asleep"
  readonly property var modes: status.ac === false
    ? [{ id: "low-power", name: "Eco", glyph: "\u{F032A}" }, { id: "balanced", name: "Balanced", glyph: "\u{F05D1}" }]
    : [{ id: "low-power", name: "Quiet", glyph: "\u{F0594}" }, { id: "balanced", name: "Balanced", glyph: "\u{F05D1}" },
       { id: "performance", name: "Performance", glyph: "\u{F04C5}" }, { id: "turbo", name: "Turbo", glyph: "\u{F0210}" }]
  readonly property string modeName: {
    for (var i = 0; i < modes.length; i++) if (modes[i].id === status.profile) return modes[i].name
    return status.profile ? String(status.profile) : "–"
  }
  readonly property var modeText: ({
    "low-power": "Less noise and heat. Good for studying, reading and coding.",
    "balanced": "Balances performance, heat and noise.",
    "performance": "For gaming or rendering. More power for the CPU and GPU.",
    "turbo": "Maximum power, high fan speed."
  })

  // Same colours as the laptop's mode LED: [top, bottom] of the logo.
  readonly property var modeColors: {
    if (status.ac === false && status.profile === "low-power") return ["#2fe36b", "#0c9a4a"]
    switch (status.profile) {
    case "low-power": return ["#ffffff", "#b9c2cc"]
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
  function readOnly(what) { notice = what + ": this version is view-only. Control comes in the next step."; noticeTimer.restart() }
  Timer { id: noticeTimer; interval: 4000; onTriggered: root.notice = "" }

  focus: true
  Keys.onEscapePressed: closeRequested()
  Keys.onPressed: function(event) {
    if (event.key >= Qt.Key_1 && event.key < Qt.Key_1 + tabs.length) { tab = event.key - Qt.Key_1; event.accepted = true }
    else if (event.key === Qt.Key_Tab) { tab = (tab + 1) % tabs.length; event.accepted = true }
  }

  Rectangle { anchors.fill: parent; color: "#0a0301" }

  Item {
    id: stage
    width: 1600; height: 900
    anchors.centerIn: parent
    scale: Math.min(root.width / width, root.height / height)

    // Background: dark clay with glowing seams, all drawn here.
    Rectangle {
      anchors.fill: parent
      clip: true
      gradient: Gradient {
        GradientStop { position: 0; color: "#170702" }
        GradientStop { position: 0.55; color: "#2c0f03" }
        GradientStop { position: 1; color: "#0d0401" }
      }
      Repeater {
        model: [[-60, 620, 620, -24, 1], [180, 760, 520, -24, 0.7], [760, 700, 700, 24, 0.8], [1040, 560, 520, 24, 1], [1000, 180, 460, -14, 0.35], [-80, 250, 380, 12, 0.4], [520, 830, 420, 0, 0.5]]
        Item {
          required property var modelData
          x: modelData[0]; y: modelData[1]; width: modelData[2]; height: 90; rotation: modelData[3]; opacity: modelData[4]
          Rectangle { y: 6; width: parent.width; height: 84; gradient: Gradient { GradientStop { position: 0; color: "#5a1d04" } GradientStop { position: 1; color: "#00000000" } } opacity: 0.55; antialiasing: true }
          Rectangle { width: parent.width; height: 5; radius: 2; antialiasing: true
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#00d8621f" } GradientStop { position: 0.6; color: "#c9581a" } GradientStop { position: 1; color: "#00d8621f" } } }
        }
      }
    }

    // Top bar
    Rectangle {
      width: parent.width; height: 48; color: "#000000"
      Logo3D { x: 14; y: 4; width: 40; height: 40; points: root.logo.points; depth: root.logo.depth; running: false; angle: 0; tilt: 0; topColor: root.modeColors[0]; bottomColor: root.modeColors[1] }
      Row {
        x: 66
        Repeater {
          model: root.tabs
          Item {
            id: tabItem
            required property int index
            required property string modelData
            width: tabText.implicitWidth + 36; height: 48
            Txt { id: tabText; anchors.centerIn: parent; text: tabItem.modelData; font.pixelSize: 17; font.weight: root.tab === tabItem.index ? Font.DemiBold : Font.Normal; color: root.tab === tabItem.index ? "#ffffff" : "#a19a95" }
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
      y: 48; height: parent.height - 48
      width: parent.width - (root.sidebar ? 318 : 0)

      // ---------------------------------------------------------------- Home
      Item {
        anchors.fill: parent
        visible: root.tab === 0

        Column {
          anchors.horizontalCenter: parent.horizontalCenter; y: 16; spacing: 4
          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            Txt { text: "NITR"; color: "#ff3a1c"; font.pixelSize: 30; font.weight: Font.Black; font.letterSpacing: 3 }
            Txt { text: "ARCHY"; color: "#ff7a2a"; font.pixelSize: 30; font.weight: Font.Light; font.letterSpacing: 3 }
          }
          Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "System Mode"; font.pixelSize: 13; color: "#cfc6c0" }
          Txt { anchors.horizontalCenter: parent.horizontalCenter; text: root.modeName; font.pixelSize: 21; font.weight: Font.DemiBold }
        }

        Frame {
          x: 60; y: 90; width: 350; height: 350
          Item {
            anchors.centerIn: parent; width: 270; height: 270
            Shape {
              id: ring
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
          x: 60; y: 462; width: 350; height: 190
          Txt { x: 24; y: 26; text: "FAN"; color: "#e2622a" }
          Repeater {
            model: [["GPU", "gpu"], ["CPU", "cpu"]]
            Item {
              required property var modelData
              required property int index
              x: 24 + index * 160; y: 52; width: 150; height: 120
              FanArt { width: 80; height: 80; rpm: root.fans[parent.modelData[1]] ?? null; running: root.live }
              Txt { x: 88; y: 14; text: parent.modelData[0]; color: "#cfc6c0"; font.pixelSize: 13 }
              Txt { x: 88; y: 32; text: root.show(root.fans[parent.modelData[1]]); font.pixelSize: 20; font.weight: Font.DemiBold }
              Txt { x: 88; y: 58; text: "RPM"; color: "#9a8a80"; font.pixelSize: 11 }
            }
          }
        }

        Logo3D {
          id: heroLogo
          readonly property point aim: {
            var p = pointer.point.position, c = heroLogo.mapToItem(root, width / 2, height / 2)
            return Qt.point((p.x - c.x) / (root.width * 0.45), (p.y - c.y) / (root.height * 0.5))
          }
          following: root.pointerActive
          aimX: Math.max(-1, Math.min(1, aim.x)); aimY: Math.max(-1, Math.min(1, aim.y))
          topColor: root.modeColors[0]; bottomColor: root.modeColors[1]
          x: parent.width / 2 - 200; y: 180; width: 400; height: 440
          points: root.logo.points; depth: root.logo.depth
          running: root.live && root.tab === 0
        }

        Frame {
          x: parent.width - 410; y: 90; width: 350; height: 690
          Txt { x: 30; y: 210; text: "TEMPERATURE"; color: "#5a2a14"; font.pixelSize: 13; font.letterSpacing: 3; rotation: 90; transformOrigin: Item.TopLeft }
          Column {
            anchors.centerIn: parent; spacing: 24
            Gauge { width: 190; height: 190; value: root.show(root.gpu.temp); unit: "°C"; label: "GPU"; fraction: root.part(root.gpu.temp, 105) }
            Gauge { width: 190; height: 190; value: root.show(root.cpu.temp); unit: "°C"; label: "CPU"; fraction: root.part(root.cpu.temp, 105) }
            Gauge { width: 190; height: 190; value: root.show(root.sys.temp); unit: "°C"; label: "System"; fraction: root.part(root.sys.temp, 105) }
          }
        }
      }

      // ------------------------------------------------------------ Scenario
      Item {
        anchors.fill: parent
        visible: root.tab === 1
        Row {
          x: 60; y: 24; spacing: 26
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
        Rectangle { x: 40; y: 56; width: 1170; height: 1; color: "#a8330f" }

        Frame {
          visible: root.scenarioTab === 0
          x: 40; y: 78; width: 850; height: 590
          Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 26; color: "#e2622a"; text: root.status.ac === false ? "On Battery" : "AC Plugged In" }
          Row {
            anchors.horizontalCenter: parent.horizontalCenter; y: 58; spacing: 16
            Repeater {
              model: root.modes
              ChoiceButton {
                required property var modelData
                glyph: modelData.glyph; label: modelData.name
                selected: root.status.profile === modelData.id
                available: (root.status.profiles || []).indexOf(modelData.id) >= 0
                onClicked: available ? root.readOnly(modelData.name + " mode") : (root.notice = modelData.name + " is not available from the Acer driver on Omarchy yet.", noticeTimer.restart())
              }
            }
          }
          Rectangle { x: 28; y: 198; width: parent.width - 56; height: 1; color: "#7a2a0c" }
          Rectangle { x: parent.width / 2; y: 214; width: 1; height: 230; color: "#7a2a0c" }
          Repeater {
            model: ["GPU", "CPU"]
            Item {
              id: dial
              required property int index
              required property string modelData
              readonly property var data_: index === 0 ? root.gpu : root.cpu
              x: 40 + index * 410; y: 220; width: 360; height: 220
              Gauge { y: 14; width: 190; height: 190; needle: true; fraction: root.part(dial.data_.usage, 100) }
              Column {
                anchors.right: parent.right; y: 18; spacing: 4
                Txt { anchors.right: parent.right; text: dial.modelData; font.pixelSize: 21 }
                Txt { anchors.right: parent.right; text: "Core Clock"; font.pixelSize: 13; color: "#cfc6c0" }
                Txt { anchors.right: parent.right; text: root.show(dial.data_.mhz); font.pixelSize: 34; font.weight: Font.DemiBold }
                Txt { anchors.right: parent.right; text: "MHz"; font.pixelSize: 12; color: "#9a8a80" }
                Txt { anchors.right: parent.right; text: "Usage"; font.pixelSize: 13; color: "#cfc6c0" }
                Txt { anchors.right: parent.right; text: dial.index === 0 && root.gpuAsleep ? "asleep" : root.show(dial.data_.usage) + "%"; font.pixelSize: 18 }
              }
            }
          }
          Rectangle { x: 28; y: 468; width: parent.width - 56; height: 1; color: "#7a2a0c" }
          Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 494; text: root.modeName; font.weight: Font.DemiBold }
          Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 520; text: root.modeText[root.status.profile] || ""; color: "#a19a95"; font.pixelSize: 13 }
        }
        Frame {
          visible: root.scenarioTab === 0
          x: 910; y: 78; width: 300; height: 150
          Txt { x: 24; y: 28; text: "Mode switch key behavior"; font.pixelSize: 14 }
          Repeater {
            model: ["Mode Cycle Switching", "Turbo On/Off"]
            Row {
              required property int index
              required property string modelData
              x: 24; y: 60 + index * 30; spacing: 10
              Rectangle { width: 16; height: 16; radius: 5; rotation: 45; color: "transparent"; border.color: "#b8480f"; border.width: 2; Rectangle { visible: parent.parent.index === 0; anchors.centerIn: parent; width: 7; height: 7; color: "#ff7a2a" } }
              Txt { text: parent.modelData; font.pixelSize: 14; color: parent.index === 0 ? "#ffffff" : "#a19a95" }
              TapHandler { onTapped: root.readOnly("Mode switch key") }
            }
          }
        }

        Frame {
          visible: root.scenarioTab === 1
          x: 40; y: 78; width: 1170; height: 470
          Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 26; color: "#e2622a"; text: "Fan Control" }
          Row {
            anchors.horizontalCenter: parent.horizontalCenter; y: 58; spacing: 16
            Repeater {
              model: [["Auto", "\u{F1797}"], ["Max", "\u{F0210}"], ["Custom", "\u{F05B7}"]]
              ChoiceButton {
                required property int index
                required property var modelData
                label: modelData[0]; glyph: modelData[1]
                selected: index === 0
                available: root.fans.control === true
                onClicked: if (index > 0) { root.notice = "Fan control is not available on Omarchy yet."; noticeTimer.restart() }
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
              x: 170 + index * 480; y: 250; width: 380; height: 170
              FanArt { width: 160; height: 160; rpm: fanBlock.rpm; running: root.live && root.tab === 1 }
              Column {
                x: 190; y: 14; spacing: 4
                Txt { text: fanBlock.modelData[0]; font.pixelSize: 21 }
                Txt { text: root.show(fanBlock.rpm); font.pixelSize: 40; font.weight: Font.DemiBold }
                Txt { text: fanBlock.rpm === null ? "RPM not available yet" : "RPM"; font.pixelSize: 13; color: "#9a8a80" }
              }
            }
          }
        }
      }

      // --------------------------------------------------- Personal Settings
      Item {
        anchors.fill: parent
        visible: root.tab === 2
        Txt { x: 40; y: 24; text: "Personal Settings"; font.weight: Font.DemiBold }
        Frame {
          x: 40; y: 60; width: 1170; height: 170
          Txt { x: 28; y: 30; text: "GPU Operating"; color: "#e2622a"; font.pixelSize: 17 }
          Rectangle { x: 28; y: 60; width: parent.width - 56; height: 1; color: "#7a2a0c" }
          Txt { x: 28; y: 78; text: "Optimus"; font.weight: Font.DemiBold }
          Txt { x: 28; y: 106; color: "#a19a95"; font.pixelSize: 13; text: "The laptop screen and USB-C use the Radeon, and HDMI uses the NVIDIA. For now, switching is only possible in NitroSense on Windows." }
        }
        Frame {
          x: 40; y: 250; width: 1170; height: 300
          Txt { x: 28; y: 30; text: "Battery & Charge"; color: "#e2622a"; font.pixelSize: 17 }
          Rectangle { x: 28; y: 60; width: parent.width - 56; height: 1; color: "#7a2a0c" }
          Row {
            x: 28; y: 80; spacing: 60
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
          Repeater {
            model: [["Optimized Battery Charging", "Stops at 80% to extend battery life.", true], ["Full Battery Charging", "Charges to 100%.", false]]
            Item {
              id: charge
              required property int index
              required property var modelData
              readonly property bool known: typeof root.battery.limit80 === "boolean"
              x: 28; y: 158 + index * 58; width: 700; height: 50
              opacity: known ? 1 : 0.5
              Rectangle { y: 4; width: 16; height: 16; radius: 5; rotation: 45; color: "transparent"; border.color: "#b8480f"; border.width: 2; Rectangle { visible: charge.known && root.battery.limit80 === charge.modelData[2]; anchors.centerIn: parent; width: 7; height: 7; color: "#ff7a2a" } }
              Txt { x: 34; text: charge.modelData[0] }
              Txt { x: 34; y: 24; text: charge.modelData[1]; color: "#a19a95"; font.pixelSize: 13 }
              TapHandler { onTapped: charge.known ? root.readOnly("80% limit") : (root.notice = "The 80% limit is not available on Omarchy yet.", noticeTimer.restart()) }
            }
          }
        }
      }

      // --------------------------------------------------------- Monitoring
      Item {
        anchors.fill: parent
        visible: root.tab === 3
        Txt { x: 40; y: 24; text: "Monitoring"; font.weight: Font.DemiBold }
        Repeater {
          model: ["GPU", "CPU"]
          Frame {
            id: chip
            required property int index
            required property string modelData
            readonly property var data_: index === 0 ? root.gpu : root.cpu
            x: 40; y: 60 + index * 300; width: 610; height: 280
            Txt { x: 28; y: 28; width: 440; elide: Text.ElideRight; color: "#a19a95"; font.pixelSize: 13; text: chip.data_.name || (chip.index === 0 && root.gpuAsleep ? "NVIDIA asleep" : "") }
            Txt { x: 28; y: 48; text: "Temperature / Usage"; font.pixelSize: 13 }
            Graph { x: 28; y: 74; width: 460; height: 100; temps: chip.index === 0 ? root.history.gpuT : root.history.cpuT; usages: chip.index === 0 ? root.history.gpuU : root.history.cpuU }
            Txt { x: 28; width: 460; y: 178; horizontalAlignment: Text.AlignRight; font.pixelSize: 12; color: "#8a8079"; text: root.range(chip.index === 0 ? root.history.gpuT : root.history.cpuT) }
            Row {
              x: 28; y: 206; spacing: 60
              Repeater {
                model: [["Fan speed", root.show(root.fans[chip.index === 0 ? "gpu" : "cpu"]) + " RPM"], ["Frequency", root.show(chip.data_.mhz) + " MHz"]].concat(chip.index === 0 ? [["Power", root.show(chip.data_.watts) + " W"]] : [])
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
          x: 670; y: 60; width: 560; height: 580
          Txt { x: 28; y: 48; text: "Temperature"; font.pixelSize: 13 }
          Graph { x: 28; y: 74; width: 400; height: 100; temps: root.history.sysT }
          Txt { x: 28; width: 400; y: 178; horizontalAlignment: Text.AlignRight; font.pixelSize: 12; color: "#8a8079"; text: root.range(root.history.sysT) }
          Column {
            anchors.right: parent.right; anchors.rightMargin: 28; y: 28; spacing: 2
            Txt { anchors.right: parent.right; text: "System"; font.pixelSize: 21 }
            Txt { anchors.right: parent.right; text: root.show(root.sys.temp) + "°"; color: "#ff1a2b"; font.pixelSize: 34; font.weight: Font.DemiBold }
          }
          Column {
            x: 28; y: 220; spacing: 22
            Repeater {
              model: [["RAM", "Usage", root.show(root.ram.used, 1) + " GB", "Total", root.show(root.ram.total, 1) + " GB"],
                ["Ethernet", "Download", root.speed((root.net.ethernet || {}).down), "Upload", root.speed((root.net.ethernet || {}).up)],
                ["Wi-Fi", "Download", root.speed((root.net.wifi || {}).down), "Upload", root.speed((root.net.wifi || {}).up)]]
              Item {
                id: line
                required property var modelData
                width: 504; height: 84
                Txt { text: line.modelData[0]; color: "#e2622a"; font.pixelSize: 14 }
                Rectangle { y: 22; width: parent.width; height: 1; color: "#7a2a0c" }
                Txt { y: 28; text: line.modelData[1]; font.pixelSize: 13; color: "#cfc6c0" }
                Txt { y: 48; text: line.modelData[2]; font.pixelSize: 19; font.weight: Font.DemiBold }
                Txt { x: 200; y: 28; text: line.modelData[3]; font.pixelSize: 13; color: "#cfc6c0" }
                Txt { x: 200; y: 48; text: line.modelData[4]; font.pixelSize: 19; font.weight: Font.DemiBold }
              }
            }
          }
        }
      }
    }

    // Right column, the same on every tab
    Rectangle {
      visible: root.sidebar
      x: 1282; y: 48; width: 318; height: 852
      gradient: Gradient { GradientStop { position: 0; color: "#532100" } GradientStop { position: 1; color: "#390f00" } }
      Column {
        x: 16; y: 18; spacing: 18
        SideCard {
          title: "Scenario Profile"
          onDetailsClicked: { root.tab = 1; root.scenarioTab = 0 }
          Column {
            width: 262; spacing: 12
            Repeater {
              model: [["Mode", root.modeName, 0], ["Fan", "Auto", 1]]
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
          onDetailsClicked: root.tab = 3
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
    Rectangle {
      x: root.sidebar ? 1238 : 1556; y: 48; width: 44; height: 36; color: "#8a3410"
      Txt { anchors.centerIn: parent; text: root.sidebar ? "»" : "«"; font.pixelSize: 20 }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.sidebar = !root.sidebar }
    }

    Rectangle {
      visible: root.notice !== ""
      anchors.horizontalCenter: parent.horizontalCenter; y: 836
      width: noticeText.implicitWidth + 48; height: 42; color: "#632903"; border.color: "#ff7a2a"
      Txt { id: noticeText; anchors.centerIn: parent; text: root.notice; font.pixelSize: 14 }
    }
  }
}
