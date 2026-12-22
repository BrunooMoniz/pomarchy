import QtQuick
import Quickshell
import "../shared/Apps.js" as Apps
import "../shared"

// Mesa e Dock: prévia viva no topo (posição, tamanho, ampliação, indicadores e
// Lixeira), efeitos de janela, comportamento completo do Dock e gerenciador de
// aplicativos fixos com adição pesquisável e restauração do padrão.
Page {
  id: page

  title: app.t("page.dock")
  intro: app.t("intro.dock")
  glyph: "dock"
  tint: Theme.macDarkBlue

  readonly property real iconSize: app.live("dock.iconSize", 54)
  readonly property real magnifiedSize: app.live("dock.magnifiedSize", 82)
  readonly property real minMagnifiedSize: Math.max(48, Math.round(page.iconSize))
  readonly property bool magnification: app.get("dock.magnification", true) === true
  readonly property string dockPosition: String(app.get("dock.position", "bottom") || "bottom")
  readonly property bool windowControlsOn: app.get("windowControls.enabled", true) === true
  readonly property bool trashSoundOn: app.get("dock.trashSound", true) === true && app.get("sounds.trash", true) === true

  property bool pickerOpen: false
  property string pickerQuery: ""

  readonly property var availableApps: {
    var favLen = app.favorites.length
    var rev = app.iconRevision
    return (pickerOpen && favLen >= 0 && rev >= 0) ? app.installedApps(pickerQuery) : []
  }

  component SizeSlider: Column {
    id: sizer

    property alias from: slider.from
    property alias to: slider.to
    property alias value: slider.value

    signal moved(real value)
    signal released(real value)

    width: 260
    spacing: 2

    MacSlider {
      id: slider
      width: parent.width
      stepSize: 1
      onMoved: function(v) { sizer.moved(v) }
      onReleased: function(v) { sizer.released(v) }
    }

    Item {
      width: parent.width
      height: smallLbl.implicitHeight

      Label {
        id: smallLbl
        x: 2
        text: app.t("dock.small")
        color: Theme.secondary
        font.pixelSize: Theme.caption
      }

      Label {
        anchors.right: parent.right
        anchors.rightMargin: 2
        text: app.t("dock.large")
        color: Theme.secondary
        font.pixelSize: Theme.caption
      }
    }
  }

  // Prévia viva do Dock
  Group {
    Item {
      width: parent.width
      height: 192

      DockScene {
        anchors.fill: parent
        anchors.margins: 12
        demo: false
        zoom: 0.58
        position: page.dockPosition
        iconSize: page.iconSize
        magnifiedSize: page.magnifiedSize
        magnification: page.magnification
        showTrash: app.get("dock.showTrash", true) === true
        showIndicators: app.get("dock.showIndicators", true) === true
      }
    }
  }

  // Tamanho e Ampliação (ranges sincronizados com Dock.qml: 32..96 e 48..140)
  Group {
    title: app.t("dock.sizeAndMag")

    FormRow {
      label: app.t("dock.size")
      minHeight: 58

      SizeSlider {
        from: 32
        to: 96
        value: page.iconSize
        onMoved: function(val) {
          let v = Math.round(val)
          app.setLive("dock.iconSize", v)
          if (page.magnifiedSize < v) app.setLive("dock.magnifiedSize", v)
        }
        onReleased: function(val) {
          let v = Math.round(val)
          app.commitLive("dock.iconSize", v)
          if (page.magnifiedSize < v) app.commitLive("dock.magnifiedSize", v)
        }
      }
    }

    SwitchRow {
      label: app.t("dock.magnification")
      description: app.t("dock.magnificationHint")
      checked: page.magnification
      onToggled: app.set("dock.magnification", !checked)
    }

    FormRow {
      label: app.t("dock.magnifiedSize")
      minHeight: 58
      enabled: page.magnification

      SizeSlider {
        from: page.minMagnifiedSize
        to: 140
        value: Math.max(page.minMagnifiedSize, page.magnifiedSize)
        onMoved: function(val) {
          let v = Math.max(Math.round(val), page.minMagnifiedSize)
          app.setLive("dock.magnifiedSize", v)
        }
        onReleased: function(val) {
          let v = Math.max(Math.round(val), page.minMagnifiedSize)
          app.commitLive("dock.magnifiedSize", v)
        }
      }
    }
  }

  // Posição e Janelas
  Group {
    title: app.t("dock.positionAndWindows")

    FormRow {
      label: app.t("dock.position")

      Segmented {
        value: page.dockPosition
        options: [
          { value: "left", label: app.t("dock.pos.left") },
          { value: "bottom", label: app.t("dock.pos.bottom") },
          { value: "right", label: app.t("dock.pos.right") }
        ]
        onChosen: function(val) { app.set("dock.position", val) }
      }
    }

    FormRow {
      label: app.t("dock.minimizeEffect")

      Segmented {
        value: app.get("dock.minimizeEffect", "genie")
        options: [
          { value: "genie", label: app.t("dock.effect.genie") },
          { value: "scale", label: app.t("dock.effect.scale") }
        ]
        onChosen: function(val) { app.set("dock.minimizeEffect", val) }
      }
    }

    FormRow {
      label: app.t("dock.doubleClick")
      enabled: page.windowControlsOn

      MacSelect {
        value: app.get("windowControls.doubleClick", "zoom")
        options: [
          { value: "zoom", label: app.t("aparencia.doubleClick.zoom") },
          { value: "minimize", label: app.t("aparencia.doubleClick.minimize") },
          { value: "none", label: app.t("aparencia.doubleClick.none") }
        ]
        onChosen: function(val) { app.set("windowControls.doubleClick", val) }
      }
    }
  }

  // Comportamento do Dock
  Group {
    title: app.t("dock.behavior")

    SwitchRow {
      label: app.t("dock.minimizeToApp")
      description: app.t("dock.minimizeToAppHint")
      checked: app.get("dock.minimizeToApp", false) === true
      onToggled: app.set("dock.minimizeToApp", !checked)
    }

    SwitchRow {
      label: app.t("dock.autohide")
      description: app.t("dock.autohideHint")
      checked: app.get("dock.autohide", false) === true
      onToggled: app.set("dock.autohide", !checked)
    }

    SwitchRow {
      label: app.t("dock.animateOpening")
      description: app.t("dock.animateOpeningHint")
      checked: app.get("dock.animateOpening", true) === true
      onToggled: app.set("dock.animateOpening", !checked)
    }

    SwitchRow {
      label: app.t("dock.showIndicators")
      description: app.t("dock.showIndicatorsHint")
      checked: app.get("dock.showIndicators", true) === true
      onToggled: app.set("dock.showIndicators", !checked)
    }

    SwitchRow {
      label: app.t("dock.showRunning")
      description: app.t("dock.showRunningHint")
      checked: app.get("dock.showRunning", true) === true
      onToggled: app.set("dock.showRunning", !checked)
    }

    SwitchRow {
      label: app.t("dock.showMinimized")
      description: app.t("dock.showMinimizedHint")
      checked: app.get("dock.showMinimized", true) === true
      onToggled: app.set("dock.showMinimized", !checked)
    }

    SwitchRow {
      label: app.t("dock.showTrash")
      checked: app.get("dock.showTrash", true) === true
      onToggled: app.set("dock.showTrash", !checked)
    }

    SwitchRow {
      label: app.t("dock.trashSound")
      description: app.t("dock.trashSoundHint")
      checked: page.trashSoundOn
      onToggled: app.setTrashSound(!page.trashSoundOn)
    }
  }

  // Gerenciador de Favoritos no Dock
  Group {
    title: app.t("dock.favorites")
    footer: app.t("dock.favoritesHint")

    // Barra de ações: Adicionar aplicativo… e Restaurar padrão
    FormRow {
      minHeight: 46
      label: ""

      PushButton {
        glyph: page.pickerOpen ? "check" : "plus"
        kind: page.pickerOpen ? "primary" : "normal"
        text: page.pickerOpen ? app.t("dock.done") : app.t("dock.addApp")
        onClicked: {
          page.pickerOpen = !page.pickerOpen
          if (!page.pickerOpen) page.pickerQuery = ""
        }
      }

      PushButton {
        text: app.t("dock.restoreDefault")
        onClicked: app.resetFavorites()
      }
    }

    // Seletor inline pesquisável de aplicativos instalados
    Item {
      visible: page.pickerOpen
      width: parent.width
      height: page.pickerOpen ? pickerCol.implicitHeight + 24 : 0

      Rectangle {
        x: Theme.rowPadX
        width: parent.width - Theme.rowPadX * 2
        height: 1
        color: Theme.separator
      }

      Column {
        id: pickerCol
        x: Theme.rowPadX
        y: 12
        width: parent.width - Theme.rowPadX * 2
        spacing: 10

        SearchField {
          width: parent.width
          placeholder: app.t("dock.addAppSearch")
          text: page.pickerQuery
          onTextChanged: page.pickerQuery = text
        }

        Label {
          visible: page.availableApps.length === 0
          width: parent.width
          topPadding: 8
          bottomPadding: 8
          horizontalAlignment: Text.AlignHCenter
          text: app.t("dock.addAppEmpty")
          color: Theme.secondary
          font.pixelSize: Theme.small
        }

        Flickable {
          visible: page.availableApps.length > 0
          width: parent.width
          height: Math.min(220, pickerList.implicitHeight)
          contentWidth: width
          contentHeight: pickerList.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          Column {
            id: pickerList
            width: parent.width
            spacing: 2

            Repeater {
              model: page.availableApps

              Item {
                id: candidate
                required property var modelData
                width: pickerList.width
                height: 38

                Rectangle {
                  anchors.fill: parent
                  radius: Theme.itemRadius
                  color: candMouse.pressed ? Theme.pressed : (candMouse.containsMouse ? Theme.hover : "transparent")
                }

                AppIconTile {
                  x: 8
                  anchors.verticalCenter: parent.verticalCenter
                  width: 26
                  height: 26
                  visible: candidate.modelData.id !== "pomar:launchpad"
                  source: (app.iconRevision >= 0 && candidate.modelData.id !== "pomar:launchpad")
                    ? Apps.iconSource(Quickshell, candidate.modelData.entry, candidate.modelData.id, app.appLibrary)
                    : ""
                  appId: candidate.modelData.id
                  label: candidate.modelData.name
                  lang: app.lang
                  textureSize: 52
                  dark: Theme.dark
                }

                IconTile {
                  x: 8
                  anchors.verticalCenter: parent.verticalCenter
                  visible: candidate.modelData.id === "pomar:launchpad"
                  size: 26
                  color: Theme.macGraphite
                  glyph: "launchpad"
                  glyphScale: 0.6
                }

                Label {
                  anchors.left: parent.left
                  anchors.leftMargin: 44
                  anchors.right: addTag.left
                  anchors.rightMargin: 10
                  anchors.verticalCenter: parent.verticalCenter
                  text: candidate.modelData.name
                  elide: Text.ElideRight
                }

                Label {
                  id: addTag
                  anchors.right: parent.right
                  anchors.rightMargin: 10
                  anchors.verticalCenter: parent.verticalCenter
                  text: "+ " + app.t("dock.add")
                  color: Theme.accent
                  font.pixelSize: Theme.small
                  font.weight: Font.Medium
                }

                MouseArea {
                  id: candMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: app.addFavorite(candidate.modelData.id)
                }
              }
            }
          }
        }
      }
    }

    // Mensagem de lista vazia diferenciando seeded === true vs false
    FormRow {
      visible: app.favorites.length === 0
      label: app.dockSeeded ? app.t("dock.favoritesCleared") : app.t("dock.favoritesEmpty")
      labelItem.color: Theme.secondary
      minHeight: 54
    }

    // Lista dos favoritos fixados
    Repeater {
      model: app.favorites

      FormRow {
        id: favorite
        required property var modelData
        required property int index
        readonly property var entry: app.appEntry(modelData)
        readonly property string titleText: app.appName(modelData, entry)
        label: titleText
        minHeight: 48

        AppIconTile {
          parent: favorite
          x: Theme.rowPadX
          anchors.verticalCenter: parent.verticalCenter
          width: 30
          height: 30
          visible: favorite.modelData !== "pomar:launchpad"
          source: (app.iconRevision >= 0 && favorite.modelData !== "pomar:launchpad")
            ? Apps.iconSource(Quickshell, favorite.entry, favorite.modelData, app.appLibrary)
            : ""
          appId: String(favorite.modelData || "")
          label: favorite.titleText
          lang: app.lang
          textureSize: 60
          dark: Theme.dark
        }

        IconTile {
          parent: favorite
          x: Theme.rowPadX
          anchors.verticalCenter: parent.verticalCenter
          visible: favorite.modelData === "pomar:launchpad"
          size: 30
          color: Theme.macGraphite
          glyph: "launchpad"
          glyphScale: 0.6
        }

        labelItem.leftPadding: 42

        PushButton {
          kind: "plain"
          glyph: "arrowUp"
          text: ""
          enabled: favorite.index > 0
          implicitWidth: 28
          onClicked: app.moveFavorite(favorite.index, -1)
        }

        PushButton {
          kind: "plain"
          glyph: "arrowDown"
          text: ""
          enabled: favorite.index < app.favorites.length - 1
          implicitWidth: 28
          onClicked: app.moveFavorite(favorite.index, 1)
        }

        PushButton {
          text: app.t("dock.remove")
          onClicked: app.removeFavorite(favorite.index)
        }
      }
    }
  }
}
