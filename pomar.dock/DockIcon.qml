import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "shared"
import "shared/Tokens.js" as Tokens

// Um item do Dock: app, Launchpad, Ajustes, janela minimizada, Lixeira ou
// separador. Só desenha. Posição e tamanho vêm do layout calculado no Dock, e
// o mouse é tratado numa área única lá, que sabe qual item está sob o cursor.
// Os filhos ficam em coordenadas da janela do Dock e seguem dock.dockPosition
// ("bottom", "left" ou "right").
Item {
  id: cell

  required property var dock
  required property var modelData

  readonly property string key: modelData ? String(modelData.key || "") : ""
  readonly property var info: dock.itemData[key] || ({})
  readonly property var slot: dock.layout.items[key] || null
  readonly property string kind: info.kind || ""
  readonly property real presence: slot ? slot.presence : 0
  // Entra e sai crescendo a partir do centro do próprio lugar.
  readonly property real size: slot ? slot.size * presence : 0
  readonly property real center: slot ? slot.center : 0
  // No minimizeToApp o app não some durante o gênio; só miniaturas somem.
  readonly property bool concealed: dock.dragKey === key || dock.settlingKey === key
    || (dock.genieKey === key && kind === "minimized")
  readonly property bool pressed: dock.pressedKey === key && !dock.dragActive
  readonly property bool bouncing: dock.animateOpening && dock.launching[key] !== undefined
  readonly property string iconSource: kind === "trash" ? dock.trashIcon : String(info.icon || "")
  readonly property bool sepHighlighted: kind === "separator" && (dock.hoverKey === key || dock.resizing)

  // Altura do pulo ao abrir um app (quicar amortecido com gravidade do Mac).
  property real lift: 0

  visible: slot !== null && presence > 0.002

  onBouncingChanged: if (bouncing && !bounce.running) bounce.start()

  SequentialAnimation {
    id: bounce
    // Salto principal com desaceleração e queda por gravidade.
    NumberAnimation {
      target: cell; property: "lift"; from: 0; to: cell.dock.bounceHeight
      duration: 220; easing.type: Easing.OutQuad
    }
    NumberAnimation {
      target: cell; property: "lift"; to: 0
      duration: 220; easing.type: Easing.InQuad
    }
    // Primeiro rebote amortecido.
    NumberAnimation {
      target: cell; property: "lift"; from: 0; to: cell.dock.bounceHeight * 0.42
      duration: 140; easing.type: Easing.OutQuad
    }
    NumberAnimation {
      target: cell; property: "lift"; to: 0
      duration: 140; easing.type: Easing.InQuad
    }
    // Assentamento sutil antes de repetir.
    NumberAnimation {
      target: cell; property: "lift"; from: 0; to: cell.dock.bounceHeight * 0.14
      duration: 90; easing.type: Easing.OutQuad
    }
    NumberAnimation {
      target: cell; property: "lift"; to: 0
      duration: 90; easing.type: Easing.InQuad
    }
    PauseAnimation { duration: 130 }
    // Sempre termina o pulo no chão; só recomeça se o app ainda não abriu.
    onFinished: {
      cell.lift = 0
      if (cell.bouncing) Qt.callLater(function() { if (cell.bouncing && !bounce.running) bounce.start() })
    }
  }

  // Ícone de app, Launchpad, Ajustes e Lixeira. Apps em squircle normalizado
  // (como no Mac); a Lixeira é um desenho e fica como está.
  AppIconTile {
    id: image
    visible: cell.kind !== "separator" && cell.kind !== "minimized"
    x: cell.dock.dockPosition === "left"
      ? cell.dock.baselineCross + cell.lift
      : (cell.dock.dockPosition === "right"
        ? cell.dock.baselineCross - cell.size - cell.lift
        : cell.center - cell.size / 2)
    y: cell.dock.vertical
      ? cell.center - cell.size / 2
      : cell.dock.baselineCross - cell.size - cell.lift
    width: cell.size
    height: cell.size
    source: cell.iconSource
    appId: String(cell.info.desktopId || cell.info.id || "")
    label: String(cell.info.label || cell.info.name || "")
    lang: cell.dock.lang
    textureSize: cell.dock.textureSize
    dark: cell.dock.dark
    normalize: cell.kind !== "trash"
    opacity: cell.concealed ? 0 : Math.min(1, cell.presence * 1.4)
    // Escurece enquanto o botão está apertado, como no Mac.
    pressed: cell.pressed
  }

  // Separador fino entre favoritos/abertos e antes das minimizadas/Lixeira.
  // Arrastá-lo redimensiona o Dock ao vivo, como no macOS.
  Rectangle {
    visible: cell.kind === "separator"
    width: cell.dock.vertical ? Math.round(cell.dock.bodyThickness * 0.62) : (cell.sepHighlighted ? 2 : 1)
    height: cell.dock.vertical ? (cell.sepHighlighted ? 2 : 1) : Math.round(cell.dock.bodyThickness * 0.62)
    radius: cell.sepHighlighted ? 1 : 0
    x: cell.dock.vertical
      ? Math.round(cell.dock.bodyCross + (cell.dock.bodyThickness - width) / 2)
      : Math.round(cell.center - width / 2)
    y: cell.dock.vertical
      ? Math.round(cell.center - height / 2)
      : Math.round(cell.dock.bodyCross + (cell.dock.bodyThickness - height) / 2)
    color: cell.sepHighlighted ? Tokens.label(cell.dock.dark) : Tokens.separator(cell.dock.dark)
    opacity: (cell.sepHighlighted ? 0.52 : 1.0) * cell.presence
    Behavior on opacity { NumberAnimation { duration: Tokens.motion.instant } }
  }

  // Ponto de app aberto, na borda externa do ícone (embaixo em "bottom",
  // à esquerda em "left", à direita em "right").
  Rectangle {
    visible: cell.dock.showIndicators && cell.kind === "app" && cell.info.running === true && !cell.concealed
    width: cell.dock.dotSize
    height: width
    radius: width / 2
    x: cell.dock.dockPosition === "left"
      ? cell.dock.bodyCross + cell.dock.dotInset
      : (cell.dock.dockPosition === "right"
        ? cell.dock.bodyCross + cell.dock.bodyThickness - cell.dock.dotInset - width
        : cell.center - width / 2)
    y: cell.dock.vertical
      ? cell.center - height / 2
      : cell.dock.bodyCross + cell.dock.bodyThickness - cell.dock.dotInset - height
    color: Tokens.label(cell.dock.dark)
    opacity: 0.72 * cell.presence
  }

  // Janela minimizada: miniatura com o selo do app.
  Loader {
    active: cell.kind === "minimized"
    // Durante o "gênio", quem aparece no lugar é a própria janela escorrendo.
    visible: !cell.concealed
    sourceComponent: thumbnail
  }

  Component {
    id: thumbnail

    Item {
      id: box
      readonly property real side: cell.size
      x: cell.dock.dockPosition === "left"
        ? cell.dock.baselineCross
        : (cell.dock.dockPosition === "right"
          ? cell.dock.baselineCross - side
          : cell.center - side / 2)
      y: cell.dock.vertical
        ? cell.center - side / 2
        : cell.dock.baselineCross - side
      width: side
      height: side
      opacity: cell.concealed ? 0 : Math.min(1, cell.presence * 1.4)

      // Entrada: a janela vem de dentro da tela e assenta no Dock.
      property real entry: 1
      transform: [
        Scale {
          origin.x: cell.dock.dockPosition === "left" ? 0 : (cell.dock.dockPosition === "right" ? box.width : box.width / 2)
          origin.y: cell.dock.vertical ? box.height / 2 : box.height
          xScale: 1 + 0.9 * (1 - box.entry)
          yScale: 1 + 0.9 * (1 - box.entry)
        },
        Translate {
          x: cell.dock.dockPosition === "left" ? 70 * (1 - box.entry)
            : (cell.dock.dockPosition === "right" ? -70 * (1 - box.entry) : 0)
          y: cell.dock.vertical ? 0 : -70 * (1 - box.entry)
        }
      ]
      NumberAnimation on entry { id: entryAnim; running: false; from: 0; to: 1; duration: Tokens.motion.slow; easing.type: Easing.OutCubic }
      Component.onCompleted: if (cell.dock.settled) entryAnim.start()

      readonly property var source: cell.dock.toplevelFor(cell.info.address, cell.dock.clientSerial)
      readonly property real ratio: view.hasContent && view.sourceSize.height > 0 ? view.sourceSize.width / view.sourceSize.height : 1.5
      readonly property real viewWidth: ratio >= 1 ? side * 0.94 : side * 0.94 * ratio
      readonly property real viewHeight: ratio >= 1 ? side * 0.94 / ratio : side * 0.94

      RectangularShadow {
        visible: view.hasContent
        anchors.fill: view
        radius: 4
        blur: 10
        offset.y: 2
        color: Tokens.shadow(cell.dock.dark)
      }

      ScreencopyView {
        id: view
        width: box.viewWidth
        height: box.viewHeight
        anchors.centerIn: parent
        captureSource: box.source
        live: false
        paintCursor: false
        visible: hasContent
        layer.enabled: true
        layer.effect: MultiEffect {
          maskEnabled: true
          maskSource: roundMask
          maskThresholdMin: 0.5
          maskSpreadAtMin: 1.0
        }
      }

      Item {
        id: roundMask
        width: view.width
        height: view.height
        visible: false
        layer.enabled: true
        Rectangle { anchors.fill: parent; radius: Math.max(3, parent.width * 0.06) }
      }

      // Sem imagem da janela, o próprio ícone do app ocupa o lugar.
      AppIconTile {
        readonly property real badge: view.hasContent ? box.side * 0.46 : box.side
        width: badge
        height: badge
        x: view.hasContent ? box.side - badge * 0.92 : 0
        y: view.hasContent ? box.side - badge * 0.92 : 0
        source: String(cell.info.icon || "")
        appId: String(cell.info.desktopId || cell.info.id || "")
        label: String(cell.info.appName || cell.info.label || cell.info.name || "")
        lang: cell.dock.lang
        textureSize: cell.dock.textureSize
        dark: cell.dock.dark
      }

      // Miniatura parada (live: false); o Dock pede um quadro novo ao passar o
      // mouse e quando a janela acaba de ser minimizada.
      Connections {
        target: cell.dock
        function onThumbRequestChanged() {
          if (box.source && view.hasContent) view.captureFrame()
        }
      }
    }
  }
}
