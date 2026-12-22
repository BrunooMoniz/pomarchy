pragma ComponentBehavior: Bound
import QtQuick
import "../shared/Tokens.js" as Tokens

// Teclado: ajustes de repetição, atraso, caixa de teste ao vivo, NumLock,
// brilho do teclado, layout de entrada (applyKeyboard + saveKeyboard) e tabela
// de atalhos do Pomarchy e do sistema.
Page {
  id: page

  title: page.app.t("page.teclado")
  intro: page.app.t("intro.teclado")
  glyph: "keyboard"
  tint: Theme.macGraphite

  readonly property int repeatRate: Number(page.app.system.kbRepeatRate !== undefined ? page.app.system.kbRepeatRate : 40)
  readonly property int repeatDelay: Number(page.app.system.kbRepeatDelay !== undefined ? page.app.system.kbRepeatDelay : 250)
  readonly property bool kbNumlock: page.app.system.kbNumlock === true
  readonly property bool kbdBacklightAvailable: page.app.system.kbdBacklightAvailable === true
  readonly property int kbdBacklight: Number(page.app.system.kbdBacklight !== undefined ? page.app.system.kbdBacklight : 50)
  readonly property bool isPt: String(page.app.lang || "pt") === "pt"

  readonly property string currentLayoutId: {
    const lay = String(page.app.system.kbLayout || "").trim().toLowerCase()
    const variant = String(page.app.system.kbVariant || "").trim().toLowerCase()
    if (!lay) return ""
    if (lay === "us" && variant === "intl") return "us-intl"
    if (variant && lay !== "br") return lay + ":" + variant
    return lay
  }

  readonly property var layoutOptions: {
    const pt = page.isPt
    const base = [
      { value: "br", label: pt ? "Português (Brasil, ABNT2)" : "Portuguese (Brazil, ABNT2)" },
      { value: "us", label: pt ? "Inglês (EUA)" : "English (US)" },
      { value: "us-intl", label: pt ? "Inglês (Internacional)" : "English (International)" },
      { value: "pt", label: pt ? "Português (Portugal)" : "Portuguese (Portugal)" },
      { value: "es", label: pt ? "Espanhol" : "Spanish" },
      { value: "de", label: pt ? "Alemão" : "German" },
      { value: "fr", label: pt ? "Francês" : "French" }
    ]
    const cur = page.currentLayoutId
    if (cur) {
      let found = false
      for (let i = 0; i < base.length; i++) {
        if (base[i].value === cur) { found = true; break }
      }
      if (!found) base.unshift({ value: cur, label: cur.toUpperCase() })
    }
    return base
  }

  function updateKeyboard(patch, persist) {
    page.app.system.applyKeyboard(patch)
    if (persist) page.app.saveKeyboard(patch)
  }

  function chooseLayout(id) {
    const raw = String(id || "").trim()
    if (!raw) return
    let lay = raw
    let variant = ""
    if (raw === "us-intl") {
      lay = "us"
      variant = "intl"
    } else if (raw.indexOf(":") >= 0) {
      const parts = raw.split(":")
      lay = parts[0]
      variant = parts.slice(1).join(":")
    }
    page.updateKeyboard({ layout: lay, variant: variant }, true)
  }

  component ShortcutRow: Item {
    id: row

    property var combos: []
    property string label: ""
    property string note: ""
    property string settingKey: ""

    width: parent ? parent.width : 0
    height: Math.max(48, texts.implicitHeight + 20)

    Rectangle {
      visible: row.y > 0
      x: Theme.rowPadX
      width: row.width - Theme.rowPadX * 2
      height: 1
      color: Theme.separator
    }

    Row {
      id: keysColumn
      x: Theme.rowPadX
      anchors.verticalCenter: parent.verticalCenter
      spacing: 8

      Repeater {
        model: row.combos
        Row {
          id: comboItem
          required property var modelData
          required property int index
          spacing: 8

          Label {
            visible: comboItem.index > 0
            anchors.verticalCenter: parent.verticalCenter
            text: page.app.t("keys.or")
            color: Theme.secondary
            font.pixelSize: Theme.small
          }

          KeyCombo {
            keys: comboItem.modelData
            size: 26
          }
        }
      }
    }

    Column {
      id: texts
      x: Theme.rowPadX + 196
      width: row.width - x - Theme.rowPadX - (toggle.visible ? toggle.width + 16 : 0)
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2

      Label {
        width: parent.width
        text: row.label
        wrapMode: Text.WordWrap
      }

      Label {
        visible: row.note !== ""
        width: parent.width
        text: row.note
        color: Theme.secondary
        font.pixelSize: Theme.small
        wrapMode: Text.WordWrap
      }
    }

    MacSwitch {
      id: toggle
      visible: row.settingKey !== ""
      anchors.right: parent.right
      anchors.rightMargin: Theme.rowPadX
      anchors.verticalCenter: parent.verticalCenter
      checked: row.settingKey !== "" && page.app.get(row.settingKey, true) === true
      onToggled: page.app.set(row.settingKey, !toggle.checked)
    }
  }

  // Digitação (estilo macOS System Settings > Keyboard)
  Group {
    title: page.app.t("kb.inputSection")

    FormRow {
      label: page.app.t("kb.repeatRate")
      description: page.app.t("kb.repeatRateHint")
      minHeight: 62

      Column {
        width: 220
        spacing: 2

        MacSlider {
          id: rateSlider
          width: parent.width
          from: 15
          to: 80
          stepSize: 1
          value: page.repeatRate
          onMoved: function(v) { page.updateKeyboard({ repeatRate: Math.round(v) }, false) }
          onReleased: function(v) { page.updateKeyboard({ repeatRate: Math.round(v) }, true) }
        }

        Item {
          width: parent.width
          height: rateSlowLbl.implicitHeight

          Label {
            id: rateSlowLbl
            x: 2
            text: page.app.t("tp.slow")
            color: Theme.secondary
            font.pixelSize: Theme.caption
          }

          Label {
            anchors.right: parent.right
            anchors.rightMargin: 2
            text: page.app.t("tp.fast")
            color: Theme.secondary
            font.pixelSize: Theme.caption
          }
        }
      }

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 48
        horizontalAlignment: Text.AlignRight
        text: Math.round(rateSlider.liveValue) + "/s"
        color: Theme.secondary
        font.pixelSize: Theme.small
      }
    }

    FormRow {
      label: page.app.t("kb.repeatDelay")
      description: page.app.t("kb.repeatDelayHint")
      minHeight: 62

      Column {
        width: 220
        spacing: 2

        MacSlider {
          id: delaySlider
          width: parent.width
          from: 150
          to: 600
          stepSize: 25
          value: page.repeatDelay
          onMoved: function(v) { page.updateKeyboard({ repeatDelay: Math.round(v) }, false) }
          onReleased: function(v) { page.updateKeyboard({ repeatDelay: Math.round(v) }, true) }
        }

        Item {
          width: parent.width
          height: delayShortLbl.implicitHeight

          Label {
            id: delayShortLbl
            x: 2
            text: page.app.t("kb.short")
            color: Theme.secondary
            font.pixelSize: Theme.caption
          }

          Label {
            anchors.right: parent.right
            anchors.rightMargin: 2
            text: page.app.t("kb.long")
            color: Theme.secondary
            font.pixelSize: Theme.caption
          }
        }
      }

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 48
        horizontalAlignment: Text.AlignRight
        text: Math.round(delaySlider.liveValue) + " ms"
        color: Theme.secondary
        font.pixelSize: Theme.small
      }
    }

    // Caixa de teste de repetição ao vivo
    FormRow {
      label: page.app.t("kb.testBox")
      minHeight: 54

      Rectangle {
        id: testField
        width: 276
        height: 32
        radius: 8
        antialiasing: true
        color: Theme.fieldFill
        border.width: testInput.activeFocus ? 1.5 : 1
        border.color: testInput.activeFocus ? Tokens.withAlpha(Theme.accent, 0.85) : Theme.fieldStroke
        Behavior on border.color { ColorAnimation { duration: Tokens.motion.instant } }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.IBeamCursor
          onClicked: testInput.forceActiveFocus()
        }

        Label {
          anchors.left: parent.left
          anchors.leftMargin: 10
          anchors.right: testClearBtn.visible ? testClearBtn.left : parent.right
          anchors.rightMargin: 8
          anchors.verticalCenter: parent.verticalCenter
          visible: testInput.text.length === 0
          text: page.app.t("kb.testPlaceholder")
          color: Theme.secondary
          font.pixelSize: Theme.body
          elide: Text.ElideRight
        }

        TextInput {
          id: testInput
          anchors.left: parent.left
          anchors.leftMargin: 10
          anchors.right: testClearBtn.visible ? testClearBtn.left : parent.right
          anchors.rightMargin: 8
          anchors.verticalCenter: parent.verticalCenter
          clip: true
          color: Theme.label
          selectionColor: Theme.accent
          selectedTextColor: Theme.accentText
          font.family: Theme.family
          font.pixelSize: Theme.body
          selectByMouse: true

          Keys.onPressed: function(ev) {
            if (ev.key === Qt.Key_Escape && testInput.text.length > 0) {
              testInput.text = ""
              ev.accepted = true
            } else if (ev.key === Qt.Key_Up || ev.key === Qt.Key_Down) {
              ev.accepted = true
            }
          }
        }

        Item {
          id: testClearBtn
          visible: testInput.text.length > 0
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
            color: testClearMouse.pressed ? Theme.secondary : Theme.tertiary
          }

          Glyph {
            anchors.centerIn: parent
            name: "close"
            size: 8.5
            weight: 3.0
            color: Theme.dark ? "#1c1c1e" : Theme.white
          }

          MouseArea {
            id: testClearMouse
            anchors.fill: parent
            anchors.margins: -3
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              testInput.text = ""
              testInput.forceActiveFocus()
            }
          }
        }
      }
    }

    SwitchRow {
      label: page.app.t("kb.numlock")
      description: page.app.t("kb.numlockHint")
      checked: page.kbNumlock
      onToggled: page.updateKeyboard({ numlock: !page.kbNumlock }, true)
    }

    FormRow {
      visible: page.kbdBacklightAvailable
      label: page.app.t("kb.backlight")

      Glyph {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        name: "sun"
        size: 16
        color: Theme.secondary
      }

      MacSlider {
        id: kbdLightSlider
        width: 204
        from: 0
        to: 100
        stepSize: 5
        value: page.kbdBacklight
        onMoved: function(v) { page.app.system.setKbdBacklight(Math.round(v)) }
        onReleased: function(v) { page.app.system.setKbdBacklight(Math.round(v)) }
      }

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 40
        horizontalAlignment: Text.AlignRight
        text: Math.round(kbdLightSlider.liveValue) + "%"
        color: Theme.secondary
        font.pixelSize: Theme.small
      }
    }
  }

  // Entrada / Layout
  Group {
    title: page.app.t("kb.layoutSection")

    FormRow {
      glyph: "globe"
      glyphColor: Theme.macBlue
      label: page.app.t("kb.layout")
      description: page.app.t("kb.layoutHint")

      MacSelect {
        minWidth: 196
        maxWidth: 250
        value: page.currentLayoutId
        options: page.layoutOptions
        onChosen: function(val) { page.chooseLayout(val) }
      }

      PushButton {
        text: page.app.t("kb.setupButton")
        onClicked: page.app.system.openKeyboardSetup()
      }
    }
  }

  // Atalhos do Pomarchy
  Group {
    title: page.app.t("keys.pomar")
    footer: page.app.t("keys.pomarHint")

    ShortcutRow {
      combos: [["⌥", page.app.t("keys.tab")]]
      label: page.app.t("keys.cmdTab")
      settingKey: "keys.cmdTab"
    }
    ShortcutRow {
      combos: [["⌘", "⌥", page.app.t("keys.space")]]
      label: page.app.t("keys.launchpad")
      settingKey: "keys.launchpad"
    }
    ShortcutRow {
      combos: [["⌘", "⌃", "↑"]]
      label: page.app.t("keys.mission")
      settingKey: "keys.missionControl"
    }
    ShortcutRow {
      combos: [["⌘", "⌃", "↓"]]
      label: page.app.t("keys.expose")
      note: page.app.t("keys.exposeNote")
    }
    ShortcutRow {
      combos: [["⌘", "M"]]
      label: page.app.t("keys.minimize")
      settingKey: "keys.minimize"
    }
    ShortcutRow {
      combos: [["⌘", "⌥", "D"]]
      label: page.app.t("keys.dock")
      settingKey: "keys.dockToggle"
    }
  }

  // Atalhos do sistema
  Group {
    title: page.app.t("keys.system")
    footer: page.app.t("keys.systemHint")

    ShortcutRow {
      combos: [["⌘", page.app.t("keys.space")]]
      label: page.app.t("keys.search")
    }
    ShortcutRow {
      combos: [["⌘", "W"]]
      label: page.app.t("keys.closeWindow")
    }
    ShortcutRow {
      combos: [["⌘", "C"], ["⌘", "V"]]
      label: page.app.t("keys.copyPaste")
    }
    ShortcutRow {
      combos: [["⌘", "1…9"]]
      label: page.app.t("keys.desktops")
    }
  }

  // Onde ficam as teclas
  Group {
    title: page.app.t("keys.legend")
    footer: page.app.t("keys.legendHint")

    ShortcutRow {
      combos: [["⌘"]]
      label: page.app.t("keys.cmdName")
    }
    ShortcutRow {
      combos: [["⌥"]]
      label: page.app.t("keys.optName")
    }
    ShortcutRow {
      combos: [["⌃"]]
      label: page.app.t("keys.ctrlName")
    }
    ShortcutRow {
      combos: [["⇧"]]
      label: page.app.t("keys.shiftName")
    }
  }
}
