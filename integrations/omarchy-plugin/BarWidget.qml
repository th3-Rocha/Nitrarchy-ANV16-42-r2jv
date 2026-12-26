import QtQuick
import QtQuick.Shapes
import Quickshell.Io
import qs.Commons
import qs.Ui

// The Nitrarchy N, flat and in the bar's own color. A click opens the panel,
// another one closes it.
BarWidget {
  id: root
  moduleName: "rocha.nitrarchy"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Same outline as the 3D logo, with y pointing up.
  property var points: []
  readonly property var box: {
    var xs = points.map(function(p) { return p[0] }), ys = points.map(function(p) { return p[1] })
    return points.length ? { left: Math.min.apply(null, xs), right: Math.max.apply(null, xs), bottom: Math.min.apply(null, ys), top: Math.max.apply(null, ys) }
                         : { left: 0, right: 1, bottom: 0, top: 1 }
  }
  function takeLogo(text) {
    try {
      var data = JSON.parse(text)
      if (Array.isArray(data.points) && data.points.length > 2 && data.points.length <= 64) points = data.points
    } catch (e) { console.warn("nitrarchy: bad logo file") }
  }
  FileView {
    path: Qt.resolvedUrl("logo.json").toString().replace("file://", "")
    onLoaded: root.takeLogo(text())
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    labelVisible: false
    hasVisualContent: true
    fixedWidth: root.vertical ? -1 : Style.bar.iconSlot
    fixedHeight: root.vertical ? Style.bar.iconSlot : -1
    tooltipText: "Nitrarchy"
    onPressed: function(mouseButton) { root.bar.run("omarchy-shell shell toggle rocha.nitrarchy '{}'") }

    // The N is narrow, so it uses the whole icon canvas to weigh as much as
    // its wider neighbours.
    Shape {
      id: mark
      readonly property real unit: height / (root.box.top - root.box.bottom)
      height: Style.bar.iconCanvas
      width: (root.box.right - root.box.left) * unit
      anchors.centerIn: parent
      scale: button.pressScale
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeWidth: -1
        fillColor: button.foreground
        PathPolyline {
          path: root.points.concat(root.points.slice(0, 1)).map(function(p) {
            return Qt.point((p[0] - root.box.left) * mark.unit, (root.box.top - p[1]) * mark.unit)
          })
        }
      }
    }
  }
}
