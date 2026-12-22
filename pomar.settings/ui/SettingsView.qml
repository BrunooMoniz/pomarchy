import QtQuick
import "../shared/Tokens.js" as Tokens

// Janela de Ajustes do Sistema estilo macOS Sequoia/Sonoma:
// - Sidebar translúcida (252 px) com Traffic Lights, barra de busca em tempo
//   real (Ctrl+F), cartão de perfil do usuário e seções agrupadas por domínio.
// - Toolbar superior (52 px) com histórico Voltar/Avançar (< >) e título da
//   página sempre visível.
FocusScope {
  id: view

  property var app

  readonly property var sections: [
    // Grupo 1: Conectividade
    [
      { id: "wifi", glyph: "wifi", tint: Theme.macBlue },
      { id: "bluetooth", glyph: "bluetooth", tint: Theme.macBlue }
    ],
    // Grupo 2: Alertas & Áudio
    [
      { id: "notificacoes", glyph: "bell", tint: Theme.macRed },
      { id: "som", glyph: "sound", tint: Theme.macPink }
    ],
    // Grupo 3: Sistema & Visual
    [
      { id: "geral", glyph: "gear", tint: Theme.macGraphite },
      { id: "aparencia", glyph: "appearance", tint: Theme.macIndigo },
      { id: "dock", glyph: "dock", tint: Theme.macDarkBlue },
      { id: "telas", glyph: "display", tint: Theme.macBlue },
      { id: "wallpaper", glyph: "wallpaper", tint: Theme.macCyan }
    ],
    // Grupo 4: Energia & Segurança
    [
      { id: "bloqueio", glyph: "lock", tint: Theme.macSlate },
      { id: "bateria", glyph: "battery", tint: Theme.macGreen }
    ],
    // Grupo 5: Entrada & Atalhos
    [
      { id: "teclado", glyph: "keyboard", tint: Theme.macGraphite },
      { id: "trackpad", glyph: "trackpad", tint: Theme.macGraphite },
      { id: "mouse", glyph: "mouse", tint: Theme.macGraphite }
    ],
    // Grupo 6: Pomarchy & Extras
    [
      { id: "barra", glyph: "menubar", tint: Theme.macBlue },
      { id: "mission", glyph: "mission", tint: Theme.macPurple },
      { id: "sobre", glyph: "leaf", tint: Theme.macGreen }
    ]
  ]

  readonly property var flatSections: {
    var out = []
    for (var g = 0; g < sections.length; g++) {
      for (var i = 0; i < sections[g].length; i++) out.push(sections[g][i])
    }
    return out
  }

  function normalizeSearch(s) {
    var txt = String(s || "").toLowerCase().trim()
    if (typeof txt.normalize === "function")
      txt = txt.normalize("NFD").replace(/[\u0300-\u036f]/g, "")
    return txt
  }

  readonly property string queryNormalized: normalizeSearch(searchField.text)
  readonly property bool searching: queryNormalized.length > 0

  // Palavras-chave extras em pt/en para garantir busca imediata em todos os
  // novos ajustes do Omarchy 4.6 e dispositivos de entrada.
  readonly property var extraKeywords: ({
    wifi: "wifi rede conectar senha esquecer desconectar ip gateway dns forget disconnect password",
    bluetooth: "bluetooth buscar procurar parear remover esquecer scan pair remove forget",
    notificacoes: "notificacoes testar limpar dispensar nao perturbe dnd test dismiss",
    som: "som audio volume mudo microfone dispositivo pipewire sound mute input output",
    geral: "geral apps padrao navegador terminal editor idioma fuso horario timezone atualizacao update default browser",
    aparencia: "aparencia temas fontes fonte icones animacoes espacamento gaps janela theme font icons animations window",
    dock: "dock mesa favoritos restaurar padrao tamanho ampliacao posicao lixeira",
    telas: "telas monitor resolucao escala rotacao girar 90 180 270 hz frequencia brilho teclado luz noturna resolution scale rotate transform",
    wallpaper: "wallpaper papel parede galeria fundo mesa background gallery",
    bloqueio: "bloqueio tela bloqueada manter acordado stay awake protecao tela screensaver suspender sleep idle inatividade",
    bateria: "bateria limite carga 80 conservacao energia perfil economia equilibrado desempenho watts tempo autonomia stay awake battery limit charge power profile",
    teclado: "teclado layout variante abnt2 br us repeticao atraso numlock luz teclado backlight setup keyboard repeat rate delay",
    trackpad: "trackpad touchpad sensibilidade aceleracao adaptativa plana clickfinger tres dedos arrastar digitar desativar gesture scroll tap sensitivity",
    mouse: "mouse ponteiro sensibilidade aceleracao adaptativa plana flat natural rolagem canhoto botao esquerdo direito scroll foco follow pointer sensitivity acceleration left handed",
    barra: "barra menus menubar relogio sistema topo",
    mission: "mission control expose janelas mesas espacos",
    sobre: "sobre copiar especificacoes specs disco armazenamento hyprland canal versao disk storage channel copy"
  })

  readonly property var filteredItems: {
    var q = view.queryNormalized
    if (!q) return view.flatSections
    var tokens = q.split(/\s+/)
    var hits = []
    for (var i = 0; i < view.flatSections.length; i++) {
      var item = view.flatSections[i]
      var hay = view.normalizeSearch(
        view.app.t("page." + item.id) + " "
        + view.app.t("intro." + item.id) + " "
        + view.app.t("kw." + item.id) + " "
        + (view.extraKeywords[item.id] || "") + " "
        + item.id
      )
      var ok = true
      for (var t = 0; t < tokens.length; t++) {
        if (tokens[t] && hay.indexOf(tokens[t]) < 0) {
          ok = false
          break
        }
      }
      if (ok) hits.push(item)
    }
    return hits
  }

  function isTextInputFocused() {
    if (searchField.activeFieldFocus) return true
    let focused = view.Window.activeFocusItem
    if (!focused) return false
    if (focused instanceof TextInput || focused instanceof TextEdit) return true
    let desc = String(focused)
    return desc.indexOf("QQuickTextInput") >= 0 || desc.indexOf("QQuickTextEdit") >= 0
  }

  readonly property Item page: pageLoader.item

  function scrollTo(y) {
    if (view.page && view.page.scrollTo) view.page.scrollTo(y)
  }

  Keys.onPressed: function(event) {
    if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_F) {
      searchField.focusInput()
      event.accepted = true
    } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Left) {
      view.app.navBack()
      event.accepted = true
    } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Right) {
      view.app.navForward()
      event.accepted = true
    } else if (event.key === Qt.Key_Escape) {
      if (searchField.text.length > 0) {
        searchField.clear()
      } else {
        view.app.close()
      }
      event.accepted = true
    } else if (!view.isTextInputFocused() && (event.key === Qt.Key_Down || event.key === Qt.Key_Up)) {
      var list = view.filteredItems
      var cur = -1
      for (var i = 0; i < list.length; i++) {
        if (list[i].id === view.app.page) { cur = i; break }
      }
      var nextIdx = cur + (event.key === Qt.Key_Down ? 1 : -1)
      if (nextIdx >= 0 && nextIdx < list.length) view.app.goTo(list[nextIdx].id)
      event.accepted = true
    }
  }

  // ------------------------------------------------------------ fundo
  // Lado direito quase opaco (leitura nítida), lado esquerdo translúcido
  // (vibrância do desfoque do Hyprland por trás da sidebar).
  Item {
    anchors.fill: parent
    anchors.leftMargin: Theme.sidebarWidth
    clip: true
    Rectangle {
      x: -Theme.windowRadius * 2
      width: parent.width + Theme.windowRadius * 2
      height: parent.height
      radius: Theme.windowRadius
      color: Theme.windowFill
    }
  }

  Item {
    width: Theme.sidebarWidth
    height: parent.height
    clip: true
    Rectangle {
      width: parent.width + Theme.windowRadius * 2
      height: parent.height
      radius: Theme.windowRadius
      color: Theme.sidebarFill
    }
  }

  Rectangle {
    x: Theme.sidebarWidth
    width: 1
    height: parent.height
    color: Theme.separator
    opacity: Theme.dark ? 1.0 : 0.72
  }

  // ------------------------------------------------------------ barra lateral
  Item {
    id: sidebar
    width: Theme.sidebarWidth
    height: parent.height

    TrafficLights {
      x: 18
      y: 18
      expanded: view.app.expanded
      onCloseClicked: view.app.close()
      onMinimizeClicked: view.app.close()
      onExpandClicked: view.app.toggleExpanded()
    }

    SearchField {
      id: searchField
      x: 12
      y: 48
      width: parent.width - 24
      placeholder: view.app.t("search.placeholder")
      onAccepted: {
        if (view.filteredItems.length > 0) view.app.goTo(view.filteredItems[0].id)
      }
    }

    Flickable {
      id: sidebarScroll
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: searchField.bottom
      anchors.topMargin: 10
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 8
      contentWidth: width
      contentHeight: sidebarCol.implicitHeight + 12
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: sidebarCol
        width: sidebarScroll.width
        spacing: 0

        // Cartão de Perfil do Usuário (estilo Conta Apple)
        Item {
          id: profileCard
          visible: !view.searching
          width: parent.width
          height: 60

          Rectangle {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 2
            anchors.bottomMargin: 6
            radius: Theme.itemRadius + 2
            antialiasing: true
            color: profileMouse.pressed ? Theme.pressed
              : (profileMouse.containsMouse ? Tokens.withAlpha(Theme.hover, Theme.hover.a * 0.8) : "transparent")
            Behavior on color { ColorAnimation { duration: Tokens.motion.instant } }
          }

          Rectangle {
            id: avatar
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -2
            width: 38
            height: 38
            radius: 19
            antialiasing: true
            gradient: Gradient {
              GradientStop { position: 0.0; color: "#3b82f6" }
              GradientStop { position: 1.0; color: "#4f46e5" }
            }

            Label {
              anchors.centerIn: parent
              text: view.app.system.userInitials
              color: Theme.white
              font.pixelSize: Theme.subtitle
              font.weight: Font.DemiBold
            }
          }

          Column {
            anchors.left: avatar.right
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: avatar.verticalCenter
            spacing: 1

            Label {
              width: parent.width
              text: view.app.system.userName
              font.pixelSize: Theme.body
              font.weight: Font.DemiBold
              elide: Text.ElideRight
            }

            Label {
              width: parent.width
              text: view.app.system.machineSubtitle
              color: Theme.secondary
              font.pixelSize: Theme.caption
              elide: Text.ElideRight
            }
          }

          MouseArea {
            id: profileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: view.app.goTo("geral")
          }
        }

        // Lista agrupada padrão (quando não há busca)
        Column {
          visible: !view.searching
          width: parent.width
          spacing: 0

          Repeater {
            model: view.sections

            Column {
              id: groupCol
              required property var modelData
              required property int index
              width: sidebarCol.width
              spacing: 1

              // Divisor sutil entre grupos
              Item {
                visible: groupCol.index > 0
                width: parent.width
                height: 11

                Rectangle {
                  x: 18
                  width: parent.width - 36
                  height: 1
                  anchors.verticalCenter: parent.verticalCenter
                  color: Theme.separator
                  opacity: 0.55
                }
              }

              Repeater {
                model: groupCol.modelData

                SidebarItem {
                  required property var modelData
                  label: view.app.t("page." + modelData.id)
                  glyph: modelData.glyph
                  tint: modelData.tint
                  selected: view.app.page === modelData.id
                  onClicked: view.app.goTo(modelData.id)
                }
              }
            }
          }
        }

        // Lista filtrada pela busca
        Column {
          visible: view.searching
          width: parent.width
          spacing: 2

          Repeater {
            model: view.filteredItems

            SidebarItem {
              required property var modelData
              label: view.app.t("page." + modelData.id)
              glyph: modelData.glyph
              tint: modelData.tint
              selected: view.app.page === modelData.id
              onClicked: view.app.goTo(modelData.id)
            }
          }

          Label {
            visible: view.filteredItems.length === 0
            width: parent.width - 32
            x: 16
            topPadding: 20
            horizontalAlignment: Text.AlignHCenter
            text: view.app.t("search.empty")
            color: Theme.secondary
            font.pixelSize: Theme.small
            wrapMode: Text.WordWrap
          }
        }
      }
    }
  }

  // ------------------------------------------------------------ área da página
  Item {
    id: content
    anchors.fill: parent
    anchors.leftMargin: Theme.sidebarWidth + 1

    // Toolbar superior estilo macOS (52 px): Voltar (<), Avançar (>) e título sempre visível.
    Item {
      id: toolbar
      width: parent.width
      height: 52

      Row {
        id: navButtons
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Item {
          width: 28
          height: 28
          opacity: view.app.canGoBack ? 1.0 : 0.32

          Rectangle {
            anchors.fill: parent
            radius: 6
            antialiasing: true
            color: backMouse.pressed ? Theme.pressed : (backMouse.containsMouse && view.app.canGoBack ? Theme.hover : "transparent")
          }

          Glyph {
            anchors.centerIn: parent
            name: "chevronLeft"
            size: 15
            weight: 2.2
            color: Theme.label
          }

          MouseArea {
            id: backMouse
            anchors.fill: parent
            enabled: view.app.canGoBack
            hoverEnabled: true
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: view.app.navBack()
          }
        }

        Item {
          width: 28
          height: 28
          opacity: view.app.canGoForward ? 1.0 : 0.32

          Rectangle {
            anchors.fill: parent
            radius: 6
            antialiasing: true
            color: fwdMouse.pressed ? Theme.pressed : (fwdMouse.containsMouse && view.app.canGoForward ? Theme.hover : "transparent")
          }

          Glyph {
            anchors.centerIn: parent
            name: "chevronRight"
            size: 15
            weight: 2.2
            color: Theme.label
          }

          MouseArea {
            id: fwdMouse
            anchors.fill: parent
            enabled: view.app.canGoForward
            hoverEnabled: true
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: view.app.navForward()
          }
        }
      }

      Label {
        anchors.left: navButtons.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.rightMargin: 20
        anchors.verticalCenter: parent.verticalCenter
        text: view.app.t("page." + view.app.page)
        font.pixelSize: Theme.title
        font.weight: Font.Bold
        elide: Text.ElideRight
      }

      Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Theme.separator
        opacity: view.page ? Tokens.clamp(view.page.contentY / 18, 0, 1) * 0.85 : 0
      }
    }

    Loader {
      id: pageLoader
      anchors.fill: parent
      anchors.topMargin: toolbar.height
      sourceComponent: {
        switch (view.app.page) {
        case "wifi": return wifiPage
        case "bluetooth": return bluetoothPage
        case "notificacoes": return notificacoesPage
        case "som": return somPage
        case "aparencia": return aparenciaPage
        case "dock": return dockPage
        case "telas": return telasPage
        case "wallpaper": return wallpaperPage
        case "bloqueio": return bloqueioPage
        case "bateria": return bateriaPage
        case "teclado": return tecladoPage
        case "trackpad": return trackpadPage
        case "mouse": return mousePage
        case "barra": return barraPage
        case "mission": return missionPage
        case "sobre": return sobrePage
        default: return geralPage
        }
      }
      onLoaded: {
        item.opacity = 0
        fadeIn.restart()
      }
    }

    NumberAnimation {
      id: fadeIn
      target: pageLoader.item
      property: "opacity"
      to: 1
      duration: Tokens.motion.fast
      easing.type: Easing.OutCubic
    }
  }

  Component { id: wifiPage; PageWifi { app: view.app } }
  Component { id: bluetoothPage; PageBluetooth { app: view.app } }
  Component { id: notificacoesPage; PageNotificacoes { app: view.app } }
  Component { id: somPage; PageSom { app: view.app } }
  Component { id: geralPage; PageGeral { app: view.app } }
  Component { id: aparenciaPage; PageAparencia { app: view.app } }
  Component { id: dockPage; PageDock { app: view.app } }
  Component { id: telasPage; PageTelas { app: view.app } }
  Component { id: wallpaperPage; PageWallpaper { app: view.app } }
  Component { id: bloqueioPage; PageTelaBloqueada { app: view.app } }
  Component { id: bateriaPage; PageBateria { app: view.app } }
  Component { id: tecladoPage; PageTeclado { app: view.app } }
  Component { id: trackpadPage; PageTrackpad { app: view.app } }
  Component { id: mousePage; PageMouse { app: view.app } }
  Component { id: barraPage; PageBarra { app: view.app } }
  Component { id: missionPage; PageMission { app: view.app } }
  Component { id: sobrePage; PageSobre { app: view.app } }

  // Contorno da janela por cima de tudo: fio escuro por fora, luz por dentro.
  Rectangle {
    anchors.fill: parent
    radius: Theme.windowRadius
    color: "transparent"
    border.width: 1
    border.color: Theme.outline
    antialiasing: true
  }

  Rectangle {
    anchors.fill: parent
    anchors.margins: 1
    radius: Theme.windowRadius - 1
    color: "transparent"
    border.width: 1
    border.color: Theme.highlight
    opacity: Theme.dark ? 0.5 : 0.8
    antialiasing: true
  }
}
