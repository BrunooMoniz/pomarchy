pragma ComponentBehavior: Bound
import QtQuick

// Mouse: ajustes de ponteiro, aceleração, botão principal, rolagem e foco
// ligados ao SystemBridge (applyMouse instantâneo via hyprctl + saveMouse em
// settings.json), no estilo macOS System Settings > Mouse.
Page {
  id: page

  title: page.app.t("page.mouse")
  intro: page.app.t("intro.mouse")
  glyph: "mouse"
  tint: Theme.macGraphite

  readonly property real sensitivity: Number(page.app.system.mouseSensitivity !== undefined ? page.app.system.mouseSensitivity : 0.0)
  readonly property string accelProfile: String(page.app.system.mouseAccelProfile || "adaptive")
  readonly property bool naturalScroll: page.app.system.mouseNaturalScroll === true
  readonly property bool leftHanded: page.app.system.mouseLeftHanded === true
  readonly property real scrollFactor: Number(page.app.system.mouseScrollFactor !== undefined ? page.app.system.mouseScrollFactor : 1.0)
  readonly property bool followMouse: page.app.system.mouseFollowMouse !== false
  readonly property var mouseDevices: Array.isArray(page.app.system.mouseDevices) ? page.app.system.mouseDevices : []

  readonly property var accelOptions: [
    { value: "adaptive", label: page.app.t("tp.accelAdaptive") },
    { value: "flat", label: page.app.t("tp.accelFlat") }
  ]

  readonly property var primaryButtonOptions: [
    { value: false, label: page.app.t("mouse.leftButton") },
    { value: true, label: page.app.t("mouse.rightButton") }
  ]

  function updateMouse(patch, persist) {
    page.app.system.applyMouse(patch)
    if (persist) page.app.saveMouse(patch)
  }

  function formatSensitivity(val) {
    const n = Number(val)
    if (Math.abs(n) < 0.005) return "0.00"
    return (n > 0 ? "+" : "") + n.toFixed(2)
  }

  function deviceLabel(item) {
    if (item !== null && typeof item === "object") return String(item.name || item.description || "")
    return String(item || "")
  }

  // Apontar
  Group {
    title: page.app.t("mouse.pointing")

    FormRow {
      label: page.app.t("mouse.sensitivity")
      description: page.app.t("mouse.sensitivityHint")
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
            page.updateMouse({ sensitivity: snapped }, false)
          }
          onReleased: function(v) {
            const snapped = Math.round(v * 20) / 20
            page.updateMouse({ sensitivity: snapped }, true)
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
      label: page.app.t("mouse.accelProfile")
      description: page.app.t("mouse.accelHint")

      Segmented {
        options: page.accelOptions
        value: page.accelProfile
        onChosen: function(val) { page.updateMouse({ accelProfile: val }, true) }
      }
    }

    FormRow {
      label: page.app.t("mouse.primaryButton")

      Segmented {
        options: page.primaryButtonOptions
        value: page.leftHanded
        onChosen: function(val) { page.updateMouse({ leftHanded: val }, true) }
      }
    }
  }

  // Rolagem
  Group {
    title: page.app.t("mouse.scrolling")

    SwitchRow {
      label: page.app.t("mouse.naturalScroll")
      description: page.app.t("mouse.naturalScrollHint")
      checked: page.naturalScroll
      onToggled: page.updateMouse({ naturalScroll: !page.naturalScroll }, true)
    }

    FormRow {
      label: page.app.t("mouse.scrollSpeed")
      description: page.app.t("mouse.scrollSpeedHint")
      minHeight: 62

      Column {
        width: 220
        spacing: 2

        MacSlider {
          id: scrollSlider
          width: parent.width
          from: 0.2
          to: 3.0
          stepSize: 0.1
          value: page.scrollFactor
          onMoved: function(v) {
            const snapped = Math.round(v * 10) / 10
            page.updateMouse({ scrollFactor: snapped }, false)
          }
          onReleased: function(v) {
            const snapped = Math.round(v * 10) / 10
            page.updateMouse({ scrollFactor: snapped }, true)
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
  }

  // Foco
  Group {
    SwitchRow {
      glyph: "pointer"
      glyphColor: Theme.macGraphite
      label: page.app.t("mouse.followMouse")
      description: page.app.t("mouse.followMouseHint")
      checked: page.followMouse
      onToggled: page.updateMouse({ followMouse: !page.followMouse }, true)
    }
  }

  // Mouses detectados
  Group {
    title: page.app.t("mouse.devices")

    FormRow {
      visible: page.mouseDevices.length === 0
      label: page.app.t("mouse.noDevices")
      labelItem.color: Theme.secondary
    }

    Repeater {
      model: page.mouseDevices

      FormRow {
        id: devRow
        required property var modelData
        glyph: "mouse"
        glyphColor: Theme.macGraphite
        label: page.deviceLabel(devRow.modelData)
      }
    }
  }
}
