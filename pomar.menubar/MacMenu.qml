import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import "shared"
import "shared/Tokens.js" as Tokens

// Menu suspenso no estilo do macOS: vidro, itens de 13 px, destaque azul com
// texto branco, coluna dedicada de checkmark, atalho alinhado à direita,
// navegação completa por teclado, submenus e confirmação embutida.
//
// items: [{ label, shortcut?, action?, enabled?, checked?, separator?,
//           submenu?: [...], confirm?: { title, button, cancel } }]
PopupWindow {
  id: menu

  property var items: []
  property Item anchorItem: null
  property bool dark: true
  property bool isSubmenu: false
  property var confirming: null
  property int hoveredIndex: -1
  property int selectedIndex: -1

  signal done()
  signal stepBar(int delta)

  readonly property var anchorWindow: anchorItem && anchorItem.QsWindow ? anchorItem.QsWindow.window : null
  readonly property bool hasChecks: {
    var list = menu.items || []
    for (var i = 0; i < list.length; i++) {
      if (list[i] && list[i].checked !== undefined) return true
    }
    return false
  }
  readonly property int checkColWidth: menu.hasChecks ? 16 : 0

  function selectable(index) {
    if (!menu.items || index < 0 || index >= menu.items.length) return false
    var item = menu.items[index]
    return !!item && item.separator !== true && item.enabled !== false
  }

  function step(delta) {
    var count = menu.items ? menu.items.length : 0
    if (count === 0) return
    var idx = menu.selectedIndex
    for (var n = 0; n < count; n++) {
      idx = idx < 0 ? (delta > 0 ? 0 : count - 1) : (idx + delta + count) % count
      if (menu.selectable(idx)) {
        menu.selectedIndex = idx
        menu.hoveredIndex = idx
        return
      }
    }
  }

  function openSubmenuFor(index, focusFirst) {
    if (!menu.selectable(index)) return false
    var item = menu.items[index]
    if (!item || !item.submenu) return false
    var targetRow = itemRepeater.itemAt(index)
    if (!targetRow) return false
    submenu.items = item.submenu
    submenu.parentIndex = index
    submenu.anchorItem = targetRow
    submenu.openMenu(focusFirst === true)
    return true
  }

  function openMenu() {
    menu.confirming = null
    menu.hoveredIndex = -1
    menu.selectedIndex = -1
    menu.visible = true
    Qt.callLater(function() { keyFocus.forceActiveFocus() })
  }

  function closeMenu() {
    if (submenu.visible) submenu.closeMenu()
    menu.visible = false
    menu.confirming = null
    menu.hoveredIndex = -1
    menu.selectedIndex = -1
  }

  function run(item) {
    if (!item || item.enabled === false || item.separator) return
    if (item.submenu) return
    if (item.confirm && !menu.confirming) { menu.confirming = item; return }
    menu.closeMenu()
    menu.done()
    if (typeof item.action === "function") item.action()
  }

  function handleKey(event) {
    if (menu.confirming) {
      if (event.key === Qt.Key_Escape) {
        menu.confirming = null
        event.accepted = true
      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        menu.run(menu.confirming)
        event.accepted = true
      }
      return
    }
    if (submenu.visible) {
      if (event.key === Qt.Key_Down) {
        submenu.step(1)
        event.accepted = true
      } else if (event.key === Qt.Key_Up) {
        submenu.step(-1)
        event.accepted = true
      } else if (event.key === Qt.Key_Left) {
        submenu.closeMenu()
        Qt.callLater(function() { keyFocus.forceActiveFocus() })
        event.accepted = true
      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        submenu.activateCurrent()
        event.accepted = true
      } else if (event.key === Qt.Key_Escape) {
        menu.closeMenu()
        menu.done()
        event.accepted = true
      }
      return
    }
    if (event.key === Qt.Key_Down) {
      menu.step(1)
      event.accepted = true
    } else if (event.key === Qt.Key_Up) {
      menu.step(-1)
      event.accepted = true
    } else if (event.key === Qt.Key_Right) {
      if (!menu.openSubmenuFor(menu.selectedIndex, true)) menu.stepBar(1)
      event.accepted = true
    } else if (event.key === Qt.Key_Left) {
      menu.stepBar(-1)
      event.accepted = true
    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (menu.selectable(menu.selectedIndex)) {
        var current = menu.items[menu.selectedIndex]
        if (current.submenu) menu.openSubmenuFor(menu.selectedIndex, true)
        else menu.run(current)
      }
      event.accepted = true
    } else if (event.key === Qt.Key_Escape) {
      menu.closeMenu()
      menu.done()
      event.accepted = true
    }
  }

  anchor.item: anchorItem
  anchor.edges: isSubmenu ? Edges.Right | Edges.Top : Edges.Bottom | Edges.Left
  anchor.gravity: Edges.Bottom | Edges.Right
  anchor.margins.top: isSubmenu ? -6 : 4
  implicitWidth: Math.max(230, column.implicitWidth + 12)
  implicitHeight: menu.confirming ? confirmBox.implicitHeight + 28 : column.implicitHeight + 12
  color: "transparent"
  visible: false

  // Inclui a janela da barra para permitir troca instantânea de menu no hover
  // (menu tracking do macOS) enquanto cliques fora fecham o menu.
  HyprlandFocusGrab {
    windows: {
      if (menu.isSubmenu) return []
      var list = [menu, submenu]
      if (menu.anchorWindow) list.push(menu.anchorWindow)
      return list
    }
    active: menu.visible && !menu.isSubmenu
    onCleared: { menu.closeMenu(); menu.done() }
  }

  Glass {
    anchors.fill: parent
    dark: menu.dark
    radius: Tokens.radius.menu
    fill: Tokens.glassStrong(menu.dark)
    shadowBlur: 24
    shadowOffsetY: 8
  }

  FocusScope {
    id: keyFocus
    anchors.fill: parent
    focus: menu.visible
    Keys.onPressed: function(event) { menu.handleKey(event) }
  }

  Column {
    id: column
    visible: !menu.confirming
    x: 6
    y: 6
    width: menu.width - 12

    Repeater {
      id: itemRepeater
      model: menu.items
      delegate: Item {
        id: row
        required property var modelData
        required property int index
        readonly property bool isSeparator: modelData.separator === true
        readonly property bool itemEnabled: modelData.enabled !== false
        readonly property bool highlighted: itemEnabled && !isSeparator
          && (menu.selectedIndex === index || (submenu.visible && submenu.parentIndex === index))
        width: column.width
        implicitWidth: (menu.hasChecks ? 26 : 12) + label.implicitWidth + shortcut.implicitWidth + 48
        height: isSeparator ? 11 : 22

        Rectangle {
          visible: row.isSeparator
          anchors.verticalCenter: parent.verticalCenter
          x: 8
          width: parent.width - 16
          height: 1
          color: Tokens.separator(menu.dark)
        }

        Rectangle {
          anchors.fill: parent
          radius: Tokens.radius.menuItem
          color: Color.accent
          visible: row.highlighted
        }

        // Coluna dedicada de 16 px para checkmarks quando o menu possui itens checked.
        Item {
          visible: !row.isSeparator && menu.hasChecks
          x: 8
          width: 16
          height: parent.height

          Shape {
            visible: row.modelData.checked === true
            anchors.centerIn: parent
            width: 10
            height: 10
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
              strokeColor: row.highlighted ? "white" : (row.itemEnabled ? Tokens.label(menu.dark) : Tokens.secondaryLabel(menu.dark))
              strokeWidth: 1.7
              fillColor: "transparent"
              capStyle: ShapePath.RoundCap
              joinStyle: ShapePath.RoundJoin
              startX: 1; startY: 5.5
              PathLine { x: 4; y: 8.5 }
              PathLine { x: 9; y: 1.5 }
            }
          }
        }

        Text {
          id: label
          visible: !row.isSeparator
          anchors.verticalCenter: parent.verticalCenter
          x: menu.hasChecks ? 26 : 12
          text: row.modelData.label || ""
          textFormat: Text.PlainText
          color: row.highlighted ? "white" : (row.itemEnabled ? Tokens.label(menu.dark) : Tokens.secondaryLabel(menu.dark))
          font.pixelSize: 13
          font.family: Style.fontFamily
        }

        Text {
          id: shortcut
          visible: !row.isSeparator
          anchors.verticalCenter: parent.verticalCenter
          anchors.right: parent.right
          anchors.rightMargin: 12
          text: row.modelData.submenu ? "›" : (row.modelData.shortcut || "")
          textFormat: Text.PlainText
          color: row.highlighted ? Qt.rgba(1, 1, 1, 0.85) : Tokens.secondaryLabel(menu.dark)
          font.pixelSize: row.modelData.submenu ? 16 : 13
          font.family: Style.fontFamily
        }

        MouseArea {
          id: area
          anchors.fill: parent
          hoverEnabled: true
          enabled: !row.isSeparator
          onEntered: {
            menu.hoveredIndex = row.index
            menu.selectedIndex = row.itemEnabled ? row.index : -1
            if (row.modelData.submenu && row.itemEnabled) {
              menu.openSubmenuFor(row.index, false)
            } else if (submenu.visible) {
              submenu.closeMenu()
            }
          }
          onExited: {
            if (menu.selectedIndex === row.index && !(submenu.visible && submenu.parentIndex === row.index))
              menu.selectedIndex = -1
          }
          onClicked: {
            if (row.modelData.submenu && row.itemEnabled) menu.openSubmenuFor(row.index, true)
            else menu.run(row.modelData)
          }
        }
      }
    }
  }

  // Confirmação embutida: o menu vira uma pergunta com dois botões.
  Column {
    id: confirmBox
    visible: !!menu.confirming
    x: 14
    y: 14
    width: menu.width - 28
    spacing: 12

    Text {
      id: confirmTitle
      width: parent.width
      wrapMode: Text.WordWrap
      text: menu.confirming && menu.confirming.confirm ? menu.confirming.confirm.title : ""
      color: Tokens.label(menu.dark)
      font.pixelSize: 13
      font.weight: Font.DemiBold
      font.family: Style.fontFamily
    }

    Row {
      id: buttons
      anchors.right: parent.right
      spacing: 8
      height: 26

      Rectangle {
        width: cancelText.implicitWidth + 24
        height: 26
        radius: 7
        color: cancelArea.containsMouse ? Tokens.pressed(menu.dark) : Tokens.hover(menu.dark)
        Text {
          id: cancelText
          anchors.centerIn: parent
          text: menu.confirming && menu.confirming.confirm ? menu.confirming.confirm.cancel : ""
          color: Tokens.label(menu.dark)
          font.pixelSize: 13
          font.family: Style.fontFamily
        }
        MouseArea { id: cancelArea; anchors.fill: parent; hoverEnabled: true; onClicked: menu.confirming = null }
      }

      Rectangle {
        width: okText.implicitWidth + 24
        height: 26
        radius: 7
        color: okArea.containsMouse ? Qt.darker(Color.accent, 1.1) : Color.accent
        Text {
          id: okText
          anchors.centerIn: parent
          text: menu.confirming && menu.confirming.confirm ? menu.confirming.confirm.button : ""
          color: "white"
          font.pixelSize: 13
          font.weight: Font.DemiBold
          font.family: Style.fontFamily
        }
        MouseArea { id: okArea; anchors.fill: parent; hoverEnabled: true; onClicked: menu.run(menu.confirming) }
      }
    }
  }

  MacMenuSub {
    id: submenu
    dark: menu.dark
    onClosed: Qt.callLater(function() { keyFocus.forceActiveFocus() })
    onDone: { menu.closeMenu(); menu.done() }
  }
}
