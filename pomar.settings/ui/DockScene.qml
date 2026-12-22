import QtQuick
import "../shared/Tokens.js" as Tokens

// Ilustração ao vivo do Dock: reflete posição na tela (inferior, esquerda,
// direita), tamanho, ampliação, indicadores e Lixeira.
// Em `demo: true` (boas-vindas), o ponteiro clica num app, o ícone quica e a
// janela abre. Em `demo: false` (Ajustes), o ponteiro desliza continuamente
// sem pausas falsas de clique.
Item {
  id: scene

  property bool active: true
  property bool demo: true
  // "bottom", "left" ou "right"
  property string position: "bottom"
  // Medidas do Dock de verdade, em px; a cena reduz pela escala `effectiveZoom`.
  property real iconSize: 54
  property real magnifiedSize: 82
  property bool magnification: true
  property bool showTrash: true
  property bool showIndicators: true

  implicitWidth: 560
  implicitHeight: 240

  readonly property bool vertical: position === "left" || position === "right"
  readonly property bool animating: active && visible && width > 0
  readonly property real u: Math.max(0.2, Math.min(width / 560, height / 240))
  // Px da cena por px do Dock de verdade, respeitando o espaço da cena.
  property real zoom: 0.62 * u
  readonly property real maxSlotSpan: vertical
    ? Math.max(24, (height - 34 * u) / Math.max(1, count * 1.18))
    : Math.max(24, (width - 48 * u) / Math.max(1, count * 1.24))
  readonly property real base: Math.min(iconSize * zoom, maxSlotSpan)
  readonly property real peakRatio: magnification ? Math.max(1, magnifiedSize / Math.max(1, iconSize)) : 1
  readonly property real peak: Math.min(base * peakRatio, vertical ? width * 0.20 : height * 0.44)
  readonly property real spacing: Math.max(2.5, base * 0.14)

  // 0..1 ao longo do Dock; negativo = ponteiro fora do Dock.
  property real pointer: -1
  property real bounce: 0
  property real windowOpen: 0

  readonly property var tints: [Theme.macBlue, Theme.macOrange, Theme.macGreen, Theme.macPurple, Theme.macRed, Theme.macCyan, Theme.macGraphite]
  readonly property var glyphs: ["launchpad", "sparkle", "leaf", "mission", "keyboard", "trackpad", "gear"]
  readonly property int clickIndex: 2
  readonly property int count: tints.length + (showTrash ? 1 : 0)

  function reset() {
    pointer = -1
    bounce = 0
    windowOpen = 0
  }

  onAnimatingChanged: if (!animating) reset()
  onDemoChanged: reset()

  // Tamanho de cada ícone para o ponteiro na posição atual.
  function sizeAt(index) {
    if (!magnification || pointer < 0) return base
    var restSpan = count * base + (count - 1) * spacing
    var center = index * (base + spacing) + base / 2
    var distance = Math.abs(center - pointer * restSpan)
    return base + (peak - base) * Tokens.magnify(distance, base * 2.5)
  }

  // Animação completa das boas-vindas (com clique, quique e abertura de janela).
  SequentialAnimation {
    running: scene.animating && scene.demo
    loops: Animation.Infinite
    PropertyAction { target: scene; property: "pointer"; value: 0.02 }
    NumberAnimation { target: scene; property: "pointer"; to: 0.96; duration: 1700; easing.type: Easing.InOutSine }
    NumberAnimation {
      target: scene; property: "pointer"
      to: (scene.clickIndex + 0.5) / scene.count
      duration: 900; easing.type: Easing.InOutSine
    }
    PauseAnimation { duration: 160 }
    SequentialAnimation {
      NumberAnimation { target: scene; property: "bounce"; to: 1; duration: 230; easing.type: Easing.OutQuad }
      NumberAnimation { target: scene; property: "bounce"; to: 0; duration: 260; easing.type: Easing.InQuad }
    }
    NumberAnimation { target: scene; property: "windowOpen"; to: 1; duration: 420; easing.type: Easing.OutCubic }
    PauseAnimation { duration: 400 }
    NumberAnimation { target: scene; property: "pointer"; to: 1.25; duration: 420; easing.type: Easing.InCubic }
    PauseAnimation { duration: 420 }
    NumberAnimation { target: scene; property: "windowOpen"; to: 0; duration: 380; easing.type: Easing.InOutQuad }
  }

  // Animação contínua da prévia dos Ajustes (sem pausas falsas de clique).
  SequentialAnimation {
    running: scene.animating && !scene.demo
    loops: Animation.Infinite
    PropertyAction { target: scene; property: "bounce"; value: 0 }
    PropertyAction { target: scene; property: "windowOpen"; value: 0 }
    NumberAnimation { target: scene; property: "pointer"; from: 0.04; to: 0.96; duration: 1900; easing.type: Easing.InOutSine }
    NumberAnimation { target: scene; property: "pointer"; from: 0.96; to: 0.04; duration: 1900; easing.type: Easing.InOutSine }
  }

  MiniDesktop {
    id: desk
    anchors.fill: parent
    u: scene.u * 1.9
    showDock: false

    // Janela que abre com o clique (só no modo demo).
    MiniWindow {
      u: desk.u
      visible: scene.windowOpen > 0.01
      tint: scene.tints[scene.clickIndex]
      width: parent.width * 0.46
      height: parent.height * 0.5
      x: (parent.width - width) / 2
      y: Tokens.lerp(parent.height * 0.62, parent.height * 0.14, scene.windowOpen)
      scale: Tokens.lerp(0.2, 1, scene.windowOpen)
      opacity: scene.windowOpen
      lifted: true
    }
  }

  // Dock horizontal (posição inferior)
  Item {
    id: dockBottom
    visible: !scene.vertical
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 8 * scene.u
    width: bottomRow.width + scene.base * 0.36
    height: scene.base + scene.base * 0.30

    Rectangle {
      anchors.fill: parent
      radius: Math.min(20 * scene.u, height * 0.36)
      antialiasing: true
      color: Tokens.glass(Theme.dark)
      border.width: 1
      border.color: Tokens.withAlpha(Theme.white, Theme.dark ? 0.14 : 0.58)
    }

    Row {
      id: bottomRow
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: scene.base * 0.15
      spacing: scene.spacing

      Repeater {
        model: scene.count
        Item {
          id: bSlot
          required property int index
          readonly property bool trash: index >= scene.tints.length
          readonly property real size: scene.sizeAt(index)
          width: size
          height: size
          anchors.bottom: parent.bottom

          IconTile {
            width: bSlot.size
            height: bSlot.size
            size: bSlot.size
            y: bSlot.index === scene.clickIndex ? -scene.bounce * scene.base * 0.55 : 0
            color: bSlot.trash ? Theme.macGraphite : scene.tints[bSlot.index]
            glyph: bSlot.trash ? "trash" : scene.glyphs[bSlot.index]
            glyphScale: 0.56
          }

          Rectangle {
            visible: scene.showIndicators && (bSlot.index === 0 || bSlot.index === 3 || (bSlot.index === scene.clickIndex && scene.windowOpen > 0.5))
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.bottom
            anchors.topMargin: Math.max(1, scene.base * 0.05)
            width: Math.max(2.5, scene.base * 0.08)
            height: width
            radius: width / 2
            color: Theme.label
            opacity: 0.78
          }
        }
      }
    }
  }

  // Dock vertical (posição esquerda ou direita)
  Item {
    id: dockSide
    visible: scene.vertical
    readonly property bool onRight: scene.position === "right"
    x: onRight ? parent.width - width - 8 * scene.u : 8 * scene.u
    y: Math.round(16 * scene.u + (parent.height - 20 * scene.u - height) / 2)
    width: scene.base + scene.base * 0.30
    height: sideCol.height + scene.base * 0.36

    Rectangle {
      anchors.fill: parent
      radius: Math.min(18 * scene.u, width * 0.36)
      antialiasing: true
      color: Tokens.glass(Theme.dark)
      border.width: 1
      border.color: Tokens.withAlpha(Theme.white, Theme.dark ? 0.14 : 0.58)
    }

    Column {
      id: sideCol
      anchors.verticalCenter: parent.verticalCenter
      x: dockSide.onRight ? undefined : scene.base * 0.15
      anchors.right: dockSide.onRight ? parent.right : undefined
      anchors.rightMargin: dockSide.onRight ? scene.base * 0.15 : 0
      spacing: scene.spacing

      Repeater {
        model: scene.count
        Item {
          id: sSlot
          required property int index
          readonly property bool trash: index >= scene.tints.length
          readonly property real size: scene.sizeAt(index)
          width: size
          height: size
          anchors.right: dockSide.onRight ? parent.right : undefined
          anchors.left: dockSide.onRight ? undefined : parent.left

          IconTile {
            width: sSlot.size
            height: sSlot.size
            size: sSlot.size
            color: sSlot.trash ? Theme.macGraphite : scene.tints[sSlot.index]
            glyph: sSlot.trash ? "trash" : scene.glyphs[sSlot.index]
            glyphScale: 0.56
          }

          Rectangle {
            visible: scene.showIndicators && (sSlot.index === 0 || sSlot.index === 3)
            anchors.verticalCenter: parent.verticalCenter
            x: dockSide.onRight ? parent.width + Math.max(1, scene.base * 0.05) : -width - Math.max(1, scene.base * 0.05)
            width: Math.max(2.5, scene.base * 0.08)
            height: width
            radius: width / 2
            color: Theme.label
            opacity: 0.78
          }
        }
      }
    }
  }

  // Ponteiro.
  Item {
    visible: scene.pointer >= 0 && scene.pointer <= 1.2
    readonly property real restSpan: scene.count * scene.base + (scene.count - 1) * scene.spacing
    x: scene.vertical
      ? (dockSide.onRight ? dockSide.x + dockSide.width * 0.32 : dockSide.x + dockSide.width * 0.48)
      : (dockBottom.x + (dockBottom.width - restSpan) / 2 + scene.pointer * restSpan - 4 * scene.u)
    y: scene.vertical
      ? (dockSide.y + (dockSide.height - restSpan) / 2 + scene.pointer * restSpan - 4 * scene.u)
      : (dockBottom.y + dockBottom.height * 0.42)
    width: 24 * scene.u
    height: width

    Glyph {
      anchors.centerIn: parent
      anchors.horizontalCenterOffset: 0.8 * scene.u
      anchors.verticalCenterOffset: 1.4 * scene.u
      size: parent.width
      name: "pointer"
      color: Tokens.withAlpha(Theme.shadow, 0.35)
      strokeColor: Tokens.withAlpha(Theme.shadow, 0.35)
      weight: 2.4
    }
    Glyph {
      anchors.fill: parent
      size: parent.width
      name: "pointer"
      color: Tokens.label(false)
      strokeColor: Tokens.label(true)
      weight: 2.2
    }
  }
}
