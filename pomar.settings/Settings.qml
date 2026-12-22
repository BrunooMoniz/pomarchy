import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons
import "shared"
import "shared/Defaults.js" as Defaults
import "shared/Tokens.js" as Tokens
import "shared/I18n.js" as I18n
import "shared/Apps.js" as Apps
import "Strings.js" as S
import "ui"

// Ajustes do Sistema estilo macOS Sequoia/Sonoma e tour de boas-vindas do
// Pomarchy OS. Painel sob demanda: `{"page": "welcome"}` abre as boas-vindas;
// `{"page": "dock"}` (ou qualquer página suportada) abre na seção escolhida.
Item {
  id: root

  // Injetados pelo shell do Omarchy ao carregar o painel.
  property var shell: null
  property var manifest: null

  property bool opened: false
  property bool surfacesVisible: false
  property bool expanded: false
  property string mode: "settings"
  property string page: "geral"
  property int step: 0
  readonly property int stepCount: 6

  readonly property var pages: [
    "wifi", "bluetooth",
    "notificacoes", "som",
    "geral", "aparencia", "dock", "telas", "wallpaper",
    "bloqueio", "bateria",
    "teclado", "trackpad", "mouse",
    "barra", "mission", "sobre"
  ]

  readonly property var pageAliases: ({
    "rede": "wifi",
    "network": "wifi",
    "notifications": "notificacoes",
    "sound": "som",
    "audio": "som",
    "general": "geral",
    "appearance": "aparencia",
    "displays": "telas",
    "display": "telas",
    "monitor": "telas",
    "monitors": "telas",
    "wallpapers": "wallpaper",
    "lock": "bloqueio",
    "lockscreen": "bloqueio",
    "battery": "bateria",
    "power": "bateria",
    "keyboard": "teclado",
    "touchpad": "trackpad",
    "mice": "mouse",
    "pointer": "mouse",
    "ponteiro": "mouse",
    "menubar": "barra",
    "about": "sobre"
  })

  property var backStack: []
  property var forwardStack: []
  readonly property bool canGoBack: backStack.length > 0
  readonly property bool canGoForward: forwardStack.length > 0

  readonly property bool testMode: Quickshell.env("POMAR_TEST") === "1"
  readonly property string home: Quickshell.env("HOME")
  readonly property string pluginId: manifest && manifest.id ? String(manifest.id) : "pomar.settings"
  readonly property var appLibrary: (shell && shell.appLibrary) ? shell.appLibrary : iconIndex
  readonly property int iconRevision: iconIndex.revision
  readonly property string lang: I18n.resolve(pomarSettings.get("language", "auto"), pomarSettings.systemLang)
  readonly property string projectUrl: "https://github.com/BrunooMoniz/pomarchy"

  property alias sound: pomarSound
  property alias system: systemBridge

  PomarSettings { id: pomarSettings }
  IconIndex { id: iconIndex }
  PomarSound { id: pomarSound; settings: pomarSettings }
  SystemBridge {
    id: systemBridge
    mouseCustomized: pomarSettings.get("mouse.customized", false) === true
  }

  PomarEvents {
    id: events
    onCommand: function(target, verb, arg) {
      if (target === "settings") {
        // Pelo barramento vale a regra do contrato: sem Pomarchy ativo, nada abre.
        if (!pomarSettings.active && verb !== "close") return
        if (verb === "toggle") root.opened ? root.close() : root.open(arg ? JSON.stringify({ page: arg }) : "{}")
        else if (verb === "open") root.open(arg ? JSON.stringify({ page: arg }) : "{}")
        else if (verb === "close") root.close()
      } else if (target === "overlay" && verb === "opened" && arg !== "settings" && root.opened) {
        // Outro overlay do Pomarchy abriu por cima: os Ajustes saem da frente.
        root.close()
      }
    }
  }

  // ---------------------------------------------------------------- textos
  function t(key) {
    var args = [S.TABLE, key, root.lang]
    for (var i = 1; i < arguments.length; i++) args.push(arguments[i])
    return I18n.tr.apply(null, args)
  }

  function fingersText(count) {
    return root.t(Number(count) === 4 ? "fingers.4" : "fingers.3")
  }

  function fileUrl(path) {
    return Util.fileUrl(path)
  }

  function resolvePage(raw) {
    var key = String(raw || "").trim().toLowerCase()
    if (!key) return ""
    if (root.pages.indexOf(key) !== -1) return key
    if (root.pageAliases[key]) return root.pageAliases[key]
    return ""
  }

  // ---------------------------------------------------------------- abrir e fechar
  // Chamado pelo shell no summon. Aqui não se exige Pomarchy ativo: quem pediu
  // os Ajustes explicitamente precisa conseguir ligar "manter em qualquer tema".
  function open(payloadJson) {
    var payload = {}
    try {
      var parsed = JSON.parse(String(payloadJson || "{}"))
      if (parsed && typeof parsed === "object") payload = parsed
    } catch (error) {
      payload = {}
    }
    var wantedRaw = String(payload.page || "")
    // Saiu das boas-vindas por outro caminho (pediram os Ajustes): conta como vista.
    if (root.opened && root.mode === "welcome" && wantedRaw !== "welcome") pomarSettings.set("welcome.seen", true)
    if (wantedRaw === "welcome") {
      root.mode = "welcome"
      root.step = 0
    } else {
      root.mode = "settings"
      var resolved = root.resolvePage(wantedRaw)
      if (resolved) root.page = resolved
      root.backStack = []
      root.forwardStack = []
    }
    closeTimer.stop()
    root.targetScreen = root.focusedScreen()
    root.surfacesVisible = true
    root.focusPrimed = false
    root.opened = true
    primeTimer.restart()
    Qt.callLater(root.focusContent)
    refreshWallpaper()
    systemBridge.refreshSystemInfo()
    if (root.mode === "settings") systemBridge.refreshForPage(root.page)
    events.send("overlay", "opened", "settings")
    return root.mode + ":" + (root.mode === "welcome" ? root.step : root.page)
  }

  function close() {
    if (!root.opened) return
    if (root.mode === "welcome") pomarSettings.set("welcome.seen", true)
    root.flushLive()
    root.opened = false
    closeTimer.restart()
  }

  function toggle() {
    root.opened ? root.close() : root.open("{}")
  }

  function toggleExpanded() {
    root.expanded = !root.expanded
  }

  function goTo(name) {
    var target = root.resolvePage(name)
    if (!target || target === root.page) return
    var nextBack = root.backStack.slice()
    nextBack.push(root.page)
    if (nextBack.length > 32) nextBack.shift()
    root.backStack = nextBack
    root.forwardStack = []
    root.page = target
    systemBridge.refreshForPage(target)
  }

  function navBack() {
    if (root.backStack.length === 0) return
    var nextBack = root.backStack.slice()
    var prev = nextBack.pop()
    var nextFwd = root.forwardStack.slice()
    nextFwd.push(root.page)
    root.backStack = nextBack
    root.forwardStack = nextFwd
    root.page = prev
    systemBridge.refreshForPage(prev)
  }

  function navForward() {
    if (root.forwardStack.length === 0) return
    var nextFwd = root.forwardStack.slice()
    var next = nextFwd.pop()
    var nextBack = root.backStack.slice()
    nextBack.push(root.page)
    root.backStack = nextBack
    root.forwardStack = nextFwd
    root.page = next
    systemBridge.refreshForPage(next)
  }

  function openWelcome() {
    root.step = 0
    root.mode = "welcome"
    root.focusPrimed = false
    primeTimer.restart()
    Qt.callLater(root.focusContent)
  }

  // ---------------------------------------------------------------- boas-vindas
  function next() {
    if (root.step < root.stepCount - 1) root.step++
    else root.finish(false)
  }

  function back() {
    if (root.step > 0) root.step--
  }

  function goToStep(index) {
    root.step = Tokens.clamp(Math.round(index), 0, root.stepCount - 1)
  }

  // Fim das boas-vindas: marca como vista; "Abrir Ajustes" segue para a
  // página Geral sem fechar a sessão.
  function finish(openSettings) {
    pomarSettings.set("welcome.seen", true)
    if (openSettings) {
      root.mode = "settings"
      root.page = "geral"
      root.backStack = []
      root.forwardStack = []
      root.focusPrimed = false
      primeTimer.restart()
      Qt.callLater(root.focusContent)
      systemBridge.refreshForPage("geral")
    } else {
      root.close()
    }
  }

  // ---------------------------------------------------------------- ajustes
  function get(key, fallback) {
    return pomarSettings.get(key, fallback)
  }

  // O hypr/pomar.lua lê estes ajustes ao carregar: depois de mudar, o
  // Hyprland precisa reler a configuração para gestos, trackpad, mouse,
  // teclado, janelas e atalhos valerem imediatamente.
  function needsReload(key) {
    return key === "alwaysOn" || key.indexOf("gestures.") === 0 || key.indexOf("keys.") === 0
      || key.indexOf("trackpad.") === 0 || key.indexOf("mouse.") === 0 || key.indexOf("keyboard.") === 0
      || key.indexOf("windowControls.") === 0
      || key === "mission.enabled" || key === "launchpad.enabled" || key === "switcher.enabled"
      || key === "dock.enabled"
  }

  function set(key, value) {
    pomarSettings.set(key, value)
    if (root.needsReload(key)) reloadTimer.restart()
    // Ligar ou desligar o Pomarchy fora dos temas dele troca também a barra.
    if (key === "alwaysOn") barTimer.restart()
    // Coordenar o dock nativo do Omarchy 4.6 quando o Dock do Pomarchy liga/desliga.
    if (key === "alwaysOn" || key === "dock.enabled") dockSyncTimer.restart()
  }

  // Grava múltiplas chaves numa única escrita atômica do settings.json.
  function setMany(pairs, triggerReload) {
    if (!pairs || typeof pairs !== "object") return
    var next = Defaults.clone(pomarSettings.data)
    var needReload = false
    var needBar = false
    var needDockSync = false
    for (var key in pairs) {
      Defaults.assign(next, key, pairs[key])
      if (root.needsReload(key)) needReload = true
      if (key === "alwaysOn") needBar = true
      if (key === "alwaysOn" || key === "dock.enabled") needDockSync = true
    }
    pomarSettings.data = Defaults.merged(next)
    pomarSettings.write()
    if (triggerReload !== false && needReload) reloadTimer.restart()
    if (needBar) barTimer.restart()
    if (needDockSync) dockSyncTimer.restart()
  }

  // Helpers atômicos para Trackpad, Mouse e Teclado: garantem aplicação ao vivo
  // via SystemBridge e gravam customized=true (+ devices) numa única escrita.
  function saveTrackpad(patch) {
    var p = patch && typeof patch === "object" ? patch : ({})
    var wasCustomized = pomarSettings.get("trackpad.customized", false) === true
    var needsLive = false
    if ("naturalScroll" in p && systemBridge.trackpadNaturalScroll !== (p.naturalScroll === true)) needsLive = true
    if ("tapToClick" in p && systemBridge.trackpadTapToClick !== (p.tapToClick === true)) needsLive = true
    if ("clickfinger" in p && systemBridge.trackpadClickfinger !== (p.clickfinger === true)) needsLive = true
    if ("disableWhileTyping" in p && systemBridge.trackpadDisableWhileTyping !== (p.disableWhileTyping === true)) needsLive = true
    if ("drag3fg" in p && systemBridge.trackpadDrag3fg !== (p.drag3fg === true)) needsLive = true
    if ("accelProfile" in p && systemBridge.trackpadAccelProfile !== (p.accelProfile === "flat" ? "flat" : "adaptive")) needsLive = true
    if ("sensitivity" in p && Math.abs(systemBridge.trackpadSensitivity - Number(p.sensitivity)) > 0.004) needsLive = true
    if ("scrollFactor" in p && Math.abs(systemBridge.trackpadScrollFactor - Number(p.scrollFactor)) > 0.004) needsLive = true
    if (needsLive) systemBridge.applyTrackpad(p)

    var pairs = ({ "trackpad.customized": true })
    if (Array.isArray(systemBridge.touchpadDevices) && systemBridge.touchpadDevices.length > 0) {
      pairs["trackpad.devices"] = systemBridge.touchpadDevices.slice()
    }
    if (!wasCustomized && systemBridge.inputLoaded) {
      pairs["trackpad.naturalScroll"] = systemBridge.trackpadNaturalScroll
      pairs["trackpad.tapToClick"] = systemBridge.trackpadTapToClick
      pairs["trackpad.scrollFactor"] = systemBridge.trackpadScrollFactor
      pairs["trackpad.sensitivity"] = systemBridge.trackpadSensitivity
      pairs["trackpad.clickfinger"] = systemBridge.trackpadClickfinger
      pairs["trackpad.disableWhileTyping"] = systemBridge.trackpadDisableWhileTyping
      pairs["trackpad.drag3fg"] = systemBridge.trackpadDrag3fg
      pairs["trackpad.accelProfile"] = systemBridge.trackpadAccelProfile
    }
    if ("naturalScroll" in p) pairs["trackpad.naturalScroll"] = systemBridge.trackpadNaturalScroll
    if ("tapToClick" in p) pairs["trackpad.tapToClick"] = systemBridge.trackpadTapToClick
    if ("scrollFactor" in p) pairs["trackpad.scrollFactor"] = systemBridge.trackpadScrollFactor
    if ("sensitivity" in p) pairs["trackpad.sensitivity"] = systemBridge.trackpadSensitivity
    if ("clickfinger" in p) pairs["trackpad.clickfinger"] = systemBridge.trackpadClickfinger
    if ("disableWhileTyping" in p) pairs["trackpad.disableWhileTyping"] = systemBridge.trackpadDisableWhileTyping
    if ("drag3fg" in p) pairs["trackpad.drag3fg"] = systemBridge.trackpadDrag3fg
    if ("accelProfile" in p) pairs["trackpad.accelProfile"] = systemBridge.trackpadAccelProfile
    if ("devices" in p && Array.isArray(p.devices)) pairs["trackpad.devices"] = p.devices.slice()
    root.setMany(pairs, false)
  }

  function saveMouse(patch) {
    var p = patch && typeof patch === "object" ? patch : ({})
    var wasCustomized = pomarSettings.get("mouse.customized", false) === true
    var needsLive = false
    if ("sensitivity" in p && Math.abs(systemBridge.mouseSensitivity - Number(p.sensitivity)) > 0.004) needsLive = true
    if ("scrollFactor" in p && Math.abs(systemBridge.mouseScrollFactor - Number(p.scrollFactor)) > 0.004) needsLive = true
    if ("accelProfile" in p && systemBridge.mouseAccelProfile !== (p.accelProfile === "flat" ? "flat" : "adaptive")) needsLive = true
    if ("naturalScroll" in p && systemBridge.mouseNaturalScroll !== (p.naturalScroll === true)) needsLive = true
    if ("leftHanded" in p && systemBridge.mouseLeftHanded !== (p.leftHanded === true)) needsLive = true
    if ("followMouse" in p && systemBridge.mouseFollowMouse !== (p.followMouse !== false)) needsLive = true
    if (needsLive) systemBridge.applyMouse(p)

    var pairs = ({ "mouse.customized": true })
    if (!wasCustomized && systemBridge.inputLoaded) {
      pairs["mouse.sensitivity"] = systemBridge.mouseSensitivity
      pairs["mouse.accelProfile"] = systemBridge.mouseAccelProfile
      pairs["mouse.naturalScroll"] = systemBridge.mouseNaturalScroll
      pairs["mouse.leftHanded"] = systemBridge.mouseLeftHanded
      pairs["mouse.scrollFactor"] = systemBridge.mouseScrollFactor
      pairs["mouse.followMouse"] = systemBridge.mouseFollowMouse
    }
    if ("sensitivity" in p) pairs["mouse.sensitivity"] = systemBridge.mouseSensitivity
    if ("accelProfile" in p) pairs["mouse.accelProfile"] = systemBridge.mouseAccelProfile
    if ("naturalScroll" in p) pairs["mouse.naturalScroll"] = systemBridge.mouseNaturalScroll
    if ("leftHanded" in p) pairs["mouse.leftHanded"] = systemBridge.mouseLeftHanded
    if ("scrollFactor" in p) pairs["mouse.scrollFactor"] = systemBridge.mouseScrollFactor
    if ("followMouse" in p) pairs["mouse.followMouse"] = systemBridge.mouseFollowMouse
    root.setMany(pairs, false)
  }

  function saveKeyboard(patch) {
    var p = patch && typeof patch === "object" ? patch : ({})
    var wasCustomized = pomarSettings.get("keyboard.customized", false) === true
    var needsLive = false
    if ("layout" in p && systemBridge.kbLayout !== String(p.layout || "")) needsLive = true
    if ("variant" in p && systemBridge.kbVariant !== String(p.variant || "")) needsLive = true
    if ("repeatRate" in p && systemBridge.kbRepeatRate !== Math.round(Number(p.repeatRate))) needsLive = true
    if ("repeatDelay" in p && systemBridge.kbRepeatDelay !== Math.round(Number(p.repeatDelay))) needsLive = true
    if ("numlock" in p && systemBridge.kbNumlock !== (p.numlock === true)) needsLive = true
    if (needsLive) systemBridge.applyKeyboard(p)

    var pairs = ({ "keyboard.customized": true })
    if (!wasCustomized && systemBridge.inputLoaded) {
      pairs["keyboard.layout"] = systemBridge.kbLayout
      pairs["keyboard.variant"] = systemBridge.kbVariant
      pairs["keyboard.repeatRate"] = systemBridge.kbRepeatRate
      pairs["keyboard.repeatDelay"] = systemBridge.kbRepeatDelay
      pairs["keyboard.numlock"] = systemBridge.kbNumlock
    }
    if ("layout" in p) pairs["keyboard.layout"] = systemBridge.kbLayout
    if ("variant" in p) pairs["keyboard.variant"] = systemBridge.kbVariant
    if ("repeatRate" in p) pairs["keyboard.repeatRate"] = systemBridge.kbRepeatRate
    if ("repeatDelay" in p) pairs["keyboard.repeatDelay"] = systemBridge.kbRepeatDelay
    if ("numlock" in p) pairs["keyboard.numlock"] = systemBridge.kbNumlock
    root.setMany(pairs, false)
  }

  // Mantém dock.trashSound e sounds.trash sempre sincronizados.
  function setTrashSound(enabled) {
    var on = !!enabled
    root.setMany({
      "dock.trashSound": on,
      "sounds.trash": on
    }, false)
  }

  // Valores ao vivo das réguas: a prévia acompanha o dedo e o arquivo é
  // regravado no máximo algumas vezes por segundo (os outros plugins relêem
  // o arquivo a cada gravação).
  property var liveValues: ({})
  property var pendingLive: ({})

  function live(key, fallback) {
    return key in root.liveValues ? root.liveValues[key] : pomarSettings.get(key, fallback)
  }

  function setLive(key, value) {
    var next = Object.assign({}, root.liveValues)
    next[key] = value
    root.liveValues = next
    var pending = Object.assign({}, root.pendingLive)
    pending[key] = value
    root.pendingLive = pending
    if (!liveTimer.running) liveTimer.start()
  }

  function commitLive(key, value) {
    var pending = Object.assign({}, root.pendingLive)
    delete pending[key]
    root.pendingLive = pending
    if (pomarSettings.get(key, null) !== value) root.set(key, value)
    var next = Object.assign({}, root.liveValues)
    delete next[key]
    root.liveValues = next
  }

  function flushLive() {
    liveTimer.stop()
    for (var key in root.pendingLive)
      if (pomarSettings.get(key, null) !== root.pendingLive[key]) root.set(key, root.pendingLive[key])
    root.pendingLive = ({})
    root.liveValues = ({})
  }

  Timer {
    id: liveTimer
    interval: 140
    onTriggered: {
      for (var key in root.pendingLive)
        if (pomarSettings.get(key, null) !== root.pendingLive[key]) pomarSettings.set(key, root.pendingLive[key])
      root.pendingLive = ({})
    }
  }

  Timer {
    id: reloadTimer
    interval: 450
    onTriggered: root.run(["hyprctl", "reload"])
  }

  Timer {
    id: barTimer
    interval: 450
    onTriggered: root.run(["pomar", "bar", "auto"])
  }

  Timer {
    id: dockSyncTimer
    interval: 550
    onTriggered: root.run(["pomar", "dock", "auto"])
  }

  // ---------------------------------------------------------------- comandos
  // Todo comando externo passa por aqui. Nos testes (POMAR_TEST=1) nenhum
  // roda: só aparece no log como POMAR_RUN.
  function run(argv) {
    if (root.testMode) {
      console.log("POMAR_RUN " + JSON.stringify(argv))
      return
    }
    if (argv[0] === "hyprctl") Quickshell.execDetached(argv)
    else Util.execArgv(argv)
  }

  // ---------------------------------------------------------------- aparência
  property string pendingTheme: ""
  readonly property string appearance: {
    var name = root.pendingTheme || pomarSettings.themeName
    // "pomar" e "pomar-escuro" são os nomes de antes do Pomarchy OS.
    if (name === "pomarchy" || name === "pomar") return "light"
    if (name === "pomarchy-escuro" || name === "pomar-escuro") return "dark"
    return ""
  }

  function chooseAppearance(dark) {
    var name = dark ? "pomarchy-escuro" : "pomarchy"
    if (name === pomarSettings.themeName && !root.pendingTheme) return
    root.pendingTheme = name
    pendingThemeTimer.restart()
    root.run(["omarchy", "theme", "set", name])
  }

  // Se a troca de tema não acontecer, a seleção volta ao tema real.
  Timer {
    id: pendingThemeTimer
    interval: 12000
    onTriggered: root.pendingTheme = ""
  }

  Connections {
    target: pomarSettings
    function onThemeNameChanged() {
      if (pomarSettings.themeName === root.pendingTheme) root.pendingTheme = ""
      Theme.reload()
      root.refreshWallpaper()
    }
    function onActiveChanged() {
      if (!pomarSettings.active && root.opened) inactiveTimer.restart()
      else inactiveTimer.stop()
    }
  }

  // Pomarchy desligado (tema de fora e sem "manter"): nada do Pomarchy na tela.
  Timer {
    id: inactiveTimer
    interval: 1500
    onTriggered: if (!pomarSettings.active && root.opened) root.close()
  }

  // Primeira imagem de cada tema Pomarchy, para as miniaturas de aparência.
  function themeWallpaper(name) {
    var model = name === "pomarchy-escuro" ? darkBackgrounds : lightBackgrounds
    if (model.count > 0) return Util.fileUrl(model.get(0, "filePath"))
    return Theme.wallpaperUrl
  }

  readonly property var wallpaperFilters: [
    "*.png", "*.jpg", "*.jpeg", "*.webp", "*.gif", "*.bmp",
    "*.PNG", "*.JPG", "*.JPEG", "*.WEBP", "*.GIF", "*.BMP"
  ]

  property alias lightWallpapers: lightBackgrounds
  property alias darkWallpapers: darkBackgrounds
  property alias userWallpapers: userBackgrounds
  property bool userWallpapersAvailable: false

  FolderListModel {
    id: lightBackgrounds
    folder: Util.fileUrl(root.home + "/.config/omarchy/themes/pomarchy/backgrounds")
    nameFilters: root.wallpaperFilters
    showDirs: false
    sortField: FolderListModel.Name
  }

  FolderListModel {
    id: darkBackgrounds
    folder: Util.fileUrl(root.home + "/.config/omarchy/themes/pomarchy-escuro/backgrounds")
    nameFilters: root.wallpaperFilters
    showDirs: false
    sortField: FolderListModel.Name
  }

  FolderListModel {
    id: userBackgrounds
    folder: Util.fileUrl(root.home + "/.config/omarchy/backgrounds")
    nameFilters: root.userWallpapersAvailable ? root.wallpaperFilters : ["__pomar_none__"]
    showDirs: false
    sortField: FolderListModel.Name
  }

  // ---------------------------------------------------------------- papel de parede
  property alias wallpapers: wallpaperModel
  readonly property int wallpaperCount: wallpaperModel.count
  property string currentWallpaperPath: ""
  readonly property string currentWallpaper: currentWallpaperPath

  FolderListModel {
    id: wallpaperModel
    folder: Util.fileUrl(root.home + "/.local/state/omarchy/current/theme/backgrounds")
    nameFilters: root.wallpaperFilters
    showDirs: false
    sortField: FolderListModel.Name
  }

  function normalizeWallpaperPath(path) {
    var s = String(path || "").trim()
    if (s.indexOf("file://") === 0) s = s.slice(7)
    try { s = decodeURIComponent(s) } catch (e) {}
    return s.replace(/\/+$/, "")
  }

  function isCurrentWallpaper(pathOrFileName) {
    var current = root.normalizeWallpaperPath(root.currentWallpaperPath)
    var candidate = root.normalizeWallpaperPath(pathOrFileName)
    if (!current || !candidate) return false
    if (current === candidate) return true
    if (candidate.indexOf("/.local/state/omarchy/current/theme/backgrounds/") !== -1) {
      var themeSlug = String(pomarSettings.themeName || "")
      if (!themeSlug || current.indexOf("/" + themeSlug + "/backgrounds/") !== -1) {
        return current.split("/").pop() === candidate.split("/").pop()
      }
    }
    if (candidate.indexOf("/") === -1) return current.split("/").pop() === candidate
    return false
  }

  function chooseWallpaper(path) {
    if (!path) return
    var normalized = root.normalizeWallpaperPath(path)
    root.currentWallpaperPath = normalized
    Theme.wallpaperPath = normalized
    root.run(["omarchy", "theme", "bg", "set", normalized])
    wallpaperRecheck.restart()
  }

  function nextWallpaper() {
    root.run(["omarchy", "theme", "bg", "next"])
    wallpaperRecheck.restart()
  }

  function refreshWallpaper() {
    if (!wallpaperProc.running) wallpaperProc.running = true
  }

  readonly property string wallpaperProbeScript: [
    "import json, os, sys",
    "home = sys.argv[1]",
    "bg_link = os.path.join(home, '.local/state/omarchy/current/background')",
    "cur = ''",
    "if os.path.lexists(bg_link):",
    "  real = os.path.realpath(bg_link)",
    "  if os.path.isfile(real): cur = real",
    "user_dir = os.path.join(home, '.config/omarchy/backgrounds')",
    "print(json.dumps({'path': cur, 'userDir': os.path.isdir(user_dir)}))"
  ].join("\n")

  Process {
    id: wallpaperProc
    command: ["python3", "-c", root.wallpaperProbeScript, root.home]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(text || "{}"))
          root.userWallpapersAvailable = d.userDir === true
          var path = String(d.path || "").trim()
          if (path) {
            root.currentWallpaperPath = path
            Theme.wallpaperPath = path
          }
        } catch (e) {}
      }
    }
  }

  Timer {
    id: wallpaperRecheck
    interval: 1500
    onTriggered: root.refreshWallpaper()
  }

  // ---------------------------------------------------------------- barra no estilo Mac
  property string cliPath: ""
  readonly property bool cliAvailable: cliPath !== ""
  property bool barMac: false
  property bool barPending: false

  FileView {
    id: cliProbe
    path: root.home + "/.local/bin/pomar"
    printErrors: false
    onLoaded: root.cliPath = path
    onLoadFailed: root.cliPath = ""
  }

  FileView {
    id: shellConfig
    path: root.home + "/.config/omarchy/shell.json"
    watchChanges: true
    printErrors: false
    onLoaded: root.readBarState(text())
    onFileChanged: reload()
  }

  function readBarState(text) {
    var found = false
    try {
      var config = JSON.parse(String(text || "{}"))
      var layout = config && config.bar && config.bar.layout ? config.bar.layout : {}
      for (var section in layout) {
        var list = layout[section]
        if (!Array.isArray(list)) continue
        for (var i = 0; i < list.length; i++)
          if (list[i] && list[i].id === "pomar.menubar") found = true
      }
    } catch (error) {
      found = false
    }
    root.barMac = found
    root.barPending = false
  }

  function toggleBarMac() {
    if (!root.cliAvailable || root.barPending) return
    root.barPending = true
    barPendingTimer.restart()
    root.run([root.cliPath, "bar", root.barMac ? "restore" : "mac"])
  }

  Timer {
    id: barPendingTimer
    interval: 8000
    onTriggered: root.barPending = false
  }

  // ---------------------------------------------------------------- Dock
  readonly property var favorites: {
    var list = pomarSettings.get("dock.favorites", [])
    return Array.isArray(list) ? list : []
  }
  readonly property bool dockSeeded: pomarSettings.get("dock.seeded", false) === true

  function appEntry(id) {
    return id === "pomar:launchpad" ? null : Apps.entryFor(DesktopEntries, id)
  }

  function appName(id, entry) {
    return id === "pomar:launchpad" ? I18n.tr(S.TABLE, "launchpad", root.lang) : Apps.displayName(entry, id)
  }

  function addFavorite(id) {
    var clean = Apps.stripDesktop(id)
    if (!clean) return
    var list = root.favorites.slice()
    if (list.indexOf(clean) !== -1) return
    list.push(clean)
    root.setMany({
      "dock.seeded": true,
      "dock.favorites": list
    }, false)
  }

  function removeFavorite(index) {
    var list = root.favorites.slice()
    if (index < 0 || index >= list.length) return
    list.splice(index, 1)
    root.setMany({
      "dock.seeded": true,
      "dock.favorites": list
    }, false)
  }

  function moveFavorite(index, delta) {
    var list = root.favorites.slice()
    var target = index + delta
    if (index < 0 || index >= list.length || target < 0 || target >= list.length) return
    var item = list.splice(index, 1)[0]
    list.splice(target, 0, item)
    root.set("dock.favorites", list)
  }

  function resetFavorites() {
    root.setMany({
      "dock.seeded": false,
      "dock.favorites": []
    }, false)
  }

  // Lista pesquisável de aplicativos instalados no sistema ainda não fixados no Dock.
  function installedApps(query) {
    var q = String(query || "").trim().toLowerCase()
    var favSet = ({})
    for (var f = 0; f < root.favorites.length; f++) favSet[root.favorites[f]] = true
    var out = []
    if (!favSet["pomar:launchpad"]) {
      var lpName = root.appName("pomar:launchpad", null)
      if (!q || lpName.toLowerCase().indexOf(q) >= 0 || "launchpad".indexOf(q) >= 0) {
        out.push({ id: "pomar:launchpad", name: lpName, entry: null })
      }
    }
    var entries = DesktopEntries && DesktopEntries.applications ? (DesktopEntries.applications.values || []) : []
    var seen = ({})
    for (var i = 0; i < entries.length; i++) {
      var entry = entries[i]
      if (!entry || !entry.id || entry.noDisplay) continue
      var id = Apps.stripDesktop(entry.id)
      if (!id || favSet[id] || seen[id]) continue
      seen[id] = true
      var name = Apps.displayName(entry, id)
      if (q && name.toLowerCase().indexOf(q) < 0 && id.toLowerCase().indexOf(q) < 0) continue
      out.push({ id: id, name: name, entry: entry })
    }
    out.sort(function(a, b) {
      if (a.id === "pomar:launchpad") return -1
      if (b.id === "pomar:launchpad") return 1
      return a.name.toLowerCase().localeCompare(b.name.toLowerCase())
    })
    return out
  }

  // ---------------------------------------------------------------- sobre
  property string installedVersion: ""
  readonly property string version: installedVersion || (manifest && manifest.version ? String(manifest.version) : "")
  readonly property string author: manifest && manifest.author ? String(manifest.author) : "Bruno Moniz"

  FileView {
    path: root.home + "/.local/share/pomar/current/VERSION"
    printErrors: false
    onLoaded: root.installedVersion = String(text() || "").trim()
  }

  function openProject() {
    root.run(["xdg-open", root.projectUrl])
  }

  // ---------------------------------------------------------------- telas
  property var targetScreen: null
  readonly property real screenWidth: targetScreen ? targetScreen.width : 1280
  readonly property real screenHeight: targetScreen ? targetScreen.height : 800
  readonly property int cardWidth: Math.round(root.expanded
    ? Math.min(1240, screenWidth - 32)
    : Math.min(1040, screenWidth - 48))
  readonly property int cardHeight: Math.round(root.expanded
    ? Math.min(820, screenHeight - 48)
    : Math.min(720, screenHeight - 64))

  function focusedScreen() {
    var name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    var list = Quickshell.screens
    for (var i = 0; i < list.length; i++)
      if (list[i].name === name) return list[i]
    return list.length > 0 ? list[0] : null
  }

  // Foco de teclado: um instante em Exclusive para pegar o teclado ao abrir,
  // depois OnDemand para não prender cliques do resto da tela.
  property bool focusPrimed: false
  readonly property int keyboardMode: root.opened
    ? (root.focusPrimed ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive)
    : WlrKeyboardFocus.None

  Timer {
    id: primeTimer
    interval: 75
    onTriggered: if (root.opened) root.focusPrimed = true
  }

  function focusContent() {
    if (!root.opened) return
    var view = root.mode === "welcome" ? welcomeLoader.item : settingsLoader.item
    if (view) view.forceActiveFocus()
  }

  onModeChanged: Qt.callLater(root.focusContent)

  Timer {
    id: closeTimer
    interval: Tokens.motion.base + 60
    onTriggered: {
      root.surfacesVisible = false
      if (root.shell && typeof root.shell.hide === "function") {
        var id = root.pluginId
        var host = root.shell
        Qt.callLater(function() { host.hide(id) })
      }
    }
  }

  // ---------------------------------------------------------------- véu
  PanelWindow {
    id: veilWindow
    screen: root.targetScreen
    visible: root.surfacesVisible && root.mode === "settings"
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "pomar-settings-veil"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item {
      anchors.fill: parent
      opacity: root.opened ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Tokens.motion.base; easing.type: Easing.OutCubic } }

      Rectangle {
        anchors.fill: parent
        color: Tokens.scrim(Theme.dark, 0.6)
      }

      Item {
        id: veilShadow
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
          maskEnabled: true
          maskInverted: true
          maskSource: veilHole
          maskThresholdMin: 0.5
          maskSpreadAtMin: 1.0
        }

        RectangularShadow {
          x: Math.round((parent.width - root.cardWidth) / 2)
          y: Math.round((parent.height - root.cardHeight) / 2)
          width: root.cardWidth
          height: root.cardHeight
          radius: Theme.windowRadius
          blur: 48
          spread: -6
          offset.y: 18
          color: Tokens.withAlpha(Theme.shadow, Theme.dark ? 0.75 : 0.42)
        }
      }

      Item {
        id: veilHole
        anchors.fill: parent
        layer.enabled: true
        visible: false
        Rectangle {
          x: Math.round((parent.width - root.cardWidth) / 2)
          y: Math.round((parent.height - root.cardHeight) / 2)
          width: root.cardWidth
          height: root.cardHeight
          radius: Theme.windowRadius
          color: "black"
        }
      }
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.close()
    }
  }

  // ---------------------------------------------------------------- janela
  PanelWindow {
    id: cardWindow
    screen: root.targetScreen
    visible: veilWindow.visible
    color: "transparent"
    implicitWidth: root.cardWidth
    implicitHeight: root.cardHeight
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "pomar-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.mode === "settings" ? root.keyboardMode : WlrKeyboardFocus.None

    Loader {
      id: settingsLoader
      anchors.fill: parent
      focus: true
      active: cardWindow.visible
      sourceComponent: SettingsView {
        app: root
        focus: true
        opacity: root.opened ? 1 : 0
        scale: root.opened ? 1 : 0.97
        Behavior on opacity { NumberAnimation { duration: Tokens.motion.base; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Tokens.motion.slow; easing.type: Easing.OutQuint } }
      }
      onLoaded: Qt.callLater(root.focusContent)
    }
  }

  // ---------------------------------------------------------------- boas-vindas
  PanelWindow {
    id: welcomeWindow
    screen: root.targetScreen
    visible: root.surfacesVisible && root.mode === "welcome"
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "pomar-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.mode === "welcome" ? root.keyboardMode : WlrKeyboardFocus.None

    Loader {
      id: welcomeLoader
      anchors.fill: parent
      focus: true
      active: welcomeWindow.visible
      sourceComponent: WelcomeView {
        app: root
        focus: true
      }
      onLoaded: Qt.callLater(root.focusContent)
    }
  }

  // ---------------------------------------------------------------- ganchos de teste
  IpcHandler {
    target: "pomar-settings-test"
    enabled: root.testMode

    function page(name: string): string {
      return root.open(JSON.stringify({ page: name }))
    }
    function scroll(y: real): string {
      var view = settingsLoader.item
      if (!view) return "-1"
      view.scrollTo(y)
      return String(view.page ? view.page.contentY : -1)
    }
    function step(index: int): string {
      root.goToStep(index)
      return String(root.step)
    }
    function next(): string {
      root.next()
      return String(root.step)
    }
    function back(): string {
      root.back()
      return String(root.step)
    }
    function set(key: string, json: string): string {
      var value = null
      try { value = JSON.parse(json) } catch (error) { return "bad json" }
      root.set(key, value)
      return JSON.stringify(pomarSettings.get(key, null))
    }
    function cli(path: string): string {
      root.cliPath = path
      return root.cliPath
    }
    function click(action: string): string {
      var parts = String(action).split(":")
      var verb = parts[0]
      var arg = parts.slice(1).join(":")
      if (verb === "close") root.close()
      else if (verb === "veil") root.close()
      else if (verb === "expand") root.toggleExpanded()
      else if (verb === "navBack") root.navBack()
      else if (verb === "navForward") root.navForward()
      else if (verb === "goTo") root.goTo(arg)
      else if (verb === "appearance") root.chooseAppearance(arg === "dark")
      else if (verb === "wallpaper") root.chooseWallpaper(wallpaperModel.get(Number(arg), "filePath"))
      else if (verb === "nextWallpaper") root.nextWallpaper()
      else if (verb === "barMac") root.toggleBarMac()
      else if (verb === "welcome") root.openWelcome()
      else if (verb === "finish") root.finish(arg === "settings")
      else if (verb === "addFavorite") root.addFavorite(arg)
      else if (verb === "remove") root.removeFavorite(Number(arg))
      else if (verb === "move") root.moveFavorite(Number(parts[1]), Number(parts[2]))
      else if (verb === "resetFavorites") root.resetFavorites()
      else if (verb === "alert") { root.set("sounds.alert", arg); pomarSound.playAlert(arg, true) }
      else if (verb === "trashSoundTest") pomarSound.playTrashEmpty(true)
      else if (verb === "project") root.openProject()
      else if (verb === "live") root.setLive(parts[1], Number(parts[2]))
      else if (verb === "commit") root.commitLive(parts[1], Number(parts[2]))
      else return "unknown"
      return "ok"
    }
    function state(): string {
      return JSON.stringify({
        opened: root.opened, visible: root.surfacesVisible, expanded: root.expanded,
        mode: root.mode, page: root.page, pages: root.pages,
        canGoBack: root.canGoBack, canGoForward: root.canGoForward,
        step: root.step, lang: root.lang, dark: Theme.dark, theme: pomarSettings.themeName,
        active: pomarSettings.active, welcomeSeen: pomarSettings.get("welcome.seen", false),
        cli: root.cliPath, barMac: root.barMac, wallpaper: root.currentWallpaper,
        wallpaperPath: root.currentWallpaperPath,
        wallpapers: wallpaperModel.count, version: root.version, favorites: root.favorites,
        gestures: pomarSettings.get("gestures", null), keys: pomarSettings.get("keys", null),
        trackpad: pomarSettings.get("trackpad", null), mouse: pomarSettings.get("mouse", null),
        keyboard: pomarSettings.get("keyboard", null), sounds: pomarSettings.get("sounds", null),
        appearance: root.appearance
      })
    }
  }
}
