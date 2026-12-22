pragma ComponentBehavior: Bound
import QtQuick
import "../shared/Tokens.js" as Tokens

// Telas: seleção interativa de monitores (hyprctl monitors -j), resolução/taxa,
// escala, rotação, brilho da tela (brightnessctl), brilho do teclado e Luz
// Noturna (omarchy-toggle-nightlight / hyprsunset).
Page {
  id: page

  title: page.app.t("page.telas")
  intro: page.app.t("intro.telas")
  glyph: "display"
  tint: Theme.macBlue

  property string selectedMonitorName: ""

  readonly property var monitorList: Array.isArray(page.app.system.monitors) ? page.app.system.monitors : []

  readonly property var selectedMonitor: {
    const list = page.monitorList
    if (list.length === 0) return null
    if (page.selectedMonitorName !== "") {
      for (let i = 0; i < list.length; i++) {
        if (list[i] && list[i].name === page.selectedMonitorName) return list[i]
      }
    }
    for (let j = 0; j < list.length; j++) {
      if (list[j] && list[j].focused) return list[j]
    }
    return list[0]
  }

  readonly property string configureTitle: {
    if (!page.selectedMonitor) return ""
    const name = String(page.selectedMonitor.name || "")
    const raw = page.app.t("telas.configureMonitor", name)
    if (!name) return raw
    return raw.indexOf(name) >= 0 ? raw : (raw + " · " + name)
  }

  function formatModeLabel(mode) {
    const raw = String(mode || "").trim()
    const match = raw.match(/^(\d+)[x×](\d+)@([0-9]+(?:\.[0-9]+)?)(?:Hz)?$/i)
    if (!match) return raw
    const hz = Number(match[3])
    const hzText = Math.abs(hz - Math.round(hz)) < 0.08 ? String(Math.round(hz)) : hz.toFixed(2)
    return match[1] + "×" + match[2] + " @ " + hzText + " Hz"
  }

  function parseModeKey(mode) {
    const raw = String(mode || "").trim()
    const match = raw.match(/^(\d+)[x×](\d+)@([0-9]+(?:\.[0-9]+)?)/i)
    if (!match) return null
    return { w: Number(match[1]), h: Number(match[2]), hz: Number(match[3]) }
  }

  readonly property var modeOptions: {
    const mon = page.selectedMonitor
    if (!mon) return []
    const avail = Array.isArray(mon.availableModes) ? mon.availableModes : []
    const seen = ({})
    const out = []
    for (let i = 0; i < avail.length; i++) {
      const m = String(avail[i] || "").trim()
      if (!m || seen[m]) continue
      seen[m] = true
      out.push({ value: m, label: page.formatModeLabel(m) })
    }
    let cur = String(mon.currentMode || "").trim()
    if (!cur && mon.width > 0 && mon.height > 0) {
      cur = mon.width + "x" + mon.height + "@" + Number(mon.refreshRate || 60).toFixed(2) + "Hz"
    }
    if (cur && !seen[cur]) {
      const curParsed = page.parseModeKey(cur)
      let matchedExisting = false
      if (curParsed) {
        for (let j = 0; j < out.length; j++) {
          const p = page.parseModeKey(out[j].value)
          if (p && p.w === curParsed.w && p.h === curParsed.h && Math.abs(p.hz - curParsed.hz) < 0.6) {
            matchedExisting = true
            break
          }
        }
      }
      if (!matchedExisting) out.unshift({ value: cur, label: page.formatModeLabel(cur) })
    }
    return out
  }

  readonly property string currentModeValue: {
    const mon = page.selectedMonitor
    if (!mon) return ""
    const opts = page.modeOptions
    if (opts.length === 0) return ""
    const cur = String(mon.currentMode || "").trim()
    if (cur) {
      for (let i = 0; i < opts.length; i++) {
        if (opts[i].value === cur) return cur
      }
    }
    const targetW = Number(mon.width || 0)
    const targetH = Number(mon.height || 0)
    const targetHz = Number(mon.refreshRate || 60)
    let bestVal = ""
    let bestDiff = 9999
    for (let j = 0; j < opts.length; j++) {
      const p = page.parseModeKey(opts[j].value)
      if (!p) continue
      if (p.w === targetW && p.h === targetH) {
        const diff = Math.abs(p.hz - targetHz)
        if (diff < bestDiff) {
          bestDiff = diff
          bestVal = opts[j].value
        }
      }
    }
    return bestVal || opts[0].value
  }

  readonly property var scalePresets: [1.0, 1.25, 1.5, 1.6, 1.75, 2.0, 2.5]

  function formatScaleLabel(sc) {
    const n = Number(sc)
    if (Math.abs(n - Math.round(n)) < 0.005) return n.toFixed(1) + "×"
    return String(Math.round(n * 100) / 100) + "×"
  }

  readonly property real currentScaleValue: {
    const mon = page.selectedMonitor
    const raw = Number(mon && mon.scale !== undefined ? mon.scale : 1.0)
    if (!isFinite(raw) || raw <= 0) return 1.0
    for (let i = 0; i < page.scalePresets.length; i++) {
      if (Math.abs(raw - page.scalePresets[i]) < 0.015) return page.scalePresets[i]
    }
    return Math.round(raw * 100) / 100
  }

  readonly property var scaleOptions: {
    const list = page.scalePresets.slice()
    const cur = page.currentScaleValue
    let found = false
    for (let i = 0; i < list.length; i++) {
      if (Math.abs(list[i] - cur) < 0.015) { found = true; break }
    }
    if (!found && cur > 0) {
      list.push(cur)
      list.sort(function(a, b) { return a - b })
    }
    const out = []
    for (let j = 0; j < list.length; j++) {
      out.push({ value: list[j], label: page.formatScaleLabel(list[j]) })
    }
    return out
  }

  readonly property int currentTransform: {
    const mon = page.selectedMonitor
    const tr = Number(mon && mon.transform !== undefined ? mon.transform : 0)
    if (!isFinite(tr) || tr < 0) return 0
    return Math.floor(tr) % 4
  }

  readonly property var rotationOptions: [
    { value: 0, label: page.app.t("telas.rot0") },
    { value: 1, label: page.app.t("telas.rot90") },
    { value: 2, label: page.app.t("telas.rot180") },
    { value: 3, label: page.app.t("telas.rot270") }
  ]

  function rotationLabel(tr) {
    const norm = Math.floor(Number(tr || 0)) % 4
    if (norm === 1) return page.app.t("telas.rot90")
    if (norm === 2) return page.app.t("telas.rot180")
    if (norm === 3) return page.app.t("telas.rot270")
    return ""
  }

  // Cartão visual clicável dos monitores
  Group {
    title: page.app.t("telas.monitors")

    FormRow {
      visible: page.monitorList.length === 0
      label: page.app.t("telas.noneDetected")
      labelItem.color: Theme.secondary

      PushButton {
        glyph: "refresh"
        text: page.app.t("telas.refresh")
        onClicked: page.app.system.refreshDisplays()
      }
    }

    Item {
      visible: page.monitorList.length > 0
      width: parent.width
      height: 176

      PushButton {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: 12
        anchors.topMargin: 10
        z: 2
        glyph: "refresh"
        text: page.app.t("telas.refresh")
        onClicked: page.app.system.refreshDisplays()
      }

      Flickable {
        anchors.fill: parent
        anchors.topMargin: 28
        contentWidth: Math.max(width, cardsRow.implicitWidth + 32)
        contentHeight: height
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Row {
          id: cardsRow
          anchors.centerIn: parent
          spacing: 22

          Repeater {
            model: page.monitorList

            Column {
              id: monCard
              required property var modelData
              readonly property bool isSelected: page.selectedMonitor !== null && page.selectedMonitor.name === monCard.modelData.name
              readonly property bool isPortrait: (Math.floor(Number(monCard.modelData.transform || 0)) % 2) === 1
              spacing: 8

              Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: monCard.isPortrait ? 78 : 154
                height: 96
                Behavior on width { NumberAnimation { duration: Tokens.motion.base; easing.type: Easing.OutCubic } }

                Rectangle {
                  anchors.fill: parent
                  radius: 9
                  antialiasing: true
                  gradient: Gradient {
                    GradientStop { position: 0.0; color: Tokens.mix(Theme.macBlue, Theme.macCyan, 0.35) }
                    GradientStop { position: 1.0; color: Tokens.mix(Theme.macIndigo, Theme.macBlue, 0.5) }
                  }
                  border.width: monCard.isSelected ? 2.5 : 1
                  border.color: monCard.isSelected ? Theme.accent : (cardMouse.containsMouse ? Tokens.withAlpha(Theme.accent, 0.55) : Theme.outline)
                  Behavior on border.color { ColorAnimation { duration: Tokens.motion.instant } }

                  // Mini barra de menus
                  Rectangle {
                    x: 2
                    y: 2
                    width: parent.width - 4
                    height: 10
                    radius: 4
                    color: Tokens.glassStrong(Theme.dark)
                  }

                  Label {
                    anchors.centerIn: parent
                    text: monCard.modelData.name
                    color: Theme.white
                    font.pixelSize: Theme.subtitle
                    font.weight: Font.Bold
                  }

                  Rectangle {
                    visible: monCard.modelData.focused
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 8
                    width: priLbl.implicitWidth + 14
                    height: 18
                    radius: 9
                    color: Tokens.withAlpha("#000000", 0.45)

                    Label {
                      id: priLbl
                      anchors.centerIn: parent
                      text: page.app.t("telas.primary")
                      color: Theme.white
                      font.pixelSize: Theme.caption
                      font.weight: Font.Medium
                    }
                  }
                }

                MouseArea {
                  id: cardMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: page.selectedMonitorName = monCard.modelData.name
                }
              }

              Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: monCard.modelData.width + "×" + monCard.modelData.height + " · " + monCard.modelData.refreshRate + " Hz"
                color: monCard.isSelected ? Theme.label : Theme.secondary
                font.pixelSize: Theme.small
                font.weight: monCard.isSelected ? Font.Medium : Font.Normal
              }
            }
          }
        }
      }
    }
  }

  // Configuração do monitor selecionado
  Group {
    visible: page.selectedMonitor !== null
    title: page.configureTitle
    footer: page.selectedMonitor && page.selectedMonitor.description ? String(page.selectedMonitor.description) : ""

    FormRow {
      label: page.app.t("telas.resolution")

      MacSelect {
        minWidth: 196
        maxWidth: 260
        enabled: page.modeOptions.length > 0
        value: page.currentModeValue
        options: page.modeOptions
        onChosen: function(val) {
          if (page.selectedMonitor) page.app.system.setMonitorMode(page.selectedMonitor.name, val)
        }
      }
    }

    FormRow {
      label: page.app.t("telas.scale")

      MacSelect {
        minWidth: 120
        maxWidth: 180
        value: page.currentScaleValue
        options: page.scaleOptions
        onChosen: function(val) {
          if (page.selectedMonitor) page.app.system.setMonitorScale(page.selectedMonitor.name, val)
        }
      }
    }

    FormRow {
      label: page.app.t("telas.rotation")

      Segmented {
        value: page.currentTransform
        options: page.rotationOptions
        onChosen: function(val) {
          if (page.selectedMonitor) page.app.system.setMonitorRotate(page.selectedMonitor.name, val)
        }
      }
    }
  }

  // Brilho e Cor
  Group {
    title: page.app.t("telas.brightnessAndColor")

    FormRow {
      visible: page.app.system.brightnessAvailable
      label: page.app.t("telas.brightness")

      Glyph {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        name: "sun"
        size: 16
        color: Theme.secondary
      }

      MacSlider {
        id: brightnessSlider
        width: 220
        from: 5
        to: 100
        stepSize: 1
        value: page.app.system.brightness
        onMoved: function(v) { page.app.system.setBrightness(v) }
        onReleased: function(v) { page.app.system.setBrightness(v) }
      }

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 40
        horizontalAlignment: Text.AlignRight
        text: Math.round(brightnessSlider.liveValue) + "%"
        color: Theme.secondary
        font.pixelSize: Theme.small
      }
    }

    FormRow {
      visible: !page.app.system.brightnessAvailable
      label: page.app.t("telas.brightness")
      description: page.app.t("telas.brightnessUnavailable")
      labelItem.color: Theme.secondary
    }

    FormRow {
      visible: page.app.system.kbdBacklightAvailable === true
      label: page.app.t("telas.kbdBrightness")

      Glyph {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        name: "keyboard"
        size: 16
        color: Theme.secondary
      }

      MacSlider {
        id: kbdBrightSlider
        width: 220
        from: 0
        to: 100
        stepSize: 5
        value: Number(page.app.system.kbdBacklight !== undefined ? page.app.system.kbdBacklight : 50)
        onMoved: function(v) { page.app.system.setKbdBacklight(Math.round(v)) }
        onReleased: function(v) { page.app.system.setKbdBacklight(Math.round(v)) }
      }

      Label {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 40
        horizontalAlignment: Text.AlignRight
        text: Math.round(kbdBrightSlider.liveValue) + "%"
        color: Theme.secondary
        font.pixelSize: Theme.small
      }
    }

    SwitchRow {
      glyph: "sun"
      glyphColor: Theme.macOrange
      label: page.app.t("telas.nightLight")
      description: page.app.t("telas.nightLightHint")
      enabled: page.app.system.nightLightAvailable
      checked: page.app.system.nightLightEnabled
      onToggled: page.app.system.toggleNightLight()
    }
  }

  // Lista detalhada dos monitores
  Group {
    visible: page.monitorList.length > 0
    title: page.app.t("telas.details")

    Repeater {
      model: page.monitorList

      FormRow {
        id: monRow
        required property var modelData
        readonly property string rotText: page.rotationLabel(monRow.modelData.transform)
        glyph: "display"
        glyphColor: (page.selectedMonitor && page.selectedMonitor.name === monRow.modelData.name) ? Theme.accent : Theme.macBlue
        label: monRow.modelData.name
        description: monRow.modelData.description
        clickable: page.monitorList.length > 1
        onClicked: page.selectedMonitorName = monRow.modelData.name

        Label {
          anchors.verticalCenter: parent ? parent.verticalCenter : undefined
          text: monRow.modelData.width + "×" + monRow.modelData.height
            + " @ " + monRow.modelData.refreshRate + " Hz · " + page.formatScaleLabel(monRow.modelData.scale)
            + (monRow.rotText !== "" ? (" · " + monRow.rotText) : "")
          color: Theme.secondary
          font.pixelSize: Theme.small
        }
      }
    }
  }
}
