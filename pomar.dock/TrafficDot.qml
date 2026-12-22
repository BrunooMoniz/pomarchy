import QtQuick
import QtQuick.Shapes

// Um dos três botões do Mac: vermelho fecha, amarelo minimiza, verde amplia.
// Apagado na janela sem foco; com o cursor no grupo, colorido e com o glifo.
Item {
  id: root

  property string kind: "close" // close | minimize | zoom
  property bool lit: true
  property bool glyph: false
  property bool dark: false
  // Quando verdadeiro no botão verde (Alt pressionado ou popover aberto), mostra '+'.
  property bool altMode: false
  property bool altHeld: false

  readonly property alias hovered: mouse.containsMouse
  readonly property alias pressed: mouse.pressed
  readonly property bool plusGlyph: kind === "zoom" && (altMode || altHeld)

  signal entered()
  signal exited()
  signal pressStarted()
  signal clicked(int modifiers)

  readonly property var dotPalette: ({
    close: { fill: "#ff5f57", edge: "#e0443e", mark: "#4d0000" },
    minimize: { fill: "#febc2e", edge: "#dea123", mark: "#995700" },
    zoom: { fill: "#28c840", edge: "#1aab29", mark: "#006500" }
  })
  readonly property var colors: dotPalette[kind] || dotPalette.close
  readonly property color inactiveFill: dark ? "#4b4b50" : "#d4d4d8"
  readonly property color inactiveEdge: dark ? "#3c3c40" : "#bfbfc4"
  readonly property color fillColor: root.lit
    ? (mouse.pressed ? Qt.darker(root.colors.fill, 1.18) : root.colors.fill)
    : root.inactiveFill
  readonly property color edgeColor: root.lit
    ? (mouse.pressed ? Qt.darker(root.colors.edge, 1.15) : root.colors.edge)
    : root.inactiveEdge

  width: 12
  height: 12

  Rectangle {
    anchors.fill: parent
    radius: width / 2
    antialiasing: true
    color: root.fillColor
    border.width: 0.5
    border.color: root.edgeColor
    Behavior on color { ColorAnimation { duration: mouse.pressed ? 40 : 110 } }
  }

  Shape {
    anchors.centerIn: parent
    width: 24
    height: 24
    scale: 0.5
    visible: root.glyph && root.lit
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeColor: (root.kind === "zoom" && !root.plusGlyph) ? "transparent" : root.colors.mark
      strokeWidth: (root.kind === "zoom" && !root.plusGlyph) ? -1 : 2.6
      fillColor: "transparent"
      capStyle: ShapePath.RoundCap
      PathSvg {
        path: root.kind === "close"
          ? "M7.5 7.5 L16.5 16.5 M16.5 7.5 L7.5 16.5"
          : (root.plusGlyph
            ? "M12 6.5 V17.5 M6.5 12 H17.5"
            : "M6.5 12 H17.5")
      }
    }

    ShapePath {
      strokeColor: "transparent"
      fillColor: (root.kind === "zoom" && !root.plusGlyph) ? root.colors.mark : "transparent"
      // Dois triângulos diagonais opostos, como o botão verde do macOS.
      PathSvg { path: "M7 17 V9.5 L14.5 17 Z M17 7 V14.5 L9.5 7 Z" }
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    anchors.margins: -4
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton
    cursorShape: Qt.PointingHandCursor
    onEntered: root.entered()
    onExited: {
      root.altHeld = false
      root.exited()
    }
    onPositionChanged: function(m) {
      root.altHeld = (m.modifiers & Qt.AltModifier) !== 0
    }
    onPressed: function(m) {
      root.altHeld = (m.modifiers & Qt.AltModifier) !== 0
      root.pressStarted()
    }
    onClicked: function(m) {
      root.clicked(m.modifiers)
    }
  }
}
