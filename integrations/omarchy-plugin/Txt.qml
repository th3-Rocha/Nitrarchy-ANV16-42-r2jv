import QtQuick

// `nitroFont` comes from NitroView, which loads the font.
Text {
  textFormat: Text.PlainText
  color: "#ffffff"
  font.family: typeof nitroFont === "string" && nitroFont !== "" ? nitroFont : "Adwaita Sans"
  // Saira is one variable file: Qt starts it at its thinnest unless told the
  // weight. Set outside the font group, which would be a binding loop.
  property int axisWeight: 0
  function matchWeight() { if (axisWeight !== font.weight) { axisWeight = font.weight; font.variableAxes = { "wdth": 125, "wght": font.weight } } }
  onFontChanged: matchWeight()
  Component.onCompleted: matchWeight()
  font.pixelSize: 15
  font.letterSpacing: 0.3
}
