import QtQuick
import "../shared/Tokens.js" as Tokens

// Botões Traffic Lights autênticos do macOS (vermelho fechar, amarelo
// minimizar/fechar, verde expandir) com hover conjunto revelando os três
// símbolos (×, −, setas diagonais).
Item {
  id: root

  property bool expanded: false

  signal closeClicked()
  signal minimizeClicked()
  signal expandClicked()

  readonly property bool hovered: closeArea.containsMouse || minArea.containsMouse || expArea.containsMouse

  implicitWidth: 52
  implicitHeight: 12

  Row {
    spacing: 8

    // Vermelho: fechar
    Rectangle {
      width: 12
      height: 12
      radius: 6
      antialiasing: true
      color: closeArea.pressed ? "#d6453d" : "#ff5f57"
      border.width: 1
      border.color: Tokens.withAlpha("#c23831", 0.55)

      Glyph {
        anchors.centerIn: parent
        visible: root.hovered
        size: 8.5
        name: "close"
        weight: 3.1
        color: Tokens.withAlpha("#4d0000", 0.78)
      }

      MouseArea {
        id: closeArea
        anchors.fill: parent
        anchors.margins: -5
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.closeClicked()
      }
    }

    // Amarelo: minimizar/fechar
    Rectangle {
      width: 12
      height: 12
      radius: 6
      antialiasing: true
      color: minArea.pressed ? "#d99b1e" : "#febc2e"
      border.width: 1
      border.color: Tokens.withAlpha("#c28718", 0.55)

      Glyph {
        anchors.centerIn: parent
        visible: root.hovered
        size: 8.5
        name: "minus"
        weight: 3.1
        color: Tokens.withAlpha("#6b4600", 0.78)
      }

      MouseArea {
        id: minArea
        anchors.fill: parent
        anchors.margins: -5
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.minimizeClicked()
      }
    }

    // Verde: alternar tamanho expandido
    Rectangle {
      width: 12
      height: 12
      radius: 6
      antialiasing: true
      color: expArea.pressed ? "#1fa634" : "#28c840"
      border.width: 1
      border.color: Tokens.withAlpha("#179129", 0.55)

      Glyph {
        anchors.centerIn: parent
        visible: root.hovered
        size: 8.5
        name: "expand"
        weight: 2.9
        color: Tokens.withAlpha("#004d0d", 0.78)
      }

      MouseArea {
        id: expArea
        anchors.fill: parent
        anchors.margins: -5
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.expandClicked()
      }
    }
  }
}
