.pragma library
.import "shared/Apps.js" as Apps

// Regras de conteúdo do Dock, sem QML: que app é cada janela, lista inicial
// de favoritos, cliques em apps e a ordem estável dos itens.

var LAUNCHPAD = "pomar:launchpad"
var SETTINGS = "pomar:settings"
var SETTINGS_DESKTOP = "pomar-settings"

function isSettingsId(id) {
  var clean = Apps.stripDesktop(id)
  return clean === SETTINGS || clean === SETTINGS_DESKTOP
}

// Webapps: a regra mora em shared/Apps.js para Dock, alternador, Mission
// Control e barra de menus reconhecerem o mesmo app.
function webappHost(windowClass) { return Apps.webappHost(windowClass) }
function execHost(execString) { return Apps.execHost(execString) }
function webappIndex(entries) { return Apps.webappIndex(entries) }

var STAND_INS = [
  { id: "omarchy-terminal", category: "TerminalEmulator" },
  { id: "omarchy-browser", category: "WebBrowser" }
]

// Chave estável de app para uma janela: o id do .desktop quando existe,
// unindo ao atalho genérico (omarchy-browser / omarchy-terminal) quando ele
// está fixado no Dock e o app em si não está.
function appKey(desktopEntries, index, windowClass, favorites) {
  var entry = Apps.entryFor(desktopEntries, windowClass, index)
  var key = entry ? entry.id : String(windowClass || "").toLowerCase()
  if (entry && Array.isArray(favorites) && favorites.indexOf(key) < 0) {
    var cats = entry.categories || []
    for (var i = 0; i < STAND_INS.length; i++) {
      var s = STAND_INS[i]
      if (key !== s.id && favorites.indexOf(s.id) >= 0 && cats.indexOf(s.category) >= 0) return s.id
    }
  }
  return key
}

// Entradas marcadas com NoDisplay=true ou Hidden=true não devem virar ícone
// fantasma entre os apps abertos (favoritos escolhidos explicitamente ficam).
function isHiddenEntry(entry, id, desktopHides) {
  if (entry && (entry.noDisplay === true || entry.hidden === true)) return true
  var clean = Apps.stripDesktop(id)
  if (desktopHides && clean && desktopHides[clean] === true) return true
  return false
}

// Lê a saída do desktop-entries.sh (Omarchy 4.6):
//   hidden<TAB><id>
//   dock-click<TAB><mode><TAB><id>
// Também aceita o formato legado (uma linha "<id>" = hidden).
function parseDesktopEntriesScan(text) {
  var hidden = ({})
  var dockClick = ({})
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim()
    if (!line || line.charAt(0) === "#") continue
    var parts = line.split("\t")
    if (parts.length >= 2 && parts[0] === "hidden") {
      var hid = Apps.stripDesktop(parts[1])
      if (hid) hidden[hid] = true
    } else if (parts.length >= 3 && parts[0] === "dock-click") {
      var mode = String(parts[1] || "").trim().toLowerCase()
      var cid = Apps.stripDesktop(parts[2])
      if (cid && mode) dockClick[cid] = mode
    } else if (parts.length === 1) {
      var legacy = Apps.stripDesktop(parts[0])
      if (legacy) hidden[legacy] = true
    }
  }
  return { hidden: hidden, dockClick: dockClick }
}

// Decide o que o clique esquerdo num app do Dock faz:
// - X-Omarchy-Dock-Click=new: se só há minimizadas, restaura a mais recente;
//   com janela aberta, abre uma janela nova.
// - X-Omarchy-Dock-Click=workspace: prioriza janelas da mesa atual, depois
//   minimizadas; sem nenhuma, abre nova.
// - Padrão macOS: se só há minimizadas, restaura a mais recente; com janelas
//   visíveis, foca a mais recente (preferindo a mesa atual) ou alterna entre
//   elas sem deixar janela presa atrás.
function pickClickAction(mode, windows, minimized, focusedAddress, currentWorkspaceId) {
  var visible = Array.isArray(windows) ? windows : []
  var mins = Array.isArray(minimized) ? minimized : []
  var focused = String(focusedAddress || "")
  var wsId = Number(currentWorkspaceId) || -1

  if (visible.length === 0 && mins.length === 0) return { action: "launch" }

  if (mode === "new") {
    if (visible.length === 0 && mins.length > 0) return { action: "restore", address: mins[0].address }
    return { action: "new" }
  }

  if (mode === "workspace") {
    var local = visible.filter(function(w) { return w.workspace && w.workspace.id === wsId })
    if (local.length > 0) return focusOrCycle(local, focused, wsId)
    if (mins.length > 0) return { action: "restore", address: mins[0].address }
    return { action: "new" }
  }

  if (visible.length === 0 && mins.length > 0) {
    return { action: "restore", address: mins[0].address }
  }

  return focusOrCycle(visible, focused, wsId)
}

function focusOrCycle(visible, focused, wsId) {
  var mine = false
  for (var i = 0; i < visible.length; i++) {
    if (visible[i].address === focused) { mine = true; break }
  }
  if (!mine) {
    // Prefere a janela mais recente que já está na mesa atual; senão a mais recente geral.
    for (var j = 0; j < visible.length; j++) {
      if (visible[j].workspace && visible[j].workspace.id === wsId) {
        return { action: "focus", address: visible[j].address }
      }
    }
    return { action: "focus", address: visible[0].address }
  }
  if (visible.length > 1) {
    var ordered = visible.slice().sort(function(a, b) {
      var aLocal = a.workspace && a.workspace.id === wsId ? 0 : 1
      var bLocal = b.workspace && b.workspace.id === wsId ? 0 : 1
      if (aLocal !== bLocal) return aLocal - bLocal
      return String(a.address).localeCompare(String(b.address))
    })
    var idx = -1
    for (var k = 0; k < ordered.length; k++) {
      if (ordered[k].address === focused) { idx = k; break }
    }
    var next = ordered[(idx + 1) % ordered.length]
    return { action: "focus", address: next.address }
  }
  // Mesmo com uma janela só já em foco, refocar garante que saia de trás de flutuantes.
  return { action: "focus", address: visible[0].address }
}

// Favoritos como ids limpos (sem ".desktop"), sem repetição nem lixo.
function normalizeFavorites(list) {
  var out = []
  var seen = ({})
  var source = Array.isArray(list) ? list : []
  for (var i = 0; i < source.length; i++) {
    if (typeof source[i] !== "string") continue
    var id = Apps.stripDesktop(source[i])
    if (!id || seen[id]) continue
    seen[id] = true
    out.push(id)
  }
  return out
}

// Mantém a ordem já conhecida e acrescenta os novos no fim, na ordem de
// chegada: apps abertos não pulam de lugar a cada troca de foco.
function stableOrder(previous, current) {
  var present = ({})
  for (var i = 0; i < current.length; i++) present[current[i]] = true
  var out = []
  var seen = ({})
  for (var j = 0; j < previous.length; j++) {
    var key = previous[j]
    if (present[key] && !seen[key]) { out.push(key); seen[key] = true }
  }
  for (var k = 0; k < current.length; k++) {
    if (!seen[current[k]]) { out.push(current[k]); seen[current[k]] = true }
  }
  return out
}

// Lista exibida = lista nova + itens que estão saindo, cada um no lugar onde
// estava, para a animação de saída acontecer no ponto certo.
function mergeDisplay(previousKeys, targetKeys) {
  var inTarget = ({})
  for (var i = 0; i < targetKeys.length; i++) inTarget[targetKeys[i]] = true
  var out = []
  var emitted = ({})
  var ti = 0
  for (var p = 0; p < previousKeys.length; p++) {
    var key = previousKeys[p]
    if (inTarget[key]) {
      while (ti < targetKeys.length) {
        var next = targetKeys[ti++]
        if (!emitted[next]) { out.push(next); emitted[next] = true }
        if (next === key) break
      }
    } else if (!emitted[key]) {
      out.push(key)
      emitted[key] = true
    }
  }
  while (ti < targetKeys.length) {
    var rest = targetKeys[ti++]
    if (!emitted[rest]) { out.push(rest); emitted[rest] = true }
  }
  return out
}

// Lista inicial na ordem do Dock do Mac (Finder, Launchpad, navegador,
// mensagens, e-mail, mapas, fotos, agenda, contatos, notas, música, terminal
// e Ajustes do Sistema). Em cada grupo entra o primeiro que existir.
var STARTER_GROUPS = [
  ["folio", "org.gnome.Nautilus"],
  [LAUNCHPAD],
  ["@browser"],
  ["WhatsApp", "Google Messages", "signal", "org.telegram.desktop", "Telegram"],
  ["HEY", "org.gnome.Geary", "thunderbird", "org.mozilla.Thunderbird"],
  ["Google Maps"],
  ["Google Photos"],
  ["Calendar", "org.gnome.Calendar"],
  ["Google Contacts"],
  ["obsidian", "md.obsidian.Obsidian"],
  ["spotify", "com.spotify.Client"],
  ["@terminal"],
  [SETTINGS_DESKTOP]
]

function starterFavorites(exists, browserId, terminalId) {
  var out = []
  var seen = ({})
  for (var g = 0; g < STARTER_GROUPS.length; g++) {
    var group = STARTER_GROUPS[g]
    for (var i = 0; i < group.length; i++) {
      var id = group[i]
      if (id === "@browser") id = Apps.stripDesktop(browserId)
      else if (id === "@terminal") id = Apps.stripDesktop(terminalId)
      if (!id || seen[id]) continue
      if (id !== LAUNCHPAD && !isSettingsId(id) && !exists(id)) continue
      out.push(id)
      seen[id] = true
      break
    }
  }
  return out
}

// "browser=chromium.desktop\nterminal=foot.desktop:new-window" -> ids limpos.
function parseDefaults(text) {
  var out = { browser: "", terminal: "" }
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim()
    var eq = line.indexOf("=")
    if (eq < 0) continue
    var name = line.slice(0, eq)
    var value = line.slice(eq + 1).split(":")[0].trim()
    if (name === "browser" || name === "terminal") out[name] = Apps.stripDesktop(value)
  }
  return out
}
