import QtQuick

// Battery, storage and memory at a glance, plus Quick Cleanup.
Flickable {
  id: root
  property var view
  property real margin: 40
  property real inner: 800
  property real handle: 0
  readonly property var data_: view.checkup
  readonly property bool wide: inner >= 860
  readonly property real cardWidth: wide ? inner * 0.66 : inner
  // Card: when it was last checked. Empty until its button is pressed.
  property var checkedAt: ({})
  function check(ids) {
    var next = Object.assign({}, checkedAt)
    ids.forEach(function(id) { next[id] = Qt.formatDateTime(new Date(), "yyyy-MM-dd hh:mm") })
    checkedAt = next
    view.toolRequested(["checkup"])
  }
  readonly property var good: ({
    battery: !(battery.health < 80) && !(battery.temp >= 50),
    storage: !(storage.usage >= 90) && !(storage.temp >= 70),
    ram: !(ram.usage >= 90)
  })
  readonly property var battery: data_.battery || ({})
  readonly property var storage: data_.storage || ({})
  readonly property var ram: data_.ram || ({})
  readonly property real releasable: view.cleanupItems.reduce(function(sum, item) { return sum + (item.busy ? 0 : item.size) }, 0)

  contentHeight: body.y + body.height + 24
  boundsBehavior: Flickable.StopAtBounds
  clip: true

  Txt { x: root.margin; y: 24; text: "Checkup"; font.weight: Font.DemiBold }
  TextLink { x: root.margin + root.inner - width - root.handle; y: 24; text: "System Info  ›"; onClicked: root.view.openSheet("system") }

  Column {
    id: body
    x: root.margin; y: 58; width: root.inner; spacing: 16
    Row {
      spacing: 20
      PushButton { id: all; objectName: "checkupAll"; width: 200; height: 60; text: "Checkup All"; onClicked: root.check(["battery", "storage", "ram"]) }
      Txt { width: root.inner - all.width - 20; anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.WordWrap; color: "#a19a95"; font.pixelSize: 13; text: "Checks the health of the battery, storage and RAM." }
    }
    Repeater {
      model: ["battery", "storage", "ram"]
      Flow {
        id: line
        required property string modelData
        readonly property bool done: root.checkedAt[modelData] !== undefined
        readonly property bool fine: root.good[modelData]
        width: root.inner; spacing: 16
        Frame {
          width: root.cardWidth; height: line.modelData === "battery" ? 236 : 172
          Txt {
            x: 28; y: 24; width: parent.width - 56; elide: Text.ElideRight; color: "#e2622a"; font.pixelSize: 16
            text: line.modelData === "battery" ? "Battery" : line.modelData === "ram" ? "RAM" : root.storage.model || "Storage"
          }
          Rectangle { x: 28; y: 50; width: parent.width - 56; height: 1; color: "#7a2a0c" }
          Column {
            x: 28; y: 64; spacing: 8
            Txt { text: !line.done ? "Unchecked" : line.fine ? "Good" : "Needs attention"; color: !line.done ? "#8a8079" : line.fine ? "#5fd38a" : "#ffb02e"; font.pixelSize: 20; font.weight: Font.DemiBold }
            PushButton { width: 130; height: 30; text: "Check"; onClicked: root.check([line.modelData]) }
            Txt { text: "Last checked: " + (root.checkedAt[line.modelData] || "–"); color: "#8a8079"; font.pixelSize: 12 }
          }
          Rectangle { x: parent.width * 0.5 - 14; y: 66; width: 1; height: parent.height - 92; color: "#7a2a0c" }
          Column {
            id: facts
            x: parent.width * 0.5; y: 66; width: parent.width * 0.5 - 28; spacing: 8
            Txt { text: line.modelData === "battery" ? "Battery Power" : line.modelData === "ram" ? "RAM Usage" : "This system"; font.pixelSize: 13 }
            Meter { width: parent.width; fraction: root.view.part(line.modelData === "battery" ? root.battery.level : line.modelData === "ram" ? root.ram.usage : root.storage.usage, 100) }
            Txt {
              width: parent.width; wrapMode: Text.WordWrap; color: "#a19a95"; font.pixelSize: 13
              text: line.modelData === "battery" ? root.view.show(root.battery.level) + "%"
                : line.modelData === "ram" ? root.view.show(root.ram.usage) + "%, " + root.view.show(root.ram.used, 1) + " of " + root.view.show(root.ram.total, 1) + " GB"
                : root.view.show(root.storage.free) + " GB free, " + root.view.show(root.storage.total) + " GB total. " + root.view.show(root.storage.temp) + "°C"
            }
            Repeater {
              model: line.modelData === "battery" ? [["Temperature", root.view.show(root.battery.temp) + "°C"], ["Cycle count", root.view.show(root.battery.cycles)], ["Health", root.view.show(root.battery.health) + "%"]] : []
              Item {
                required property var modelData
                width: facts.width; height: 18
                Txt { text: parent.modelData[0]; font.pixelSize: 13 }
                Txt { anchors.right: parent.right; text: parent.modelData[1]; color: "#a19a95"; font.pixelSize: 13 }
              }
            }
          }
        }
        Rectangle {
          visible: line.modelData !== "ram"
          width: root.wide ? root.inner - root.cardWidth - 16 : root.inner; height: 172; color: "#e02a1000"
          Column {
            x: 24; y: 24; spacing: 14
            Txt { text: line.modelData === "battery" ? "Optimize Battery" : "Optimize Storage Space"; font.pixelSize: 14 }
            PushButton {
              objectName: line.modelData === "battery" ? "" : "quickCleanup"
              width: 210; text: line.modelData === "battery" ? "Battery Calibration" : "Quick Cleanup"
              onClicked: root.view.openSheet(line.modelData === "battery" ? "calibration" : "cleanup")
            }
            TextLink { visible: line.modelData === "battery"; text: "Battery & Charge  ›"; onClicked: root.view.tab = 2 }
            Txt {
              visible: line.modelData !== "battery"
              color: "#a19a95"; font.pixelSize: 13; text: root.view.bytes(root.releasable) + " can be freed"
            }
          }
        }
      }
    }
  }
}
