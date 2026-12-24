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
  readonly property real r: Math.min(width, height) / 2 - 8

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: 1.5; strokeColor: "#7a2f0a"; fillColor: "transparent"
      PathAngleArc { centerX: root.width / 2; centerY: root.height / 2; radiusX: root.r + 5; radiusY: root.r + 5; startAngle: 90; sweepAngle: 270 }
    }
    ShapePath {
      strokeWidth: 9; strokeColor: "#4a1b05"; fillColor: "transparent"; capStyle: ShapePath.FlatCap
      strokeStyle: ShapePath.DashLine; dashPattern: [0.22, 0.3]
      PathAngleArc { centerX: root.width / 2; centerY: root.height / 2; radiusX: root.r - 6; radiusY: root.r - 6; startAngle: 90; sweepAngle: 270 }
    }
  }
  // The coloured arc is cut into slices: a stroke can't carry a gradient.
  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    visible: root.shown > 0.005
    ShapePath {
      strokeWidth: 0; strokeColor: "transparent"
      fillGradient: ConicalGradient {
        centerX: root.width / 2; centerY: root.height / 2; angle: -90
        GradientStop { position: 0; color: "#ff0d1c" }
        GradientStop { position: 0.3; color: "#ff0d1c" }
        GradientStop { position: 1; color: "#ff8900" }
      }
      PathAngleArc { centerX: root.width / 2; centerY: root.height / 2; radiusX: root.r; radiusY: root.r; startAngle: 90; sweepAngle: 270 * root.shown }
      PathAngleArc { moveToStart: false; centerX: root.width / 2; centerY: root.height / 2; radiusX: root.r - 13; radiusY: root.r - 13; startAngle: 90 + 270 * root.shown; sweepAngle: -270 * root.shown }
    }
  }
  Rectangle {
    visible: root.needle
    width: 3; height: root.r * 0.8; radius: 1.5; color: "#ff7a2a"; antialiasing: true
    x: root.width / 2 - 1.5; y: root.height / 2
    transformOrigin: Item.Top
    rotation: 270 * root.shown
  }
  Column {
    visible: !root.needle
    anchors.centerIn: parent
    Txt { anchors.horizontalCenter: parent.horizontalCenter; text: root.value; font.pixelSize: root.r * 0.5; font.weight: Font.DemiBold }
    Txt { anchors.horizontalCenter: parent.horizontalCenter; text: root.unit; color: "#9a8a80"; font.pixelSize: 13 }
  }
  Txt { visible: root.label !== ""; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: -6; text: root.label; font.pixelSize: 14 }
}
