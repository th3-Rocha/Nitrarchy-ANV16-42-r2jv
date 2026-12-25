import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "rocha.focus"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string script: Qt.resolvedUrl("focus.sh").toString().replace("file://", "")
  // The monitor this bar is on is the one that stays on.
  readonly property string monitorName: {
    var window = root.QsWindow.window
    var monitor = window && window.screen ? Hyprland.monitorFor(window.screen) : Hyprland.focusedMonitor
    return monitor ? monitor.name : ""
  }
  property bool focusOn: false

  function readState(text) {
    var session = String(text || "").split("\t")[0].trim()
    root.focusOn = session !== "" && session === Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
  }

  FileView {
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/nitrarchy/focus"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.readState(text())
    onLoadFailed: root.readState("")
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    active: root.focusOn
    text: root.focusOn ? "󰊖" : "󱤙"
    tooltipText: root.focusOn ? "Game Focus is on. Click to bring the other monitors back"
                              : "Game Focus: keep only this monitor on"
    onPressed: function(mouseButton) {
      if (root.monitorName) root.bar.run(Util.shellQuote(root.script) + " toggle " + Util.shellQuote(root.monitorName))
    }
  }
}
