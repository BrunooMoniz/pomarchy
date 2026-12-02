.pragma library

// Identidade de apps: liga janelas (classe do Hyprland / appId do Wayland) às
// entradas .desktop, que dão nome, ícone e o jeito certo de abrir.
// Os singletons do Quickshell chegam por parâmetro porque uma biblioteca JS
// não enxerga o contexto QML.

function stripDesktop(id) {
  var value = String(id || "").trim()
  return value.slice(-8) === ".desktop" ? value.slice(0, -8) : value
}

// Webapps do Omarchy abrem no Chromium com --app=URL e a janela ganha a
// classe "chrome-HOST__CAMINHO-PERFIL" em vez da do .desktop. Sem ligar o
// host ao .desktop, o WhatsApp aberto apareceria sem nome e sem ícone.
function webappHost(windowClass) {
  var match = /^(?:chrome|chromium|brave|msedge|vivaldi|opera|helium)-([^_]+)__/i.exec(String(windowClass || ""))
  return match ? match[1].toLowerCase() : ""
}

function execHost(execString) {
  var match = /https?:\/\/([^\/\s"'?#]+)/i.exec(String(execString || ""))
  return match ? match[1].toLowerCase() : ""
}

// Mapa host -> id do .desktop, mais tabelas para apps de terminal (--app-id=
// e org.omarchy.<cmd>) e webapps com StartupWMClass=chrome-HOST__, montado a
// partir de todos os apps instalados.
function webappIndex(entries) {
  var index = ({})
  var appIds = ({})
  var tui = ({})
  var list = entries || []
  for (var i = 0; i < list.length; i++) {
    var entry = list[i]
    if (!entry || !entry.id) continue
    var host = execHost(entry.execString)
    if (host && !(host in index)) index[host] = entry.id
    var sc = String(entry.startupClass || "")
    var scHost = webappHost(sc)
    if (scHost && !(scHost in index)) index[scHost] = entry.id
    var execStr = String(entry.execString || "")
    if (execStr.indexOf("--app-id=") >= 0) {
      var words = execStr.split(/\s+/)
      for (var w = 0; w < words.length; w++) {
        if (words[w].indexOf("--app-id=") === 0) {
          var flagId = words[w].slice("--app-id=".length).replace(/^["']|["']$/g, "")
          if (flagId && !(flagId in appIds)) appIds[flagId] = entry.id
        }
      }
    }
    if (entry.runInTerminal && entry.command && entry.command.length > 0) {
      var program = String(entry.command[0] || "")
      var base = program.slice(program.lastIndexOf("/") + 1)
      if (base && !(base in tui)) tui[base] = entry.id
    }
  }
  index.__appIds = appIds
  index.__tui = tui
  return index
}

function entryFor(desktopEntries, appId, index) {
  var id = stripDesktop(appId)
  if (!id || !desktopEntries) return null
  if (index) {
    if (index.__appIds && index.__appIds[id]) {
      var byFlag = desktopEntries.byId(index.__appIds[id])
      if (byFlag) return byFlag
    }
    if (id.indexOf("org.omarchy.") === 0 && index.__tui) {
      var cmd = id.slice("org.omarchy.".length)
      if (cmd && index.__tui[cmd]) {
        var byTui = desktopEntries.byId(index.__tui[cmd])
        if (byTui) return byTui
      }
    }
  }
  var host = webappHost(id)
  if (host && index && index[host]) {
    var web = desktopEntries.byId(index[host])
    if (web) return web
  }
  return desktopEntries.byId(id)
    || desktopEntries.byId(id.toLowerCase())
    || desktopEntries.heuristicLookup(id)
    || null
}

function displayName(entry, fallbackId) {
  if (entry && entry.name) return entry.name
  var id = stripDesktop(fallbackId)
  var tail = id.split(".").pop() || id
  return tail.length ? tail.charAt(0).toUpperCase() + tail.slice(1) : id
}

function iconCandidates(entry, fallbackId) {
  var names = []
  var icon = entry && entry.icon ? String(entry.icon).trim() : ""
  if (icon) names.push(icon)
  var id = stripDesktop(fallbackId)
  if (id) {
    if (names.indexOf(id) < 0) names.push(id)
    var lower = id.toLowerCase()
    if (names.indexOf(lower) < 0) names.push(lower)
    if (id.indexOf("org.omarchy.") === 0) {
      var suffix = id.slice("org.omarchy.".length)
      if (suffix && suffix !== "omarchy" && names.indexOf(suffix) < 0) names.push(suffix)
      if (names.indexOf("omarchy") < 0) names.push("omarchy")
    } else if (lower === "omarchy" && names.indexOf("omarchy") < 0) {
      names.push("omarchy")
    }
  }
  return names
}

function iconSource(quickshell, entry, fallbackId, appLibrary) {
  var icon = entry && entry.icon ? String(entry.icon) : ""
  if (icon.indexOf("/") === 0) return "file://" + icon
  if (icon.indexOf("file://") === 0 || icon.indexOf("image://") === 0) return icon
  // No Omarchy 4.6, shell.appLibrary resolve os ícones temáticos (Papercraft,
  // Arcade) com ?theme=<revision>, recarregando ao vivo na troca de tema.
  if (appLibrary && typeof appLibrary.iconSource === "function") {
    var candidates = iconCandidates(entry, fallbackId)
    if (candidates.length > 0) {
      var fromLib = appLibrary.iconSource(candidates)
      if (fromLib) return fromLib
    }
  }
  var themed = icon ? quickshell.iconPath(icon, true) : ""
  if (themed) return themed
  var byId = fallbackId ? quickshell.iconPath(stripDesktop(fallbackId).toLowerCase(), true) : ""
  if (byId) return byId
  return quickshell.iconPath("application-x-executable", "")
}

// Abre pelo mesmo caminho do lançador do Omarchy: apps TUI via omarchy-launch-tui
// (que nomeia a janela como org.omarchy.<cmd>) e GUI via gtk-launch no uwsm.
function launch(quickshell, desktopId, desktopEntries) {
  var id = stripDesktop(desktopId)
  if (!id) return
  var entry = desktopEntries ? desktopEntries.byId(id) : null
  if (entry && entry.runInTerminal && entry.command && entry.command.length > 0) {
    var cmd = []
    for (var i = 0; i < entry.command.length; i++) {
      var word = String(entry.command[i] || "")
      if (!/^%[a-zA-Z]$/.test(word)) cmd.push(word)
    }
    if (cmd.length > 0) {
      quickshell.execDetached(["omarchy-launch-tui"].concat(cmd))
      return
    }
  }
  quickshell.execDetached(["uwsm-app", "--", "gtk-launch", "--", id + ".desktop"])
}

// Classe de janela -> chave estável de app, para agrupar janelas no Dock e no
// alternador. Usa o id do .desktop quando existe.
function appKey(desktopEntries, windowClass, index) {
  var entry = entryFor(desktopEntries, windowClass, index)
  return entry ? entry.id : String(windowClass || "").toLowerCase()
}

function sameApp(desktopEntries, windowClass, desktopId, index) {
  if (!windowClass || !desktopId) return false
  return appKey(desktopEntries, windowClass, index) === stripDesktop(desktopId)
}

// Em teste (POMAR_TEST=1) nada é aberto de verdade: só fica anotado no log.
// Defesa extra: o harness também troca uwsm-app e gtk-launch por dublês.
function launchGuarded(quickshell, desktopId, desktopEntries) {
  if (quickshell.env("POMAR_TEST") === "1") {
    console.log("POMAR_LAUNCH " + stripDesktop(desktopId))
    return
  }
  launch(quickshell, desktopId, desktopEntries)
}
