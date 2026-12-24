import QtQuick
import QtQuick.Shapes

// History of one or two values, 0..100, newest on the right.
Item {
  id: root
  property var temps: []
  property var usages: []
  property int slots: 60
  function line(values, close) {
    var out = [], first = slots - values.length
    for (var i = 0; i < values.length; i++)
      out.push(Qt.point((first + i) / (slots - 1) * width, height * (1 - Math.max(0, Math.min(100, values[i])) / 100)))
    if (close && out.length) {
      out.push(Qt.point(width, height))
      out.push(Qt.point(first / (slots - 1) * width, height))
    }
    return out
  }
  Rectangle { anchors.fill: parent; color: "#120602" }
  Repeater {
    model: 9
    Rectangle { required property int index; width: root.width; height: 1; y: (index + 1) * root.height / 10; color: "#2c1206" }
  }
  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: "#40ff0d1c"; PathPolyline { path: root.line(root.temps, true) } }
    ShapePath { strokeWidth: 2; strokeColor: "#ff1a2b"; fillColor: "transparent"; PathPolyline { path: root.line(root.temps, false) } }
    ShapePath { strokeWidth: 2; strokeColor: "#ffa000"; fillColor: "transparent"; PathPolyline { path: root.line(root.usages, false) } }
  }
}
