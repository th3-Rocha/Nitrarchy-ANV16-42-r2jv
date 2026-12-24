import QtQuick
import Quickshell
import Quickshell.Io

// Window that hosts the panel. The status reader runs only while it is open.
Item {
  id: root
  property var shell: null
  property bool closingFromHost: false
  property var logo: ({ depth: 4, points: [] })

  function open(payloadJson) {
    var wanted = {}
    try { wanted = JSON.parse(String(payloadJson || "{}")) || {} } catch (e) { }
    if (typeof wanted.tab === "number" && wanted.tab >= 0 && wanted.tab < view.tabs.length) view.tab = Math.floor(wanted.tab)
    if (typeof wanted.mode === "string") setMode(wanted.mode)
    if (window.visible) view.forceActiveFocus()
    else floatRule.running = true
  }
  // Opens floating instead of tiled. The rule
  // lives in the running session only; the window opens once it is in place.
  Process {
    id: floatRule
    command: ["hyprctl", "eval", 'hl.window_rule({ name = "nitrarchy", match = { title = "^Nitrarchy$", class = "^org.quickshell$" }, float = true, center = true, size = { ' + window.implicitWidth + ', ' + window.implicitHeight + ' } })']
    onExited: root.show()
  }
  function show() {
    window.visible = true
    view.forceActiveFocus()
  }
  function close() {
    closingFromHost = true
    window.visible = false
    closingFromHost = false
  }
  function requestClose() {
    if (shell && typeof shell.hide === "function") shell.hide("rocha.nitrarchy")
    else window.visible = false
  }

  function takeLogo(text) {
    try {
      var data = JSON.parse(text)
      if (Array.isArray(data.points) && data.points.length > 2 && data.points.length <= 64) logo = data
    } catch (e) { console.warn("nitrarchy: bad logo file") }
  }
  FileView {
    path: Qt.resolvedUrl("logo.local.json").toString().replace("file://", "")
    printErrors: false
    onLoaded: root.takeLogo(text())
    onLoadFailed: publicLogo.path = Qt.resolvedUrl("logo.json").toString().replace("file://", "")
  }
  FileView { id: publicLogo; onLoaded: root.takeLogo(text()) }

  Process {
    running: window.visible
    command: ["python3", Qt.resolvedUrl("nitro-status.py").toString().replace("file://", "")]
    stdout: SplitParser {
      onRead: function(line) {
        try { view.status = JSON.parse(line) } catch (e) { console.warn("nitrarchy: bad status line") }
      }
    }
  }

  // Power modes go through Omarchy's own command, the same one its power menu
  // uses, so both always agree. No root, and no direct write to the hardware.
  readonly property var ppdNames: ({ "low-power": "power-saver", "balanced": "balanced", "performance": "performance" })
  function setMode(profile) {
    if (setProc.running || !ppdNames[profile] || profile === view.status.profile) return
    setProc.wanted = profile
    setProc.command = ["omarchy-powerprofiles-set", view.status.ac === false ? "battery" : "ac", ppdNames[profile]]
    setProc.running = true
  }
  Process {
    id: setProc
    property string wanted: ""
    onExited: function(code) {
      if (code !== 0) { view.say("Omarchy could not change the power mode."); return }
      profileFile.reload()
    }
  }
  // Read back what the firmware really took, without waiting for the reader.
  FileView {
    id: profileFile
    path: "/sys/firmware/acpi/platform_profile"
    onLoaded: {
      var now = text().trim()
      if (!setProc.wanted || !now) return
      view.status = Object.assign({}, view.status, { profile: now })
      if (now !== setProc.wanted) view.say("The laptop kept its current power mode.")
      setProc.wanted = ""
    }
  }

  FloatingWindow {
    id: window
    visible: false
    title: "Nitrarchy"
    color: "#0a0301"
    readonly property real fit: screen ? Math.min(1440, screen.width * 0.86, screen.height * 0.86 * 16 / 9) : 1280
    implicitWidth: Math.round(fit)
    implicitHeight: Math.round(fit * 9 / 16)
    minimumSize: Qt.size(380, 360)
    onVisibleChanged: if (!visible && !root.closingFromHost && root.shell && typeof root.shell.hide === "function") root.shell.hide("rocha.nitrarchy")

    NitroView {
      id: view
      anchors.fill: parent
      logo: root.logo
      live: window.visible
      onCloseRequested: root.requestClose()
      onModeRequested: function(profile) { root.setMode(profile) }
    }
  }
}
