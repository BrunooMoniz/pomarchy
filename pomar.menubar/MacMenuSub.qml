import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.Commons
import "shared"
import "shared/Tokens.js" as Tokens

// Submenu de um MacMenu (um nível só: o QML não deixa um componente conter a
// si mesmo, e o macOS raramente passa disso na barra de menus).
PopupWindow {
  id: sub

  property var items: []
  property Item anchorItem: null
  property int parentIndex: -1
  property bool dark: true
  property int selectedIndex: -1

  signal done()
  signal subClosed()

  readonly property bool hasChecks: {
    var list = sub.items || []
    for (var i = 0; i < list.length; i++) {
      if (list[i] && list[i].checked !== undefined) return true
    }
    return false
  }
  readonly property int checkColWidth: sub.hasChecks ? 16 : 0

  function selectable(index) {
    if (!sub.items || index < 0 || index >= sub.items.length) return false
    var item = sub.items[index]
    return !!item && item.separator !== true && item.enabled !== false
  }

  function step(delta) {
    var count = sub.items ? sub.items.length : 0
    if (count === 0) return
    var idx = sub.selectedIndex
    for (var n = 0; n < count; n++) {
      idx = idx < 0 ? (delta > 0 ? 0 : count - 1) : (idx + delta + count) % count
      if (sub.selectable(idx)) {
        sub.selectedIndex = idx
        return
      }
    }
  }

  function selectFirst() {
    sub.selectedIndex = -1
    sub.step(1)
  }

  function activateItem(item) {
    if (!item || item.separator === true || item.enabled === false) return
    sub.closeMenu()
    sub.done()
    if (typeof item.action === "function") item.action()
  }

  function activateCurrent() {
    if (!sub.selectable(sub.selectedIndex)) return
    sub.activateItem(sub.items[sub.selectedIndex])
  }

  function openMenu(focusFirst) {
    sub.selectedIndex = -1
    sub.visible = true
    if (focusFirst) sub.selectFirst()
    Qt.callLater(function() { keyFocus.forceActiveFocus() })
  }

  function closeMenu() {
    sub.visible = false
    sub.selectedIndex = -1
  }

  anchor.item: anchorItem
  anchor.edges: Edges.Right | Edges.Top
  anchor.gravity: Edges.Bottom | Edges.Right
  anchor.margins.top: -6
  anchor.margins.left: 4
  implicitWidth: Math.max(180, column.implicitWidth + 12)
  implicitHeight: column.implicitHeight + 12
  color: "transparent"
  visible: false

  Glass {
    anchors.fill: parent
    dark: sub.dark
    radius: Tokens.radius.menu
    fill: Tokens.glassStrong(sub.dark)
    shadowBlur: 24
    shadowOffsetY: 8
  }

  FocusScope {
    id: keyFocus
    anchors.fill: parent
    focus: sub.visible
    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Down) {
        sub.step(1)
        event.accepted = true
      } else if (event.key === Qt.Key_Up) {
        sub.step(-1)
        event.accepted = true
      } else if (event.key === Qt.Key_Left) {
        sub.closeMenu()
        sub.subClosed()
        event.accepted = true
      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        sub.activateCurrent()
        event.accepted = true
      } else if (event.key === Qt.Key_Escape) {
        sub.closeMenu()
        sub.done()
        event.accepted = true
      }
    }
  }

  Column {
    id: column
    x: 6
    y: 6
    width: sub.width - 12

    Repeater {
      model: sub.items
      delegate: Item {
        id: row
        required property var modelData
        required property int index
        readonly property bool itemEnabled: modelData.enabled !== false
        readonly property bool isSeparator: modelData.separator === true
        readonly property bool highlighted: itemEnabled && !isSeparator && sub.selectedIndex === index

        width: column.width
        implicitWidth: (sub.hasChecks ? 26 : 12) + label.implicitWidth + (shortcut.implicitWidth > 0 ? shortcut.implicitWidth + 24 : 20) + 12
        height: isSeparator ? 11 : 22

        Rectangle {
          visible: row.isSeparator
          anchors.verticalCenter: parent.verticalCenter
          x: 8
          width: parent.width - 16
          height: 1
          color: Tokens.separator(sub.dark)
        }

        Rectangle {
          anchors.fill: parent
          radius: Tokens.radius.menuItem
          color: Color.accent
          visible: row.highlighted
        }

        // Coluna dedicada de 16 px para checkmarks quando o submenu possui itens checked.
        Item {
          visible: !row.isSeparator && sub.hasChecks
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
              strokeColor: row.highlighted ? "white" : (row.itemEnabled ? Tokens.label(sub.dark) : Tokens.secondaryLabel(sub.dark))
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
          x: sub.hasChecks ? 26 : 12
          text: row.modelData.label || ""
          textFormat: Text.PlainText
          color: row.highlighted ? "white" : (row.itemEnabled ? Tokens.label(sub.dark) : Tokens.secondaryLabel(sub.dark))
          font.pixelSize: 13
          font.family: Style.fontFamily
        }

        Text {
          id: shortcut
          visible: !row.isSeparator && String(row.modelData.shortcut || "").length > 0
          anchors.verticalCenter: parent.verticalCenter
          anchors.right: parent.right
          anchors.rightMargin: 12
          text: row.modelData.shortcut || ""
          textFormat: Text.PlainText
          color: row.highlighted ? Qt.rgba(1, 1, 1, 0.85) : Tokens.secondaryLabel(sub.dark)
          font.pixelSize: 13
          font.family: Style.fontFamily
        }

        MouseArea {
          id: area
          anchors.fill: parent
          hoverEnabled: true
          enabled: !row.isSeparator
          onEntered: sub.selectedIndex = row.itemEnabled ? row.index : -1
          onExited: if (sub.selectedIndex === row.index) sub.selectedIndex = -1
          onClicked: sub.activateItem(row.modelData)
        }
      }
    }
  }
}
