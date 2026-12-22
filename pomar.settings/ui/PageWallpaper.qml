import QtQuick
import QtQuick.Effects
import "../shared/Tokens.js" as Tokens

// Papel de Parede: prévia grande da mesa atual no topo + botão Próximo papel
// de parede + Galeria do Omarchy + grade clicável dos papéis de parede de
// Pomarchy Claro, Pomarchy Escuro e tema atual.
Page {
  id: page

  title: app.t("page.wallpaper")
  intro: app.t("intro.wallpaper")
  glyph: "wallpaper"
  tint: Theme.macCyan
  showHeader: false

  readonly property string activeWallpaperPath: String(app.currentWallpaperPath || app.currentWallpaper || "")

  function normalizePath(p) {
    let s = String(p || "").trim()
    if (s.indexOf("file://") === 0) s = s.slice(7)
    try { s = decodeURIComponent(s) } catch (e) {}
    return s.replace(/\/+$/, "")
  }

  function isSelectedWallpaper(filePath, fileName) {
    let curFull = page.normalizePath(page.activeWallpaperPath)
    let candFull = page.normalizePath(filePath)
    if (!curFull) return false
    if (candFull && curFull === candFull) return true
    if (candFull.indexOf("/.local/state/omarchy/current/theme/backgrounds/") !== -1) {
      let curTheme = String(app.system.currentTheme || "")
      if (!curTheme || curFull.indexOf("/" + curTheme + "/backgrounds/") !== -1) {
        return curFull.split("/").pop() === String(fileName || "")
      }
    }
    if (curFull.indexOf("/") === -1) return curFull === String(fileName || "")
    return false
  }

  readonly property string currentName: {
    let p = page.activeWallpaperPath
    if (!p) return ""
    let file = p.split("/").pop() || ""
    return file.replace(/\.[^.]+$/, "").replace(/^[0-9]+[-_ ]*/, "").replace(/[-_]+/g, " ")
  }

  readonly property bool isOtherTheme: app.appearance === ""
  readonly property bool anyWallpapers: app.wallpaperCount > 0 || app.lightWallpapers.count > 0 || app.darkWallpapers.count > 0

  component WallpaperGrid: Item {
    id: gridWrap
    property var model
    width: parent ? parent.width : 0
    height: model && model.count > 0 ? flow.implicitHeight + 32 : 0
    visible: model && model.count > 0

    Flow {
      id: flow
      x: 16
      y: 16
      width: parent.width - 32
      spacing: 14

      Repeater {
        model: gridWrap.model

        Item {
          id: thumb
          required property string filePath
          required property string fileName
          readonly property bool selected: page.isSelectedWallpaper(filePath, fileName)
          width: 148
          height: 92

          Rectangle {
            x: -4
            y: -4
            width: parent.width + 8
            height: parent.height + 8
            radius: 12
            color: "transparent"
            border.width: 3
            border.color: thumb.selected ? Theme.accent : "transparent"
            antialiasing: true
          }

          Item {
            id: picture
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect {
              maskEnabled: true
              maskSource: thumbMask
              maskThresholdMin: 0.5
              maskSpreadAtMin: 1.0
            }

            Rectangle {
              anchors.fill: parent
              color: Theme.track
            }

            Image {
              anchors.fill: parent
              source: app.fileUrl(thumb.filePath)
              fillMode: Image.PreserveAspectCrop
              sourceSize.width: 300
              asynchronous: true
              smooth: true
            }
          }

          Item {
            id: thumbMask
            anchors.fill: parent
            layer.enabled: true
            visible: false
            Rectangle {
              anchors.fill: parent
              radius: 8
              color: "black"
            }
          }

          Rectangle {
            anchors.fill: parent
            radius: 8
            color: "transparent"
            border.width: 1
            border.color: Theme.outline
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: app.chooseWallpaper(thumb.filePath)
          }
        }
      }
    }
  }

  // Cartão de prévia grande da mesa atual
  Group {
    Item {
      width: parent.width
      height: Math.max(214, heroRow.implicitHeight + 40)

      Row {
        id: heroRow
        x: 18
        width: parent.width - 36
        anchors.verticalCenter: parent.verticalCenter
        spacing: 20

        // Prévia da tela com barra de menus + dock sobre o wallpaper atual
        Item {
          id: heroWrap
          width: 280
          height: 174
          anchors.verticalCenter: parent.verticalCenter

          Item {
            id: heroShot
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect {
              maskEnabled: true
              maskSource: heroMask
              maskThresholdMin: 0.5
              maskSpreadAtMin: 1.0
            }

            Rectangle {
              anchors.fill: parent
              gradient: Gradient {
                GradientStop { position: 0; color: Tokens.mix(Theme.macBlue, Theme.macCyan, 0.4) }
                GradientStop { position: 1; color: Tokens.mix(Theme.macIndigo, Theme.macPurple, 0.4) }
              }
            }

            Image {
              anchors.fill: parent
              source: Theme.wallpaperUrl
              fillMode: Image.PreserveAspectCrop
              sourceSize.width: 560
              asynchronous: true
              smooth: true
            }

            // Mini barra de menus
            Rectangle {
              width: parent.width
              height: 12
              color: Tokens.glassStrong(Theme.dark)
            }

            // Mini Dock
            Rectangle {
              anchors.horizontalCenter: parent.horizontalCenter
              anchors.bottom: parent.bottom
              anchors.bottomMargin: 6
              width: 112
              height: 16
              radius: 5
              color: Tokens.glass(Theme.dark)
              border.width: 1
              border.color: Tokens.withAlpha(Theme.white, Theme.dark ? 0.14 : 0.55)
            }
          }

          Item {
            id: heroMask
            anchors.fill: parent
            layer.enabled: true
            visible: false
            Rectangle { anchors.fill: parent; radius: 10; color: "black" }
          }

          Rectangle {
            anchors.fill: parent
            radius: 10
            color: "transparent"
            border.width: 1
            border.color: Theme.outline
            antialiasing: true
          }
        }

        Column {
          width: parent.width - heroWrap.width - parent.spacing
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8

          Label {
            width: parent.width
            text: app.t("wallpaper.current")
            color: Theme.secondary
            font.pixelSize: Theme.small
          }

          Label {
            width: parent.width
            text: page.currentName || app.t("page.wallpaper")
            font.pixelSize: Theme.heading
            font.weight: Font.Bold
            elide: Text.ElideRight
          }

          Label {
            width: parent.width
            text: app.t("geral.wallpaperHint")
            color: Theme.secondary
            font.pixelSize: Theme.small
            wrapMode: Text.WordWrap
          }

          Item { width: 1; height: 4 }

          Flow {
            width: parent.width
            spacing: 8

            PushButton {
              text: app.t("wallpaper.next")
              onClicked: app.nextWallpaper()
            }

            PushButton {
              glyph: "wallpaper"
              text: app.t("wallpaper.gallery")
              onClicked: app.system.openWallpaperSwitcher()
            }
          }
        }
      }
    }
  }

  // Tema atual (quando diferente de pomarchy / pomarchy-escuro, ou se não há coleções Pomarchy)
  Group {
    visible: (page.isOtherTheme || (app.lightWallpapers.count === 0 && app.darkWallpapers.count === 0)) && app.wallpaperCount > 0
    title: app.t("wallpaper.currentTheme")

    WallpaperGrid {
      model: app.wallpapers
    }
  }

  // Pomarchy Claro
  Group {
    visible: app.lightWallpapers.count > 0
    title: app.t("wallpaper.pomarchyLight")

    WallpaperGrid {
      model: app.lightWallpapers
    }
  }

  // Pomarchy Escuro
  Group {
    visible: app.darkWallpapers.count > 0
    title: app.t("wallpaper.pomarchyDark")

    WallpaperGrid {
      model: app.darkWallpapers
    }
  }

  // Estado vazio
  Group {
    visible: !page.anyWallpapers

    FormRow {
      label: app.t("wallpaper.empty")
      labelItem.color: Theme.secondary
    }
  }
}
