import QtQuick
import QtQuick.Shapes

// Dark panel. "flat" is a plain box with hatch marks and corner details;
// "left" and "right" are the Home panels, with a lit notch facing the logo.
Item {
  id: root
  property string kind: "flat"
  property bool hatch: true
  property color fill: "#e6040100"
  property color line: "#5a2408"
  readonly property bool home: kind !== "flat"
  readonly property real cut: home ? 18 : 0
  readonly property real notch: 20
  readonly property real notchTop: height * (kind === "left" ? 0.44 : 0.28)
  readonly property real notchBottom: height * (kind === "left" ? 0.82 : 0.71)
  default property alias content: inner.data

  // Outline for the right-hand panel; the left one is its mirror.
  function outline() {
    var w = width, h = height, c = cut, n = notch, t = notchTop, b = notchBottom
    if (!home) return [Qt.point(0, 0), Qt.point(w, 0), Qt.point(w, h), Qt.point(0, h), Qt.point(0, 0)]
    var p = [[0, 0], [w - c, 0], [w, c], [w, h - 2 * c], [w - 2 * c, h], [0, h], [0, b], [n, b - n * 1.3], [n, t + n * 1.3], [0, t], [0, 0]]
    return p.map(function(a) { return Qt.point(kind === "left" ? w - a[0] : a[0], a[1]) })
  }
  function bracket() {
    var n = notch, t = notchTop, b = notchBottom
    return [[0, t - 14], [0, t], [n, t + n * 1.3], [n, b - n * 1.3], [0, b], [0, b + 14]].map(function(a) { return Qt.point(kind === "left" ? width - a[0] : a[0], a[1]) })
  }

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: root.home ? 1.6 : 1; strokeColor: root.home ? "#7a2f0a" : "#2a1006"; fillColor: root.fill
      PathPolyline { path: root.outline() }
    }
    // Corner marks of the flat box
    ShapePath {
      strokeWidth: root.home ? 0 : 1.4; strokeColor: root.home ? "transparent" : "#7a2f0a"; fillColor: "transparent"
      startX: root.width - 20; startY: 7
      PathLine { x: root.width - 7; y: 7 }
      PathLine { x: root.width - 7; y: 34 }
      PathMove { x: 6; y: root.height - 7 }
      PathLine { x: 94; y: root.height - 7 }
    }
    ShapePath {
      strokeWidth: 0; strokeColor: "transparent"; fillColor: root.hatch ? "#5a2408" : "transparent"
      startX: 14; startY: root.height - 7
      PathLine { x: 14; y: root.height - 13 }
      PathLine { x: 36; y: root.height - 13 }
      PathLine { x: 44; y: root.height - 7 }
      PathMove { x: root.width - 46; y: root.height - 5 }
      PathLine { x: root.width - 5; y: root.height - 34 }
      PathLine { x: root.width - 5; y: root.height - 20 }
      PathLine { x: root.width - 27; y: root.height - 5 }
    }
    // Lit notch: two soft strokes for the glow, one sharp
    ShapePath { strokeWidth: root.home ? 11 : 0; strokeColor: root.home ? "#20ff6a1a" : "transparent"; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathPolyline { path: root.bracket() } }
    ShapePath { strokeWidth: root.home ? 6 : 0; strokeColor: root.home ? "#38ff6a1a" : "transparent"; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathPolyline { path: root.bracket() } }
    ShapePath { strokeWidth: root.home ? 2.6 : 0; strokeColor: root.home ? "#ff7a2a" : "transparent"; fillColor: "transparent"; joinStyle: ShapePath.MiterJoin; PathPolyline { path: root.bracket() } }
  }

  // Slanted marks fading in, then a solid wedge and a thin line.
  Item {
    visible: root.hatch
    x: root.home ? (root.kind === "left" ? root.width * 0.42 : 8) : 7; y: root.home ? -7 : 5
    width: root.width * 0.5; height: 7
    Shape {
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeWidth: 0; strokeColor: "transparent"; fillColor: root.home ? "#ff8a2a" : "#7a2f0a"
        startX: 128; startY: 0
        PathLine { x: 160; y: 0 }
        PathLine { x: 153; y: 7 }
        PathLine { x: 121; y: 7 }
      }
      ShapePath { strokeWidth: 1.2; strokeColor: root.home ? "#a8430f" : "#6a2608"; fillColor: "transparent"; startX: 158; startY: 0.6; PathLine { x: Math.max(160, Math.min(220, root.width * 0.5)); y: 0.6 } }
    }
    Repeater {
      model: 14
      Shape {
        required property int index
        x: 8 + index * 8; width: 10; height: 7
        ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: Qt.rgba(0.85, 0.36, 0.1, 0.12 + index * (root.home ? 0.05 : 0.03)); startX: 6; startY: 0; PathLine { x: 9; y: 0 } PathLine { x: 3; y: 7 } PathLine { x: 0; y: 7 } }
      }
    }
  }
  Item { id: inner; anchors.fill: parent }
}
