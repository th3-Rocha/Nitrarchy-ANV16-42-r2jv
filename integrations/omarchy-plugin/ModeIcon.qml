import QtQuick
import QtQuick.Shapes

// Line icons of the mode and fan buttons, drawn on a 56 x 48 grid.
Item {
  id: root
  property string name: ""
  property color color: "#ffffff"
  implicitWidth: 56; implicitHeight: 48

  component Lines: ShapePath { strokeColor: root.color; strokeWidth: 3.4; fillColor: "transparent"; capStyle: ShapePath.FlatCap; joinStyle: ShapePath.MiterJoin }
  component Solid: ShapePath { strokeColor: "transparent"; strokeWidth: 0; fillColor: root.color }
  component Icon: Shape { width: 56; height: 48; preferredRendererType: Shape.CurveRenderer }

  Icon { // moon and stars in a rounded frame
    visible: root.name === "quiet"
    Lines { startX: 14; startY: 4; PathLine { x: 42; y: 4 } PathQuad { x: 54; y: 24; controlX: 52; controlY: 6 } PathQuad { x: 42; y: 44; controlX: 52; controlY: 42 } PathLine { x: 14; y: 44 } PathQuad { x: 2; y: 24; controlX: 4; controlY: 42 } PathQuad { x: 14; y: 4; controlX: 4; controlY: 6 } }
    Solid { startX: 27; startY: 11; PathArc { x: 40; y: 31; radiusX: 13.5; radiusY: 13.5; useLargeArc: true; direction: PathArc.Counterclockwise } PathArc { x: 27; y: 11; radiusX: 14; radiusY: 14 } }
    Solid { startX: 38; startY: 11; PathLine { x: 39.6; y: 15.4 } PathLine { x: 44; y: 17 } PathLine { x: 39.6; y: 18.6 } PathLine { x: 38; y: 23 } PathLine { x: 36.4; y: 18.6 } PathLine { x: 32; y: 17 } PathLine { x: 36.4; y: 15.4 } }
  }
  Icon { // nested triangles pointing down
    visible: root.name === "balanced"
    Lines { startX: 3; startY: 4; PathLine { x: 53; y: 4 } PathLine { x: 28; y: 28 } PathLine { x: 3; y: 4 } PathLine { x: 10; y: 4 } }
    Solid { startX: 18; startY: 9; PathLine { x: 38; y: 9 } PathLine { x: 28; y: 19 } }
    Lines { strokeWidth: 4; startX: 6; startY: 17; PathLine { x: 28; y: 38 } PathLine { x: 50; y: 17 } }
    Lines { strokeWidth: 4; startX: 13; startY: 32; PathLine { x: 28; y: 46 } PathLine { x: 43; y: 32 } }
  }
  Icon { // speedometer leaving a trail
    visible: root.name === "performance"
    Lines { PathAngleArc { centerX: 32; centerY: 25; radiusX: 19; radiusY: 19; startAngle: 215; sweepAngle: 85 } }
    Lines { PathAngleArc { centerX: 32; centerY: 25; radiusX: 19; radiusY: 19; startAngle: -20; sweepAngle: 155 } }
    Lines { strokeWidth: 3; startX: 6; startY: 16; PathLine { x: 18; y: 16 } PathMove { x: 1; y: 25 } PathLine { x: 17; y: 25 } PathMove { x: 4; y: 34 } PathLine { x: 19; y: 34 } }
    Solid { startX: 53; startY: 4; PathLine { x: 35.5; y: 29 } PathArc { x: 28.5; y: 22; radiusX: 5; radiusY: 5 } }
  }
  Item { // fan leaving a trail
    visible: root.name === "turbo"
    width: 56; height: 48
    FanArt { x: 16; y: 8; width: 34; height: 34; blades: 8; weight: 1.6; color: root.color; running: false }
    Icon {
      Lines { PathAngleArc { centerX: 33; centerY: 25; radiusX: 20.5; radiusY: 20.5; startAngle: 200; sweepAngle: 195 } }
      Lines { strokeWidth: 3; startX: 7; startY: 13; PathLine { x: 18; y: 13 } PathMove { x: 1; y: 22 } PathLine { x: 13; y: 22 } PathMove { x: 4; y: 31 } PathLine { x: 14; y: 31 } PathMove { x: 9; y: 40 } PathLine { x: 21; y: 40 } }
    }
  }
  Icon { // leaf
    visible: root.name === "eco"
    Solid { startX: 48; startY: 4; PathCubic { x: 14; y: 36; control1X: 16; control1Y: 4; control2X: 6; control2Y: 20 } PathCubic { x: 48; y: 4; control1X: 34; control1Y: 48; control2X: 50; control2Y: 30 } }
    ShapePath { strokeColor: "#141210"; strokeWidth: 2.4; fillColor: "transparent"; startX: 12; startY: 38; PathQuad { x: 38; y: 14; controlX: 22; controlY: 22 } }
    Lines { strokeWidth: 3; startX: 8; startY: 45; PathQuad { x: 16; y: 33; controlX: 11; controlY: 38 } }
  }
  FanArt { visible: root.name === "fan-auto" || root.name === "fan-custom"; anchors.centerIn: parent; width: 52; height: 52; blades: 13; weight: 0.9; color: root.color; running: false }
  FanArt { visible: root.name === "fan-max"; anchors.centerIn: parent; width: 52; height: 52; blades: 26; color: root.color; running: false }
  Txt { visible: root.name === "fan-auto"; anchors.centerIn: parent; text: "A"; font.pixelSize: 18; font.weight: Font.Bold; color: root.color }
  Txt { visible: root.name === "fan-custom"; anchors.centerIn: parent; text: "\u{F05B7}"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 24; color: root.color }
}
