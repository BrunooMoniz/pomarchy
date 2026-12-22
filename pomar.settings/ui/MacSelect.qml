import QtQuick
import QtQuick.Effects
import QtQuick.Controls as QQC
import "../shared/Tokens.js" as Tokens

// Botão pop-up / dropdown estilo macOS (Sequoia/Sonoma): mostra o valor atual
// à esquerda e o indicador duplo de setas à direita; ao clicar abre menu
// translúcido flutuante com checkmark na opção ativa, abertura inteligente
// (para cima quando não há espaço abaixo), largura ajustada à opção mais
// longa, fechamento automático ao rolar e navegação completa por teclado.
Item {
  id: root

  // Array de { value, label } (ou strings simples).
  property var options: []
  property var value
  property string placeholder: ""
  property real minWidth: 146
  property real maxWidth: 260

  property real maxOptionWidth: 0
  property bool openUpward: false
  property real popupOffsetX: 0
  property real openAnchorX: 0
  property real openAnchorY: 0
  property var scrollParent: null
  property int highlightedIndex: -1

  signal chosen(var value)

  readonly property var normalizedOptions: {
    var src = Array.isArray(options) ? options : []
    var out = []
    for (var i = 0; i < src.length; i++) {
      var item = src[i]
      if (item !== null && typeof item === "object")
        out.push({ value: item.value, label: String(item.label !== undefined ? item.label : item.value) })
      else
        out.push({ value: item, label: String(item) })
    }
    return out
  }

  readonly property string currentLabel: {
    var list = normalizedOptions
    for (var i = 0; i < list.length; i++) {
      if (list[i].value === root.value) return list[i].label
    }
    return root.placeholder || (list.length > 0 ? list[0].label : "")
  }

  readonly property int selectedIndex: {
    var list = normalizedOptions
    for (var i = 0; i < list.length; i++) {
      if (list[i].value === root.value) return i
    }
    return list.length > 0 ? 0 : -1
  }

  readonly property real computedPopupWidth: {
    var raw = Math.max(root.width, root.maxOptionWidth + 46, 184)
    var content = root.Window.contentItem
    if (content && content.width > 64) return Math.min(raw, content.width - 32)
    return raw
  }

  implicitWidth: Tokens.clamp(labelMeasure.implicitWidth + 46, root.minWidth, root.maxWidth)
  implicitHeight: 28
  opacity: enabled ? 1 : 0.45

  function recomputeOptionWidth() {
    var list = root.normalizedOptions
    var best = 0
    for (var i = 0; i < list.length; i++) {
      optionMetrics.text = list[i].label
      var w = Math.ceil(Math.max(optionMetrics.advanceWidth, optionMetrics.boundingRect.width))
      if (w > best) best = w
    }
    root.maxOptionWidth = best
  }

  function findScrollParent() {
    let p = root.parent
    while (p) {
      if (p instanceof Flickable) return p
      p = p.parent
    }
    return null
  }

  function checkAnchorMoved() {
    var content = root.Window.contentItem
    if (!content) return
    var pt = root.mapToItem(content, 0, 0)
    if (Math.abs(pt.x - root.openAnchorX) > 1 || Math.abs(pt.y - root.openAnchorY) > 1) {
      popup.close()
    }
  }

  function openMenu() {
    var list = root.normalizedOptions
    if (list.length === 0) return
    root.recomputeOptionWidth()
    root.scrollParent = root.findScrollParent()

    var w = root.computedPopupWidth
    var estContentH = list.length > 0 ? (list.length * 30 - 2) : 0
    var estPopupH = Math.min(248, estContentH) + 10
    var offsetX = Math.round(root.width - w)
    var upward = false

    var content = root.Window.contentItem
    if (content) {
      var belowPt = root.mapToItem(content, 0, root.height)
      var abovePt = root.mapToItem(content, 0, 0)
      var winH = content.height
      var spaceBelow = winH - belowPt.y - 16
      var spaceAbove = abovePt.y - 16
      upward = (belowPt.y + estPopupH > winH - 16) && (spaceAbove > spaceBelow)
      root.openAnchorX = abovePt.x
      root.openAnchorY = abovePt.y
      if (abovePt.x + offsetX < 12) offsetX = Math.round(12 - abovePt.x)
      if (abovePt.x + offsetX + w > content.width - 12)
        offsetX = Math.round(content.width - 12 - w - abovePt.x)
    }

    root.openUpward = upward
    root.popupOffsetX = offsetX
    root.highlightedIndex = root.selectedIndex
    popup.open()
  }

  function chooseIndex(idx) {
    var list = root.normalizedOptions
    if (idx < 0 || idx >= list.length) return
    var picked = list[idx].value
    popup.close()
    if (picked !== root.value) root.chosen(picked)
  }

  onNormalizedOptionsChanged: root.recomputeOptionWidth()
  Component.onCompleted: root.recomputeOptionWidth()

  TextMetrics {
    id: optionMetrics
    font.family: Theme.family
    font.pixelSize: Theme.body
    font.weight: Font.Medium
  }

  Label {
    id: labelMeasure
    visible: false
    text: root.currentLabel
    font.pixelSize: Theme.body
    font.weight: Font.Medium
  }

  Connections {
    target: root.scrollParent
    enabled: popup.visible && root.scrollParent !== null
    function onContentYChanged() { popup.close() }
  }

  Timer {
    id: posWatch
    interval: 50
    repeat: true
    running: popup.visible
    onTriggered: root.checkAnchorMoved()
  }

  RectangularShadow {
    anchors.fill: face
    radius: face.radius
    blur: 3
    offset.y: 1
    color: Tokens.withAlpha(Theme.shadow, 0.16)
  }

  Rectangle {
    id: face
    anchors.fill: parent
    radius: 7
    antialiasing: true
    color: Theme.control
    border.width: 1
    border.color: popup.visible ? Tokens.withAlpha(Theme.accent, 0.7) : Theme.controlStroke
  }

  Rectangle {
    anchors.fill: parent
    radius: face.radius
    color: trigger.pressed ? Theme.pressed : (trigger.containsMouse ? Theme.hover : "transparent")
    Behavior on color { ColorAnimation { duration: Tokens.motion.instant } }
  }

  Label {
    anchors.left: parent.left
    anchors.leftMargin: 10
    anchors.right: chevronPill.left
    anchors.rightMargin: 8
    anchors.verticalCenter: parent.verticalCenter
    text: root.currentLabel
    font.pixelSize: Theme.body
    font.weight: Font.Medium
    color: Theme.label
    elide: Text.ElideRight
  }

  Rectangle {
    id: chevronPill
    anchors.right: parent.right
    anchors.rightMargin: 5
    anchors.verticalCenter: parent.verticalCenter
    width: 18
    height: 18
    radius: 5
    antialiasing: true
    color: Theme.dark ? Tokens.withAlpha(Theme.white, 0.12) : Tokens.withAlpha(Theme.accent, 0.12)

    Glyph {
      anchors.centerIn: parent
      name: "chevronUpDown"
      size: 11
      weight: 2.3
      color: Theme.dark ? Theme.label : Theme.accent
    }
  }

  MouseArea {
    id: trigger
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: {
      if (root.normalizedOptions.length === 0) return
      if (popup.visible) popup.close()
      else root.openMenu()
    }
  }

  QQC.Popup {
    id: popup
    x: root.popupOffsetX
    y: root.openUpward ? -popup.height - 5 : root.height + 5
    width: root.computedPopupWidth
    padding: 5
    modal: false
    focus: true
    closePolicy: QQC.Popup.CloseOnEscape | QQC.Popup.CloseOnPressOutsideParent

    onOpened: {
      root.highlightedIndex = root.selectedIndex
      menuFlick.forceActiveFocus()
      menuFlick.ensureHighlightedVisible()
    }

    enter: Transition {
      NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: Tokens.motion.instant; easing.type: Easing.OutCubic }
    }
    exit: Transition {
      NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: Tokens.motion.instant; easing.type: Easing.InCubic }
    }

    background: Item {
      RectangularShadow {
        anchors.fill: menuBg
        radius: menuBg.radius
        blur: 18
        offset.y: 6
        spread: -2
        color: Tokens.withAlpha(Theme.shadow, Theme.dark ? 0.65 : 0.28)
      }

      Rectangle {
        id: menuBg
        anchors.fill: parent
        radius: 10
        antialiasing: true
        color: Tokens.glassStrong(Theme.dark)
        border.width: 1
        border.color: Theme.outline
      }
    }

    contentItem: Flickable {
      id: menuFlick
      focus: true
      implicitWidth: popup.width - 10
      implicitHeight: Math.min(248, menuCol.implicitHeight)
      contentWidth: width
      contentHeight: menuCol.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      function ensureHighlightedVisible() {
        if (root.highlightedIndex < 0) return
        var rowTop = root.highlightedIndex * 30
        var rowBottom = rowTop + 28
        if (rowTop < menuFlick.contentY) {
          menuFlick.contentY = rowTop
        } else if (rowBottom > menuFlick.contentY + menuFlick.height) {
          menuFlick.contentY = Math.max(0, rowBottom - menuFlick.height)
        }
      }

      Keys.onPressed: function(event) {
        var count = root.normalizedOptions.length
        if (event.key === Qt.Key_Escape) {
          popup.close()
          event.accepted = true
        } else if (event.key === Qt.Key_Down) {
          if (count > 0) {
            root.highlightedIndex = root.highlightedIndex < count - 1 ? root.highlightedIndex + 1 : 0
            menuFlick.ensureHighlightedVisible()
          }
          event.accepted = true
        } else if (event.key === Qt.Key_Up) {
          if (count > 0) {
            root.highlightedIndex = root.highlightedIndex > 0 ? root.highlightedIndex - 1 : count - 1
            menuFlick.ensureHighlightedVisible()
          }
          event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          if (root.highlightedIndex >= 0 && root.highlightedIndex < count) {
            root.chooseIndex(root.highlightedIndex)
          } else {
            popup.close()
          }
          event.accepted = true
        }
      }

      Column {
        id: menuCol
        width: parent.width
        spacing: 2

        Repeater {
          model: root.normalizedOptions

          Item {
            id: opt
            required property var modelData
            required property int index
            readonly property bool selected: modelData.value === root.value
            readonly property bool active: optMouse.containsMouse || opt.index === root.highlightedIndex
            width: menuCol.width
            height: 28

            Rectangle {
              anchors.fill: parent
              radius: 6
              antialiasing: true
              color: opt.active ? Theme.accent : "transparent"
            }

            Glyph {
              id: checkGlyph
              x: 7
              anchors.verticalCenter: parent.verticalCenter
              visible: opt.selected
              name: "check"
              size: 12
              weight: 2.6
              color: opt.active ? Theme.accentText : Theme.label
            }

            Label {
              anchors.left: parent.left
              anchors.leftMargin: 24
              anchors.right: parent.right
              anchors.rightMargin: 10
              anchors.verticalCenter: parent.verticalCenter
              text: opt.modelData.label
              font.pixelSize: Theme.body
              font.weight: opt.selected ? Font.Medium : Font.Normal
              color: opt.active ? Theme.accentText : Theme.label
              elide: Text.ElideRight
            }

            MouseArea {
              id: optMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: root.highlightedIndex = opt.index
              onClicked: root.chooseIndex(opt.index)
            }
          }
        }
      }
    }
  }
}
