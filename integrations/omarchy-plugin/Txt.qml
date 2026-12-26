import QtQuick

// `nitroFont` comes from NitroView, which loads the font.
Text {
  textFormat: Text.PlainText
  color: "#ffffff"
  font.family: typeof nitroFont === "string" && nitroFont !== "" ? nitroFont : "Adwaita Sans"
  font.variableAxes: ({ "wdth": 118 })
  font.pixelSize: 15
  font.letterSpacing: 0.3
}
