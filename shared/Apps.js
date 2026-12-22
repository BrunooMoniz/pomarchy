.pragma library

// Identidade de apps: liga janelas (classe do Hyprland / appId do Wayland) às
// entradas .desktop, que dão nome, ícone e o jeito certo de abrir.
// Os singletons do Quickshell chegam por parâmetro porque uma biblioteca JS
// não enxerga o contexto QML.

// Aliases conhecidos de .desktop quando a janela anuncia uma classe reverse-DNS
// ou um helper com NoDisplay=true em vez do .desktop principal.
var ENTRY_ALIASES = {
  "com.t3tools.t3code": ["t3code"],
  "com.google.chrome": ["google-chrome", "google-chrome-stable"],
  "folio-chooser": ["folio"],
  "pomar:settings": ["pomar-settings"],
  "pomar:launchpad": ["pomar-launchpad"],
  "pomar:mission": ["pomar-mission-control"]
}

// Aliases conhecidos de nomes de ícones para resolver corretamente webapps,
// wrappers reverse-DNS e apps próprios do Pomarchy.
var ICON_ALIASES = {
  "pomar:settings": ["pomar-settings"],
  "pomar-settings": ["pomar-settings"],
  "pomar:launchpad": ["pomar-launchpad"],
  "pomar-launchpad": ["pomar-launchpad"],
  "pomar:mission": ["pomar-mission-control"],
  "pomar-mission": ["pomar-mission-control"],
  "pomar-mission-control": ["pomar-mission-control"],
  "com.t3tools.t3code": ["t3code"],
  "com.t3tools.t3code.desktop": ["t3code"],
  "t3code": ["t3code"],
  "t3 code": ["t3code"],
  "folio": ["folio"],
  "folio-chooser": ["folio"],
  "foot": ["foot"],
  "calendar": ["calendar"],
  "calendario": ["calendar"],
  "calendário": ["calendar"],
  "calendar.notion.so": ["calendar"],
  "chrome-calendar.notion.so__-default": ["calendar"],
  "whatsapp": ["whatsapp"],
  "whatsapp business": ["whatsapp-business", "whatsapp"],
  "whatsapp-business": ["whatsapp-business", "whatsapp"],
  "slack nora finance": ["slack"],
  "slack": ["slack"],
  "norafinance.slack.com": ["slack"],
  "chrome-norafinance.slack.com__-default": ["slack"],
  "obsidian": ["obsidian"],
  "md.obsidian.obsidian": ["obsidian"],
  "google-chrome": ["google-chrome"],
  "com.google.chrome": ["google-chrome"],
  "google chrome": ["google-chrome"]
}

function stripDesktop(id) {
  var value = String(id || "").trim()
  return value.slice(-8) === ".desktop" ? value.slice(0, -8) : value
}

function stripIconExt(name) {
  return String(name || "").trim().replace(/\.(png|svg|xpm|webp|ico)$/i, "")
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
// e org.omarchy.<cmd>), StartupWMClass e webapps, priorizando entradas visíveis
// (noDisplay !== true) sobre auxiliares ocultos.
function webappIndex(entries) {
  var index = ({})
  var appIds = ({})
  var tui = ({})
  var startup = ({})
  var list = entries || []

  function ingest(entry) {
    if (!entry || !entry.id) return
    var host = execHost(entry.execString)
    if (host && !(host in index)) index[host] = entry.id
    var sc = String(entry.startupClass || "").trim()
    if (sc) {
      var scLower = sc.toLowerCase()
      if (!(scLower in startup)) startup[scLower] = entry.id
      var scHost = webappHost(sc)
      if (scHost && !(scHost in index)) index[scHost] = entry.id
    }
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

  // Primeira passagem: apenas entradas visíveis (noDisplay !== true).
  for (var i = 0; i < list.length; i++) {
    if (list[i] && list[i].noDisplay !== true) ingest(list[i])
  }
  // Segunda passagem: entradas ocultas só entram se não houver equivalente visível.
  for (var j = 0; j < list.length; j++) {
    if (list[j] && list[j].noDisplay === true) ingest(list[j])
  }

  index.__appIds = appIds
  index.__tui = tui
  index.__startup = startup
  return index
}

function entryFor(desktopEntries, appId, index) {
  var id = stripDesktop(appId)
  if (!id || !desktopEntries) return null
  var lower = id.toLowerCase()
  var hiddenFallback = null

  function consider(entry) {
    if (!entry) return null
    if (entry.noDisplay !== true) return entry
    if (!hiddenFallback) hiddenFallback = entry
    return null
  }

  function tryById(targetId) {
    if (!targetId) return null
    return consider(desktopEntries.byId(targetId))
  }

  var found = null

  if (index) {
    if (index.__appIds && index.__appIds[id]) {
      found = tryById(index.__appIds[id])
      if (found) return found
    }
    if (id.indexOf("org.omarchy.") === 0 && index.__tui) {
      var cmd = id.slice("org.omarchy.".length)
      if (cmd && index.__tui[cmd]) {
        found = tryById(index.__tui[cmd])
        if (found) return found
      }
    }
    var host = webappHost(id)
    if (host && index[host]) {
      found = tryById(index[host])
      if (found) return found
    }
    if (index.__startup && index.__startup[lower]) {
      found = tryById(index.__startup[lower])
      if (found) return found
    }
  }

  found = tryById(id) || tryById(lower)
  if (found) return found

  var aliases = ENTRY_ALIASES[lower]
  if (aliases) {
    for (var a = 0; a < aliases.length; a++) {
      found = tryById(aliases[a])
      if (found) return found
    }
  }

  // Último segmento de reverse-DNS (ex.: com.t3tools.T3Code -> t3code).
  if (id.indexOf(".") >= 0) {
    var tail = id.split(".").pop()
    var tailLower = tail ? tail.toLowerCase() : ""
    if (tailLower && tailLower !== lower) {
      found = tryById(tail) || tryById(tailLower)
      if (found) return found
      if (index && index.__startup && index.__startup[tailLower]) {
        found = tryById(index.__startup[tailLower])
        if (found) return found
      }
    }
  }

  if (typeof desktopEntries.heuristicLookup === "function") {
    found = consider(desktopEntries.heuristicLookup(id))
    if (found) return found
  }

  // Se encontramos apenas uma entrada com NoDisplay=true, procura nos
  // DesktopEntries carregados uma entrada visível equivalente por StartupWMClass,
  // id minúsculo ou último segmento.
  if (hiddenFallback && desktopEntries.applications && desktopEntries.applications.values) {
    var values = desktopEntries.applications.values
    var tailCheck = id.indexOf(".") >= 0 ? id.split(".").pop().toLowerCase() : ""
    var fallbackSc = String(hiddenFallback.startupClass || "").toLowerCase()
    for (var v = 0; v < values.length; v++) {
      var candidate = values[v]
      if (!candidate || candidate.noDisplay === true) continue
      var cid = stripDesktop(candidate.id).toLowerCase()
      var csc = String(candidate.startupClass || "").toLowerCase()
      if (cid === lower || csc === lower
          || (tailCheck && (cid === tailCheck || csc === tailCheck))
          || (fallbackSc && csc === fallbackSc)) {
        return candidate
      }
    }
  }

  return hiddenFallback
}

function displayName(entry, fallbackId) {
  if (entry && entry.name) return entry.name
  var id = stripDesktop(fallbackId)
  var tail = id.split(".").pop() || id
  return tail.length ? tail.charAt(0).toUpperCase() + tail.slice(1) : id
}

function titleFor(entry, fallbackId) {
  return displayName(entry, fallbackId)
}

function iconCandidates(entry, fallbackId) {
  var names = []

  function pushUnique(value) {
    var s = String(value || "").trim()
    if (!s || s.indexOf("/") === 0 || s.indexOf("file://") === 0 || s.indexOf("image://") === 0) return
    if (names.indexOf(s) < 0) names.push(s)
  }

  function addWithVariants(raw) {
    var value = String(raw || "").trim()
    if (!value) return
    if (value.indexOf("/") === 0 || value.indexOf("file://") === 0 || value.indexOf("image://") === 0) return

    var stripped = stripIconExt(value)
    var lower = value.toLowerCase()
    var strippedLower = stripped.toLowerCase()

    // Mapeamentos conhecidos têm alta prioridade quando o identificador bate.
    var mapped = ICON_ALIASES[lower] || ICON_ALIASES[strippedLower]
    if (mapped) {
      for (var m = 0; m < mapped.length; m++) pushUnique(mapped[m])
    }

    pushUnique(value)
    if (stripped !== value) pushUnique(stripped)
    if (lower !== value) pushUnique(lower)
    if (strippedLower !== stripped) pushUnique(strippedLower)

    // Nome com espaços (ex.: "WhatsApp Business" -> "whatsapp-business").
    if (strippedLower.indexOf(" ") >= 0) {
      var slug = strippedLower.replace(/\s+/g, "-")
      pushUnique(slug)
      var slugMapped = ICON_ALIASES[slug]
      if (slugMapped) {
        for (var sm = 0; sm < slugMapped.length; sm++) pushUnique(slugMapped[sm])
      }
    }

    // Webapp class -> host (ex.: chrome-calendar.notion.so__-Default -> calendar.notion.so).
    var host = webappHost(stripped)
    if (host) {
      var hostMapped = ICON_ALIASES[host]
      if (hostMapped) {
        for (var hm = 0; hm < hostMapped.length; hm++) pushUnique(hostMapped[hm])
      }
      var hostLead = host.split(".")[0]
      if (hostLead && ICON_ALIASES[hostLead]) {
        for (var hl = 0; hl < ICON_ALIASES[hostLead].length; hl++) pushUnique(ICON_ALIASES[hostLead][hl])
      }
    }
  }

  var icon = entry && entry.icon ? String(entry.icon).trim() : ""
  if (icon) addWithVariants(icon)

  var entryId = entry && entry.id ? stripDesktop(entry.id) : ""
  if (entryId) addWithVariants(entryId)

  var startupClass = entry && entry.startupClass ? String(entry.startupClass).trim() : ""
  if (startupClass) addWithVariants(startupClass)

  var entryName = entry && entry.name ? String(entry.name).trim() : ""
  if (entryName) addWithVariants(entryName)

  var id = stripDesktop(fallbackId)
  if (id) {
    addWithVariants(id)
    var lowerId = id.toLowerCase()
    if (id.indexOf("org.omarchy.") === 0) {
      var suffix = id.slice("org.omarchy.".length)
      if (suffix && suffix !== "omarchy") pushUnique(suffix)
      pushUnique("omarchy")
    } else if (lowerId === "omarchy") {
      pushUnique("omarchy")
    } else if (id.indexOf(".") >= 0) {
      var tail = id.split(".").pop()
      if (tail) addWithVariants(tail)
    }
  }

  return names
}

function iconSource(quickshell, entry, fallbackId, appLibrary) {
  var icon = entry && entry.icon ? String(entry.icon).trim() : ""
  if (icon.indexOf("/") === 0) return "file://" + icon
  if (icon.indexOf("file://") === 0 || icon.indexOf("image://") === 0) return icon

  var candidates = iconCandidates(entry, fallbackId)

  // Consulta IconIndex próprio ou shell.appLibrary quando disponível.
  if (appLibrary && typeof appLibrary.iconSource === "function" && candidates.length > 0) {
    var fromLib = appLibrary.iconSource(candidates)
    if (fromLib) return fromLib
  }

  // Fallback seguro via Quickshell.iconPath(cand, true) — nunca passa "" para
  // evitar o fallback de ícone genérico quebrado.
  if (quickshell && typeof quickshell.iconPath === "function") {
    for (var i = 0; i < candidates.length; i++) {
      var hit = quickshell.iconPath(candidates[i], true)
      if (hit) return hit
    }
    return quickshell.iconPath("application-x-executable", true)
  }

  return ""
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
