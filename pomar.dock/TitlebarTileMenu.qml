import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.Commons
import "shared"
import "shared/Tokens.js" as Tokens
import "shared/I18n.js" as I18n

// Popover estilo macOS Sequoia para o botão verde (hover prolongado) e menu de
// contexto (clique direito) da barra de título das janelas.
PanelWindow {
  id: win

  property bool opened: false
  property bool dark: false
  property string lang: "pt"
  property var targetScreen: null
  property string targetAddress: ""
  property var targetOrigin: [0, 0]
  property real anchorX: 0
  property real anchorY: 0
  property int current: -1

  signal actionTriggered(string actionId, string address)
  signal dismissed()

  readonly property var labels: ({
    "zoom": { pt: "Maximizar / Preencher", en: "Maximize / Fill" },
    "fullscreen": { pt: "Tela cheia", en: "Full Screen" },
    "tileLeft": { pt: "Ajustar à esquerda", en: "Tile Window to Left" },
    "tileRight": { pt: "Ajustar à direita", en: "Tile Window to Right" },
    "toggleFloat": { pt: "Alternar flutuante", en: "Toggle Floating" },
    "minimize": { pt: "Minimizar", en: "Minimize" },
    "close": { pt: "Fechar", en: "Close" }
  })

  function tr(key) {
    return I18n.tr(win.labels, key, win.lang)
  }

  readonly property var rows: [
    { id: "zoom", icon: "fill", text: win.tr("zoom") },
    { id: "fullscreen", icon: "fullscreen", text: win.tr("fullscreen") },
    { separator: true },
    { id: "tile-left", icon: "left", text: win.tr("tileLeft") },
    { id: "tile-right", icon: "right", text: win.tr("tileRight") },
    { id: "toggle-float", icon: "float", text: win.tr("toggleFloat") },
    { separator: true },
    { id: "minimize", icon: "minimize", text: win.tr("minimize") },
    { id: "close", icon: "close", text: win.tr("close") }
  ]

  readonly property int inset: 6
  readonly property int rowHeight: 26

  function openAt(screen, address, origin, x, y) {
    win.targetScreen = screen
    win.targetAddress = address
    win.targetOrigin = origin || [0, 0]
    win.anchorX = x
    win.anchorY = y
    win.current = -1
    win.opened = true
  }

  function closeMenu() {
    if (!win.opened) return
    win.opened = false
    win.current = -1
  }

  function selectable(index) {
    if (index < 0 || index >= win.rows.length) return false
    var r = win.rows[index]
    return !!r && r.separator !== true
  }

  function step(delta) {
    var count = win.rows.length
    if (!count) return
    var idx = win.current
    for (var n = 0; n < count; n++) {
      idx = idx < 0 ? (delta > 0 ? 0 : count - 1) : (idx + delta + count) % count
      if (win.selectable(idx)) {
        win.current = idx
        return
      }
    }
  }

  function activate(index) {
    if (!win.selectable(index)) return
    var actionId = win.rows[index].id
    var addr = win.targetAddress
    win.closeMenu()
    win.actionTriggered(actionId, addr)
  }

  visible: win.opened && win.targetScreen !== null
  screen: win.targetScreen
  color: "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "pomar-menu"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: win.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  onVisibleChanged: {
    if (!visible) return
    win.current = -1
    appear.restart()
    Qt.callLater(function() { keys.forceActiveFocus() })
  }

  NumberAnimation {
    id: appear
    target: card
    property: "opacity"
    from: 0
    to: 1
    duration: Tokens.motion.instant
    easing.type: Easing.OutCubic
  }

  // Clique fora fecha o popover.
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.AllButtons
    onPressed: {
      win.closeMenu()
      win.dismissed()
    }
  }

  Item {
    id: keys
    focus: true
    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape) {
        win.closeMenu()
        win.dismissed()
      } else if (event.key === Qt.Key_Down) {
        win.step(1)
      } else if (event.key === Qt.Key_Up) {
        win.step(-1)
      } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) && win.selectable(win.current)) {
        win.activate(win.current)
      }
      event.accepted = true
    }
  }

  Column {
    id: measure
    visible: false
    Repeater {
      model: win.rows
      Text {
        required property var modelData
        text: modelData.separator ? "" : String(modelData.text || "")
        font.family: Style.fontFamily
        font.pixelSize: 13
      }
    }
  }

  Item {
    id: card
    width: Math.round(Tokens.clamp(measure.width + 58, 210, 300))
    height: column.height + 2 * win.inset
    x: Math.round(Tokens.clamp(win.anchorX - 18, 8, Math.max(8, win.width - width - 8)))
    y: Math.round(Tokens.clamp(win.anchorY + 4, 8, Math.max(8, win.height - height - 8)))

    Glass {
      anchors.fill: parent
      dark: win.dark
      radius: Tokens.radius.menu
      fill: Tokens.glassStrong(win.dark)
      shadowBlur: 28
      shadowOffsetY: 8
    }

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    HoverHandler { onHoveredChanged: if (!hovered) win.current = -1 }

    Column {
      id: column
      x: win.inset
      y: win.inset
      width: card.width - 2 * win.inset

      Repeater {
        model: win.rows

        Item {
          id: row
          required property var modelData
          required property int index
          readonly property bool isSeparator: modelData.separator === true
          readonly property bool highlighted: !isSeparator && win.current === index
          readonly property color fg: highlighted ? "white" : Tokens.label(win.dark)
          readonly property color iconFill: highlighted ? Qt.rgba(1, 1, 1, 0.85) : Tokens.secondaryLabel(win.dark)

          width: column.width
          height: isSeparator ? 11 : win.rowHeight

          Rectangle {
            visible: row.isSeparator
            x: 10
            width: parent.width - 20
            height: 1
            anchors.verticalCenter: parent.verticalCenter
            color: Tokens.separator(win.dark)
          }

          Rectangle {
            anchors.fill: parent
            radius: Tokens.radius.menuItem
            color: Color.accent
            visible: row.highlighted
          }

          // Ícone geométrico minimalista no estilo do popover do macOS Sequoia.
          Item {
            id: glyphBox
            visible: !row.isSeparator
            x: 10
            width: 16
            height: 12
            anchors.verticalCenter: parent.verticalCenter

            // Moldura da tela para preencher / esquerda / direita / tela cheia.
            Rectangle {
              visible: row.modelData.icon === "fill" || row.modelData.icon === "left"
                || row.modelData.icon === "right" || row.modelData.icon === "fullscreen"
              anchors.fill: parent
              radius: 2.5
              color: "transparent"
              border.width: 1.2
              border.color: row.fg
              opacity: 0.85

              Rectangle {
                visible: row.modelData.icon === "fill" || row.modelData.icon === "fullscreen"
                anchors.fill: parent
                anchors.margins: row.modelData.icon === "fullscreen" ? 1 : 2.5
                radius: 1
                color: row.iconFill
              }

              Rectangle {
                visible: row.modelData.icon === "left"
                x: 2.5
                y: 2.5
                width: Math.floor((parent.width - 5) / 2)
                height: parent.height - 5
                radius: 1
                color: row.iconFill
              }

              Rectangle {
                visible: row.modelData.icon === "right"
                x: parent.width - 2.5 - width
                y: 2.5
                width: Math.floor((parent.width - 5) / 2)
                height: parent.height - 5
                radius: 1
                color: row.iconFill
              }
            }

            // Janela flutuante sobreposta.
            Item {
              visible: row.modelData.icon === "float"
              anchors.fill: parent
              Rectangle {
                x: 0; y: 3; width: 11; height: 9; radius: 2
                color: "transparent"; border.width: 1.2; border.color: row.fg; opacity: 0.55
              }
              Rectangle {
                x: 5; y: 0; width: 11; height: 9; radius: 2
                color: row.iconFill; border.width: 1.2; border.color: row.fg
              }
            }

            // Minimizar.
            Rectangle {
              visible: row.modelData.icon === "minimize"
              anchors.centerIn: parent
              width: 10
              height: 1.6
              radius: 1
              color: row.fg
            }

            // Fechar.
            Shape {
              visible: row.modelData.icon === "close"
              anchors.centerIn: parent
              width: 10
              height: 10
              preferredRendererType: Shape.CurveRenderer
              ShapePath {
                strokeColor: row.fg
                strokeWidth: 1.5
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathSvg { path: "M1.5 1.5 L8.5 8.5 M8.5 1.5 L1.5 8.5" }
              }
            }
          }

          Text {
            visible: !row.isSeparator
            x: 34
            width: parent.width - 44
            anchors.verticalCenter: parent.verticalCenter
            text: String(row.modelData.text || "")
            textFormat: Text.PlainText
            elide: Text.ElideRight
            maximumLineCount: 1
            font.family: Style.fontFamily
            font.pixelSize: 13
            color: row.fg
          }

          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            enabled: !row.isSeparator
            onEntered: win.current = row.index
            onClicked: win.activate(row.index)
          }
        }
      }
    }
  }
}
