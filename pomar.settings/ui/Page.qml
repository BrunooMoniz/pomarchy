import QtQuick
import "../shared/Tokens.js" as Tokens

// Página dos Ajustes: rola suavemente com barra de rolagem discreta estilo Mac,
// cartão de cabeçalho compacto opcional e grupos "inset grouped" empilhados.
Flickable {
  id: page

  property var app
  property string title: ""
  property string intro: ""
  property string glyph: ""
  property color tint: Theme.macGraphite
  property bool showHeader: true
  default property alias body: column.data

  contentWidth: width
  contentHeight: column.implicitHeight + 36
  clip: true
  boundsBehavior: Flickable.StopAtBounds
  flickDeceleration: 4000
  maximumFlickVelocity: 5000

  function scrollTo(y) {
    page.contentY = Tokens.clamp(y, 0, Math.max(0, page.contentHeight - page.height))
  }

  Column {
    id: column
    x: Theme.pagePadX
    width: page.width - Theme.pagePadX * 2
    topPadding: 6
    spacing: 20

    Rectangle {
      visible: page.showHeader
      width: parent.width
      height: header.implicitHeight + 28
      radius: Theme.groupRadius
      color: Theme.card
      border.width: 1
      border.color: Theme.cardStroke
      antialiasing: true

      Row {
        id: header
        x: 16
        width: parent.width - 32
        anchors.verticalCenter: parent.verticalCenter
        spacing: 14

        IconTile {
          id: bigTile
          anchors.verticalCenter: parent.verticalCenter
          size: 46
          color: page.tint
          glyph: page.glyph
        }

        Column {
          width: parent.width - bigTile.width - parent.spacing
          anchors.verticalCenter: parent.verticalCenter
          spacing: 3

          Label {
            width: parent.width
            text: page.title
            font.pixelSize: Theme.heading
            font.weight: Font.Bold
            elide: Text.ElideRight
          }

          Label {
            width: parent.width
            visible: page.intro !== ""
            text: page.intro
            color: Theme.secondary
            font.pixelSize: Theme.small
            wrapMode: Text.WordWrap
            lineHeight: 1.15
          }
        }
      }
    }
  }

  // Indicador de rolagem fino, só enquanto rola (como no Mac).
  Rectangle {
    readonly property real ratio: page.height / Math.max(page.height, page.contentHeight)
    visible: ratio < 1
    parent: page
    x: page.width - 7
    width: 4
    radius: 2
    height: Math.max(28, page.height * ratio - 8)
    y: 4 + (page.height - 8 - height) * (page.contentY / Math.max(1, page.contentHeight - page.height))
    color: Theme.secondary
    opacity: page.moving || scrollHold.running ? 0.55 : 0
    Behavior on opacity { NumberAnimation { duration: Tokens.motion.slow } }
  }

  Timer {
    id: scrollHold
    interval: 700
  }

  onContentYChanged: scrollHold.restart()
}
