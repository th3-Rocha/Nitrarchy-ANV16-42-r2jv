import QtQuick

// Thin usage bar.
Rectangle {
  id: root
  property real fraction: 0
  height: 7; color: "#33302e"
  Rectangle {
    height: parent.height; width: root.width * Math.max(0, Math.min(1, root.fraction))
    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#a8430f" } GradientStop { position: 1; color: "#ff7a2a" } }
  }
}
