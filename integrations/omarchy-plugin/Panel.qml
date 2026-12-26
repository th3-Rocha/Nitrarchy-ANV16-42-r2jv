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
    window.visible = true
    view.forceActiveFocus()
    view.askTools()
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

  // nitro-mode.py goes through Omarchy's own command, like its power menu, and
  // writes only the Acer mode that command doesn't know. No root.
  function setMode(profile) {
    // Asking for the mode already shown is fine: what is shown can be a moment old.
    if (setProc.running || !view.modeAvailable(profile)) return
    setProc.wanted = profile
    setProc.command = ["python3", Qt.resolvedUrl("nitro-mode.py").toString().replace("file://", ""), "set", profile === "low-power" ? "eco" : profile]
    setProc.running = true
  }
  Process {
    id: setProc
    property string wanted: ""
    onExited: function(code) {
      if (code !== 0) { view.say("Could not change the power mode."); return }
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
      if (view.mode !== setProc.wanted) view.say("The laptop kept its current power mode.")
      setProc.wanted = ""
    }
  }

  // While one change runs, the newest one waits; a slider sends several.
  function setFans(cpu, gpu) {
    if (fanProc.running) { fanProc.next = [cpu, gpu]; return }
    fanProc.command = ["python3", Qt.resolvedUrl("nitro-fan.py").toString().replace("file://", ""), "set", cpu, gpu]
    fanProc.running = true
  }
  Process {
    id: fanProc
    property var next: null
    onExited: function(code) {
      if (!next) {
        // 3: sent, but the laptop still reports something else.
        if (code !== 0) { view.fanWanted = null; view.say(code === 3 ? "The laptop did not confirm the fan change." : "Could not change the fans.") }
        return
      }
      var waiting = next
      next = null
      Qt.callLater(root.setFans, waiting[0], waiting[1])
    }
  }

  // The smaller tools, one at a time and in order.
  property var toolQueue: []
  function runTool(args) {
    toolQueue = toolQueue.concat([args])
    nextTool()
  }
  function nextTool() {
    if (toolProc.running || !toolQueue.length) return
    toolProc.args = toolQueue[0]
    toolQueue = toolQueue.slice(1)
    toolProc.command = ["python3", Qt.resolvedUrl("nitro-tools.py").toString().replace("file://", "")].concat(toolProc.args)
    toolProc.running = true
  }
  Process {
    id: toolProc
    property var args: []
    stdout: StdioCollector { id: toolOut }
    onExited: {
      var answer = null
      try { answer = JSON.parse(toolOut.text) } catch (e) { console.warn("nitrarchy: no answer from nitro-tools " + args[0]) }
      view.toolDone(args, answer)
      Qt.callLater(root.nextTool)
    }
  }

  readonly property var installedApps: window.visible ? DesktopEntries.applications.values.filter(function(app) { return !app.noDisplay }).map(function(app) {
    return { id: app.id, name: app.name, icon: app.icon ? Quickshell.iconPath(app.icon, true) : "" }
  }).sort(function(a, b) { return a.name.localeCompare(b.name) }) : []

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
      apps: root.installedApps
      onCloseRequested: root.requestClose()
      onModeRequested: function(profile) { root.setMode(profile) }
      onFansRequested: function(cpu, gpu) { root.setFans(cpu, gpu) }
      onToolRequested: function(args) { root.runTool(args) }
      onAppRequested: function(id) { Quickshell.execDetached(["uwsm-app", "--", "gtk-launch", id + ".desktop"]) }
      onUpdateRequested: Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation", "omarchy-update"])
    }
  }
}
