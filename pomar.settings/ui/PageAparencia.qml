import QtQuick
import QtQuick.Effects
import "../shared/Tokens.js" as Tokens

// Aparência: miniaturas Claro / Escuro lado a lado estilo macOS Sequoia,
// seleção de tema, fonte e ícones do Omarchy, controles e efeitos de janela,
// e compatibilidade com outros temas.
Page {
  id: page

  title: app.t("page.aparencia")
  intro: app.t("intro.aparencia")
  glyph: "appearance"
  tint: Theme.macIndigo

  readonly property bool windowControlsOn: app.get("windowControls.enabled", true) === true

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

  readonly property var themeOptions: page.toSelectOptions(app.system.allThemes)
  readonly property var fontOptions: page.toSelectOptions(app.system.allFonts)
  readonly property var iconThemeOptions: page.toSelectOptions(app.system.allIconThemes)

  component AppearanceChoice: Item {
    id: choice

    property bool darkMode: false
    property string label: ""
    property bool selected: false
    property string wallpaper: ""

    signal clicked()

    width: 164
    height: 136

    Rectangle {
      x: -4
      y: -4
      width: shot.width + 8
      height: shot.height + 8
      radius: 13
      color: "transparent"
      border.width: 3
      border.color: choice.selected ? Theme.accent : "transparent"
      antialiasing: true
    }

    Item {
      id: shot
      width: 164
      height: 102
      layer.enabled: true
      layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: shotMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
      }

      Rectangle {
        anchors.fill: parent
        gradient: Gradient {
          GradientStop { position: 0; color: Tokens.mix(Theme.macBlue, Theme.macPurple, 0.35) }
          GradientStop { position: 1; color: Tokens.mix(Theme.macPurple, Theme.macOrange, 0.45) }
        }
      }

      Image {
        anchors.fill: parent
        source: choice.wallpaper
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 340
        asynchronous: true
        smooth: true
      }

      // Barra de menus da miniatura
      Rectangle {
        width: parent.width
        height: 10
        color: Tokens.glassStrong(choice.darkMode)
      }

      // Janela da miniatura
      Rectangle {
        x: 24
        y: 22
        width: 102
        height: 62
        radius: 6
        antialiasing: true
        color: Tokens.glassStrong(choice.darkMode)
        border.width: 1
        border.color: Tokens.outline(choice.darkMode)

        Row {
          x: 6
          y: 5
          spacing: 3
          Repeater {
            model: ["#ff5f57", "#febc2e", "#28c840"]
            Rectangle {
              required property color modelData
              width: 5
              height: 5
              radius: 2.5
              color: modelData
            }
          }
        }

        Column {
          x: 8
          y: 19
          spacing: 5
          Repeater {
            model: [64, 48, 72, 40]
            Rectangle {
              required property real modelData
              width: modelData
              height: 4
              radius: 2
              color: Tokens.secondaryLabel(choice.darkMode)
              opacity: 0.55
            }
          }
        }

        Rectangle {
          anchors.right: parent.right
          anchors.rightMargin: 8
          anchors.bottom: parent.bottom
          anchors.bottomMargin: 7
          width: 24
          height: 8
          radius: 4
          color: Theme.accent
        }
      }

      // Dock da miniatura
      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 4
        width: 72
        height: 12
        radius: 4
        color: Tokens.glass(choice.darkMode)
      }
    }

    Item {
      id: shotMask
      width: shot.width
      height: shot.height
      layer.enabled: true
      visible: false
      Rectangle {
        anchors.fill: parent
        radius: 9
        color: "black"
      }
    }

    Rectangle {
      width: shot.width
      height: shot.height
      radius: 9
      color: "transparent"
      border.width: 1
      border.color: Theme.outline
      antialiasing: true
    }

    Label {
      anchors.horizontalCenter: shot.horizontalCenter
      anchors.top: shot.bottom
      anchors.topMargin: 10
      text: choice.label
      font.weight: choice.selected ? Font.DemiBold : Font.Normal
      color: choice.selected ? Theme.label : Theme.secondary
    }

    MouseArea {
      anchors.fill: parent
      anchors.margins: -4
      cursorShape: Qt.PointingHandCursor
      onClicked: choice.clicked()
    }
  }

  // Miniaturas Pomarchy Claro / Escuro
  Group {
    title: app.t("geral.appearance")
    footer: app.t("geral.appearanceHint")

    Item {
      width: parent.width
      height: 176

      Row {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 4
        spacing: 38

        AppearanceChoice {
          label: app.t("geral.light")
          darkMode: false
          selected: app.appearance === "light"
          wallpaper: app.themeWallpaper("pomarchy")
          onClicked: app.chooseAppearance(false)
        }

        AppearanceChoice {
          label: app.t("geral.dark")
          darkMode: true
          selected: app.appearance === "dark"
          wallpaper: app.themeWallpaper("pomarchy-escuro")
          onClicked: app.chooseAppearance(true)
        }
      }
    }
  }

  // Tema e Tipografia do Omarchy
  Group {
    visible: page.themeOptions.length > 0 || page.fontOptions.length > 0 || page.iconThemeOptions.length > 0
    title: app.t("aparencia.omarchyThemeSection")

    FormRow {
      visible: page.themeOptions.length > 0
      label: app.t("aparencia.systemTheme")
      description: app.t("aparencia.systemThemeHint")

      MacSelect {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        minWidth: 190
        maxWidth: 300
        value: app.system.currentTheme
        placeholder: app.system.currentTheme || app.t("window.unavailable")
        options: page.themeOptions
        onChosen: function(val) { app.system.setTheme(val) }
      }
    }

    FormRow {
      visible: page.fontOptions.length > 0
      label: app.t("aparencia.monoFont")
      description: app.t("aparencia.monoFontHint")

      MacSelect {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        minWidth: 190
        maxWidth: 300
        value: app.system.currentFont
        placeholder: app.system.currentFont || app.t("window.unavailable")
        options: page.fontOptions
        onChosen: function(val) { app.system.setFont(val) }
      }
    }

    FormRow {
      visible: page.iconThemeOptions.length > 0
      label: app.t("aparencia.iconTheme")
      description: app.t("aparencia.iconThemeHint")

      MacSelect {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        minWidth: 190
        maxWidth: 300
        value: app.system.currentIconTheme
        placeholder: app.system.currentIconTheme || app.t("window.unavailable")
        options: page.iconThemeOptions
        onChosen: function(val) { app.system.setIconTheme(val) }
      }
    }
  }

  // Janelas e Efeitos
  Group {
    title: app.t("aparencia.windowsAndEffects")

    SwitchRow {
      label: app.t("geral.windowControls")
      description: app.t("geral.windowControlsHint")
      checked: page.windowControlsOn
      onToggled: app.set("windowControls.enabled", !page.windowControlsOn)
    }

    SwitchRow {
      label: app.t("aparencia.showTitle")
      description: app.t("aparencia.showTitleHint")
      enabled: page.windowControlsOn
      checked: app.get("windowControls.showTitle", true) === true
      onToggled: app.set("windowControls.showTitle", !checked)
    }

    FormRow {
      label: app.t("aparencia.doubleClick")
      description: app.t("aparencia.doubleClickHint")
      enabled: page.windowControlsOn

      MacSelect {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        value: app.get("windowControls.doubleClick", "zoom")
        options: [
          { value: "zoom", label: app.t("aparencia.doubleClick.zoom") },
          { value: "minimize", label: app.t("aparencia.doubleClick.minimize") },
          { value: "none", label: app.t("aparencia.doubleClick.none") }
        ]
        onChosen: function(val) { app.set("windowControls.doubleClick", val) }
      }
    }

    SwitchRow {
      label: app.t("aparencia.animations")
      description: app.t("aparencia.animationsHint")
      checked: app.system.animationsEnabled === true
      onToggled: app.system.toggleAnimations()
    }

    SwitchRow {
      label: app.t("aparencia.windowGaps")
      description: app.t("aparencia.windowGapsHint")
      checked: app.system.windowGapsEnabled === true
      onToggled: app.system.toggleWindowGaps()
    }
  }

  // Compatibilidade com outros temas
  Group {
    title: app.t("aparencia.compatibility")

    SwitchRow {
      label: app.t("geral.alwaysOn")
      description: app.t("geral.alwaysOnHint")
      checked: app.get("alwaysOn", false) === true
      onToggled: app.set("alwaysOn", !checked)
    }
  }
}
