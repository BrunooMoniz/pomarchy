import QtQuick

// Som: Efeitos Sonoros estilo macOS no topo (alerta com preview ao vivo,
// efeitos da interface, som da Lixeira com botão Testar e volume dos alertas),
// seguido de controles reais de Saída e Entrada (PipeWire / PulseAudio).
Page {
  id: page

  title: app.t("page.som")
  intro: app.t("intro.som")
  glyph: "sound"
  tint: Theme.macPink

  readonly property string alertSound: String(app.get("sounds.alert", "tink") || "tink")
  readonly property int alertVolume: Math.round(Number(app.live("sounds.volume", 80)))
  readonly property bool uiEffectsOn: app.get("sounds.enabled", true) === true
  readonly property bool trashSoundOn: app.get("sounds.trash", true) === true && app.get("dock.trashSound", true) === true

  readonly property var outputDeviceOptions: {
    let list = app.system.outputDevices || []
    let out = []
    for (let i = 0; i < list.length; i++) {
      out.push({ value: list[i].name, label: list[i].description || list[i].name })
    }
    return out
  }

  readonly property var inputDeviceOptions: {
    let list = app.system.inputDevices || []
    let out = []
    for (let i = 0; i < list.length; i++) {
      out.push({ value: list[i].name, label: list[i].description || list[i].name })
    }
    return out
  }

  readonly property string currentOutputDevice: {
    if (app.system.defaultOutputDevice) return app.system.defaultOutputDevice
    let list = app.system.outputDevices || []
    for (let i = 0; i < list.length; i++) {
      if (list[i].isDefault) return list[i].name
    }
    return list.length > 0 ? list[0].name : ""
  }

  readonly property string currentInputDevice: {
    if (app.system.defaultInputDevice) return app.system.defaultInputDevice
    let list = app.system.inputDevices || []
    for (let i = 0; i < list.length; i++) {
      if (list[i].isDefault) return list[i].name
    }
    return list.length > 0 ? list[0].name : ""
  }

  // 1. Efeitos Sonoros (topo, igual ao macOS)
  Group {
    title: app.t("som.effects")

    FormRow {
      label: app.t("som.alertSound")
      description: app.t("som.alertSoundHint")

      PushButton {
        glyph: "play"
        text: app.t("som.test")
        onClicked: app.sound.playAlert(page.alertSound, true)
      }

      MacSelect {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        minWidth: 120
        value: page.alertSound
        options: [
          { value: "tink", label: app.t("som.alert.tink") },
          { value: "pop", label: app.t("som.alert.pop") },
          { value: "glass", label: app.t("som.alert.glass") },
          { value: "basso", label: app.t("som.alert.basso") }
        ]
        onChosen: function(val) {
          app.set("sounds.alert", val)
          app.sound.playAlert(val, true)
        }
      }
    }

    FormRow {
      label: app.t("som.alertVolume")

      MacSlider {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 210
        from: 0
        to: 100
        stepSize: 1
        value: page.alertVolume
        onMoved: function(v) { app.setLive("sounds.volume", Math.round(v)) }
        onReleased: function(v) {
          let rounded = Math.round(v)
          app.commitLive("sounds.volume", rounded)
          app.sound.playAlert(page.alertSound, true)
        }
      }

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 38
        horizontalAlignment: Text.AlignRight
        text: page.alertVolume + "%"
        color: Theme.secondary
        font.pixelSize: Theme.small
      }
    }

    SwitchRow {
      label: app.t("som.uiEffects")
      description: app.t("som.uiEffectsHint")
      checked: page.uiEffectsOn
      onToggled: app.set("sounds.enabled", !page.uiEffectsOn)
    }

    FormRow {
      label: app.t("som.trashSound")
      description: app.t("som.trashSoundHint")
      enabled: page.uiEffectsOn

      PushButton {
        glyph: "play"
        text: app.t("som.test")
        onClicked: app.sound.playTrashEmpty(true)
      }

      MacSwitch {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        checked: page.trashSoundOn
        onToggled: app.setTrashSound(!page.trashSoundOn)
      }
    }
  }

  // 2. Saída
  Group {
    title: app.t("som.output")

    FormRow {
      visible: !app.system.audioAvailable
      label: app.t("som.unavailable")
      labelItem.color: Theme.secondary
    }

    FormRow {
      visible: app.system.audioAvailable
      label: app.t("som.outputVolume")

      Glyph {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        name: app.system.outputMuted || app.system.outputVolume === 0 ? "mute" : "sound"
        size: 16
        color: Theme.secondary
      }

      MacSlider {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 210
        from: 0
        to: 100
        stepSize: 1
        value: app.system.outputMuted ? 0 : app.system.outputVolume
        onMoved: function(v) { app.system.setOutputVolume(v) }
        onReleased: function(v) { app.system.setOutputVolume(v) }
      }

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 38
        horizontalAlignment: Text.AlignRight
        text: (app.system.outputMuted ? 0 : app.system.outputVolume) + "%"
        color: Theme.secondary
        font.pixelSize: Theme.small
      }
    }

    SwitchRow {
      visible: app.system.audioAvailable
      label: app.t("som.muteOutput")
      checked: app.system.outputMuted
      onToggled: app.system.setOutputMuted(!app.system.outputMuted)
    }

    FormRow {
      visible: app.system.audioAvailable && page.outputDeviceOptions.length > 0
      label: app.t("som.outputDevice")

      MacSelect {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        minWidth: 210
        maxWidth: 340
        value: page.currentOutputDevice
        placeholder: app.t("som.noDevices")
        options: page.outputDeviceOptions
        onChosen: function(val) { app.system.setDefaultOutput(val) }
      }
    }
  }

  // 3. Entrada (Microfone)
  Group {
    visible: app.system.audioAvailable
    title: app.t("som.input")

    FormRow {
      label: app.t("som.inputVolume")

      Glyph {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        name: "mic"
        size: 16
        color: app.system.inputMuted ? Theme.tertiary : Theme.secondary
      }

      MacSlider {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 210
        from: 0
        to: 100
        stepSize: 1
        value: app.system.inputMuted ? 0 : app.system.inputVolume
        onMoved: function(v) { app.system.setInputVolume(v) }
        onReleased: function(v) { app.system.setInputVolume(v) }
      }

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 38
        horizontalAlignment: Text.AlignRight
        text: (app.system.inputMuted ? 0 : app.system.inputVolume) + "%"
        color: Theme.secondary
        font.pixelSize: Theme.small
      }
    }

    SwitchRow {
      label: app.t("som.muteInput")
      checked: app.system.inputMuted
      onToggled: app.system.setInputMuted(!app.system.inputMuted)
    }

    FormRow {
      visible: page.inputDeviceOptions.length > 0
      label: app.t("som.inputDevice")

      MacSelect {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        minWidth: 210
        maxWidth: 340
        value: page.currentInputDevice
        placeholder: app.t("som.noDevices")
        options: page.inputDeviceOptions
        onChosen: function(val) { app.system.setDefaultInput(val) }
      }
    }
  }
}
