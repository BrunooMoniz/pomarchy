import QtQuick

// Notificações: modo Não Perturbe real (via Omarchy shell), teste e limpeza
// de notificações, e atalho para os alertas sonoros do Pomarchy.
Page {
  id: page

  title: app.t("page.notificacoes")
  intro: app.t("intro.notificacoes")
  glyph: "bell"
  tint: Theme.macRed

  readonly property string currentAlertLabel: {
    let name = String(app.get("sounds.alert", "tink") || "tink")
    return app.t("som.alert." + name)
  }

  Group {
    title: app.t("notif.focus")
    footer: app.system.dndAvailable ? "" : app.t("notif.unavailable")

    SwitchRow {
      glyph: "moon"
      glyphColor: Theme.macIndigo
      label: app.t("notif.dnd")
      description: app.t("notif.dndHint")
      enabled: app.system.dndAvailable
      checked: app.system.dndEnabled
      onToggled: app.system.toggleDnd()
    }
  }

  Group {
    title: app.t("notif.actions")

    FormRow {
      glyph: "bell"
      glyphColor: Theme.macRed
      label: app.t("notif.test")
      description: app.t("notif.testHint")

      PushButton {
        text: app.t("notif.testButton")
        onClicked: app.system.testNotification()
      }
    }

    FormRow {
      glyph: "trash"
      glyphColor: Theme.macGraphite
      label: app.t("notif.dismissAll")
      description: app.t("notif.dismissAllHint")

      PushButton {
        text: app.t("notif.dismissAllButton")
        onClicked: app.system.dismissAllNotifications()
      }
    }
  }

  Group {
    title: app.t("notif.alerts")

    SwitchRow {
      glyph: "sound"
      glyphColor: Theme.macPink
      label: app.t("notif.playSound")
      description: app.t("notif.playSoundHint")
      checked: app.get("sounds.enabled", true) === true
      onToggled: app.set("sounds.enabled", !checked)
    }

    DisclosureRow {
      label: app.t("notif.configureSound")
      value: page.currentAlertLabel
      onClicked: app.goTo("som")
    }
  }
}
