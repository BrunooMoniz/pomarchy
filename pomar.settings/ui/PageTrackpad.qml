pragma ComponentBehavior: Bound
import QtQuick

// Trackpad: ativação geral, seção "Apontar e Rolar" ligada ao SystemBridge
// (applyTrackpad instantâneo via hyprctl + saveTrackpad em settings.json) e
// todas as cenas animadas de gestos multi-toque estilo Mac.
Page {
  id: page

  title: page.app.t("page.trackpad")
  intro: page.app.t("intro.trackpad")
  glyph: "trackpad"
  tint: Theme.macGraphite

  readonly property bool touchpadEnabled: page.app.system.touchpadEnabled !== false
  readonly property real sensitivity: Number(page.app.system.trackpadSensitivity !== undefined ? page.app.system.trackpadSensitivity : 0.4)
  readonly property real scrollFactor: Number(page.app.system.trackpadScrollFactor !== undefined ? page.app.system.trackpadScrollFactor : 0.6)
  readonly property bool naturalScroll: page.app.system.trackpadNaturalScroll !== false
  readonly property bool tapToClick: page.app.system.trackpadTapToClick !== false
  readonly property bool clickfinger: page.app.system.trackpadClickfinger !== false
  readonly property bool disableWhileTyping: page.app.system.trackpadDisableWhileTyping !== false
  readonly property bool drag3fg: page.app.system.trackpadDrag3fg === true
  readonly property string accelProfile: String(page.app.system.trackpadAccelProfile || "adaptive")
  readonly property var touchpadDevices: Array.isArray(page.app.system.touchpadDevices) ? page.app.system.touchpadDevices : []

  readonly property string deviceFooter: {
    if (page.touchpadDevices.length === 0) return ""
    const names = []
    for (let i = 0; i < page.touchpadDevices.length; i++) {
      const item = page.touchpadDevices[i]
      const name = (item !== null && typeof item === "object") ? String(item.name || "") : String(item || "")
      if (name) names.push(name)
    }
    if (names.length === 0) return ""
    const joined = names.join(", ")
    const raw = page.app.t("tp.deviceDetected", joined)
    return raw.indexOf(joined) >= 0 ? raw : (raw + ": " + joined)
  }

  readonly property bool gestures: page.app.get("gestures.enabled", true) === true
  readonly property int spaces: page.app.get("gestures.spacesFingers", 3)
  readonly property int mission: page.app.get("gestures.missionFingers", 3)
  readonly property bool pinch: page.app.get("gestures.launchpadPinch", true) === true

  readonly property var clickfingerOptions: [
    { value: true, label: page.app.t("tp.clickfingerTwo") },
    { value: false, label: page.app.t("tp.clickfingerCorner") }
  ]

  readonly property var accelOptions: [
    { value: "adaptive", label: page.app.t("tp.accelAdaptive") },
    { value: "flat", label: page.app.t("tp.accelFlat") }
  ]

  readonly property var fingerOptions: [
    { value: 3, label: page.app.t("fingers.3short") },
    { value: 4, label: page.app.t("fingers.4short") }
  ]

  function updateTrackpad(patch, persist) {
    page.app.system.applyTrackpad(patch)
    if (persist) page.app.saveTrackpad(patch)
  }

  function formatSensitivity(val) {
    const n = Number(val)
    if (Math.abs(n) < 0.005) return "0.00"
    return (n > 0 ? "+" : "") + n.toFixed(2)
  }

  // Linha de gesto: ilustração à esquerda, nome, explicação e controle à direita.
  component GestureRow: Item {
    id: row

    property string gesture: "spaces"
    property int fingers: 3
    property string title: ""
    property string description: ""
    property string note: ""
    property bool live: true
    default property alias control: controlSlot.data

    width: parent ? parent.width : 0
    height: Math.max(scene.height, texts.implicitHeight) + 28
    opacity: row.live ? 1 : 0.5

    Rectangle {
      visible: row.y > 0
      x: Theme.rowPadX
      width: row.width - Theme.rowPadX * 2
      height: 1
      color: Theme.separator
    }

    GestureScene {
      id: scene
      x: 8
      anchors.verticalCenter: parent.verticalCenter
      width: 320
      height: 150
      gesture: row.gesture
      fingers: row.fingers
      active: row.live
    }

    Column {
      id: texts
      anchors.left: scene.right
      anchors.leftMargin: 14
      anchors.right: parent.right
      anchors.rightMargin: Theme.rowPadX + 4
      anchors.verticalCenter: parent.verticalCenter
      spacing: 5

      Label {
        width: parent.width
        text: row.title
        font.pixelSize: Theme.subtitle
        font.weight: Font.DemiBold
        wrapMode: Text.WordWrap
      }

      Label {
        width: parent.width
        text: row.description
        color: Theme.secondary
        wrapMode: Text.WordWrap
        lineHeight: 1.1
      }

      Label {
        visible: row.note !== ""
        width: parent.width
        text: row.note
        color: Theme.secondary
        font.pixelSize: Theme.small
        wrapMode: Text.WordWrap
      }

      Item { width: 1; height: controlSlot.children.length > 0 ? 4 : 0 }

      Row {
        id: controlSlot
        spacing: 8
      }
    }
  }

  // Ativar / desativar o trackpad
  Group {
    footer: page.deviceFooter

    SwitchRow {
      glyph: "trackpad"
      glyphColor: Theme.macGraphite
      label: page.app.t("tp.enabled")
      description: page.app.t("tp.enabledHint")
      checked: page.touchpadEnabled
      onToggled: page.app.system.setTouchpadEnabled(!page.touchpadEnabled)
    }
  }

  // Apontar e Rolar
  Group {
    title: page.app.t("tp.pointing")
    enabled: page.touchpadEnabled

    FormRow {
      label: page.app.t("tp.sensitivity")
      description: page.app.t("tp.sensitivityHint")
      minHeight: 62

      Column {
        width: 220
        spacing: 2

        MacSlider {
          id: sensSlider
          width: parent.width
          from: -0.8
          to: 1.0
          stepSize: 0.05
          value: page.sensitivity
          onMoved: function(v) {
            const snapped = Math.round(v * 20) / 20
            page.updateTrackpad({ sensitivity: snapped }, false)
          }
          onReleased: function(v) {
            const snapped = Math.round(v * 20) / 20
            page.updateTrackpad({ sensitivity: snapped }, true)
          }
        }

        Item {
          width: parent.width
          height: sensSlowLbl.implicitHeight

          Label {
            id: sensSlowLbl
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
        width: 44
        horizontalAlignment: Text.AlignRight
        text: page.formatSensitivity(sensSlider.liveValue)
        color: Theme.secondary
        font.pixelSize: Theme.small
      }
    }

    FormRow {
      label: page.app.t("tp.scrollSpeed")
      description: page.app.t("tp.scrollSpeedHint")
      minHeight: 62

      Column {
        width: 220
        spacing: 2

        MacSlider {
          id: scrollSlider
          width: parent.width
          from: 0.2
          to: 2.5
          stepSize: 0.1
          value: page.scrollFactor
          onMoved: function(v) {
            const snapped = Math.round(v * 10) / 10
            page.updateTrackpad({ scrollFactor: snapped }, false)
          }
          onReleased: function(v) {
            const snapped = Math.round(v * 10) / 10
            page.updateTrackpad({ scrollFactor: snapped }, true)
          }
        }

        Item {
          width: parent.width
          height: scrollSlowLbl.implicitHeight

          Label {
            id: scrollSlowLbl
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
        width: 44
        horizontalAlignment: Text.AlignRight
        text: scrollSlider.liveValue.toFixed(1) + "×"
        color: Theme.secondary
        font.pixelSize: Theme.small
      }
    }

    SwitchRow {
      label: page.app.t("tp.naturalScroll")
      description: page.app.t("tp.naturalScrollHint")
      checked: page.naturalScroll
      onToggled: page.updateTrackpad({ naturalScroll: !page.naturalScroll }, true)
    }

    SwitchRow {
      label: page.app.t("tp.tapToClick")
      description: page.app.t("tp.tapToClickHint")
      checked: page.tapToClick
      onToggled: page.updateTrackpad({ tapToClick: !page.tapToClick }, true)
    }

    FormRow {
      label: page.app.t("tp.clickfinger")
      description: page.app.t("tp.clickfingerHint")

      Segmented {
        options: page.clickfingerOptions
        value: page.clickfinger
        onChosen: function(val) { page.updateTrackpad({ clickfinger: val }, true) }
      }
    }

    SwitchRow {
      label: page.app.t("tp.disableWhileTyping")
      description: page.app.t("tp.disableWhileTypingHint")
      checked: page.disableWhileTyping
      onToggled: page.updateTrackpad({ disableWhileTyping: !page.disableWhileTyping }, true)
    }

    SwitchRow {
      label: page.app.t("tp.drag3fg")
      description: page.app.t("tp.drag3fgHint")
      checked: page.drag3fg
      onToggled: page.updateTrackpad({ drag3fg: !page.drag3fg }, true)
    }

    FormRow {
      label: page.app.t("tp.accelProfile")

      Segmented {
        options: page.accelOptions
        value: page.accelProfile
        onChosen: function(val) { page.updateTrackpad({ accelProfile: val }, true) }
      }
    }
  }

  // Interruptor geral dos gestos
  Group {
    enabled: page.touchpadEnabled

    SwitchRow {
      label: page.app.t("trackpad.enable")
      description: page.app.t("trackpad.enableHint")
      glyph: "trackpad"
      glyphColor: Theme.macGraphite
      checked: page.gestures
      onToggled: page.app.set("gestures.enabled", !page.gestures)
    }
  }

  // Cenas animadas de gestos
  Group {
    title: page.app.t("trackpad.gestures")
    footer: page.app.t("trackpad.gesturesHint")
    enabled: page.touchpadEnabled && page.gestures

    GestureRow {
      gesture: "spaces"
      fingers: page.spaces
      live: page.touchpadEnabled && page.gestures
      title: page.app.t("g.spaces.title")
      description: page.app.t("g.spaces.desc", page.app.fingersText(page.spaces))

      Segmented {
        options: page.fingerOptions
        value: page.spaces
        onChosen: function(val) { page.app.set("gestures.spacesFingers", val) }
      }
    }

    GestureRow {
      gesture: "mission"
      fingers: page.mission
      live: page.touchpadEnabled && page.gestures && page.app.get("mission.enabled", true) === true
      title: page.app.t("g.mission.title")
      description: page.app.t("g.mission.desc", page.app.fingersText(page.mission))

      Segmented {
        options: page.fingerOptions
        value: page.mission
        onChosen: function(val) { page.app.set("gestures.missionFingers", val) }
      }
    }

    GestureRow {
      gesture: "expose"
      fingers: page.mission
      live: page.touchpadEnabled && page.gestures && page.app.get("mission.enabled", true) === true
      title: page.app.t("g.expose.title")
      description: page.app.t("g.expose.desc", page.app.fingersText(page.mission))
      note: page.app.t("g.expose.note")
    }

    GestureRow {
      gesture: "launchpad"
      live: page.touchpadEnabled && page.gestures && page.pinch
      title: page.app.t("g.launchpad.title")
      description: page.app.t("g.launchpad.desc")

      Row {
        spacing: 10
        MacSwitch {
          anchors.verticalCenter: parent.verticalCenter
          checked: page.pinch
          onToggled: page.app.set("gestures.launchpadPinch", !page.pinch)
        }
        Label {
          anchors.verticalCenter: parent.verticalCenter
          text: page.app.t("trackpad.pinch")
        }
      }
    }

    GestureRow {
      gesture: "launchpadClose"
      live: page.touchpadEnabled && page.gestures && page.pinch
      title: page.app.t("g.launchpadClose.title")
      description: page.app.t("g.launchpadClose.desc")
      note: page.app.t("g.launchpadClose.note")
    }
  }
}
