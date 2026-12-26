import QtQuick
import QtQuick.Shapes

// Three-quarter gauge. fraction is 0..1; the arc runs from orange to red.
Item {
  id: root
  property real fraction: 0
  property string value: "–"
  property string unit: ""
  property string label: ""
  property bool needle: false
  property real shown: Math.max(0, Math.min(1, fraction))
  Behavior on shown { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
  readonly property real c: width / 2
  readonly property real r: Math.min(width, height) / 2 - (needle ? 4 : 12)
  readonly property real thick: Math.max(8, r * 0.17)

  Rectangle {
    visible: !root.needle
    width: 2 * (root.r - root.thick - 3); height: width; radius: width / 2; x: root.c - width / 2; y: x
    gradient: Gradient { GradientStop { position: 0; color: "#4a0508" } GradientStop { position: 0.45; color: "#1c0503" } GradientStop { position: 1; color: "#2a1503" } }
    opacity: 0.8
  }
  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    // Thin outer arcs left and right, or one inner echo on the dials
    ShapePath {
      strokeWidth: 2; strokeColor: "#6a2608"; fillColor: "transparent"
      PathAngleArc { centerX: root.c; centerY: root.c; radiusX: root.r + 8; radiusY: root.r + 8; startAngle: 135; sweepAngle: root.needle ? 0 : 90 }
      PathAngleArc { moveToStart: true; centerX: root.c; centerY: root.c; radiusX: root.r + 8; radiusY: root.r + 8; startAngle: 315; sweepAngle: root.needle ? 0 : 90 }
    }
    ShapePath {
      strokeWidth: 1; strokeColor: "#3a1505"; fillColor: "transparent"
      PathAngleArc { centerX: root.c; centerY: root.c; radiusX: root.r - 2; radiusY: root.r - 2; startAngle: 0; sweepAngle: 90 }
    }
    // Ticks where the arc hasn't got to
    ShapePath {
      strokeWidth: root.thick * 0.8; strokeColor: "#5a2408"; fillColor: "transparent"; capStyle: ShapePath.FlatCap
      strokeStyle: ShapePath.DashLine; dashPattern: [2.6 / (root.thick * 0.8), 2.6 / (root.thick * 0.8)]
      PathAngleArc { centerX: root.c; centerY: root.c; radiusX: root.r - root.thick / 2; radiusY: root.r - root.thick / 2; startAngle: 92 + 268 * root.shown; sweepAngle: Math.max(0, 268 * (1 - root.shown)) }
    }
    ShapePath {
      strokeWidth: root.needle ? root.r * 0.16 : 0; strokeColor: root.needle ? "#38200c" : "transparent"; fillColor: "transparent"; capStyle: ShapePath.FlatCap
      PathAngleArc { centerX: root.c; centerY: root.c; radiusX: root.r * 0.62; radiusY: root.r * 0.62; startAngle: 90; sweepAngle: 270 }
    }
    ShapePath {
      strokeWidth: root.needle ? root.r * 0.10 : 0; strokeColor: root.needle ? "#4a0a08" : "transparent"; fillColor: "transparent"; capStyle: ShapePath.FlatCap
      PathAngleArc { centerX: root.c; centerY: root.c; radiusX: root.r * 0.44; radiusY: root.r * 0.44; startAngle: 90; sweepAngle: 270 }
    }
  }
  // The coloured arc, and a wider, fainter copy as its glow. Filled shapes: a
  // stroke can't carry a gradient.
  Repeater {
    model: [[7, 0.10], [3.5, 0.18], [0, 1]]
    Shape {
      id: arc
      required property var modelData
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      visible: root.shown > 0.005
      opacity: modelData[1]
      ShapePath {
        strokeWidth: 0; strokeColor: "transparent"
        fillGradient: ConicalGradient {
          centerX: root.c; centerY: root.c; angle: -90
          GradientStop { position: 0; color: "#ff0d1c" }
          GradientStop { position: 0.45; color: "#ff0d1c" }
          GradientStop { position: 0.75; color: "#ff5a0e" }
          GradientStop { position: 1; color: "#ffa000" }
        }
        PathAngleArc { centerX: root.c; centerY: root.c; radiusX: root.r + arc.modelData[0]; radiusY: radiusX; startAngle: 90; sweepAngle: 270 * root.shown }
        PathAngleArc { moveToStart: false; centerX: root.c; centerY: root.c; radiusX: root.r - root.thick - arc.modelData[0]; radiusY: radiusX; startAngle: 90 + 270 * root.shown; sweepAngle: -270 * root.shown }
      }
    }
  }
  Shape {
    visible: root.needle
    width: 8; height: root.r * 0.78
    x: root.c - 4; y: root.c
    transformOrigin: Item.Top
    rotation: 270 * root.shown
    preferredRendererType: Shape.CurveRenderer
    ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: "#ff7a2a"; startX: 2; startY: 0; PathLine { x: 6; y: 0 } PathLine { x: 4.6; y: root.r * 0.78 } PathLine { x: 3.4; y: root.r * 0.78 } }
  }
  Column {
    visible: !root.needle
    anchors.centerIn: parent
    Txt { anchors.horizontalCenter: parent.horizontalCenter; text: root.value; font.pixelSize: root.r * 0.44; font.weight: Font.DemiBold }
    Txt { anchors.horizontalCenter: parent.horizontalCenter; text: root.unit; color: "#a19a95"; font.pixelSize: Math.max(11, root.r * 0.17) }
  }
  Txt { visible: root.label !== ""; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: root.width * 0.09; text: root.label; font.pixelSize: 13; color: "#e0d8d2" }
}
