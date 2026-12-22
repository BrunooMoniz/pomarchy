pragma ComponentBehavior: Bound
import QtQuick
import "../shared/Tokens.js" as Tokens

// Tela Bloqueada: aviso de Stay Awake, proteção de tela (toggle, tempo e
// pré-visualização), bloqueio automático, suspensão automática e bloqueio
// imediato.
Page {
  id: page

  title: page.app.t("page.bloqueio")
  intro: page.app.t("intro.bloqueio")
  glyph: "lock"
  tint: Theme.macSlate

  readonly property bool stayAwake: page.app.system.stayAwake === true
  readonly property bool screensaverOn: page.app.system.screensaverEnabled !== false
  readonly property bool suspendOn: page.app.system.suspendEnabled === true

  function timeoutOptions(base, currentVal) {
    const out = base.slice()
    let found = false
    for (let i = 0; i < out.length; i++) {
      if (out[i].value === currentVal) { found = true; break }
    }
    if (!found && currentVal > 0) {
      out.push({ value: currentVal, label: Math.round(currentVal) + " s" })
      out.sort(function(a, b) {
        if (a.value === 0) return 1
        if (b.value === 0) return -1
        return a.value - b.value
      })
    }
    return out
  }

  readonly property var screensaverOptions: timeoutOptions([
    { value: 60, label: page.app.t("bloqueio.1m") },
    { value: 120, label: page.app.t("bloqueio.2m") },
    { value: 150, label: page.app.t("bloqueio.2m30") },
    { value: 300, label: page.app.t("bloqueio.5m") },
    { value: 600, label: page.app.t("bloqueio.10m") },
    { value: 1200, label: page.app.t("bloqueio.20m") },
    { value: 1800, label: page.app.t("bloqueio.30m") },
    { value: 0, label: page.app.t("bloqueio.never") }
  ], page.app.system.idleScreensaver)

  readonly property var lockOptions: timeoutOptions([
    { value: 60, label: page.app.t("bloqueio.1m") },
    { value: 120, label: page.app.t("bloqueio.2m") },
    { value: 300, label: page.app.t("bloqueio.5m") },
    { value: 600, label: page.app.t("bloqueio.10m") },
    { value: 900, label: page.app.t("bloqueio.15m") },
    { value: 1800, label: page.app.t("bloqueio.30m") },
    { value: 3600, label: page.app.t("bloqueio.1h") },
    { value: 0, label: page.app.t("bloqueio.never") }
  ], page.app.system.idleLock)

  // Aviso visual quando "Manter acordado" pausa proteção de tela e bloqueio
  Rectangle {
    visible: page.stayAwake
    width: parent ? parent.width : 0
    height: Math.max(54, bannerText.implicitHeight + 24)
    radius: Theme.groupRadius
    antialiasing: true
    color: Tokens.withAlpha(Theme.macOrange, Theme.dark ? 0.18 : 0.12)
    border.width: 1
    border.color: Tokens.withAlpha(Theme.macOrange, Theme.dark ? 0.50 : 0.40)

    IconTile {
      id: bannerIcon
      x: Theme.rowPadX
      anchors.verticalCenter: parent.verticalCenter
      size: 28
      color: Theme.macOrange
      glyph: "sun"
    }

    Label {
      id: bannerText
      anchors.left: bannerIcon.right
      anchors.leftMargin: 12
      anchors.right: bannerSwitch.left
      anchors.rightMargin: 14
      anchors.verticalCenter: parent.verticalCenter
      text: page.app.t("lock.stayAwakeBanner")
      color: Theme.label
      font.weight: Font.Medium
      wrapMode: Text.WordWrap
      lineHeight: 1.15
    }

    MacSwitch {
      id: bannerSwitch
      anchors.right: parent.right
      anchors.rightMargin: Theme.rowPadX
      anchors.verticalCenter: parent.verticalCenter
      checked: page.stayAwake
      onToggled: page.app.system.toggleStayAwake()
    }
  }

  // Inatividade: proteção de tela, bloqueio, suspensão e Stay Awake
  Group {
    title: page.app.t("bloqueio.inactivity")
    footer: page.app.t("bloqueio.inactivityHint")

    SwitchRow {
      glyph: "sparkle"
      glyphColor: Theme.macCyan
      label: page.app.t("lock.screensaverToggle")
      description: page.app.t("lock.screensaverToggleHint")
      checked: page.screensaverOn
      onToggled: page.app.system.toggleScreensaver()
    }

    FormRow {
      glyph: "clock"
      glyphColor: Theme.macBlue
      label: page.app.t("bloqueio.screensaverAfter")

      MacSelect {
        minWidth: 142
        enabled: page.screensaverOn && !page.stayAwake
        value: page.app.system.idleScreensaver
        options: page.screensaverOptions
        onChosen: function(val) { page.app.system.setIdleTimeout("screensaver", val) }
      }

      PushButton {
        glyph: "play"
        text: page.app.t("lock.previewScreensaver")
        enabled: page.screensaverOn
        onClicked: page.app.system.previewScreensaver()
      }
    }

    FormRow {
      glyph: "lock"
      glyphColor: Theme.macSlate
      label: page.app.t("bloqueio.lockAfter")
      enabled: !page.stayAwake

      MacSelect {
        minWidth: 150
        enabled: !page.stayAwake
        value: page.app.system.idleLock
        options: page.lockOptions
        onChosen: function(val) { page.app.system.setIdleTimeout("lock", val) }
      }
    }

    SwitchRow {
      glyph: "moon"
      glyphColor: Theme.macIndigo
      label: page.app.t("lock.autoSuspend")
      description: page.app.t("lock.autoSuspendHint")
      checked: page.suspendOn
      onToggled: page.app.system.toggleSuspend()
    }

    SwitchRow {
      glyph: "sun"
      glyphColor: Theme.macOrange
      label: page.app.t("lock.stayAwake")
      description: page.app.t("lock.stayAwakeHint")
      checked: page.stayAwake
      onToggled: page.app.system.toggleStayAwake()
    }
  }

  // Bloqueio imediato
  Group {
    title: page.app.t("bloqueio.quickAction")

    FormRow {
      glyph: "lock"
      glyphColor: Theme.macSlate
      label: page.app.t("bloqueio.lockNowLabel")
      description: page.app.t("bloqueio.lockNowHint")

      PushButton {
        kind: "primary"
        glyph: "lock"
        text: page.app.t("bloqueio.lockNowButton")
        onClicked: page.app.system.lockNow()
      }
    }
  }
}
