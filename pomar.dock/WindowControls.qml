import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons
import "shared/Tokens.js" as Tokens
import "shared/Apps.js" as Apps

// Barra superior estilo macOS encaixada no topo de cada janela lado a lado da
// mesa à vista: fundo com cantos superiores arredondados, semáforo (fechar,
// minimizar, zoom), título centralizado, duplo clique configurável e popover de
// ajuste/tiling no botão verde ou clique direito.
Scope {
  id: controls

  property var hypr: null
  property var settings: null
  property var events: null
  property string lang: "pt"
  property bool enabled: false
  property bool dark: false
  // Mesmo valor do pomar.lua (M.TITLE_GAP) e do border_size.
  readonly property int gap: 28
  readonly property int border: 1

  readonly property bool showTitle: settings ? settings.get("windowControls.showTitle", true) === true : true
  readonly property string doubleClickAction: settings ? String(settings.get("windowControls.doubleClick", "zoom") || "zoom") : "zoom"

  signal closeRequested(string address)
  signal minimizeRequested(string address)
  signal zoomRequested(string address)
  signal fullscreenRequested(string address)
  signal focusRequested(string address)

  readonly property string activeAddress: hypr && Hyprland.activeToplevel
    ? hypr.normalizeAddress(Hyprland.activeToplevel.address) : ""

  // Janelas agrupadas em abas: o Hyprland desenha a barra de abas logo acima
  // delas, no espaço da barra superior. A barra sobe para cima das abas, com a
  // altura que a groupbar ocupa na config.
  property int groupReserve: 28
  property bool groupStacked: false
  // group:groupbar:disable_when_only: grupo de uma aba só sem barra de abas.
  property bool groupHideWhenOnly: false
  // Quando o plugin nativo hyprbars do Omarchy 4.6 está ativo com
  // workspace_tag vazio, o próprio compositor desenha a titlebar integrada
  // em todos os aplicativos (sem emenda e sem overlay duplicado).
  property bool hyprbarsEnabled: false
  property string hyprbarsTag: "omarchy-titlebar"
  readonly property bool nativeTitlebars: hyprbarsEnabled && hyprbarsTag === ""

  function readGroupbar(text) {
    var values = ({})
    var pattern = /"option"\s*:\s*"group:groupbar:(\w+)"\s*,\s*"(?:int|bool)"\s*:\s*(true|false|-?\d+)/g
    var match
    while ((match = pattern.exec(text)) !== null)
      values[match[1]] = match[2] === "true" ? 1 : match[2] === "false" ? 0 : Number(match[2])
    if (values.height !== undefined) {
      controls.groupStacked = values.stacked === 1
      controls.groupHideWhenOnly = values.disable_when_only === 1
      controls.groupReserve = values.enabled === 0 ? 0
        : values.height + (values.indicator_height || 0) + (values.indicator_gap || 0) + (values.gaps_out || 0)
    }
    var hbEn = /"option"\s*:\s*"plugin:hyprbars:enabled"\s*,\s*"(?:int|bool)"\s*:\s*(true|false|1|0)/.exec(text)
    var hbTag = /"option"\s*:\s*"plugin:hyprbars:workspace_tag"\s*,\s*"str"\s*:\s*"([^"]*)"/.exec(text)
    controls.hyprbarsEnabled = hbEn ? (hbEn[1] === "true" || hbEn[1] === "1") : false
    controls.hyprbarsTag = hbTag ? hbTag[1] : "omarchy-titlebar"
  }

  Process {
    id: groupbarProc
    command: ["sh", "-c", "for o in enabled height indicator_height indicator_gap gaps_out stacked disable_when_only; do hyprctl -j getoption group:groupbar:$o; done; hyprctl -j getoption plugin:hyprbars:enabled 2>/dev/null; hyprctl -j getoption plugin:hyprbars:workspace_tag 2>/dev/null"]
    stdout: StdioCollector { onStreamFinished: controls.readGroupbar(text) }
  }

  Component.onCompleted: groupbarProc.running = true

  onEnabledChanged: if (!enabled) tileMenu.closeMenu()

  function dispatch(luaExpression) {
    if (controls.events && typeof controls.events.dispatch === "function")
      controls.events.dispatch(luaExpression)
    else
      Hyprland.dispatch(String(luaExpression))
  }

  // Uma aba só já é grupo: o Hyprland desenha a barra de abas do mesmo jeito,
  // a não ser com group:groupbar:disable_when_only.
  function grouped(c) {
    if (!c || !Array.isArray(c.grouped)) return false
    return c.grouped.length > 1 || (c.grouped.length === 1 && !groupHideWhenOnly)
  }

  // Onde começa, em cima, o que é da janela (a barra de abas, se agrupada).
  function topOf(c) { return c.at[1] - (grouped(c) ? groupReserve : 0) }

  // Canto superior esquerdo da barra de título, em coordenadas do Hyprland.
  function origin(c) { return [Math.round(c.at[0]), Math.round(topOf(c) - border - gap)] }

  function barWidthFor(c) {
    return c && c.size ? Math.max(120, Math.round(c.size[0])) : 120
  }

  function titleFor(c) {
    if (!c) return ""
    var title = String(c.title || "").trim()
    if (title.length > 0) return title
    var cls = String(c["class"] || c.initialClass || "").trim()
    return cls ? Apps.displayName(null, cls) : ""
  }

  // Antes de agir, confere numa consulta nova se a janela ainda está onde a
  // barra está: trocar janelas de lugar pelo teclado não gera evento, e um
  // clique nos botões de antes fecharia a janela errada.
  property var pending: null

  function act(kind, address, gx, gy) {
    if (verifyProc.running) return
    controls.pending = { kind: kind, address: address, gx: gx, gy: gy }
    verifyProc.running = true
  }

  function verified(text) {
    var request = controls.pending
    controls.pending = null
    if (!request) return
    var list = []
    try { list = JSON.parse(text) } catch (error) { list = [] }
    var c = null
    for (var i = 0; i < list.length; i++) {
      if (hypr.normalizeAddress(list[i].address) === request.address) c = list[i]
    }
    var here = c ? origin(c) : null
    // As abas de um grupo dividem o mesmo lugar: só a aba à vista (a de foco
    // mais recente do grupo) recebe o clique, senão fecharia uma aba escondida.
    var visibleTab = c
    if (c && Array.isArray(c.grouped) && c.grouped.length > 1) {
      var members = c.grouped.map(function(a) { return hypr.normalizeAddress(a) })
      for (var j = 0; j < list.length; j++) {
        var other = list[j]
        if (members.indexOf(hypr.normalizeAddress(other.address)) !== -1
            && (other.focusHistoryID || 0) < (visibleTab.focusHistoryID || 0)) visibleTab = other
      }
    }
    if (!here || visibleTab !== c || Math.abs(here[0] - request.gx) > 2 || Math.abs(here[1] - request.gy) > 2) {
      controls.unsettle() // a janela mudou de lugar: a barra volta no lugar novo
      if (controls.hypr) controls.hypr.refreshNow()
      return
    }
    if (request.kind === "close") controls.closeRequested(request.address)
    else if (request.kind === "minimize") controls.minimizeRequested(request.address)
    else if (request.kind === "fullscreen") controls.fullscreenRequested(request.address)
    else controls.zoomRequested(request.address)
  }

  Process {
    id: verifyProc
    command: ["hyprctl", "-j", "clients"]
    stdout: StdioCollector { onStreamFinished: controls.verified(text) }
  }

  // Encaixa a janela na metade esquerda ou direita da área útil do monitor.
  function tileWindow(address, side) {
    var addr = hypr ? hypr.normalizeAddress(address) : String(address || "")
    var c = hypr && addr ? hypr.byAddress[addr] : null
    if (!addr || !c) return
    var mon = null
    var monitors = hypr ? hypr.monitors : []
    for (var i = 0; i < monitors.length; i++) {
      if (monitors[i].id === c.monitor) { mon = monitors[i]; break }
    }
    var scale = mon && mon.scale > 0 ? mon.scale : 1
    var monX = mon ? Math.round(mon.x || 0) : 0
    var monY = mon ? Math.round(mon.y || 0) : 0
    var monW = mon ? Math.round((mon.width || 1920) / scale) : 1920
    var monH = mon ? Math.round((mon.height || 1080) / scale) : 1080
    var res = mon && Array.isArray(mon.reserved) ? mon.reserved : [0, 0, 0, 0]
    var pad = 10
    var titleReserve = controls.gap
    var ux = monX + (res[0] || 0) + pad
    var uy = monY + (res[1] || 0) + pad + titleReserve
    var uw = Math.max(320, monW - (res[0] || 0) - (res[2] || 0) - pad * 2)
    var uh = Math.max(240, monH - (res[1] || 0) - (res[3] || 0) - pad * 2 - titleReserve)
    var halfW = Math.floor((uw - pad) / 2)
    var targetX = side === "right" ? ux + halfW + pad : ux
    var targetW = side === "right" ? (uw - halfW - pad) : halfW
    var winArg = 'window = "address:' + addr + '"'
    if (c.fullscreen) {
      controls.dispatch('hl.dsp.window.fullscreen({ mode = "maximized", action = "unset", ' + winArg + ' })')
    }
    controls.dispatch('hl.dsp.window.float({ action = "on", ' + winArg + ' })')
    controls.dispatch('hl.dsp.window.resize({ x = ' + targetW + ', y = ' + uh + ', relative = false, ' + winArg + ' })')
    controls.dispatch('hl.dsp.window.move({ x = ' + targetX + ', y = ' + uy + ', relative = false, ' + winArg + ' })')
    controls.dispatch('hl.dsp.focus({ ' + winArg + ' })')
  }

  // Estabilização ágil após eventos de janela (~180 ms) preservando verified()
  // antes de ações destrutivas.
  property bool settled: true
  property var lastGeometry: ({})

  function unsettle() {
    controls.settled = false
    tileMenu.closeMenu()
    settle.restart()
  }

  Timer {
    id: settle
    interval: 140
    onTriggered: {
      if (controls.hypr) controls.hypr.refreshNow()
      reveal.restart()
    }
  }
  Timer {
    id: reveal
    interval: 40
    onTriggered: controls.settled = true
  }
  // Redimensionar não gera evento no Hyprland; confere periodicamente.
  Timer {
    interval: 500
    repeat: true
    running: controls.enabled
    onTriggered: if (controls.hypr) controls.hypr.refreshNow()
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = String(event.name || "")
      if (name === "configreloaded" && !groupbarProc.running) groupbarProc.running = true
      if (controls.hypr && controls.hypr.refreshEvents[name] === true) controls.unsettle()
    }
  }

  Connections {
    target: controls.hypr
    function onSerialChanged() {
      var list = controls.hypr.clients
      var now = ({})
      var moved = false
      for (var i = 0; i < list.length; i++) {
        var c = list[i]
        var key = [c.at[0], c.at[1], c.size[0], c.size[1]].join(",")
        now[c.address] = key
        if (controls.lastGeometry[c.address] !== undefined && controls.lastGeometry[c.address] !== key) moved = true
      }
      controls.lastGeometry = now
      if (moved && controls.settled) controls.unsettle()
    }
  }

  // Geometria da barra e centro de cada botão em coordenadas do Hyprland
  // (para os testes E2E clicarem com vpointer).
  function describe() {
    var out = []
    var screens = Quickshell.screens
    for (var s = 0; s < screens.length; s++) {
      var list = windowsOn(monitorFor(screens[s]))
      for (var i = 0; i < list.length; i++) {
        var c = list[i]
        var place = controls.nativeTitlebars
          ? [Math.round(c.at[0]), Math.round(c.at[1] - gap)]
          : origin(c)
        var w = barWidthFor(c)
        var x = place[0] + 12 + 6
        var y = place[1] + Math.round(gap / 2)
        out.push({
          address: c.address,
          origin: place,
          x: place[0],
          y: place[1],
          width: w,
          height: gap,
          active: c.address === activeAddress,
          close: [x, y],
          minimize: [x + 20, y],
          zoom: [x + 40, y],
          buttons: {
            close: [x, y],
            minimize: [x + 20, y],
            zoom: [x + 40, y]
          }
        })
      }
    }
    return { enabled: enabled, native: nativeTitlebars, settled: settled, windows: out }
  }

  function monitorFor(screen) {
    var list = hypr ? hypr.monitors : []
    for (var i = 0; i < list.length; i++) {
      if (screen && list[i].name === screen.name) return list[i]
    }
    return null
  }

  // Janelas lado a lado da mesa à vista neste monitor. Flutuantes e em tela
  // cheia ficam de fora (não há espaço em cima delas). A ampliada pelo botão
  // verde guarda o espaço, e as que ficaram atrás dela não mostram barra.
  function windowsOn(monitor) {
    if (!monitor || !hypr) return []
    if (monitor.specialWorkspace && ((monitor.specialWorkspace.id || 0) !== 0 || String(monitor.specialWorkspace.name || "") !== "")) return []
    var active = monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
    var tiled = []
    var zoomed = []
    var groupsSeen = ({})
    // Em ordem de uso: de cada grupo fica só a aba à vista (a de foco mais recente).
    var list = hypr.clients
    for (var i = 0; i < list.length; i++) {
      var c = list[i]
      if (c.monitor !== monitor.id || !c.workspace || c.workspace.id !== active) continue
      if (c.floating || c.hidden) continue
      if (grouped(c)) {
        var key = c.grouped.slice().sort().join(",")
        if (groupsSeen[key] || groupStacked) continue
        groupsSeen[key] = true
      }
      var mode = c.fullscreen || 0
      if (mode === 1) zoomed.push(c)
      else if (mode === 0) tiled.push(c)
      else return []
    }
    return zoomed.length ? zoomed : tiled
  }

  // Janelas com barra superior à vista, em todos os monitores.
  readonly property var shownWindows: {
    var out = []
    var screens = Quickshell.screens
    for (var s = 0; s < screens.length; s++) out = out.concat(windowsOn(monitorFor(screens[s])))
    return out
  }
  readonly property var shownAddresses: shownWindows.map(function(c) { return c.address })

  function screenFor(client) {
    var list = hypr && client ? hypr.monitors : []
    var name = ""
    for (var i = 0; i < list.length; i++) if (list[i].id === client.monitor) name = list[i].name
    var screens = Quickshell.screens
    for (var s = 0; s < screens.length; s++) if (screens[s].name === name) return screens[s]
    return null
  }

  // Uma janela flutuante por cima da barra de título: a barra some e o clique
  // passa integralmente para a janela flutuante.
  function covered(x, y, w, h, workspaceId) {
    var list = hypr ? hypr.clients : []
    for (var i = 0; i < list.length; i++) {
      var c = list[i]
      if (!c.floating || !c.workspace || c.workspace.id !== workspaceId) continue
      if (x < c.at[0] + c.size[0] && c.at[0] < x + w && y < c.at[1] + c.size[1] && c.at[1] < y + h) return true
    }
    return false
  }

  TitlebarTileMenu {
    id: tileMenu
    dark: controls.dark
    lang: controls.lang
    onActionTriggered: function(actionId, address) {
      if (actionId === "zoom") controls.act("zoom", address, tileMenu.targetOrigin[0], tileMenu.targetOrigin[1])
      else if (actionId === "fullscreen") controls.act("fullscreen", address, tileMenu.targetOrigin[0], tileMenu.targetOrigin[1])
      else if (actionId === "tile-left") controls.tileWindow(address, "left")
      else if (actionId === "tile-right") controls.tileWindow(address, "right")
      else if (actionId === "toggle-float") controls.dispatch('hl.dsp.window.float({ action = "toggle", window = "address:' + address + '" })')
      else if (actionId === "minimize") controls.act("minimize", address, tileMenu.targetOrigin[0], tileMenu.targetOrigin[1])
      else if (actionId === "close") controls.act("close", address, tileMenu.targetOrigin[0], tileMenu.targetOrigin[1])
    }
  }

  Variants {
    model: (controls.enabled && !controls.nativeTitlebars) ? controls.shownAddresses : []

    delegate: PanelWindow {
      id: surface

      required property string modelData
      readonly property var client: controls.hypr ? controls.hypr.byAddress[modelData] || null : null
      readonly property var where: controls.screenFor(client)
      readonly property var place: client ? controls.origin(client) : [0, 0]
      readonly property int gx: place[0]
      readonly property int gy: place[1]
      readonly property int barWidth: controls.barWidthFor(client)
      readonly property bool active: modelData === controls.activeAddress
      readonly property bool hiddenBehind: client && client.workspace
        ? controls.covered(gx, gy, barWidth, controls.gap, client.workspace.id) : true
      readonly property bool interactive: controls.settled && !hiddenBehind
      readonly property bool menuOpenHere: tileMenu.opened && tileMenu.targetAddress === modelData
      readonly property bool groupHovered: groupHover.hovered || closeDot.hovered || minDot.hovered || zoomDot.hovered || menuOpenHere
      readonly property bool lit: active || groupHovered
      readonly property string windowTitle: {
        if (!client) return ""
        if (active && Hyprland.activeToplevel && Hyprland.activeToplevel.title)
          return String(Hyprland.activeToplevel.title)
        return controls.titleFor(client)
      }

      // Evita reabrir o popover logo após clicar no botão verde com o cursor parado.
      property bool zoomClickSuppressed: false

      screen: where
      visible: client !== null && where !== null
      anchors { top: true; left: true }
      margins { top: gy - (where ? where.y : 0); left: gx - (where ? where.x : 0) }
      implicitWidth: barWidth
      implicitHeight: controls.gap
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "pomar-window-controls"
      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      mask: Region {
        width: surface.hiddenBehind ? 0 : surface.barWidth
        height: surface.hiddenBehind ? 0 : controls.gap
      }

      onInteractiveChanged: if (!interactive) greenHoverTimer.stop()

      Timer {
        id: greenHoverTimer
        interval: 420
        onTriggered: {
          if (!surface.interactive || !zoomDot.hovered || surface.zoomClickSuppressed || !surface.where) return
          var localX = surface.gx + 58 - surface.where.x
          var localY = surface.gy + controls.gap - surface.where.y
          tileMenu.openAt(surface.where, surface.modelData, [surface.gx, surface.gy], localX, localY)
        }
      }

      Item {
        id: barRoot
        anchors.fill: parent
        opacity: controls.settled && !surface.hiddenBehind ? 1 : 0
        enabled: opacity > 0.99 && surface.interactive
        Behavior on opacity { NumberAnimation { duration: controls.settled ? 120 : 50 } }

        // Fundo real de barra de título macOS: cantos superiores arredondados
        // (12 px) e borda inferior reta colada na janela.
        Item {
          anchors.fill: parent
          clip: true

          Rectangle {
            x: 0
            y: 0
            width: parent.width
            height: parent.height + 12
            radius: 12
            antialiasing: true
            color: surface.active
              ? (controls.dark ? Qt.rgba(40 / 255, 40 / 255, 42 / 255, 0.97)
                               : Qt.rgba(236 / 255, 236 / 255, 239 / 255, 0.97))
              : (controls.dark ? Qt.rgba(28 / 255, 28 / 255, 30 / 255, 0.94)
                               : Qt.rgba(246 / 255, 246 / 255, 248 / 255, 0.94))
            border.width: 1
            border.color: controls.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.10)
            Behavior on color { ColorAnimation { duration: Tokens.motion.instant } }
          }

          // Filete superior sutil de brilho interno estilo macOS.
          Rectangle {
            x: 12
            y: 1
            width: Math.max(0, parent.width - 24)
            height: 1
            color: controls.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.65)
          }

          // Filete divisor inferior que une a barra ao topo da janela.
          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: controls.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
          }
        }

        // Cliques na barra (fora do semáforo): foco, duplo clique e menu de contexto.
        MouseArea {
          id: barMouse
          anchors.fill: parent
          acceptedButtons: Qt.LeftButton | Qt.RightButton
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) {
              greenHoverTimer.stop()
              if (!surface.where) return
              var localX = surface.gx + mouse.x - surface.where.x
              var localY = surface.gy + controls.gap - surface.where.y
              tileMenu.openAt(surface.where, surface.modelData, [surface.gx, surface.gy], localX, localY)
              return
            }
            controls.focusRequested(surface.modelData)
          }
          onDoubleClicked: function(mouse) {
            if (mouse.button !== Qt.LeftButton) return
            if (controls.doubleClickAction === "zoom")
              controls.act("zoom", surface.modelData, surface.gx, surface.gy)
            else if (controls.doubleClickAction === "minimize")
              controls.act("minimize", surface.modelData, surface.gx, surface.gy)
          }
        }

        // Título centralizado com margem segura para não colidir com os 3 botões.
        Text {
          id: titleLabel
          visible: controls.showTitle && width > 24 && text.length > 0
          anchors.verticalCenter: parent.verticalCenter
          x: surface.barWidth >= 220 ? 76 : 74
          width: Math.max(0, surface.barWidth - (surface.barWidth >= 220 ? 152 : 84))
          horizontalAlignment: surface.barWidth >= 220 ? Text.AlignHCenter : Text.AlignLeft
          elide: Text.ElideRight
          maximumLineCount: 1
          text: surface.windowTitle
          textFormat: Text.PlainText
          font.family: Style.fontFamily
          font.pixelSize: 12
          font.weight: Font.DemiBold
          color: surface.active
            ? (controls.dark ? "#f5f5f7" : "#1d1d1f")
            : (controls.dark ? Qt.rgba(245 / 255, 245 / 255, 247 / 255, 0.45)
                             : Qt.rgba(29 / 255, 29 / 255, 31 / 255, 0.45))
          Behavior on color { ColorAnimation { duration: Tokens.motion.instant } }
        }

        // Container do semáforo com margem uniforme de 4 px ao redor das bolinhas
        // (12 px à esquerda, 8 px entre elas, 12×12) para HoverHandler e hitbox
        // coincidirem 100%.
        Item {
          id: trafficGroup
          x: 8
          y: 4
          width: 60
          height: 20

          HoverHandler { id: groupHover }

          Row {
            x: 4
            y: 4
            spacing: 8

            TrafficDot {
              id: closeDot
              kind: "close"
              lit: surface.lit
              glyph: surface.groupHovered
              dark: controls.dark
              onClicked: {
                greenHoverTimer.stop()
                controls.act("close", surface.modelData, surface.gx, surface.gy)
              }
            }

            TrafficDot {
              id: minDot
              kind: "minimize"
              lit: surface.lit
              glyph: surface.groupHovered
              dark: controls.dark
              onClicked: {
                greenHoverTimer.stop()
                controls.act("minimize", surface.modelData, surface.gx, surface.gy)
              }
            }

            TrafficDot {
              id: zoomDot
              kind: "zoom"
              lit: surface.lit
              glyph: surface.groupHovered
              dark: controls.dark
              altMode: surface.menuOpenHere
              onEntered: {
                if (surface.interactive && !surface.zoomClickSuppressed && !tileMenu.opened)
                  greenHoverTimer.restart()
              }
              onExited: {
                greenHoverTimer.stop()
                surface.zoomClickSuppressed = false
              }
              onPressStarted: {
                greenHoverTimer.stop()
                surface.zoomClickSuppressed = true
              }
              onClicked: function(modifiers) {
                greenHoverTimer.stop()
                surface.zoomClickSuppressed = true
                if (tileMenu.opened) tileMenu.closeMenu()
                var kind = (modifiers & Qt.AltModifier) !== 0 ? "fullscreen" : "zoom"
                controls.act(kind, surface.modelData, surface.gx, surface.gy)
              }
            }
          }
        }
      }
    }
  }
}
