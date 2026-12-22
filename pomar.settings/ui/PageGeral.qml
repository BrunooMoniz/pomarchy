import QtQuick
import "../shared/Tokens.js" as Tokens

// Geral: resumo "Sobre Este Mac" no topo com hardware real, navegação rápida,
// aplicativos padrão do Omarchy, idioma e região (Pomarchy, Omarchy e fuso
// horário), atualizações do sistema e tour de boas-vindas.
Page {
  id: page

  title: app.t("page.geral")
  intro: app.t("intro.geral")
  glyph: "gear"
  tint: Theme.macGraphite
  showHeader: false

  function toSelectOptions(list) {
    let src = Array.isArray(list) ? list : []
    let out = []
    for (let i = 0; i < src.length; i++) {
      let item = src[i]
      if (item !== null && typeof item === "object") {
        let val = item.value !== undefined ? item.value : (item.name !== undefined ? item.name : "")
        let lbl = item.label !== undefined ? item.label : (item.displayName !== undefined ? item.displayName : val)
        if (val !== "") out.push({ value: String(val), label: String(lbl) })
      } else if (item !== undefined && item !== null && String(item) !== "") {
        out.push({ value: String(item), label: String(item) })
      }
    }
    return out
  }

  readonly property var browserOptions: page.toSelectOptions(app.system.availableBrowsers)
  readonly property var terminalOptions: page.toSelectOptions(app.system.availableTerminals)
  readonly property var editorOptions: page.toSelectOptions(app.system.availableEditors)

  readonly property string normalizedOmarchyLang: {
    let raw = String(app.system.omarchyLanguage || "").trim().toLowerCase()
    if (raw.indexOf("pt") === 0) return "pt"
    if (raw.indexOf("en") === 0) return "en"
    return raw
  }

  readonly property string appearanceSummary: {
    if (app.appearance === "light") return app.t("geral.light")
    if (app.appearance === "dark") return app.t("geral.dark")
    return app.system.currentTheme || app.t("geral.otherTheme")
  }

  readonly property string dockSummary: {
    let pos = String(app.get("dock.position", "bottom") || "bottom")
    return app.t("dock.pos." + pos)
  }

  readonly property string displaySummary: {
    let mons = app.system.monitors || []
    if (mons.length === 0) return ""
    let m = mons[0]
    for (let i = 0; i < mons.length; i++) {
      if (mons[i].focused) { m = mons[i]; break }
    }
    return m.width + "×" + m.height
  }

  readonly property string soundSummary: {
    if (!app.system.audioAvailable) return ""
    return app.system.outputMuted ? "0%" : (app.system.outputVolume + "%")
  }

  readonly property string wallpaperSummary: {
    let p = String(app.currentWallpaperPath || Theme.wallpaperPath || "")
    if (!p) return ""
    let base = p.split("/").pop().replace(/\.[^.]+$/, "").replace(/^\d+-/, "")
    if (!base) return ""
    return base.replace(/[-_]+/g, " ").replace(/\b\w/g, function(ch) { return ch.toUpperCase() })
  }

  readonly property string hardwareLine: {
    let parts = []
    if (app.system.cpuModel) parts.push(app.system.cpuModel)
    if (app.system.ramTotal) parts.push(app.system.ramTotal)
    return parts.join(" · ")
  }

  readonly property string osLine: {
    let parts = ["Pomarchy OS" + (app.version ? (" " + app.version) : "")]
    if (app.system.omarchyVersion) parts.push("Omarchy " + app.system.omarchyVersion)
    return parts.join(" · ")
  }

  // Cartão "Sobre Este Mac"
  Rectangle {
    width: parent.width
    height: aboutRow.implicitHeight + 36
    radius: Theme.groupRadius
    color: Theme.card
    border.width: 1
    border.color: Theme.cardStroke
    antialiasing: true

    Row {
      id: aboutRow
      x: 18
      width: parent.width - 36
      anchors.verticalCenter: parent.verticalCenter
      spacing: 16

      IconTile {
        id: macTile
        anchors.verticalCenter: parent.verticalCenter
        size: 56
        color: Theme.macBlue
        glyph: "laptop"
      }

      Column {
        width: parent.width - macTile.width - aboutBtn.width - parent.spacing * 2
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3

        Label {
          width: parent.width
          text: app.system.machineModel || "Pomarchy OS"
          font.pixelSize: Theme.heading
          font.weight: Font.Bold
          elide: Text.ElideRight
        }

        Label {
          visible: page.hardwareLine !== ""
          width: parent.width
          text: page.hardwareLine
          color: Theme.secondary
          font.pixelSize: Theme.small
          elide: Text.ElideRight
        }

        Label {
          width: parent.width
          text: page.osLine
          color: Theme.secondary
          font.pixelSize: Theme.caption
          elide: Text.ElideRight
        }
      }

      PushButton {
        id: aboutBtn
        anchors.verticalCenter: parent.verticalCenter
        text: app.t("geral.viewAbout")
        onClicked: app.goTo("sobre")
      }
    }
  }

  // Acesso rápido via DisclosureRow
  Group {
    title: app.t("geral.quickAccess")

    DisclosureRow {
      glyph: "appearance"
      glyphColor: Theme.macIndigo
      label: app.t("page.aparencia")
      value: page.appearanceSummary
      onClicked: app.goTo("aparencia")
    }

    DisclosureRow {
      glyph: "dock"
      glyphColor: Theme.macDarkBlue
      label: app.t("page.dock")
      value: page.dockSummary
      onClicked: app.goTo("dock")
    }

    DisclosureRow {
      glyph: "display"
      glyphColor: Theme.macBlue
      label: app.t("page.telas")
      value: page.displaySummary
      onClicked: app.goTo("telas")
    }

    DisclosureRow {
      glyph: "sound"
      glyphColor: Theme.macPink
      label: app.t("page.som")
      value: page.soundSummary
      onClicked: app.goTo("som")
    }

    DisclosureRow {
      glyph: "wallpaper"
      glyphColor: Theme.macCyan
      label: app.t("page.wallpaper")
      value: page.wallpaperSummary
      onClicked: app.goTo("wallpaper")
    }

    DisclosureRow {
      glyph: "leaf"
      glyphColor: Theme.macGreen
      label: app.t("page.sobre")
      value: app.version
      onClicked: app.goTo("sobre")
    }
  }

  // Aplicativos Padrão (Omarchy)
  Group {
    visible: page.browserOptions.length > 0 || page.terminalOptions.length > 0 || page.editorOptions.length > 0
    title: app.t("geral.defaultApps")

    FormRow {
      visible: page.browserOptions.length > 0
      glyph: "globe"
      glyphColor: Theme.macBlue
      label: app.t("geral.defaultBrowser")

      MacSelect {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        minWidth: 180
        maxWidth: 280
        value: app.system.defaultBrowser
        placeholder: app.system.defaultBrowser || app.t("window.unavailable")
        options: page.browserOptions
        onChosen: function(val) { app.system.setDefaultBrowser(val) }
      }
    }

    FormRow {
      visible: page.terminalOptions.length > 0
      glyph: "keyboard"
      glyphColor: Theme.macSlate
      label: app.t("geral.defaultTerminal")

      MacSelect {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        minWidth: 180
        maxWidth: 280
        value: app.system.defaultTerminal
        placeholder: app.system.defaultTerminal || app.t("window.unavailable")
        options: page.terminalOptions
        onChosen: function(val) { app.system.setDefaultTerminal(val) }
      }
    }

    FormRow {
      visible: page.editorOptions.length > 0
      glyph: "gear"
      glyphColor: Theme.macIndigo
      label: app.t("geral.defaultEditor")

      MacSelect {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        minWidth: 180
        maxWidth: 280
        value: app.system.defaultEditor
        placeholder: app.system.defaultEditor || app.t("window.unavailable")
        options: page.editorOptions
        onChosen: function(val) { app.system.setDefaultEditor(val) }
      }
    }
  }

  // Idioma e Região
  Group {
    title: app.t("geral.languageAndRegion")
    footer: app.t("geral.languageHint")

    FormRow {
      label: app.t("geral.pomarchyLanguage")
      glyph: "globe"
      glyphColor: Theme.macBlue

      Segmented {
        value: app.get("language", "auto")
        options: [
          { value: "auto", label: app.t("geral.langAuto") },
          { value: "pt", label: app.t("geral.langPt") },
          { value: "en", label: app.t("geral.langEn") }
        ]
        onChosen: function(val) { app.set("language", val) }
      }
    }

    FormRow {
      label: app.t("geral.omarchyLanguage")
      description: app.t("geral.omarchyLanguageHint")

      Segmented {
        value: page.normalizedOmarchyLang
        options: [
          { value: "pt", label: app.t("geral.langPt") },
          { value: "en", label: app.t("geral.langEn") }
        ]
        onChosen: function(val) { app.system.setOmarchyLanguage(val) }
      }
    }

    FormRow {
      glyph: "clock"
      glyphColor: Theme.macOrange
      label: app.t("geral.timezone")
      description: String(app.system.timezone || "") !== "" ? app.system.timezone : app.t("window.unavailable")

      PushButton {
        text: app.t("geral.change")
        onClicked: app.system.openTimezoneMenu()
      }
    }
  }

  // Sistema
  Group {
    title: app.t("geral.system")

    FormRow {
      glyph: "refresh"
      glyphColor: app.system.updateAvailable ? Theme.macBlue : Theme.macGraphite
      label: app.t("geral.updates")
      description: app.system.updateAvailable ? app.t("geral.updateAvailableHint") : app.t("geral.upToDateHint")

      Rectangle {
        visible: app.system.updateAvailable === true
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: updBadgeLabel.implicitWidth + 16
        height: 22
        radius: 11
        color: Tokens.withAlpha(Theme.macBlue, Theme.dark ? 0.24 : 0.14)

        Label {
          id: updBadgeLabel
          anchors.centerIn: parent
          text: app.t("geral.updateAvailable")
          color: Theme.macBlue
          font.pixelSize: Theme.caption
          font.weight: Font.DemiBold
        }
      }

      PushButton {
        kind: app.system.updateAvailable ? "primary" : "normal"
        text: app.t("geral.updateButton")
        onClicked: app.system.openSystemUpdate()
      }
    }

    FormRow {
      label: app.t("geral.welcome")
      description: app.t("geral.welcomeHint")
      glyph: "sparkle"
      glyphColor: Theme.macPurple

      PushButton {
        text: app.t("geral.welcomeButton")
        onClicked: app.openWelcome()
      }
    }
  }
}
