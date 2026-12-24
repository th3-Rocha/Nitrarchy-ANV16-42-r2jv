import QtQuick
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "rocha.nitrarchy"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F04C5}"
    tooltipText: "Nitrarchy"
    onPressed: function(mouseButton) { root.bar.run("omarchy-shell shell toggle rocha.nitrarchy '{}'") }
  }
}
