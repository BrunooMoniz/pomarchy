import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// Efeitos "gênio" e "escala" do macOS ao minimizar e ao restaurar: a imagem
// ao vivo da janela vai para o lugar dela no Dock (ou sai dele de volta),
// adaptando-se à borda atual do Dock ("bottom", "left" ou "right"). Fica numa
// camada própria por cima de tudo, sem mouse nem teclado; a janela de verdade
// sai de cena por baixo logo depois que o efeito começa.
PanelWindow {
  id: win

  property var toplevel: null
  // Retângulos em coordenadas da tela do Dock.
  property rect fromRect: Qt.rect(0, 0, 100, 100)
  property rect toRect: Qt.rect(0, 0, 54, 54)
  // "bottom" | "left" | "right"
  property string position: "bottom"
  // "genie" | "scale"
  property string effect: "genie"
  property real progress: 0
  property bool running: false
  property int duration: 560
  property int scaleDuration: 340
  signal done(bool reversed)

  property bool reversed: false
  readonly property bool useScale: win.effect === "scale"
  readonly property bool sideGenie: !win.useScale && (win.position === "left" || win.position === "right")

  visible: running
  color: "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "pomar-genie"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  mask: Region {}

  // Janela -> Dock (minimizar) ou Dock -> janela (restaurar). O destino
  // (toRect) vem ligado ao lugar do item no Dock e acompanha se ele mudar.
  function play(toplevel, fromRect, reverse) {
    anim.stop()
    win.toplevel = toplevel
    win.fromRect = fromRect
    win.reversed = reverse === true
    win.progress = win.reversed ? 1 : 0
    win.running = true
    anim.from = win.progress
    anim.to = win.reversed ? 0 : 1
    anim.duration = win.useScale ? win.scaleDuration : win.duration
    anim.easing.type = win.useScale ? Easing.InOutCubic : Easing.InOutSine
    anim.start()
  }

  function stop() {
    anim.stop()
    win.running = false
  }

  NumberAnimation {
    id: anim
    target: win
    property: "progress"
    easing.type: Easing.InOutSine
    onFinished: {
      win.running = false
      win.done(win.reversed)
    }
  }

  // No gênio lateral, contra-rotaciona a captura para que a borda da janela
  // voltada ao Dock vire a base (v = 1) no shader de funil; o ShaderEffect
  // rotaciona o resultado de volta para as coordenadas da tela.
  Item {
    id: captureHost
    width: win.sideGenie ? Math.max(1, win.fromRect.height) : Math.max(1, win.fromRect.width)
    height: win.sideGenie ? Math.max(1, win.fromRect.width) : Math.max(1, win.fromRect.height)

    ScreencopyView {
      id: capture
      width: Math.max(1, win.fromRect.width)
      height: Math.max(1, win.fromRect.height)
      transformOrigin: Item.TopLeft
      x: win.sideGenie && win.position === "right" ? Math.max(1, win.fromRect.height) : 0
      y: win.sideGenie && win.position === "left" ? Math.max(1, win.fromRect.width) : 0
      rotation: win.sideGenie ? (win.position === "left" ? -90 : 90) : 0
      captureSource: win.running ? win.toplevel : null
      live: true
    }
  }

  ShaderEffectSource {
    id: texture
    sourceItem: win.useScale ? null : captureHost
    hideSource: !win.useScale
    live: true
    smooth: true
  }

  ShaderEffect {
    id: genieEffect
    visible: !win.useScale && capture.hasContent
    transformOrigin: Item.TopLeft
    x: win.position === "left" ? win.width : 0
    y: win.position === "right" ? win.height : 0
    width: win.position === "bottom" ? win.width : win.height
    height: win.position === "bottom" ? win.height : win.width
    rotation: win.position === "left" ? 90 : (win.position === "right" ? -90 : 0)

    property variant source: texture
    property real progress: win.progress
    property real radius: 12
    property vector4d sourceRect: win.position === "left"
      ? Qt.vector4d(win.fromRect.y, win.width - win.fromRect.x - win.fromRect.width, win.fromRect.height, win.fromRect.width)
      : (win.position === "right"
        ? Qt.vector4d(win.height - win.fromRect.y - win.fromRect.height, win.fromRect.x, win.fromRect.height, win.fromRect.width)
        : Qt.vector4d(win.fromRect.x, win.fromRect.y, win.fromRect.width, win.fromRect.height))
    property vector4d targetRect: win.position === "left"
      ? Qt.vector4d(win.toRect.y, win.width - win.toRect.x - win.toRect.width, win.toRect.height, win.toRect.width)
      : (win.position === "right"
        ? Qt.vector4d(win.height - win.toRect.y - win.toRect.height, win.toRect.x, win.toRect.height, win.toRect.width)
        : Qt.vector4d(win.toRect.x, win.toRect.y, win.toRect.width, win.toRect.height))
    mesh: GridMesh { resolution: Qt.size(8, 48) }
    vertexShader: Qt.resolvedUrl("shaders/genie.vert.qsb")
    fragmentShader: Qt.resolvedUrl("shaders/genie.frag.qsb")
  }

  // Efeito Escala do macOS: redução suave com easing cúbico e cantos
  // arredondados direto para o alvo no Dock, sem distorção de funil.
  Item {
    id: scaleView
    readonly property real t: Math.max(0, Math.min(1, win.progress))
    visible: win.useScale && capture.hasContent
    x: win.fromRect.x + (win.toRect.x - win.fromRect.x) * t
    y: win.fromRect.y + (win.toRect.y - win.fromRect.y) * t
    width: Math.max(1, win.fromRect.width + (win.toRect.width - win.fromRect.width) * t)
    height: Math.max(1, win.fromRect.height + (win.toRect.height - win.fromRect.height) * t)
    opacity: t < 0.85 ? 1 : Math.max(0, 1 - (t - 0.85) / 0.15)
    layer.enabled: visible
    layer.effect: MultiEffect {
      maskEnabled: true
      maskSource: scaleMask
      maskThresholdMin: 0.5
      maskSpreadAtMin: 1.0
    }

    ShaderEffectSource {
      id: scaleTexture
      anchors.fill: parent
      sourceItem: win.useScale ? captureHost : null
      hideSource: win.useScale
      live: true
      smooth: true
    }
  }

  Item {
    id: scaleMask
    width: scaleView.width
    height: scaleView.height
    visible: false
    layer.enabled: true
    Rectangle {
      anchors.fill: parent
      radius: Math.max(4, 12 * (1 - 0.45 * scaleView.t))
      color: "black"
      antialiasing: true
    }
  }
}
