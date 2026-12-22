pragma ComponentBehavior: Bound
import QtQuick
import "../shared/Tokens.js" as Tokens

// Bateria: nível, consumo e estimativa reais (/sys/class/power_supply/BAT*),
// perfil de energia (omarchy-powerprofiles-set), saúde/limite de carga
// (80%/100%/sem limite), Stay Awake e suspensão automática.
Page {
  id: page

  title: page.app.t("page.bateria")
  intro: page.app.t("intro.bateria")
  glyph: "battery"
  tint: Theme.macGreen

  readonly property bool charging: page.app.system.batteryStatus === "Charging"

  readonly property string statusText: {
    const st = String(page.app.system.batteryStatus || "")
    if (st === "Charging") return page.app.t("bateria.charging")
    if (st === "Discharging") return page.app.t("bateria.discharging")
    if (st === "Full") return page.app.t("bateria.full")
    if (st === "Not charging") return page.app.t("bateria.notCharging")
    return page.app.t("bateria.unknown")
  }

  readonly property color levelColor: {
    if (page.charging) return Theme.macGreen
    if (page.app.system.batteryPercent <= 15) return Theme.macRed
    if (page.app.system.batteryPercent <= 30) return Theme.macOrange
    return Theme.macGreen
  }

  readonly property string powerDrawRaw: {
    const val = page.app.system.batteryPowerDraw
    if (val === undefined || val === null) return ""
    if (typeof val === "number") return val > 0.05 ? (val.toFixed(1) + " W") : ""
    return String(val).trim()
  }

  readonly property string timeEstimateRaw: String(page.app.system.batteryTimeEstimate || "").trim()

  readonly property string powerDrawText: formatMetric("bat.powerDraw", page.powerDrawRaw)
  readonly property string timeEstimateText: formatMetric("bat.timeEstimate", page.timeEstimateRaw)
  readonly property bool hasMetrics: page.powerDrawText !== "" || page.timeEstimateText !== ""

  function formatMetric(key, val) {
    if (!val) return ""
    const raw = page.app.t(key, val)
    return raw.indexOf(val) >= 0 ? raw : (raw + ": " + val)
  }

  readonly property var profileOptions: {
    const src = page.app.system.powerProfiles || ["power-saver", "balanced", "performance"]
    const out = []
    for (let i = 0; i < src.length; i++) {
      const p = src[i]
      if (p === "power-saver") out.push({ value: p, label: page.app.t("bateria.mode.saver") })
      else if (p === "balanced") out.push({ value: p, label: page.app.t("bateria.mode.balanced") })
      else if (p === "performance") out.push({ value: p, label: page.app.t("bateria.mode.performance") })
    }
    return out
  }

  readonly property var limitOptions: [
    { value: "on", label: page.app.t("bat.limitOn") },
    { value: "once", label: page.app.t("bat.limitOnce") },
    { value: "off", label: page.app.t("bat.limitOff") }
  ]

  // Nível da bateria
  Group {
    title: page.app.t("bateria.level")

    FormRow {
      visible: !page.app.system.batteryAvailable
      glyph: "bolt"
      glyphColor: Theme.macGreen
      label: page.app.t("bateria.acOnly")
      description: page.app.t("bateria.acOnlyHint")
    }

    Item {
      visible: page.app.system.batteryAvailable
      width: parent.width
      height: page.hasMetrics ? 132 : 108

      Column {
        x: 18
        width: parent.width - 36
        anchors.verticalCenter: parent.verticalCenter
        spacing: 12

        Item {
          width: parent.width
          height: 30

          Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Label {
              anchors.verticalCenter: parent.verticalCenter
              text: page.app.system.batteryPercent + "%"
              font.pixelSize: Theme.display
              font.weight: Font.Bold
            }

            Glyph {
              visible: page.charging
              anchors.verticalCenter: parent.verticalCenter
              name: "bolt"
              size: 18
              color: Theme.macGreen
            }
          }

          Label {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: page.statusText
            color: Theme.secondary
            font.pixelSize: Theme.body
          }
        }

        // Barra de carga estilo macOS
        Rectangle {
          width: parent.width
          height: 12
          radius: 6
          color: Theme.track
          antialiasing: true

          Rectangle {
            width: Math.max(12, parent.width * Tokens.clamp(page.app.system.batteryPercent / 100.0, 0, 1))
            height: parent.height
            radius: 6
            antialiasing: true
            color: page.levelColor
            Behavior on width { NumberAnimation { duration: Tokens.motion.base; easing.type: Easing.OutCubic } }
          }
        }

        // Consumo e tempo estimado (quando disponíveis)
        Item {
          visible: page.hasMetrics
          width: parent.width
          height: Math.max(powerLbl.implicitHeight, timeLbl.implicitHeight)

          Label {
            id: powerLbl
            visible: page.powerDrawText !== ""
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: page.powerDrawText
            color: Theme.secondary
            font.pixelSize: Theme.small
          }

          Label {
            id: timeLbl
            visible: page.timeEstimateText !== ""
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: page.timeEstimateText
            color: Theme.secondary
            font.pixelSize: Theme.small
          }
        }
      }
    }
  }

  // Modo de energia (omarchy-powerprofiles-set)
  Group {
    title: page.app.t("bateria.powerMode")
    footer: page.app.system.powerProfileAvailable ? page.app.t("bateria.powerModeHint") : page.app.t("bateria.profileUnavailable")

    FormRow {
      label: page.app.t("bateria.powerMode")
      enabled: page.app.system.powerProfileAvailable

      Segmented {
        enabled: page.app.system.powerProfileAvailable
        value: page.app.system.powerProfile
        options: page.profileOptions
        onChosen: function(val) { page.app.system.setPowerProfile(val) }
      }
    }
  }

  // Saúde da bateria (limite de carga)
  Group {
    visible: page.app.system.batteryLimitAvailable === true
    title: page.app.t("bat.healthSection")
    footer: page.app.t("bat.limitHint")

    FormRow {
      glyph: "battery"
      glyphColor: Theme.macGreen
      label: page.app.t("bat.limit")

      Segmented {
        value: String(page.app.system.batteryLimitMode || "off")
        options: page.limitOptions
        onChosen: function(val) { page.app.system.setBatteryLimit(val) }
      }
    }
  }

  // Energia e inatividade
  Group {
    title: page.app.t("bloqueio.inactivity")

    SwitchRow {
      glyph: "sun"
      glyphColor: Theme.macOrange
      label: page.app.t("bat.stayAwake")
      description: page.app.t("bat.stayAwakeHint")
      checked: page.app.system.stayAwake === true
      onToggled: page.app.system.toggleStayAwake()
    }

    SwitchRow {
      glyph: "moon"
      glyphColor: Theme.macIndigo
      label: page.app.t("bat.autoSuspend")
      description: page.app.t("bat.autoSuspendHint")
      checked: page.app.system.suspendEnabled === true
      onToggled: page.app.system.toggleSuspend()
    }
  }
}
