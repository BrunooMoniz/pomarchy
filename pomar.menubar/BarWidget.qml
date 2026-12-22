import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons
import qs.Ui
import "shared"
import "shared/Tokens.js" as Tokens
import "shared/Apps.js" as Apps
import "shared/I18n.js" as I18n
import "Strings.js" as Strings

// Canto esquerdo da barra de menus do Mac: logo do sistema, nome do app ativo
// em negrito e menus padrão (Arquivo, Editar, Visualizar, Janela, Ajuda) com
// hover-switching (menu tracking) e navegação por teclado.
//
// Com o Pomarchy desligado (outro tema) ou a barra de menus desligada nos
// ajustes, vira o logo de sempre do Omarchy e abre o menu do Omarchy: a barra
// nunca fica sem menu.
BarWidget {
  id: root

  PomarSettings { id: settings }
  PomarEvents { id: events }

  readonly property bool testMode: Quickshell.env("POMAR_TEST") === "1"
  readonly property bool shown: true
  readonly property bool macMode: settings.active && settings.get("menubar.enabled", true)
  readonly property string lang: I18n.resolve(settings.get("language", "auto"), settings.systemLang)
  readonly property bool dark: Tokens.isDark(Color.background)
  readonly property var active: ToplevelManager.activeToplevel
  readonly property string appId: active ? String(active.appId || "") : ""
  readonly property var webIndex: Apps.webappIndex(DesktopEntries.applications.values)
  readonly property var entry: appId ? Apps.entryFor(DesktopEntries, appId, webIndex) : null
  readonly property int workspaceId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
  readonly property string rawAppName: appId ? Apps.displayName(entry, appId) : tr("desktopFallback")
  readonly property string appName: shortAppName(rawAppName)
  readonly property bool dockAutohide: settings.get("dock.autohide", false) === true
  // Largura mínima normalizada do bloco inteiro da barra de menus: mantém os
  // menus colados no nome do app (como no macOS) e trava a posição das mesas
  // (omarchy.workspaces) no mesmo pixel em todas as páginas e aplicativos.
  readonly property int minBarWidth: 440

  function shortAppName(name) {
    var s = String(name || "").trim()
    if (!s) return tr("desktopFallback")
    s = s.replace(/\s*\(Beta\)\s*$/i, "")
    if (/^Slack\b/i.test(s)) return "Slack"
    if (/^WhatsApp\b/i.test(s)) return "WhatsApp"
    return s
  }

  property string activeMenuId: ""
  property bool switchingMenu: false
  property double lastHoverSwitchMs: 0
  readonly property var menuOrder: ["system", "app", "file", "edit", "view", "window", "help"]

  visible: shown
  implicitWidth: root.macMode ? Math.max(root.minBarWidth, row.implicitWidth + 8) : (logoButton.width + 6)
  implicitHeight: barSize

  onMacModeChanged: if (!root.macMode) root.closeAllMenus()

  function tr(key) {
    var args = [Strings.TABLE, key, root.lang]
    for (var i = 1; i < arguments.length; i++) args.push(arguments[i])
    return I18n.tr.apply(null, args)
  }

  function run(command) {
    if (root.testMode) {
      console.log("POMAR_RUN " + JSON.stringify(command))
      return
    }
    Quickshell.execDetached(command)
  }

  function activeAddress() {
    var hyprActive = Hyprland.activeToplevel
    return hyprActive ? String(hyprActive.address || "").replace(/[^0-9a-fx]/gi, "") : ""
  }

  function activeTarget() {
    var addr = root.activeAddress()
    return addr ? '"address:' + addr + '"' : "nil"
  }

  function workspaceItems() {
    var items = []
    var list = Hyprland.workspaces.values || []
    var seen = ({})
    var ids = []
    for (var d = 1; d <= 6; d++) { seen[d] = true; ids.push(d) }
    for (var i = 0; i < list.length; i++) {
      var wid = list[i].id
      if (wid > 0 && !seen[wid]) { seen[wid] = true; ids.push(wid) }
    }
    ids.sort(function(a, b) { return a - b })
    var next = 1
    while (seen[next]) next++
    var addr = root.activeAddress()
    var winArg = addr ? 'window = "address:' + addr + '", ' : ""
    ids.forEach(function(id) {
      items.push({
        label: tr("desktop", id),
        checked: id === root.workspaceId,
        action: function() {
          events.dispatch('hl.dsp.window.move({ ' + winArg + 'workspace = "' + id + '", follow = true })')
        }
      })
    })
    items.push({ separator: true })
    items.push({
      label: tr("newDesktop"),
      action: function() {
        events.dispatch('hl.dsp.window.move({ ' + winArg + 'workspace = "' + next + '", follow = true })')
      }
    })
    return items
  }

  function systemItems() {
    return [
      { label: tr("about"), action: function() { root.run(["omarchy-launch-about"]) } },
      { separator: true },
      { label: tr("pomarSettings"), action: function() { root.run(["omarchy-shell", "shell", "summon", "pomar.settings", '{"page":"geral"}']) } },
      { label: tr("welcome"), action: function() { root.run(["omarchy-shell", "shell", "summon", "pomar.settings", '{"page":"welcome"}']) } },
      { label: tr("omarchySettings"), action: function() { root.run(["omarchy", "menu", "summon", "setup"]) } },
      { separator: true },
      // O melhor do Omarchy à mão, com os atalhos de sempre.
      { label: tr("omarchyMenu"), shortcut: "⌘" + tr("space"), action: function() { root.run(["omarchy-menu", "toggle"]) } },
      { label: tr("keybindings"), shortcut: "⌘K", action: function() { root.run(["omarchy-menu-keybindings"]) } },
      { label: tr("capture"), shortcut: "⌘⌃C", action: function() { root.run(["omarchy-menu", "toggle", "capture"]) } },
      { separator: true },
      { label: "Launchpad", shortcut: "⌘⌥" + tr("space"), action: function() { events.send("launchpad", "toggle") } },
      { label: "Mission Control", shortcut: "⌘⌃↑", action: function() { events.send("mission", "toggle") } },
      { separator: true },
      { label: tr("sleep"), action: function() { root.run(["systemctl", "suspend"]) } },
      { label: tr("restart"), confirm: { title: tr("restartAsk"), button: tr("restartButton"), cancel: tr("cancel") },
        action: function() { root.run(["omarchy", "system", "reboot"]) } },
      { label: tr("shutdown"), confirm: { title: tr("shutdownAsk"), button: tr("shutdownButton"), cancel: tr("cancel") },
        action: function() { root.run(["omarchy", "system", "shutdown"]) } },
      { separator: true },
      { label: tr("lock"), shortcut: "⌘⌃L", action: function() { root.run(["omarchy", "system", "lock"]) } },
      { label: tr("logout"), confirm: { title: tr("logoutAsk"), button: tr("logoutButton"), cancel: tr("cancel") },
        action: function() { root.run(["omarchy", "system", "logout"]) } }
    ]
  }

  function appItems() {
    var hasWindow = root.appId !== ""
    var address = root.activeAddress()
    var target = root.activeTarget()
    var key = root.entry ? root.entry.id : root.appId
    return [
      { label: tr("newWindow"), enabled: !!root.entry, action: function() { Apps.launchGuarded(Quickshell, root.entry.id, DesktopEntries) } },
      { separator: true },
      { label: tr("minimize"), shortcut: "⌘M", enabled: hasWindow,
        action: function() { events.send("dock", "minimize", address) } },
      { label: tr("fullscreen"), shortcut: "⌘F", enabled: hasWindow,
        action: function() { events.dispatch('hl.dsp.window.fullscreen({ mode = "fullscreen", window = ' + target + ' })') } },
      { label: tr("float"), shortcut: "⌘T", enabled: hasWindow,
        action: function() { events.dispatch('hl.dsp.window.float({ action = "toggle", window = ' + target + ' })') } },
      { label: tr("moveTo"), enabled: hasWindow, submenu: root.workspaceItems() },
      { label: tr("allWindows"), shortcut: "⌘⌃↓", enabled: hasWindow, action: function() { events.send("mission", "expose", key) } },
      { separator: true },
      { label: tr("closeWindow"), shortcut: "⌘W", enabled: hasWindow,
        action: function() { events.dispatch('hl.dsp.window.close({ window = ' + target + ' })') } },
      { label: tr("quitApp", root.appName), enabled: hasWindow, action: function() { root.quitApp() } }
    ]
  }

  function fileItems() {
    var hasWindow = root.appId !== ""
    var target = root.activeTarget()
    return [
      { label: tr("newWindow"), enabled: !!root.entry, action: function() { Apps.launchGuarded(Quickshell, root.entry.id, DesktopEntries) } },
      { separator: true },
      { label: tr("closeWindow"), shortcut: "⌘W", enabled: hasWindow,
        action: function() { events.dispatch('hl.dsp.window.close({ window = ' + target + ' })') } },
      { label: hasWindow ? tr("quitApp", root.appName) : tr("closeAll"), enabled: hasWindow,
        action: function() { root.quitApp() } }
    ]
  }

  function editItems() {
    return [
      { label: tr("clipboard"), action: function() { root.run(["omarchy-menu-clipboard"]) } },
      { label: tr("emojis"), action: function() { root.run(["omarchy-menu-emoji"]) } },
      { separator: true },
      { label: tr("captureScreen"), shortcut: "⌘⌃C", action: function() { root.run(["omarchy-menu", "toggle", "capture"]) } }
    ]
  }

  function viewItems() {
    var hasWindow = root.appId !== ""
    var target = root.activeTarget()
    var key = root.entry ? root.entry.id : root.appId
    return [
      { label: tr("toggleFullscreen"), shortcut: "⌘F", enabled: hasWindow,
        action: function() { events.dispatch('hl.dsp.window.fullscreen({ mode = "fullscreen", window = ' + target + ' })') } },
      { separator: true },
      { label: "Mission Control", shortcut: "⌘⌃↑", action: function() { events.send("mission", "toggle") } },
      { label: tr("appWindows"), shortcut: "⌘⌃↓", enabled: hasWindow, action: function() { events.send("mission", "expose", key) } },
      { label: "Launchpad", shortcut: "⌘⌥" + tr("space"), action: function() { events.send("launchpad", "toggle") } },
      { separator: true },
      { label: root.dockAutohide ? tr("showDock") : tr("hideDock"), shortcut: "⌘⌥D",
        action: function() { events.send("dock", "autohide-toggle") } }
    ]
  }

  function windowItems() {
    var hasWindow = root.appId !== ""
    var address = root.activeAddress()
    var target = root.activeTarget()
    return [
      { label: tr("minimize"), shortcut: "⌘M", enabled: hasWindow,
        action: function() { events.send("dock", "minimize", address) } },
      { label: tr("zoom"), enabled: hasWindow,
        action: function() { events.dispatch('hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle", window = ' + target + ' })') } },
      { label: tr("toggleFloat"), shortcut: "⌘T", enabled: hasWindow,
        action: function() { events.dispatch('hl.dsp.window.float({ action = "toggle", window = ' + target + ' })') } },
      { separator: true },
      { label: tr("moveTo"), enabled: hasWindow, submenu: root.workspaceItems() },
      { separator: true },
      { label: tr("bringAllToFront"), enabled: hasWindow, action: function() { root.bringAllToFront() } }
    ]
  }

  function helpItems() {
    return [
      { label: tr("keybindings"), shortcut: "⌘K", action: function() { root.run(["omarchy-menu-keybindings"]) } },
      { label: tr("systemSettings"), action: function() { root.run(["omarchy-shell", "shell", "summon", "pomar.settings", '{"page":"geral"}']) } },
      { label: tr("welcomeTour"), action: function() { root.run(["omarchy-shell", "shell", "summon", "pomar.settings", '{"page":"welcome"}']) } },
      { separator: true },
      { label: tr("aboutPomarchy"), action: function() { root.run(["omarchy-launch-about"]) } }
    ]
  }

  // Encerrar = fechar com educação todas as janelas do app (cada app decide se
  // pergunta antes de fechar, como no Mac).
  function quitApp() {
    var targetKey = Apps.appKey(DesktopEntries, root.appId, root.webIndex)
    var list = Hyprland.toplevels.values || []
    for (var i = 0; i < list.length; i++) {
      var w = list[i].wayland
      if (!w || Apps.appKey(DesktopEntries, w.appId, root.webIndex) !== targetKey) continue
      events.dispatch('hl.dsp.window.close({ window = "address:' + String(list[i].address).replace(/[^0-9a-fx]/gi, "") + '" })')
    }
  }

  // Trazer todas as janelas do app ativo para o topo da pilha.
  function bringAllToFront() {
    var targetKey = Apps.appKey(DesktopEntries, root.appId, root.webIndex)
    var activeAddr = root.activeAddress()
    var list = Hyprland.toplevels.values || []
    for (var i = 0; i < list.length; i++) {
      var w = list[i].wayland
      if (!w || Apps.appKey(DesktopEntries, w.appId, root.webIndex) !== targetKey) continue
      var addr = String(list[i].address).replace(/[^0-9a-fx]/gi, "")
      if (addr) events.dispatch('hl.dsp.window.alter_zorder({ mode = "top", window = "address:' + addr + '" })')
    }
    if (activeAddr) events.dispatch('hl.dsp.focus({ window = "address:' + activeAddr + '" })')
  }

  function menuControlFor(id) {
    if (id === "system") return systemMenu
    if (id === "app") return appMenu
    if (id === "file") return fileMenu
    if (id === "edit") return editMenu
    if (id === "view") return viewMenu
    if (id === "window") return windowMenu
    if (id === "help") return helpMenu
    return null
  }

  function itemsFor(id) {
    if (id === "system") return root.systemItems()
    if (id === "app") return root.appItems()
    if (id === "file") return root.fileItems()
    if (id === "edit") return root.editItems()
    if (id === "view") return root.viewItems()
    if (id === "window") return root.windowItems()
    if (id === "help") return root.helpItems()
    return []
  }

  function closeAllMenus() {
    root.switchingMenu = true
    var ids = root.menuOrder
    for (var i = 0; i < ids.length; i++) {
      var ctrl = root.menuControlFor(ids[i])
      if (ctrl && ctrl.visible) ctrl.closeMenu()
    }
    root.activeMenuId = ""
    root.switchingMenu = false
  }

  function openMenu(id) {
    var target = root.menuControlFor(id)
    if (!target) return
    root.switchingMenu = true
    var ids = root.menuOrder
    for (var i = 0; i < ids.length; i++) {
      if (ids[i] === id) continue
      var ctrl = root.menuControlFor(ids[i])
      if (ctrl && ctrl.visible) ctrl.closeMenu()
    }
    target.items = root.itemsFor(id)
    root.activeMenuId = id
    target.openMenu()
    root.switchingMenu = false
  }

  function toggleMenu(id) {
    if (root.activeMenuId === id) {
      if (Date.now() - root.lastHoverSwitchMs < 300) return
      root.closeAllMenus()
      return
    }
    root.openMenu(id)
  }

  function hoverSwitch(id) {
    if (!root.macMode || root.activeMenuId === "" || root.activeMenuId === id) return
    root.lastHoverSwitchMs = Date.now()
    root.openMenu(id)
  }

  function stepBarMenu(delta) {
    if (!root.macMode || root.activeMenuId === "") return
    var idx = root.menuOrder.indexOf(root.activeMenuId)
    if (idx < 0) return
    var next = root.menuOrder[(idx + delta + root.menuOrder.length) % root.menuOrder.length]
    root.openMenu(next)
  }

  function onMenuClosed(id) {
    if (!root.switchingMenu && root.activeMenuId === id) root.activeMenuId = ""
  }

  Row {
    id: row
    anchors.verticalCenter: parent.verticalCenter
    x: 2
    spacing: 2

    // Logo do sistema (Pomarchy / Omarchy).
    Item {
      id: logoButton
      width: logo.implicitWidth + 18
      height: root.barSize - 6
      anchors.verticalCenter: parent.verticalCenter
      Rectangle {
        anchors.fill: parent
        radius: 6
        color: root.activeMenuId === "system" ? Tokens.pressed(root.dark) : Tokens.hover(root.dark)
        visible: root.activeMenuId === "system" || logoArea.containsMouse
      }
      Text {
        id: logo
        anchors.centerIn: parent
        text: ""
        font.family: "omarchy"
        font.pixelSize: 15
        color: Color.bar.text
      }
      MouseArea {
        id: logoArea
        anchors.fill: parent
        hoverEnabled: true
        onEntered: root.hoverSwitch("system")
        onClicked: {
          if (!root.macMode) { root.run(["omarchy-menu", "toggle"]); return }
          root.toggleMenu("system")
        }
      }
    }

    // Nome do aplicativo em foco, em negrito (largura natural estilo macOS;
    // a largura total da menubar é normalizada por minBarWidth para travar as mesas).
    Item {
      id: appButton
      visible: root.macMode
      width: Math.min(appLabel.implicitWidth, 150) + 18
      height: root.barSize - 6
      anchors.verticalCenter: parent.verticalCenter
      Rectangle {
        anchors.fill: parent
        radius: 6
        color: root.activeMenuId === "app" ? Tokens.pressed(root.dark) : Tokens.hover(root.dark)
        visible: root.activeMenuId === "app" || appArea.containsMouse
      }
      Text {
        id: appLabel
        anchors.centerIn: parent
        width: Math.min(implicitWidth, 150)
        elide: Text.ElideRight
        maximumLineCount: 1
        text: root.appName
        textFormat: Text.PlainText
        color: Color.bar.text
        font.pixelSize: 13
        font.weight: Font.Bold
        font.family: Style.fontFamily
      }
      MouseArea {
        id: appArea
        anchors.fill: parent
        hoverEnabled: true
        onEntered: root.hoverSwitch("app")
        onClicked: root.toggleMenu("app")
      }
    }

    // Arquivo / File
    Item {
      id: fileButton
      visible: root.macMode
      width: fileLabel.implicitWidth + 16
      height: root.barSize - 6
      anchors.verticalCenter: parent.verticalCenter
      Rectangle {
        anchors.fill: parent
        radius: 6
        color: root.activeMenuId === "file" ? Tokens.pressed(root.dark) : Tokens.hover(root.dark)
        visible: root.activeMenuId === "file" || fileArea.containsMouse
      }
      Text {
        id: fileLabel
        anchors.centerIn: parent
        text: root.tr("menuFile")
        textFormat: Text.PlainText
        color: Color.bar.text
        font.pixelSize: 13
        font.weight: Font.Medium
        font.family: Style.fontFamily
      }
      MouseArea {
        id: fileArea
        anchors.fill: parent
        hoverEnabled: true
        onEntered: root.hoverSwitch("file")
        onClicked: root.toggleMenu("file")
      }
    }

    // Editar / Edit
    Item {
      id: editButton
      visible: root.macMode
      width: editLabel.implicitWidth + 16
      height: root.barSize - 6
      anchors.verticalCenter: parent.verticalCenter
      Rectangle {
        anchors.fill: parent
        radius: 6
        color: root.activeMenuId === "edit" ? Tokens.pressed(root.dark) : Tokens.hover(root.dark)
        visible: root.activeMenuId === "edit" || editArea.containsMouse
      }
      Text {
        id: editLabel
        anchors.centerIn: parent
        text: root.tr("menuEdit")
        textFormat: Text.PlainText
        color: Color.bar.text
        font.pixelSize: 13
        font.weight: Font.Medium
        font.family: Style.fontFamily
      }
      MouseArea {
        id: editArea
        anchors.fill: parent
        hoverEnabled: true
        onEntered: root.hoverSwitch("edit")
        onClicked: root.toggleMenu("edit")
      }
    }

    // Visualizar / View
    Item {
      id: viewButton
      visible: root.macMode
      width: viewLabel.implicitWidth + 16
      height: root.barSize - 6
      anchors.verticalCenter: parent.verticalCenter
      Rectangle {
        anchors.fill: parent
        radius: 6
        color: root.activeMenuId === "view" ? Tokens.pressed(root.dark) : Tokens.hover(root.dark)
        visible: root.activeMenuId === "view" || viewArea.containsMouse
      }
      Text {
        id: viewLabel
        anchors.centerIn: parent
        text: root.tr("menuView")
        textFormat: Text.PlainText
        color: Color.bar.text
        font.pixelSize: 13
        font.weight: Font.Medium
        font.family: Style.fontFamily
      }
      MouseArea {
        id: viewArea
        anchors.fill: parent
        hoverEnabled: true
        onEntered: root.hoverSwitch("view")
        onClicked: root.toggleMenu("view")
      }
    }

    // Janela / Window
    Item {
      id: windowButton
      visible: root.macMode
      width: windowLabel.implicitWidth + 16
      height: root.barSize - 6
      anchors.verticalCenter: parent.verticalCenter
      Rectangle {
        anchors.fill: parent
        radius: 6
        color: root.activeMenuId === "window" ? Tokens.pressed(root.dark) : Tokens.hover(root.dark)
        visible: root.activeMenuId === "window" || windowArea.containsMouse
      }
      Text {
        id: windowLabel
        anchors.centerIn: parent
        text: root.tr("menuWindow")
        textFormat: Text.PlainText
        color: Color.bar.text
        font.pixelSize: 13
        font.weight: Font.Medium
        font.family: Style.fontFamily
      }
      MouseArea {
        id: windowArea
        anchors.fill: parent
        hoverEnabled: true
        onEntered: root.hoverSwitch("window")
        onClicked: root.toggleMenu("window")
      }
    }

    // Ajuda / Help
    Item {
      id: helpButton
      visible: root.macMode
      width: helpLabel.implicitWidth + 16
      height: root.barSize - 6
      anchors.verticalCenter: parent.verticalCenter
      Rectangle {
        anchors.fill: parent
        radius: 6
        color: root.activeMenuId === "help" ? Tokens.pressed(root.dark) : Tokens.hover(root.dark)
        visible: root.activeMenuId === "help" || helpArea.containsMouse
      }
      Text {
        id: helpLabel
        anchors.centerIn: parent
        text: root.tr("menuHelp")
        textFormat: Text.PlainText
        color: Color.bar.text
        font.pixelSize: 13
        font.weight: Font.Medium
        font.family: Style.fontFamily
      }
      MouseArea {
        id: helpArea
        anchors.fill: parent
        hoverEnabled: true
        onEntered: root.hoverSwitch("help")
        onClicked: root.toggleMenu("help")
      }
    }
  }

  MacMenu {
    id: systemMenu
    anchorItem: logoButton
    dark: root.dark
    onDone: root.onMenuClosed("system")
    onStepBar: function(delta) { root.stepBarMenu(delta) }
  }

  MacMenu {
    id: appMenu
    anchorItem: appButton
    dark: root.dark
    onDone: root.onMenuClosed("app")
    onStepBar: function(delta) { root.stepBarMenu(delta) }
  }

  MacMenu {
    id: fileMenu
    anchorItem: fileButton
    dark: root.dark
    onDone: root.onMenuClosed("file")
    onStepBar: function(delta) { root.stepBarMenu(delta) }
  }

  MacMenu {
    id: editMenu
    anchorItem: editButton
    dark: root.dark
    onDone: root.onMenuClosed("edit")
    onStepBar: function(delta) { root.stepBarMenu(delta) }
  }

  MacMenu {
    id: viewMenu
    anchorItem: viewButton
    dark: root.dark
    onDone: root.onMenuClosed("view")
    onStepBar: function(delta) { root.stepBarMenu(delta) }
  }

  MacMenu {
    id: windowMenu
    anchorItem: windowButton
    dark: root.dark
    onDone: root.onMenuClosed("window")
    onStepBar: function(delta) { root.stepBarMenu(delta) }
  }

  MacMenu {
    id: helpMenu
    anchorItem: helpButton
    dark: root.dark
    onDone: root.onMenuClosed("help")
    onStepBar: function(delta) { root.stepBarMenu(delta) }
  }

  IpcHandler {
    target: "pomar-menubar-test"
    enabled: root.testMode
    function openSystem(): void { root.openMenu("system") }
    function openApp(): void { root.openMenu("app") }
    function openMenu(name: string): void { root.openMenu(name) }
    function closeAll(): void { root.closeAllMenus() }
    function state(): string {
      return JSON.stringify({
        shown: root.shown,
        macMode: root.macMode,
        app: root.appName,
        appId: root.appId,
        activeMenu: root.activeMenuId,
        width: Math.round(root.implicitWidth)
      })
    }
  }
}
