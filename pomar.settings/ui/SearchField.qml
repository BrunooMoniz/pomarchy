import QtQuick
import "../shared/Tokens.js" as Tokens

// Campo de busca estilo macOS System Settings: lupa à esquerda, input limpo
// e botão circular × para limpar quando há texto.
Item {
  id: root

  property alias text: input.text
  property string placeholder: ""
  readonly property bool activeFieldFocus: input.activeFocus

  signal accepted()

  implicitWidth: 228
  implicitHeight: 30

  function focusInput() {
    input.forceActiveFocus()
    input.selectAll()
  }

  function clear() {
    input.text = ""
  }

  Rectangle {
    anchors.fill: parent
    radius: 8
    antialiasing: true
    color: Theme.fieldFill
    border.width: input.activeFocus ? 1.5 : 1
    border.color: input.activeFocus ? Tokens.withAlpha(Theme.accent, 0.85) : Theme.fieldStroke
    Behavior on border.color { ColorAnimation { duration: Tokens.motion.instant } }
  }

  Glyph {
    id: icon
    x: 9
    anchors.verticalCenter: parent.verticalCenter
    name: "search"
    size: 13
    weight: 2.2
    color: input.activeFocus ? Theme.accent : Theme.secondary
  }

  Label {
    anchors.left: icon.right
    anchors.leftMargin: 7
    anchors.right: clearBtn.visible ? clearBtn.left : parent.right
    anchors.rightMargin: 8
    anchors.verticalCenter: parent.verticalCenter
    visible: input.text.length === 0
    text: root.placeholder
    color: Theme.secondary
    font.pixelSize: Theme.body
    elide: Text.ElideRight
  }

  TextInput {
    id: input
    anchors.left: icon.right
    anchors.leftMargin: 7
    anchors.right: clearBtn.visible ? clearBtn.left : parent.right
    anchors.rightMargin: 6
    anchors.verticalCenter: parent.verticalCenter
    clip: true
    color: Theme.label
    selectionColor: Theme.accent
    selectedTextColor: Theme.accentText
    font.family: Theme.family
    font.pixelSize: Theme.body
    selectByMouse: true
    onAccepted: root.accepted()

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape && input.text.length > 0) {
        input.text = ""
        event.accepted = true
      }
    }
  }

  Item {
    id: clearBtn
    visible: input.text.length > 0
    anchors.right: parent.right
    anchors.rightMargin: 6
    anchors.verticalCenter: parent.verticalCenter
    width: 18
    height: 18

    Rectangle {
      anchors.centerIn: parent
      width: 15
      height: 15
      radius: 7.5
      antialiasing: true
      color: clearMouse.pressed ? Theme.secondary : Theme.tertiary
    }

    Glyph {
      anchors.centerIn: parent
      name: "close"
      size: 8.5
      weight: 3.0
      color: Theme.dark ? "#1c1c1e" : Theme.white
    }

    MouseArea {
      id: clearMouse
      anchors.fill: parent
      anchors.margins: -3
      cursorShape: Qt.PointingHandCursor
      onClicked: {
        input.text = ""
        input.forceActiveFocus()
      }
    }
  }
}
