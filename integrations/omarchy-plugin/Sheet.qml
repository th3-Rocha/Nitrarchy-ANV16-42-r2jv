import QtQuick

// Window inside the panel: the Scenario Manager, the app picker, Quick
// Cleanup and System Info.
Rectangle {
  id: root
  property var view
  readonly property string kind: view.sheet
  readonly property string title: ({ profiles: "Scenario Manager", apps: "App Shortcut", cleanup: "Quick Cleanup", system: "System Info", calibration: "Battery Calibration" })[kind] || ""
  visible: kind !== ""
  color: "#b0000000"
  // Nothing behind it may be clicked or scrolled.
  MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: root.view.closeSheet(); onWheel: function(wheel) { wheel.accepted = true } }

  Frame {
    anchors.centerIn: parent
    width: Math.min(560, parent.width - 32); height: Math.min(parent.height - 32, 76 + (content.item ? content.item.implicitHeight : 0) + 28)
    fill: "#f8120602"
    MouseArea { anchors.fill: parent }
    Txt { x: 28; y: 26; text: root.title; color: "#e2622a"; font.pixelSize: 17 }
    Txt { anchors.right: parent.right; anchors.rightMargin: 28; y: 26; text: "✕"; font.pixelSize: 16; MouseArea { anchors.fill: parent; anchors.margins: -10; cursorShape: Qt.PointingHandCursor; onClicked: root.view.closeSheet() } }
    Rectangle { x: 28; y: 58; width: parent.width - 56; height: 1; color: "#7a2a0c" }
    Loader {
      id: content
      x: 28; y: 76; width: parent.width - 56; height: parent.height - 76 - 28
      sourceComponent: root.kind === "profiles" ? profiles : root.kind === "apps" ? apps : root.kind === "cleanup" ? cleanup : root.kind === "system" ? system : root.kind === "calibration" ? calibration : null
    }
  }

  Component {
    id: profiles
    Item {
      implicitHeight: 130 + root.view.settings.profiles.length * 48
      Column {
        width: parent.width; spacing: 10
        Txt { width: parent.width; wrapMode: Text.WordWrap; color: "#a19a95"; font.pixelSize: 13; text: "Save the mode and fans in use now, then switch to them with one click." }
        Row {
          spacing: 10
          SearchField {
            id: name
            width: content.width - 130; hint: "Name"; limit: 24
            function save() { if (root.view.saveProfile(text)) text = "" }
            onAccepted: save(); onEscaped: root.view.closeSheet()
          }
          PushButton { objectName: "saveProfile"; width: 120; height: 36; text: "Save"; enabled: name.text.trim() !== ""; onClicked: name.save() }
        }
        ListView {
          width: parent.width; height: Math.min(contentHeight, content.height - y); clip: true; spacing: 4
          boundsBehavior: Flickable.StopAtBounds
          model: root.view.settings.profiles
          delegate: Rectangle {
            id: entry
            required property int index
            required property var modelData
            width: ListView.view.width; height: 44; color: hover.hovered ? "#381504" : "#1c0a03"
            border.width: root.view.profileName === modelData.name ? 1 : 0; border.color: "#ff7a2a"
            HoverHandler { id: hover }
            Txt { x: 12; y: 5; width: parent.width - 150; elide: Text.ElideRight; text: entry.modelData.name; font.pixelSize: 14; font.weight: Font.DemiBold }
            Txt { x: 12; y: 25; text: root.view.describe(entry.modelData); color: "#a19a95"; font.pixelSize: 12 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.view.applyProfile(entry.modelData) }
            TextLink { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: "Delete"; font.pixelSize: 13; onClicked: root.view.removeProfile(entry.index) }
          }
        }
      }
    }
  }

  Component {
    id: apps
    Item {
      implicitHeight: 480
      Component.onCompleted: search.grab()
      SearchField { id: search; width: parent.width - (remove.visible ? 130 : 0); hint: "Search apps"; onEscaped: root.view.closeSheet(); onAccepted: if (list.count) root.view.setApp(list.model[0].id) }
      PushButton { id: remove; visible: root.view.settings.apps[root.view.appSlot] !== ""; anchors.right: parent.right; width: 120; height: 36; text: "Remove"; onClicked: root.view.setApp("") }
      ListView {
        id: list
        y: 48; width: parent.width; height: parent.height - 48; clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.view.apps.filter(function(app) { return app.name.toLowerCase().indexOf(search.text.trim().toLowerCase()) >= 0 })
        delegate: Rectangle {
          id: app
          required property var modelData
          width: ListView.view.width; height: 44; color: appMouse.containsMouse ? "#381504" : "transparent"
          Image { x: 8; y: 6; width: 32; height: 32; sourceSize: Qt.size(64, 64); source: app.modelData.icon; asynchronous: true }
          Txt { x: 54; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 64; elide: Text.ElideRight; text: app.modelData.name; font.pixelSize: 14 }
          MouseArea { id: appMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.view.setApp(app.modelData.id) }
        }
      }
    }
  }

  Component {
    id: cleanup
    Item {
      id: cleaner
      // Everything that can go is ticked at first; what the person unticks stays.
      property var kept: ({})
      readonly property var chosen: root.view.cleanupItems.filter(function(item) { return !item.busy && !kept[item.id] })
      readonly property real total: chosen.reduce(function(sum, item) { return sum + item.size }, 0)
      implicitHeight: 150 + Math.max(1, root.view.cleanupItems.length) * 40
      Column {
        width: parent.width; spacing: 10
        Txt { width: parent.width; wrapMode: Text.WordWrap; color: "#a19a95"; font.pixelSize: 13; text: "These are temporary files that programs create again when they need them. Your own files and the trash are never touched." }
        Txt { visible: root.view.cleanupItems.length === 0; text: "Nothing to clean."; font.pixelSize: 14 }
        Repeater {
          model: root.view.cleanupItems
          Item {
            id: item
            required property var modelData
            readonly property bool on: !modelData.busy && !cleaner.kept[modelData.id]
            width: content.width; height: 30; opacity: modelData.busy ? 0.55 : 1
            Rectangle { y: 7; width: 16; height: 16; color: "transparent"; border.width: 2; border.color: "#b8480f"; Rectangle { visible: item.on; anchors.centerIn: parent; width: 8; height: 8; color: "#ff7a2a" } }
            Txt { x: 30; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 120; elide: Text.ElideRight; text: item.modelData.name + (item.modelData.busy ? " (close it first)" : ""); font.pixelSize: 14 }
            Txt { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: root.view.bytes(item.modelData.size); color: "#a19a95"; font.pixelSize: 14 }
            MouseArea { anchors.fill: parent; enabled: !item.modelData.busy; cursorShape: Qt.PointingHandCursor; onClicked: { var next = Object.assign({}, cleaner.kept); next[item.modelData.id] = item.on; cleaner.kept = next } }
          }
        }
        Row {
          anchors.right: parent.right; spacing: 12
          PushButton { width: 120; text: "Cancel"; onClicked: root.view.closeSheet() }
          PushButton {
            objectName: "confirmCleanup"
            width: 210; strong: true; enabled: cleaner.chosen.length > 0 && !root.view.cleaning
            text: root.view.cleaning ? "Cleaning..." : "Delete " + root.view.bytes(cleaner.total)
            onClicked: root.view.clean(cleaner.chosen.map(function(item) { return item.id }))
          }
        }
      }
    }
  }

  Component {
    id: calibration
    Item {
      id: cycle
      readonly property string phase: root.view.settings.calibration || ""
      readonly property var steps: [["charge", "Charge to 100% with the charger in."], ["drain", "Unplug it and use the laptop until 10%."], ["recharge", "Plug it in and leave it until 100%."]]
      implicitHeight: list.height
      Column {
        id: list
        width: parent.width; spacing: 14
        Txt { width: parent.width; wrapMode: Text.WordWrap; color: "#a19a95"; font.pixelSize: 13; text: "One full cycle, so the battery percentage is accurate again. It takes several hours, and you can keep using the laptop. You get a notification at each step, and the 80% limit comes back at the end." }
        Repeater {
          model: cycle.steps
          Row {
            required property int index
            required property var modelData
            readonly property bool now: cycle.phase === modelData[0]
            spacing: 14
            Txt { text: parent.index + 1; color: parent.now ? "#ff7a2a" : "#8a8079"; font.weight: Font.DemiBold }
            Txt { text: parent.modelData[1]; color: parent.now || cycle.phase === "" ? "#ffffff" : "#8a8079"; font.pixelSize: 14 }
          }
        }
        Txt { visible: !root.view.limitKnown; width: parent.width; wrapMode: Text.WordWrap; color: "#ffb02e"; font.pixelSize: 13; text: "The 80% limit needs a setup step first. See the Nitrarchy guide." }
        Row {
          anchors.right: parent.right; spacing: 12
          PushButton { width: 120; text: "Close"; onClicked: root.view.closeSheet() }
          PushButton {
            objectName: "calibrate"
            width: 210; strong: true; enabled: root.view.limitKnown || cycle.phase !== ""
            text: cycle.phase ? "Stop Calibration" : "Start Calibration"
            onClicked: { var stop = cycle.phase !== ""; root.view.ask("calibrate", null, stop ? "stop" : "start") }
          }
        }
      }
    }
  }

  Component {
    id: system
    Item {
      implicitHeight: 34 * rows.count
      Column {
        width: parent.width
        Repeater {
          id: rows
          model: root.view.checkup.system || []
          Item {
            required property var modelData
            width: content.width; height: 34
            Txt { text: parent.modelData[0]; color: "#a19a95"; font.pixelSize: 14 }
            Txt { anchors.right: parent.right; width: parent.width - 130; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; text: parent.modelData[1]; font.pixelSize: 14 }
          }
        }
      }
    }
  }
}
