pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "Tokens.js" as Tokens
import "IconShapes.js" as IconShapes

// Ícone de app normalizado em squircle contínuo do macOS (superelipse n=4.6),
// unificando Dock, Launchpad, alternador e Mission Control:
// - Calendário dinâmico ao vivo (dia da semana + dia do mês) para apps de calendário;
// - Ícones "full" (já quadrados/squircles) recortados sem distorção (escala uniforme);
// - Ícones "free" (redondos, pastas, molduras com padding) em placa macOS elegante;
// - Destaque especular superior (rim highlight 1px) e sombra suave coerente com macOS.
Item {
  id: root

  property url source
  property string fallbackLetter: ""
  property bool dark: false
  // false = ícone cru, sem placa nem recorte (ex.: a Lixeira, que é um desenho).
  property bool normalize: true
  // Escurece como o ícone apertado no Dock do Mac.
  property bool pressed: false
  property real tileScale: 1.0
  property string appId: ""
  property string label: ""
  property string lang: "pt"
  property real textureSize: Math.max(64, Math.round(width * 2))
  property int measured: 0
  property bool loadFailed: false
  property date today: new Date()

  readonly property string sourceText: String(source || "")
  readonly property string shape: normalize ? IconShapes.lookup(sourceText, measured) : "raw"
  readonly property var crop: IconShapes.box(sourceText, measured)
  readonly property real cornerRadius: width * 0.2237
  readonly property string uiFont: Tokens.uiFont(Qt.fontFamilies())

  readonly property bool isCalendarApp: {
    if (!root.normalize) return false
    var fields = [root.appId, root.label, root.sourceText]
    for (let i = 0; i < fields.length; i++) {
      let s = String(fields[i] || "").toLowerCase()
      if (!s) continue
      if (/(?:^|[\/\-_.\s:])(?:calendar|calendario|calendário)(?:$|[\/\-_.\s:.])/.test(s)) return true
    }
    return false
  }

  readonly property string effectiveLang: String(root.lang || "pt").toLowerCase().indexOf("en") === 0 ? "en" : "pt"
  readonly property var weekdaysPt: ["DOM", "SEG", "TER", "QUA", "QUI", "SEX", "SÁB"]
  readonly property var weekdaysEn: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
  readonly property string weekdayLabel: (effectiveLang === "en" ? weekdaysEn : weekdaysPt)[today.getDay()] || ""
  readonly property string dayNumberLabel: String(today.getDate())

  readonly property string computedLetter: {
    var raw = String(root.fallbackLetter || "").trim()
    if (!raw) raw = String(root.label || "").trim()
    if (!raw) raw = String(root.appId || "").trim()
    return raw.length > 0 ? raw.charAt(0).toUpperCase() : ""
  }

  readonly property bool showFallback: root.normalize && !root.isCalendarApp
    && root.computedLetter.length > 0 && (!root.sourceText || root.loadFailed)
  readonly property bool hasSquircleFrame: root.normalize
    && (root.isCalendarApp || root.showFallback || root.shape === "full" || root.shape === "free")

  // Curva cúbica Bézier ajustada à superelipse |x|^4.6 + |y|^4.6 = 1 em [0, 256]
  // (curvatura contínua estilo macOS, sem overshoot e 4-way simétrica).
  readonly property string squirclePath256: "M 128.00 0.00 C 195.33 0.00 220.43 0.24 238.10 17.90 C 255.76 35.57 256.00 60.67 256.00 128.00 C 256.00 195.33 255.76 220.43 238.10 238.10 C 220.43 255.76 195.33 256.00 128.00 256.00 C 60.67 256.00 35.57 255.76 17.90 238.10 C 0.24 220.43 0.00 195.33 0.00 128.00 C 0.00 60.67 0.24 35.57 17.90 17.90 C 35.57 0.24 60.67 0.00 128.00 0.00 Z"
  readonly property string squircleBorderPath256: "M 128.00 1.50 C 194.54 1.50 219.35 1.74 236.81 19.19 C 254.26 36.65 254.50 61.46 254.50 128.00 C 254.50 194.54 254.26 219.35 236.81 236.81 C 219.35 254.26 194.54 254.50 128.00 254.50 C 61.46 254.50 36.65 254.26 19.19 236.81 C 1.74 219.35 1.50 194.54 1.50 128.00 C 1.50 61.46 1.74 36.65 19.19 19.19 C 36.65 1.74 61.46 1.50 128.00 1.50 Z"
  readonly property string squircleTopRimPath256: "M 20.50 20.50 C 37.80 3.10 61.80 2.50 128.00 2.50 C 194.20 2.50 218.20 3.10 235.50 20.50"

  implicitWidth: 64
  implicitHeight: 64

  onSourceTextChanged: root.loadFailed = false
  onIsCalendarAppChanged: if (root.isCalendarApp) root.today = new Date()

  // Atualiza o Calendário Dinâmico a cada minuto (inclusive na virada da meia-noite).
  Timer {
    interval: 60000
    repeat: true
    running: root.isCalendarApp && root.visible
    onTriggered: root.today = new Date()
  }

  // Sombra suave coerente com ícones do macOS (fora da camada de recorte/pressão).
  RectangularShadow {
    anchors.fill: tileContent
    visible: root.hasSquircleFrame && root.width >= 20
    radius: root.width * 0.23
    blur: Math.max(6, Math.round(root.width * 0.14))
    spread: -Math.max(1, Math.round(root.width * 0.03))
    offset.y: Math.max(1.5, root.width * 0.04)
    color: root.dark ? Qt.rgba(0, 0, 0, 0.34) : Qt.rgba(0, 0, 0, 0.18)
  }

  Item {
    id: tileContent
    anchors.fill: parent
    scale: root.tileScale
    transformOrigin: Item.Center

    layer.enabled: root.pressed
    layer.effect: MultiEffect { brightness: -0.26 }

    // Ícone cru (Lixeira com normalize: false, ou antes de terminar a primeira medição).
    Image {
      id: rawImage
      anchors.centerIn: parent
      visible: !root.hasSquircleFrame && !root.isCalendarApp
      width: parent.width
      height: parent.height
      source: visible ? root.source : ""
      sourceSize: Qt.size(root.textureSize, root.textureSize)
      fillMode: Image.PreserveAspectFit
      smooth: true
      mipmap: true
      asynchronous: true
      onStatusChanged: if (status === Image.Error) root.loadFailed = true
    }

    // Conteúdo mascarado pelo squircle contínuo macOS (full, free, calendário ou fallback).
    Item {
      id: squircleContent
      anchors.fill: parent
      visible: root.hasSquircleFrame
      layer.enabled: visible
      layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: squircleMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
      }

      // 1) Placa elegante estilo macOS para ícones de formato livre ("free").
      Rectangle {
        anchors.fill: parent
        visible: !root.isCalendarApp && !root.showFallback && root.shape === "free"
        gradient: Gradient {
          GradientStop { position: 0.0; color: root.dark ? "#2c2c2e" : "#ffffff" }
          GradientStop { position: 1.0; color: root.dark ? "#222224" : "#f2f2f7" }
        }
      }

      // Ícone de formato livre dentro da placa: proporção preservada e tamanho
      // visual equilibrado mesmo quando o SVG traz padding externo (ex.: foot, folio).
      Image {
        id: freeImage
        visible: !root.isCalendarApp && !root.showFallback && root.shape === "free"
        readonly property bool isSvg: /\.svg(?:$|\?)/i.test(root.sourceText)
        readonly property real spanX: Math.max(0.35, root.crop.x1 - root.crop.x0)
        readonly property real spanY: Math.max(0.35, root.crop.y1 - root.crop.y0)
        readonly property real spanMax: Math.max(spanX, spanY)
        readonly property real freeScale: isSvg ? 0.78 : Math.min(0.88, 0.72 / spanMax)
        readonly property real rawCx: (root.crop.x0 + root.crop.x1) * 0.5
        readonly property real rawCy: (root.crop.y0 + root.crop.y1) * 0.5
        readonly property real cx: isSvg ? 0.5 : Math.max(0.42, Math.min(0.58, rawCx))
        readonly property real cy: isSvg ? 0.5 : Math.max(0.42, Math.min(0.58, rawCy))
        width: squircleContent.width * freeScale
        height: squircleContent.height * freeScale
        x: squircleContent.width * 0.5 - cx * width
        y: squircleContent.height * 0.5 - cy * height
        source: visible ? root.source : ""
        sourceSize: isSvg ? Qt.size(0, 0) : Qt.size(root.textureSize, root.textureSize)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        asynchronous: true
        onStatusChanged: if (status === Image.Error) root.loadFailed = true
      }

      // 2) Quadrado/squircle cheio ("full"): escala uniforme sem Image.Stretch
      // (zero distorção) e sem zoom quando já preenche o canvas (cover >= 0.95).
      Image {
        id: fullImage
        visible: !root.isCalendarApp && !root.showFallback && root.shape === "full"
        readonly property real spanX: Math.max(0.5, root.crop.x1 - root.crop.x0)
        readonly property real spanY: Math.max(0.5, root.crop.y1 - root.crop.y0)
        readonly property real uniformSpan: Math.min(spanX, spanY)
        readonly property real cx: (root.crop.x0 + root.crop.x1) * 0.5
        readonly property real cy: (root.crop.y0 + root.crop.y1) * 0.5
        width: squircleContent.width / uniformSpan
        height: squircleContent.height / uniformSpan
        x: squircleContent.width * 0.5 - cx * width
        y: squircleContent.height * 0.5 - cy * height
        source: visible ? root.source : ""
        sourceSize: Qt.size(root.textureSize, root.textureSize)
        fillMode: Image.PreserveAspectCrop
        smooth: true
        mipmap: true
        asynchronous: true
        onStatusChanged: if (status === Image.Error) root.loadFailed = true
      }

      // 3) Ícone de Calendário Dinâmico AO VIVO no estilo clássico do macOS.
      Item {
        id: calendarTile
        anchors.fill: parent
        visible: root.isCalendarApp

        // Corpo branco suave do calendário.
        Rectangle {
          anchors.fill: parent
          gradient: Gradient {
            GradientStop { position: 0.0; color: "#ffffff" }
            GradientStop { position: 0.78; color: "#f9f9fb" }
            GradientStop { position: 1.0; color: "#f0f0f4" }
          }
        }

        // Cabeçalho vermelho macOS (~29% da altura) com dia da semana abreviado.
        Rectangle {
          id: calendarHeader
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          height: Math.max(10, Math.round(parent.height * 0.295))
          gradient: Gradient {
            GradientStop { position: 0.0; color: "#ff4f45" }
            GradientStop { position: 0.52; color: "#ff3b30" }
            GradientStop { position: 1.0; color: "#e02d22" }
          }

          Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: Math.max(0.5, calendarHeader.height * 0.04)
            text: root.weekdayLabel
            textFormat: Text.PlainText
            color: "#ffffff"
            font.family: root.uiFont
            font.pixelSize: Math.max(6, Math.round(calendarHeader.height * 0.58))
            font.weight: Font.Bold
            font.letterSpacing: Math.max(0.3, root.width * 0.014)
          }

          // Filete sutil de separação sob a faixa vermelha.
          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: Qt.rgba(0.62, 0.06, 0.04, 0.24)
          }
        }

        // Número do dia atual centralizado no corpo branco.
        Item {
          anchors.top: calendarHeader.bottom
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom

          Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -Math.round(parent.height * 0.02)
            text: root.dayNumberLabel
            textFormat: Text.PlainText
            color: "#1d1d1f"
            font.family: root.uiFont
            font.pixelSize: Math.max(11, Math.round(root.height * 0.50))
            font.weight: Font.DemiBold
          }
        }
      }

      // 4) Monograma fallback quando não há ícone ou a imagem falha.
      Rectangle {
        anchors.fill: parent
        visible: root.showFallback
        gradient: Gradient {
          GradientStop { position: 0.0; color: root.dark ? "#545864" : "#8b92a1" }
          GradientStop { position: 1.0; color: root.dark ? "#2f323a" : "#616775" }
        }

        Text {
          anchors.centerIn: parent
          text: root.computedLetter
          textFormat: Text.PlainText
          color: "#ffffff"
          font.family: root.uiFont
          font.pixelSize: Math.max(12, Math.round(root.height * 0.48))
          font.weight: Font.DemiBold
        }
      }
    }

    // Máscara squircle vetorial fixa em 256x256 (renderizada uma única vez na GPU
    // e escalada por mipmap sem repaints durante a magnificação do Dock).
    Item {
      id: squircleMask
      width: 256
      height: 256
      visible: false
      layer.enabled: true
      layer.smooth: true
      layer.mipmap: true

      Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          fillColor: "black"
          strokeWidth: -1
          PathSvg { path: root.squirclePath256 }
        }
      }
    }

    // Destaque especular superior (rim highlight 1px) + filete sutil de contorno macOS.
    Shape {
      id: squircleRim
      visible: root.hasSquircleFrame && root.width >= 16
      width: 256
      height: 256
      preferredRendererType: Shape.CurveRenderer
      transform: Scale {
        xScale: root.width / 256
        yScale: root.height / 256
      }

      ShapePath {
        fillColor: "transparent"
        strokeColor: root.dark ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(1, 1, 1, 0.62)
        strokeWidth: 3.4
        capStyle: ShapePath.RoundCap
        PathSvg { path: root.squircleTopRimPath256 }
      }

      ShapePath {
        fillColor: "transparent"
        strokeColor: root.dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.10)
        strokeWidth: 2.8
        PathSvg { path: root.squircleBorderPath256 }
      }
    }
  }

  // Medição de alta qualidade (64x64) do formato, uma vez por ícone.
  Canvas {
    id: probe
    width: 64
    height: 64
    visible: false
    readonly property string src: (root.normalize && !root.isCalendarApp) ? root.sourceText : ""
    function measure() {
      if (!src || IconShapes.known(src)) return
      if (isImageLoaded(src)) requestPaint()
      else loadImage(src)
    }
    onSrcChanged: measure()
    Component.onCompleted: measure()
    onImageLoaded: requestPaint()
    onPaint: {
      if (!src || !isImageLoaded(src)) return
      if (!IconShapes.known(src)) {
        let ctx = getContext("2d")
        ctx.clearRect(0, 0, 64, 64)
        ctx.drawImage(src, 0, 0, 64, 64)
        IconShapes.remember(src, ctx.getImageData(0, 0, 64, 64).data, 64)
      }
      root.measured++
    }
  }
}
