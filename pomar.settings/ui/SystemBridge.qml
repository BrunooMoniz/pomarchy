import QtQuick
import Quickshell
import Quickshell.Io

// Ponte entre os Ajustes e os subsistemas reais do Omarchy 4.6 (Wi-Fi,
// Bluetooth, Áudio PipeWire, Notificações, Telas/Modo/Escala/Rotação/Brilho/Luz
// Noturna, Bateria/Limite/Energia, Tela Bloqueada/Stay Awake, Entrada ao vivo
// Trackpad/Mouse/Teclado, Aparência do Omarchy, Apps Padrão e Hardware).
//
// Segurança absoluta em POMAR_TEST=1: NENHUM comando do sistema roda; retorna
// fixtures realistas instantâneos e loga POMAR_RUN [...] em qualquer ação.
Item {
  id: bridge

  readonly property bool testMode: Quickshell.env("POMAR_TEST") === "1"
  readonly property string home: Quickshell.env("HOME") || ""

  // ---------------------------------------------------------------- perfil, hardware e apps padrão
  property string userName: Quickshell.env("USER") || "Pomarchy"
  property string hostName: ""
  property string machineModel: ""
  property string cpuModel: ""
  property string ramTotal: ""
  property string kernelVersion: ""
  property string omarchyVersion: ""
  property string diskSummary: ""
  property string hyprlandVersion: ""
  property string omarchyChannel: ""
  property string timezone: ""
  property bool updateAvailable: false
  property string defaultBrowser: ""
  property string defaultTerminal: ""
  property string defaultEditor: ""
  property var availableBrowsers: ["chrome", "chromium", "brave", "firefox", "zen"]
  property var availableTerminals: ["foot", "alacritty", "ghostty", "kitty"]
  property var availableEditors: ["nvim", "plain", "code", "cursor", "zed", "helix"]
  property string omarchyLanguage: ""
  property bool specsCopied: false
  property bool systemInfoLoaded: false
  property bool updateCheckDone: false

  readonly property string userInitials: {
    var parts = String(userName || "").trim().split(/\s+/)
    if (parts.length >= 2) return String(parts[0].charAt(0) + parts[parts.length - 1].charAt(0)).toUpperCase()
    var one = String(parts[0] || "P")
    return one.slice(0, 2).toUpperCase()
  }

  readonly property string machineSubtitle: {
    if (machineModel && omarchyVersion) return machineModel + " · Omarchy"
    if (machineModel) return machineModel
    return "Pomarchy OS"
  }

  // ---------------------------------------------------------------- entrada ao vivo (trackpad, mouse, teclado)
  property bool inputLoaded: false
  property bool mouseCustomized: false
  property var touchpadDevices: []
  property var mouseDevices: []
  property bool touchpadEnabled: true
  property real trackpadSensitivity: 0.4
  property real trackpadScrollFactor: 0.6
  property bool trackpadNaturalScroll: true
  property bool trackpadTapToClick: true
  property bool trackpadClickfinger: true
  property bool trackpadDisableWhileTyping: true
  property bool trackpadDrag3fg: false
  property string trackpadAccelProfile: "adaptive"
  property real mouseSensitivity: 0.0
  property string mouseAccelProfile: "adaptive"
  property bool mouseNaturalScroll: false
  property bool mouseLeftHanded: false
  property real mouseScrollFactor: 1.0
  property bool mouseFollowMouse: true
  property string kbLayout: "br"
  property string kbVariant: ""
  property int kbRepeatRate: 40
  property int kbRepeatDelay: 250
  property bool kbNumlock: false
  property bool kbdBacklightAvailable: false
  property int kbdBacklight: 0

  // ---------------------------------------------------------------- wi-fi
  property bool wifiAvailable: true
  property bool wifiEnabled: false
  property string wifiCurrentSsid: ""
  property var wifiNetworks: []
  property bool wifiBusy: false
  property string wifiError: ""
  property string wifiIp: ""
  property string wifiGateway: ""
  property string wifiDns: ""
  property string wifiDevice: ""

  // ---------------------------------------------------------------- bluetooth
  property bool btAvailable: true
  property bool btEnabled: false
  property var btDevices: []
  property bool btBusy: false
  property var btDiscovered: []
  property bool btScanning: false
  property string btError: ""

  // ---------------------------------------------------------------- som
  property bool audioAvailable: true
  property int outputVolume: 70
  property bool outputMuted: false
  property int inputVolume: 65
  property bool inputMuted: false
  property var outputDevices: []
  property var inputDevices: []
  property string defaultOutputDevice: ""
  property string defaultInputDevice: ""

  // ---------------------------------------------------------------- notificações
  property bool dndAvailable: true
  property bool dndEnabled: false

  // ---------------------------------------------------------------- telas
  property var monitors: []
  property bool brightnessAvailable: false
  property int brightness: 80
  property bool nightLightAvailable: true
  property bool nightLightEnabled: false

  // ---------------------------------------------------------------- bateria
  property bool batteryAvailable: false
  property int batteryPercent: 100
  property string batteryStatus: "Unknown"
  property bool powerProfileAvailable: false
  property string powerProfile: "balanced"
  property var powerProfiles: ["power-saver", "balanced", "performance"]
  property string batteryPowerDraw: ""
  property string batteryTimeEstimate: ""
  property bool batteryLimitAvailable: false
  property string batteryLimitMode: "off"

  // ---------------------------------------------------------------- tela bloqueada e idle
  property int idleScreensaver: 150
  property int idleLock: 300
  property bool stayAwake: false
  property bool screensaverEnabled: true
  property bool suspendEnabled: true

  // ---------------------------------------------------------------- aparência do Omarchy
  property var allThemes: []
  property string currentTheme: ""
  property var allFonts: []
  property string currentFont: ""
  property var allIconThemes: []
  property string currentIconTheme: ""
  property bool animationsEnabled: true
  property bool windowGapsEnabled: true

  // ---------------------------------------------------------------- helpers
  function logTestRun(argv) {
    console.log("POMAR_RUN " + JSON.stringify(argv))
  }

  function runDetached(argv) {
    if (bridge.testMode) {
      bridge.logTestRun(argv)
      return
    }
    Quickshell.execDetached(argv)
  }

  function clampNum(val, low, high, fallback) {
    var n = Number(val)
    if (!isFinite(n)) return fallback
    if (n < low) return low
    if (n > high) return high
    return n
  }

  function cleanDeviceName(raw) {
    return String(raw || "").replace(/[\x00-\x1f\x7f;]/g, "").trim()
  }

  function cleanToken(raw) {
    return String(raw || "").replace(/[\x00-\x1f\x7f;]/g, "").trim()
  }

  function luaQuote(raw) {
    var s = String(raw || "").replace(/[\x00-\x1f\x7f]/g, "")
    return "\"" + s.replace(/\\/g, "\\\\").replace(/"/g, "\\\"") + "\""
  }

  function runHyprApply(luaCode, batchCmd) {
    if (bridge.testMode) {
      bridge.logTestRun(["hyprctl", "--batch", batchCmd])
      return
    }
    // Omarchy 4.6 (Hyprland 0.57 Lua) aceita `hyprctl eval`; Hyprland legado aceita `hyprctl --batch keyword`.
    Quickshell.execDetached([
      "sh", "-c",
      "out=$(hyprctl eval \"$1\" 2>&1); rc=$?; if [ $rc -ne 0 ] || printf '%s' \"$out\" | grep -qiE \"unknown request|error|failed|can't work\"; then hyprctl --batch \"$2\" >/dev/null 2>&1 || true; fi",
      "_", luaCode, batchCmd
    ])
  }

  function loadTestFixtures() {
    bridge.userName = "Pomarchy User"
    bridge.hostName = "pomarchy"
    bridge.machineModel = "Workstation"
    bridge.cpuModel = "8-Core Processor"
    bridge.ramTotal = "16 GB"
    bridge.kernelVersion = "6.12.10-arch1-1"
    bridge.omarchyVersion = "4.6"
    bridge.diskSummary = "256 GB free of 512 GB"
    bridge.hyprlandVersion = "0.57.2"
    bridge.omarchyChannel = "stable"
    bridge.timezone = "UTC"
    bridge.updateAvailable = false
    bridge.defaultBrowser = "chrome"
    bridge.defaultTerminal = "foot"
    bridge.defaultEditor = "nvim"
    bridge.availableBrowsers = ["chrome", "chromium", "brave", "firefox", "zen"]
    bridge.availableTerminals = ["foot", "alacritty", "ghostty", "kitty"]
    bridge.availableEditors = ["nvim", "plain", "code", "cursor", "zed", "helix"]
    bridge.omarchyLanguage = "en"
    bridge.specsCopied = false
    bridge.systemInfoLoaded = true

    bridge.inputLoaded = true
    bridge.touchpadDevices = ["virtual-touchpad"]
    bridge.mouseDevices = ["wireless-mouse"]
    bridge.touchpadEnabled = true
    bridge.trackpadSensitivity = 0.4
    bridge.trackpadScrollFactor = 0.6
    bridge.trackpadNaturalScroll = true
    bridge.trackpadTapToClick = true
    bridge.trackpadClickfinger = true
    bridge.trackpadDisableWhileTyping = true
    bridge.trackpadDrag3fg = false
    bridge.trackpadAccelProfile = "adaptive"
    bridge.mouseSensitivity = 0.0
    bridge.mouseAccelProfile = "adaptive"
    bridge.mouseNaturalScroll = false
    bridge.mouseLeftHanded = false
    bridge.mouseScrollFactor = 1.0
    bridge.mouseFollowMouse = true
    bridge.kbLayout = "us"
    bridge.kbVariant = ""
    bridge.kbRepeatRate = 40
    bridge.kbRepeatDelay = 250
    bridge.kbNumlock = false
    bridge.kbdBacklightAvailable = true
    bridge.kbdBacklight = 50

    bridge.wifiAvailable = true
    bridge.wifiEnabled = true
    bridge.wifiCurrentSsid = "Pomar Wi-Fi"
    bridge.wifiError = ""
    bridge.wifiIp = "192.0.2.42"
    bridge.wifiGateway = "192.0.2.1"
    bridge.wifiDns = "1.1.1.1, 8.8.8.8"
    bridge.wifiDevice = "wlan0"
    bridge.wifiNetworks = [
      { ssid: "Pomar Wi-Fi", signal: 92, security: "WPA3", active: true, saved: true },
      { ssid: "Office 5G", signal: 74, security: "WPA2", active: false, saved: true },
      { ssid: "Guest", signal: 51, security: "WPA2", active: false, saved: false }
    ]

    bridge.btAvailable = true
    bridge.btEnabled = true
    bridge.btError = ""
    bridge.btScanning = false
    bridge.btDevices = [
      { mac: "02:00:00:00:00:01", name: "Wireless Headphones", connected: true, paired: true },
      { mac: "02:00:00:00:00:02", name: "Wireless Trackpad", connected: true, paired: true },
      { mac: "02:00:00:00:00:03", name: "Mechanical Keyboard", connected: false, paired: true }
    ]
    bridge.btDiscovered = [
      { mac: "02:00:00:00:00:04", name: "Studio Headphones" }
    ]

    bridge.audioAvailable = true
    bridge.outputVolume = 72
    bridge.outputMuted = false
    bridge.inputVolume = 64
    bridge.inputMuted = false
    bridge.defaultOutputDevice = "alsa_output.builtin"
    bridge.defaultInputDevice = "alsa_input.builtin"
    bridge.outputDevices = [
      { name: "alsa_output.builtin", description: "Built-in Speakers", isDefault: true },
      { name: "bluez_output.headphones", description: "Wireless Headphones", isDefault: false }
    ]
    bridge.inputDevices = [
      { name: "alsa_input.builtin", description: "Internal Microphone", isDefault: true }
    ]

    bridge.dndAvailable = true
    bridge.dndEnabled = false

    bridge.monitors = [
      {
        name: "eDP-1",
        description: "Built-in Display",
        width: 2880,
        height: 1800,
        refreshRate: 60,
        scale: 2,
        focused: true,
        disabled: false,
        transform: 0,
        currentMode: "2880x1800@60",
        availableModes: ["2880x1800@60", "2560x1600@60", "1920x1200@60"]
      }
    ]
    bridge.brightnessAvailable = true
    bridge.brightness = 80
    bridge.nightLightAvailable = true
    bridge.nightLightEnabled = false

    bridge.batteryAvailable = true
    bridge.batteryPercent = 84
    bridge.batteryStatus = "Discharging"
    bridge.batteryPowerDraw = "8.4 W"
    bridge.batteryTimeEstimate = "5h 12m"
    bridge.batteryLimitAvailable = true
    bridge.batteryLimitMode = "on"
    bridge.powerProfileAvailable = true
    bridge.powerProfile = "balanced"
    bridge.powerProfiles = ["power-saver", "balanced", "performance"]

    bridge.idleScreensaver = 150
    bridge.idleLock = 300
    bridge.stayAwake = false
    bridge.screensaverEnabled = true
    bridge.suspendEnabled = true

    bridge.allThemes = ["Pomarchy", "Pomarchy Escuro", "Tokyo Night", "Catppuccin", "Gruvbox"]
    bridge.currentTheme = "Pomarchy"
    bridge.allFonts = ["JetBrainsMono Nerd Font", "CaskaydiaMono Nerd Font", "FiraCode Nerd Font"]
    bridge.currentFont = "JetBrainsMono Nerd Font"
    bridge.allIconThemes = ["Papercraft", "Original"]
    bridge.currentIconTheme = "Papercraft"
    bridge.animationsEnabled = true
    bridge.windowGapsEnabled = true
  }

  Component.onCompleted: {
    if (bridge.testMode) bridge.loadTestFixtures()
  }

  // ---------------------------------------------------------------- dispatcher sob demanda
  function refreshSystemInfo() {
    if (bridge.testMode) return
    if (!sysInfoProc.running) sysInfoProc.running = true
    bridge.refreshDefaults()
    if (!bridge.updateCheckDone && !updateCheckProc.running) {
      bridge.updateCheckDone = true
      updateCheckProc.running = true
    }
  }

  function refreshDefaults() {
    if (bridge.testMode) return
    if (!defaultsProc.running) defaultsProc.running = true
  }

  function refreshForPage(pageId) {
    if (bridge.testMode) return
    if (!bridge.systemInfoLoaded) bridge.refreshSystemInfo()
    switch (pageId) {
    case "wifi": bridge.refreshWifi(false); break
    case "bluetooth": bridge.refreshBluetooth(); break
    case "som": bridge.refreshAudio(); break
    case "notificacoes": bridge.refreshNotifications(); break
    case "telas": bridge.refreshDisplays(); break
    case "bateria":
      bridge.refreshBattery()
      bridge.refreshLock()
      break
    case "bloqueio": bridge.refreshLock(); break
    case "mouse":
    case "trackpad":
    case "teclado":
      bridge.refreshInput()
      break
    case "aparencia":
      bridge.refreshAppearance()
      break
    case "geral":
      bridge.refreshSystemInfo()
      bridge.refreshDisplays()
      bridge.refreshAudio()
      bridge.refreshAppearance()
      break
    case "sobre":
      bridge.refreshSystemInfo()
      bridge.refreshDisplays()
      bridge.refreshAudio()
      break
    }
  }

  // ---------------------------------------------------------------- 1. hardware, perfil e apps padrão
  function setDefaultBrowser(name) {
    var clean = bridge.cleanToken(name)
    if (!clean) return
    bridge.defaultBrowser = clean
    bridge.runDetached(["omarchy-default-browser", clean])
    if (!bridge.testMode) defaultsRecheck.restart()
  }

  function setDefaultTerminal(name) {
    var clean = bridge.cleanToken(name)
    if (!clean) return
    bridge.defaultTerminal = clean
    bridge.runDetached(["omarchy-default-terminal", clean])
    if (!bridge.testMode) defaultsRecheck.restart()
  }

  function setDefaultEditor(name) {
    var clean = bridge.cleanToken(name)
    if (!clean) return
    bridge.defaultEditor = clean
    bridge.runDetached(["omarchy-default-editor", clean])
    if (!bridge.testMode) defaultsRecheck.restart()
  }

  function setOmarchyLanguage(lang) {
    var clean = bridge.cleanToken(lang)
    if (!clean) return
    bridge.omarchyLanguage = clean
    bridge.runDetached(["omarchy-language", clean])
    if (!bridge.testMode) defaultsRecheck.restart()
  }

  function openTimezoneMenu() {
    bridge.runDetached(["omarchy-menu-timezone"])
  }

  function openSystemUpdate() {
    bridge.runDetached(["omarchy-launch-floating-terminal-with-presentation", "omarchy-update"])
  }

  function copySpecs() {
    var lines = []
    var header = "Pomarchy OS"
    if (bridge.omarchyVersion) header += " / Omarchy " + bridge.omarchyVersion
    if (bridge.omarchyChannel) header += " (" + bridge.omarchyChannel + ")"
    lines.push(header)
    if (bridge.hostName) lines.push("Host: " + bridge.hostName)
    if (bridge.machineModel) lines.push("Model: " + bridge.machineModel)
    if (bridge.cpuModel) lines.push("CPU: " + bridge.cpuModel)
    if (bridge.ramTotal) lines.push("Memory: " + bridge.ramTotal)
    if (bridge.diskSummary) lines.push("Storage: " + bridge.diskSummary)
    if (bridge.hyprlandVersion) lines.push("Hyprland: " + bridge.hyprlandVersion)
    if (bridge.kernelVersion) lines.push("Kernel: " + bridge.kernelVersion)
    var payload = lines.join("\n") + "\n"
    bridge.specsCopied = true
    specsCopiedTimer.restart()
    if (bridge.testMode) {
      bridge.logTestRun(["wl-copy", payload])
      return
    }
    Quickshell.execDetached(["wl-copy", "--", payload])
  }

  Timer {
    id: specsCopiedTimer
    interval: 2200
    onTriggered: bridge.specsCopied = false
  }

  Timer {
    id: defaultsRecheck
    interval: 900
    onTriggered: if (!bridge.testMode) bridge.refreshDefaults()
  }

  readonly property string sysInfoScript: [
    "import json, os, pwd, platform, re, shutil, socket, subprocess",
    "def read_one(p):",
    "  try:",
    "    with open(p, 'r', encoding='utf-8', errors='ignore') as f: return f.read().strip()",
    "  except OSError: return ''",
    "def run_out(cmd, timeout=2):",
    "  if not shutil.which(cmd[0]): return ''",
    "  try:",
    "    r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)",
    "    return r.stdout.strip() if r.returncode == 0 else ''",
    "  except Exception: return ''",
    "home = os.environ.get('HOME', '')",
    "cfg_home = os.environ.get('XDG_CONFIG_HOME') or os.path.join(home, '.config')",
    "pw = None",
    "try: pw = pwd.getpwuid(os.getuid())",
    "except KeyError: pass",
    "gecos = (pw.pw_gecos.split(',')[0].strip() if pw and pw.pw_gecos else '')",
    "if not gecos:",
    "  gecos = run_out(['git', 'config', '--global', '--get', 'user.name'], 1)",
    "raw_name = (pw.pw_name if pw else os.environ.get('USER', 'User'))",
    "uname = gecos or (raw_name[:1].upper() + raw_name[1:])",
    "product = read_one('/sys/devices/virtual/dmi/id/product_name')",
    "vendor = read_one('/sys/devices/virtual/dmi/id/sys_vendor')",
    "if product.lower() in ('system product name', 'to be filled by o.e.m.', 'default string'): product = ''",
    "if vendor and product and vendor.split()[0].lower() not in product.lower():",
    "  if vendor.split()[0].lower() in ('dell', 'lenovo', 'apple', 'hp', 'asus', 'acer', 'framework'):",
    "    product = vendor.split()[0] + ' ' + product",
    "cpu = ''",
    "try:",
    "  with open('/proc/cpuinfo', 'r', encoding='utf-8', errors='ignore') as f:",
    "    for line in f:",
    "      if line.startswith('model name'):",
    "        cpu = line.split(':', 1)[1].strip()",
    "        break",
    "except OSError: pass",
    "ram = ''",
    "try:",
    "  with open('/proc/meminfo', 'r', encoding='utf-8', errors='ignore') as f:",
    "    for line in f:",
    "      if line.startswith('MemTotal:'):",
    "        kb = int(line.split()[1])",
    "        gb = round(kb / (1024 * 1024))",
    "        ram = f'{gb} GB'",
    "        break",
    "except (OSError, ValueError): pass",
    "lang_raw = read_one(os.path.join(cfg_home, 'omarchy', 'language')) or os.environ.get('LANG', '')",
    "is_pt = lang_raw.lower().startswith('pt')",
    "disk_summary = ''",
    "try:",
    "  du = shutil.disk_usage('/')",
    "  free_gb = round(du.free / (1024 ** 3))",
    "  total_gb = round(du.total / (1024 ** 3))",
    "  disk_summary = f'{free_gb} GB livres de {total_gb} GB' if is_pt else f'{free_gb} GB free of {total_gb} GB'",
    "except OSError: pass",
    "om_ver = run_out(['omarchy-version'], 2)",
    "om_chan = run_out(['omarchy-channel-current'], 2) or 'stable'",
    "hypr_ver = ''",
    "hv_out = run_out(['hyprctl', 'version'], 2)",
    "if hv_out:",
    "  m = re.search(r'Hyprland\\s+([0-9][^\\s,]*)', hv_out)",
    "  hypr_ver = m.group(1) if m else hv_out.splitlines()[0].strip()",
    "tz = run_out(['timedatectl', 'show', '--property=Timezone', '--value'], 2)",
    "if not tz:",
    "  tz = read_one('/etc/timezone')",
    "if not tz and os.path.islink('/etc/localtime'):",
    "  rp = os.path.realpath('/etc/localtime')",
    "  if '/zoneinfo/' in rp: tz = rp.split('/zoneinfo/', 1)[1]",
    "print(json.dumps({",
    "  'userName': uname, 'hostName': socket.gethostname(), 'machineModel': product,",
    "  'cpuModel': cpu, 'ramTotal': ram, 'kernelVersion': platform.release(),",
    "  'omarchyVersion': om_ver, 'diskSummary': disk_summary,",
    "  'hyprlandVersion': hypr_ver, 'omarchyChannel': om_chan, 'timezone': tz",
    "}))"
  ].join("\n")

  Process {
    id: sysInfoProc
    command: ["python3", "-c", bridge.sysInfoScript]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(text || "{}"))
          if (d.userName) bridge.userName = String(d.userName)
          if (d.hostName !== undefined) bridge.hostName = String(d.hostName)
          if (d.machineModel !== undefined) bridge.machineModel = String(d.machineModel)
          if (d.cpuModel !== undefined) bridge.cpuModel = String(d.cpuModel)
          if (d.ramTotal !== undefined) bridge.ramTotal = String(d.ramTotal)
          if (d.kernelVersion !== undefined) bridge.kernelVersion = String(d.kernelVersion)
          if (d.omarchyVersion !== undefined) bridge.omarchyVersion = String(d.omarchyVersion)
          if (d.diskSummary !== undefined) bridge.diskSummary = String(d.diskSummary)
          if (d.hyprlandVersion !== undefined) bridge.hyprlandVersion = String(d.hyprlandVersion)
          if (d.omarchyChannel !== undefined) bridge.omarchyChannel = String(d.omarchyChannel)
          if (d.timezone !== undefined) bridge.timezone = String(d.timezone)
          bridge.systemInfoLoaded = true
        } catch (e) {}
      }
    }
  }

  readonly property string updateCheckScript: [
    "import json, shutil, subprocess",
    "avail = False",
    "if shutil.which('omarchy-update-available'):",
    "  try:",
    "    r = subprocess.run(['omarchy-update-available'], capture_output=True, text=True, timeout=12)",
    "    avail = (r.returncode == 0)",
    "  except Exception: avail = False",
    "print(json.dumps({'updateAvailable': avail}))"
  ].join("\n")

  Process {
    id: updateCheckProc
    command: ["python3", "-c", bridge.updateCheckScript]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(text || "{}"))
          bridge.updateAvailable = d.updateAvailable === true
        } catch (e) {}
      }
    }
  }

  readonly property string defaultsScript: [
    "import json, os, re, shutil, subprocess",
    "def read_one(p):",
    "  try:",
    "    with open(p, 'r', encoding='utf-8', errors='ignore') as f: return f.read().strip()",
    "  except OSError: return ''",
    "def run_out(cmd, timeout=2):",
    "  if not shutil.which(cmd[0]): return ''",
    "  try:",
    "    r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)",
    "    return r.stdout.strip() if r.returncode == 0 else ''",
    "  except Exception: return ''",
    "def map_browser(raw):",
    "  s = (raw or '').strip().lower()",
    "  if 'chromium' in s: return 'chromium'",
    "  if 'chrome' in s: return 'chrome'",
    "  if 'brave' in s: return 'brave'",
    "  if 'firefox' in s: return 'firefox'",
    "  if 'zen' in s: return 'zen'",
    "  if 'edge' in s: return 'edge'",
    "  return s",
    "def map_terminal(raw):",
    "  s = (raw or '').strip().lower()",
    "  for k in ('foot', 'alacritty', 'ghostty', 'kitty'):",
    "    if k in s: return k",
    "  return s",
    "def map_editor(raw):",
    "  s = (raw or '').strip().lower()",
    "  if s == 'zeditor': return 'zed'",
    "  if s in ('subl', 'sublime_text'): return 'sublime_text'",
    "  for k in ('nvim', 'plain', 'code', 'cursor', 'zed', 'helix', 'vim', 'emacs'):",
    "    if s == k or s.endswith('/' + k): return k",
    "  return s",
    "home = os.environ.get('HOME', '')",
    "cfg_home = os.environ.get('XDG_CONFIG_HOME') or os.path.join(home, '.config')",
    "state_home = os.environ.get('XDG_STATE_HOME') or os.path.join(home, '.local', 'state')",
    "browser = map_browser(run_out(['omarchy-default-browser'], 2))",
    "if not browser:",
    "  browser = map_browser(read_one(os.path.join(cfg_home, 'omarchy', 'default', 'browser')))",
    "if not browser:",
    "  browser = map_browser(run_out(['xdg-settings', 'get', 'default-web-browser'], 2))",
    "terminal = map_terminal(run_out(['omarchy-default-terminal'], 2))",
    "if not terminal:",
    "  tlist = read_one(os.path.join(cfg_home, 'xdg-terminals.list'))",
    "  for line in tlist.splitlines():",
    "    line = line.strip()",
    "    if line and not line.startswith('#'):",
    "      terminal = map_terminal(line); break",
    "if not terminal:",
    "  terminal = map_terminal(run_out(['xdg-terminal-exec', '--print-id'], 2))",
    "editor = map_editor(run_out(['omarchy-default-editor'], 2))",
    "if not editor:",
    "  editor = map_editor(read_one(os.path.join(state_home, 'omarchy', 'defaults', 'editor')))",
    "if not editor:",
    "  uwsm = read_one(os.path.join(cfg_home, 'uwsm', 'default'))",
    "  m = re.search(r'EDITOR=([^#\\s]+)', uwsm)",
    "  raw_ed = m.group(1).strip(chr(34) + chr(39)) if m else os.environ.get('EDITOR', '')",
    "  editor = map_editor(raw_ed)",
    "om_lang = read_one(os.path.join(cfg_home, 'omarchy', 'language'))",
    "if om_lang: om_lang = om_lang.splitlines()[0].strip()",
    "else: om_lang = run_out(['omarchy-language'], 2)",
    "print(json.dumps({",
    "  'browser': browser, 'terminal': terminal, 'editor': editor, 'language': om_lang",
    "}))"
  ].join("\n")

  Process {
    id: defaultsProc
    command: ["python3", "-c", bridge.defaultsScript]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(text || "{}"))
          if (d.browser !== undefined) bridge.defaultBrowser = String(d.browser)
          if (d.terminal !== undefined) bridge.defaultTerminal = String(d.terminal)
          if (d.editor !== undefined) bridge.defaultEditor = String(d.editor)
          if (d.language !== undefined) bridge.omarchyLanguage = String(d.language)
        } catch (e) {}
      }
    }
  }

  // ---------------------------------------------------------------- 2. entrada ao vivo (trackpad, mouse, teclado)
  property var pendingTrackpadApply: null
  property var pendingMouseApply: null
  property var pendingKeyboardApply: null
  property int pendingKbdBacklight: -1

  function refreshInput() {
    if (bridge.testMode) return
    if (!inputProc.running) inputProc.running = true
  }

  function setTouchpadEnabled(enabled) {
    var on = !!enabled
    bridge.touchpadEnabled = on
    if (bridge.testMode) {
      bridge.logTestRun(["omarchy-toggle-touchpad", on ? "on" : "off"])
      return
    }
    var devs = Array.isArray(bridge.touchpadDevices) ? bridge.touchpadDevices : []
    var luaParts = []
    var batchParts = []
    for (var i = 0; i < devs.length; i++) {
      var dev = bridge.cleanDeviceName(devs[i])
      if (!dev) continue
      luaParts.push("pcall(hl.device, { name = " + bridge.luaQuote(dev) + ", enabled = " + (on ? "true" : "false") + " })")
      batchParts.push("keyword device[" + dev + "]:enabled " + (on ? "true" : "false"))
    }
    var action = on ? "on" : "off"
    var luaFallback = luaParts.join("; ")
    var batchFallback = batchParts.join("; ")
    Quickshell.execDetached([
      "sh", "-c",
      "if command -v omarchy-toggle-touchpad >/dev/null 2>&1; then omarchy-toggle-touchpad \"$1\"; elif [ -n \"$2\" ]; then hyprctl eval \"$2\" >/dev/null 2>&1 || hyprctl --batch \"$3\" >/dev/null 2>&1; fi",
      "_", action, luaFallback, batchFallback
    ])
    inputRecheck.restart()
  }

  function applyTrackpad(patch) {
    var p = patch && typeof patch === "object" ? patch : ({})
    if ("sensitivity" in p) bridge.trackpadSensitivity = Math.round(bridge.clampNum(p.sensitivity, -1.0, 1.0, bridge.trackpadSensitivity) * 100) / 100
    if ("scrollFactor" in p) bridge.trackpadScrollFactor = Math.round(bridge.clampNum(p.scrollFactor, 0.2, 2.5, bridge.trackpadScrollFactor) * 100) / 100
    if ("naturalScroll" in p) bridge.trackpadNaturalScroll = p.naturalScroll === true
    if ("tapToClick" in p) bridge.trackpadTapToClick = p.tapToClick === true
    if ("clickfinger" in p) bridge.trackpadClickfinger = p.clickfinger === true
    if ("disableWhileTyping" in p) bridge.trackpadDisableWhileTyping = p.disableWhileTyping === true
    if ("drag3fg" in p) bridge.trackpadDrag3fg = p.drag3fg === true
    if ("accelProfile" in p) bridge.trackpadAccelProfile = p.accelProfile === "flat" ? "flat" : "adaptive"

    var nat = bridge.trackpadNaturalScroll ? "true" : "false"
    var tap = bridge.trackpadTapToClick ? "true" : "false"
    var clk = bridge.trackpadClickfinger ? "true" : "false"
    var dwt = bridge.trackpadDisableWhileTyping ? "true" : "false"
    var d3 = bridge.trackpadDrag3fg ? "1" : "0"
    var sf = bridge.trackpadScrollFactor.toFixed(2)
    var sens = bridge.trackpadSensitivity.toFixed(2)
    var accel = bridge.trackpadAccelProfile === "flat" ? "flat" : "adaptive"
    var applyGlobalSens = ("mouseCustomized" in p) ? !p.mouseCustomized : !bridge.mouseCustomized

    var batch = [
      "keyword input:touchpad:natural_scroll " + nat,
      "keyword input:touchpad:tap-to-click " + tap,
      "keyword input:touchpad:clickfinger_behavior " + clk,
      "keyword input:touchpad:disable_while_typing " + dwt,
      "keyword input:touchpad:scroll_factor " + sf,
      "keyword input:touchpad:drag_3fg " + d3
    ]
    var inputFields = [
      "touchpad = { natural_scroll = " + nat
        + ", tap_to_click = " + tap
        + ", clickfinger_behavior = " + clk
        + ", disable_while_typing = " + dwt
        + ", scroll_factor = " + sf
        + ", drag_3fg = " + d3 + " }"
    ]
    if (applyGlobalSens) {
      batch.push("keyword input:sensitivity " + sens)
      batch.push("keyword input:accel_profile " + accel)
      inputFields.push("sensitivity = " + sens)
      inputFields.push("accel_profile = " + bridge.luaQuote(accel))
    }

    var luaParts = ["pcall(hl.config, { input = { " + inputFields.join(", ") + " } })"]
    var devs = Array.isArray(bridge.touchpadDevices) ? bridge.touchpadDevices : []
    for (var i = 0; i < devs.length; i++) {
      var dev = bridge.cleanDeviceName(devs[i])
      if (!dev) continue
      batch.push("keyword device[" + dev + "]:natural_scroll " + nat)
      batch.push("keyword device[" + dev + "]:tap-to-click " + tap)
      batch.push("keyword device[" + dev + "]:clickfinger_behavior " + clk)
      batch.push("keyword device[" + dev + "]:disable_while_typing " + dwt)
      batch.push("keyword device[" + dev + "]:scroll_factor " + sf)
      batch.push("keyword device[" + dev + "]:sensitivity " + sens)
      batch.push("keyword device[" + dev + "]:accel_profile " + accel)
      luaParts.push(
        "pcall(hl.device, { name = " + bridge.luaQuote(dev)
        + ", natural_scroll = " + nat
        + ", tap_to_click = " + tap
        + ", clickfinger_behavior = " + clk
        + ", disable_while_typing = " + dwt
        + ", scroll_factor = " + sf
        + ", sensitivity = " + sens
        + ", accel_profile = " + bridge.luaQuote(accel) + " })"
      )
    }

    var batchCmd = batch.join("; ")
    var luaCode = luaParts.join("; ")
    if (bridge.testMode) {
      bridge.logTestRun(["hyprctl", "--batch", batchCmd])
      return
    }
    bridge.pendingTrackpadApply = { lua: luaCode, batch: batchCmd }
    trackpadApplyTimer.restart()
  }

  function applyMouse(patch) {
    var p = patch && typeof patch === "object" ? patch : ({})
    if ("sensitivity" in p) bridge.mouseSensitivity = Math.round(bridge.clampNum(p.sensitivity, -1.0, 1.0, bridge.mouseSensitivity) * 100) / 100
    if ("accelProfile" in p) bridge.mouseAccelProfile = p.accelProfile === "flat" ? "flat" : "adaptive"
    if ("naturalScroll" in p) bridge.mouseNaturalScroll = p.naturalScroll === true
    if ("leftHanded" in p) bridge.mouseLeftHanded = p.leftHanded === true
    if ("scrollFactor" in p) bridge.mouseScrollFactor = Math.round(bridge.clampNum(p.scrollFactor, 0.2, 3.0, bridge.mouseScrollFactor) * 100) / 100
    if ("followMouse" in p) bridge.mouseFollowMouse = p.followMouse !== false

    var sens = bridge.mouseSensitivity.toFixed(2)
    var accel = bridge.mouseAccelProfile === "flat" ? "flat" : "adaptive"
    var nat = bridge.mouseNaturalScroll ? "true" : "false"
    var left = bridge.mouseLeftHanded ? "true" : "false"
    var sf = bridge.mouseScrollFactor.toFixed(2)
    var fm = bridge.mouseFollowMouse ? "1" : "2"

    var batch = [
      "keyword input:sensitivity " + sens,
      "keyword input:accel_profile " + accel,
      "keyword input:natural_scroll " + nat,
      "keyword input:left_handed " + left,
      "keyword input:scroll_factor " + sf,
      "keyword input:follow_mouse " + fm
    ]
    var luaParts = [
      "pcall(hl.config, { input = { sensitivity = " + sens
      + ", accel_profile = " + bridge.luaQuote(accel)
      + ", natural_scroll = " + nat
      + ", left_handed = " + left
      + ", scroll_factor = " + sf
      + ", follow_mouse = " + fm + " } })"
    ]

    var devs = Array.isArray(bridge.mouseDevices) ? bridge.mouseDevices : []
    for (var i = 0; i < devs.length; i++) {
      var dev = bridge.cleanDeviceName(devs[i])
      if (!dev) continue
      batch.push("keyword device[" + dev + "]:sensitivity " + sens)
      batch.push("keyword device[" + dev + "]:accel_profile " + accel)
      batch.push("keyword device[" + dev + "]:natural_scroll " + nat)
      batch.push("keyword device[" + dev + "]:left_handed " + left)
      batch.push("keyword device[" + dev + "]:scroll_factor " + sf)
      luaParts.push(
        "pcall(hl.device, { name = " + bridge.luaQuote(dev)
        + ", sensitivity = " + sens
        + ", accel_profile = " + bridge.luaQuote(accel)
        + ", natural_scroll = " + nat
        + ", left_handed = " + left
        + ", scroll_factor = " + sf + " })"
      )
    }

    var batchCmd = batch.join("; ")
    var luaCode = luaParts.join("; ")
    if (bridge.testMode) {
      bridge.logTestRun(["hyprctl", "--batch", batchCmd])
      return
    }
    bridge.pendingMouseApply = { lua: luaCode, batch: batchCmd }
    mouseApplyTimer.restart()
  }

  function applyKeyboard(patch) {
    var p = patch && typeof patch === "object" ? patch : ({})
    if ("layout" in p) bridge.kbLayout = bridge.cleanToken(p.layout)
    if ("variant" in p) bridge.kbVariant = bridge.cleanToken(p.variant)
    if ("repeatRate" in p) bridge.kbRepeatRate = Math.round(bridge.clampNum(p.repeatRate, 15, 80, bridge.kbRepeatRate))
    if ("repeatDelay" in p) bridge.kbRepeatDelay = Math.round(bridge.clampNum(p.repeatDelay, 150, 600, bridge.kbRepeatDelay))
    if ("numlock" in p) bridge.kbNumlock = p.numlock === true

    var lay = bridge.cleanToken(bridge.kbLayout)
    var variant = bridge.cleanToken(bridge.kbVariant)
    var rate = String(bridge.kbRepeatRate)
    var delay = String(bridge.kbRepeatDelay)
    var numlock = bridge.kbNumlock ? "true" : "false"

    var batch = []
    var luaFields = []
    if (lay) {
      batch.push("keyword input:kb_layout " + lay)
      luaFields.push("kb_layout = " + bridge.luaQuote(lay))
    }
    batch.push("keyword input:kb_variant " + variant)
    luaFields.push("kb_variant = " + bridge.luaQuote(variant))
    batch.push("keyword input:repeat_rate " + rate)
    luaFields.push("repeat_rate = " + rate)
    batch.push("keyword input:repeat_delay " + delay)
    luaFields.push("repeat_delay = " + delay)
    batch.push("keyword input:numlock_by_default " + numlock)
    luaFields.push("numlock_by_default = " + numlock)

    var batchCmd = batch.join("; ")
    var luaCode = "pcall(hl.config, { input = { " + luaFields.join(", ") + " } })"
    if (bridge.testMode) {
      bridge.logTestRun(["hyprctl", "--batch", batchCmd])
      return
    }
    bridge.pendingKeyboardApply = { lua: luaCode, batch: batchCmd }
    keyboardApplyTimer.restart()
  }

  function setKbdBacklight(pct) {
    var clamped = Math.max(0, Math.min(100, Math.round(Number(pct) || 0)))
    bridge.kbdBacklight = clamped
    if (bridge.testMode) {
      bridge.logTestRun(["brightnessctl", "-d", "*kbd_backlight*", "set", clamped + "%"])
      return
    }
    bridge.pendingKbdBacklight = clamped
    kbdBacklightTimer.restart()
  }

  function openKeyboardSetup() {
    bridge.runDetached(["omarchy-setup-keyboard"])
  }

  Timer {
    id: trackpadApplyTimer
    interval: 60
    onTriggered: {
      if (bridge.testMode || !bridge.pendingTrackpadApply) return
      var job = bridge.pendingTrackpadApply
      bridge.pendingTrackpadApply = null
      bridge.runHyprApply(job.lua, job.batch)
    }
  }

  Timer {
    id: mouseApplyTimer
    interval: 60
    onTriggered: {
      if (bridge.testMode || !bridge.pendingMouseApply) return
      var job = bridge.pendingMouseApply
      bridge.pendingMouseApply = null
      bridge.runHyprApply(job.lua, job.batch)
    }
  }

  Timer {
    id: keyboardApplyTimer
    interval: 60
    onTriggered: {
      if (bridge.testMode || !bridge.pendingKeyboardApply) return
      var job = bridge.pendingKeyboardApply
      bridge.pendingKeyboardApply = null
      bridge.runHyprApply(job.lua, job.batch)
    }
  }

  Timer {
    id: kbdBacklightTimer
    interval: 60
    onTriggered: {
      if (bridge.testMode || bridge.pendingKbdBacklight < 0) return
      var v = bridge.pendingKbdBacklight + "%"
      bridge.pendingKbdBacklight = -1
      Quickshell.execDetached(["brightnessctl", "-d", "*kbd_backlight*", "set", v])
    }
  }

  Timer {
    id: inputRecheck
    interval: 500
    onTriggered: if (!bridge.testMode) bridge.refreshInput()
  }

  readonly property string inputScript: [
    "import json, os, shutil, subprocess",
    "home = os.environ.get('HOME', '')",
    "cfg_dir = os.environ.get('POMAR_CONFIG_DIR') or os.path.join(home, '.config', 'pomar')",
    "saved = {}",
    "try:",
    "  with open(os.path.join(cfg_dir, 'settings.json'), 'r', encoding='utf-8') as f:",
    "    raw = json.load(f)",
    "    if isinstance(raw, dict): saved = raw",
    "except Exception: pass",
    "tp_saved = saved.get('trackpad') if isinstance(saved.get('trackpad'), dict) else {}",
    "ms_saved = saved.get('mouse') if isinstance(saved.get('mouse'), dict) else {}",
    "tp_devs, ms_devs = [], []",
    "tp_scroll_dev = None",
    "kb_layout_dev, kb_variant_dev = '', ''",
    "hw_tp = ''",
    "if shutil.which('omarchy-hw-touchpad'):",
    "  try:",
    "    r = subprocess.run(['omarchy-hw-touchpad'], capture_output=True, text=True, timeout=2)",
    "    if r.returncode == 0: hw_tp = r.stdout.strip()",
    "  except Exception: pass",
    "if shutil.which('hyprctl'):",
    "  try:",
    "    r = subprocess.run(['hyprctl', 'devices', '-j'], capture_output=True, text=True, timeout=3)",
    "    if r.returncode == 0:",
    "      data = json.loads(r.stdout)",
    "      for m in data.get('mice', []):",
    "        name = str(m.get('name', '')).strip()",
    "        if not name: continue",
    "        low = name.lower()",
    "        if 'touchpad' in low or 'trackpad' in low or (hw_tp and name == hw_tp):",
    "          if name not in tp_devs: tp_devs.append(name)",
    "          sf = m.get('scrollFactor')",
    "          if isinstance(sf, (int, float)) and sf > 0 and tp_scroll_dev is None:",
    "            tp_scroll_dev = float(sf)",
    "        else:",
    "          if name not in ms_devs: ms_devs.append(name)",
    "      kbs = data.get('keyboards', [])",
    "      main_kb = next((k for k in kbs if k.get('main')), kbs[0] if kbs else None)",
    "      if main_kb:",
    "        kb_layout_dev = str(main_kb.get('layout', '')).strip()",
    "        kb_variant_dev = str(main_kb.get('variant', '')).strip()",
    "  except Exception: pass",
    "opts = {}",
    "opt_names = [",
    "  'input:sensitivity', 'input:accel_profile', 'input:natural_scroll',",
    "  'input:left_handed', 'input:scroll_factor', 'input:follow_mouse',",
    "  'input:kb_layout', 'input:kb_variant', 'input:repeat_rate',",
    "  'input:repeat_delay', 'input:numlock_by_default',",
    "  'input:touchpad:natural_scroll', 'input:touchpad:tap-to-click',",
    "  'input:touchpad:clickfinger_behavior', 'input:touchpad:disable_while_typing',",
    "  'input:touchpad:scroll_factor', 'input:touchpad:drag_3fg'",
    "]",
    "if shutil.which('hyprctl'):",
    "  try:",
    "    batch = ' ; '.join('j/getoption ' + o for o in opt_names)",
    "    r = subprocess.run(['hyprctl', '--batch', batch], capture_output=True, text=True, timeout=3)",
    "    dec = json.JSONDecoder()",
    "    buf = r.stdout or ''",
    "    pos = 0",
    "    while pos < len(buf):",
    "      idx = buf.find('{', pos)",
    "      if idx < 0: break",
    "      try:",
    "        obj, end = dec.raw_decode(buf, idx)",
    "        if isinstance(obj, dict) and 'option' in obj: opts[obj['option']] = obj",
    "        pos = end",
    "      except ValueError:",
    "        pos = idx + 1",
    "  except Exception: pass",
    "def opt_bool(k, fb):",
    "  o = opts.get(k)",
    "  if not o: return fb",
    "  if 'bool' in o: return bool(o['bool'])",
    "  if 'int' in o: return bool(o['int'])",
    "  return fb",
    "def opt_float(k, fb):",
    "  o = opts.get(k)",
    "  if not o: return fb",
    "  if 'float' in o: return float(o['float'])",
    "  if 'int' in o: return float(o['int'])",
    "  return fb",
    "def opt_int(k, fb):",
    "  o = opts.get(k)",
    "  if not o: return fb",
    "  if 'int' in o: return int(o['int'])",
    "  return fb",
    "def opt_str(k, fb):",
    "  o = opts.get(k)",
    "  if not o: return fb",
    "  s = str(o.get('str', '')).strip()",
    "  if not s or s == '[[EMPTY]]': return fb",
    "  return s",
    "disabled_file = os.path.join(home, '.local/state/omarchy/toggles/hypr/touchpad-disabled-name')",
    "tp_enabled = True",
    "try:",
    "  if os.path.isfile(disabled_file) and open(disabled_file, 'r', encoding='utf-8').read().strip():",
    "    tp_enabled = False",
    "except OSError: pass",
    "global_sens = round(opt_float('input:sensitivity', 0.0), 2)",
    "global_accel = 'flat' if opt_str('input:accel_profile', 'adaptive') == 'flat' else 'adaptive'",
    "tp_sens = round(float(tp_saved['sensitivity']), 2) if tp_saved.get('customized') and isinstance(tp_saved.get('sensitivity'), (int, float)) else global_sens",
    "tp_accel = ('flat' if tp_saved.get('accelProfile') == 'flat' else 'adaptive') if tp_saved.get('customized') else global_accel",
    "tp_scroll_opt = opt_float('input:touchpad:scroll_factor', 0.6)",
    "if tp_saved.get('customized') and isinstance(tp_saved.get('scrollFactor'), (int, float)):",
    "  tp_scroll = round(float(tp_saved['scrollFactor']), 2)",
    "elif tp_scroll_dev is not None:",
    "  tp_scroll = round(tp_scroll_dev, 2)",
    "else:",
    "  tp_scroll = round(tp_scroll_opt, 2)",
    "ms_sens = round(float(ms_saved['sensitivity']), 2) if ms_saved.get('customized') and isinstance(ms_saved.get('sensitivity'), (int, float)) else global_sens",
    "ms_accel = ('flat' if ms_saved.get('accelProfile') == 'flat' else 'adaptive') if ms_saved.get('customized') else global_accel",
    "kbd_avail, kbd_pct = False, 0",
    "if shutil.which('brightnessctl'):",
    "  try:",
    "    r = subprocess.run(['brightnessctl', '-d', '*kbd_backlight*', '-m'], capture_output=True, text=True, timeout=2)",
    "    if r.returncode == 0 and r.stdout.strip():",
    "      cols = r.stdout.strip().splitlines()[0].split(',')",
    "      if len(cols) >= 4 and cols[3].endswith('%'):",
    "        kbd_pct = int(cols[3][:-1])",
    "        kbd_avail = True",
    "  except Exception: pass",
    "print(json.dumps({",
    "  'touchpadDevices': tp_devs,",
    "  'mouseDevices': ms_devs,",
    "  'touchpadEnabled': tp_enabled,",
    "  'trackpadSensitivity': tp_sens,",
    "  'trackpadScrollFactor': tp_scroll,",
    "  'trackpadNaturalScroll': opt_bool('input:touchpad:natural_scroll', True),",
    "  'trackpadTapToClick': opt_bool('input:touchpad:tap-to-click', True),",
    "  'trackpadClickfinger': opt_bool('input:touchpad:clickfinger_behavior', True),",
    "  'trackpadDisableWhileTyping': opt_bool('input:touchpad:disable_while_typing', True),",
    "  'trackpadDrag3fg': opt_int('input:touchpad:drag_3fg', 0) != 0,",
    "  'trackpadAccelProfile': tp_accel,",
    "  'mouseSensitivity': ms_sens,",
    "  'mouseAccelProfile': ms_accel,",
    "  'mouseNaturalScroll': opt_bool('input:natural_scroll', False),",
    "  'mouseLeftHanded': opt_bool('input:left_handed', False),",
    "  'mouseScrollFactor': round(opt_float('input:scroll_factor', 1.0), 2),",
    "  'mouseFollowMouse': opt_int('input:follow_mouse', 1) == 1,",
    "  'kbLayout': opt_str('input:kb_layout', kb_layout_dev or 'br'),",
    "  'kbVariant': opt_str('input:kb_variant', kb_variant_dev),",
    "  'kbRepeatRate': opt_int('input:repeat_rate', 40),",
    "  'kbRepeatDelay': opt_int('input:repeat_delay', 250),",
    "  'kbNumlock': opt_bool('input:numlock_by_default', False),",
    "  'kbdBacklightAvailable': kbd_avail,",
    "  'kbdBacklight': kbd_pct",
    "}))"
  ].join("\n")

  Process {
    id: inputProc
    command: ["python3", "-c", bridge.inputScript]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(text || "{}"))
          if (Array.isArray(d.touchpadDevices)) bridge.touchpadDevices = d.touchpadDevices
          if (Array.isArray(d.mouseDevices)) bridge.mouseDevices = d.mouseDevices
          if (d.touchpadEnabled !== undefined) bridge.touchpadEnabled = d.touchpadEnabled === true
          if (d.trackpadSensitivity !== undefined) bridge.trackpadSensitivity = Number(d.trackpadSensitivity)
          if (d.trackpadScrollFactor !== undefined) bridge.trackpadScrollFactor = Number(d.trackpadScrollFactor)
          if (d.trackpadNaturalScroll !== undefined) bridge.trackpadNaturalScroll = d.trackpadNaturalScroll === true
          if (d.trackpadTapToClick !== undefined) bridge.trackpadTapToClick = d.trackpadTapToClick === true
          if (d.trackpadClickfinger !== undefined) bridge.trackpadClickfinger = d.trackpadClickfinger === true
          if (d.trackpadDisableWhileTyping !== undefined) bridge.trackpadDisableWhileTyping = d.trackpadDisableWhileTyping === true
          if (d.trackpadDrag3fg !== undefined) bridge.trackpadDrag3fg = d.trackpadDrag3fg === true
          if (d.trackpadAccelProfile) bridge.trackpadAccelProfile = String(d.trackpadAccelProfile)
          if (d.mouseSensitivity !== undefined) bridge.mouseSensitivity = Number(d.mouseSensitivity)
          if (d.mouseAccelProfile) bridge.mouseAccelProfile = String(d.mouseAccelProfile)
          if (d.mouseNaturalScroll !== undefined) bridge.mouseNaturalScroll = d.mouseNaturalScroll === true
          if (d.mouseLeftHanded !== undefined) bridge.mouseLeftHanded = d.mouseLeftHanded === true
          if (d.mouseScrollFactor !== undefined) bridge.mouseScrollFactor = Number(d.mouseScrollFactor)
          if (d.mouseFollowMouse !== undefined) bridge.mouseFollowMouse = d.mouseFollowMouse === true
          if (d.kbLayout !== undefined) bridge.kbLayout = String(d.kbLayout)
          if (d.kbVariant !== undefined) bridge.kbVariant = String(d.kbVariant)
          if (d.kbRepeatRate !== undefined) bridge.kbRepeatRate = Number(d.kbRepeatRate)
          if (d.kbRepeatDelay !== undefined) bridge.kbRepeatDelay = Number(d.kbRepeatDelay)
          if (d.kbNumlock !== undefined) bridge.kbNumlock = d.kbNumlock === true
          bridge.kbdBacklightAvailable = d.kbdBacklightAvailable === true
          if (d.kbdBacklight !== undefined) bridge.kbdBacklight = Number(d.kbdBacklight)
          bridge.inputLoaded = true
        } catch (e) {}
      }
    }
  }

  // ---------------------------------------------------------------- 3. wi-fi
  function refreshWifi(rescan) {
    if (bridge.testMode) return
    if (wifiProc.running) return
    bridge.wifiBusy = true
    wifiProc.command = ["python3", "-c", bridge.wifiScript, rescan === true ? "1" : "0"]
    wifiProc.running = true
  }

  function setWifiEnabled(enabled) {
    bridge.wifiEnabled = !!enabled
    bridge.wifiError = ""
    if (!enabled) {
      bridge.wifiCurrentSsid = ""
      bridge.wifiIp = ""
      bridge.wifiGateway = ""
      bridge.wifiDns = ""
    }
    if (bridge.testMode) {
      bridge.logTestRun(["nmcli", "radio", "wifi", enabled ? "on" : "off"])
      return
    }
    bridge.wifiBusy = true
    Quickshell.execDetached(["nmcli", "radio", "wifi", enabled ? "on" : "off"])
    wifiRecheck.restart()
  }

  function connectWifi(ssid, password) {
    var target = String(ssid || "").trim()
    if (!target) return
    var pwd = password !== undefined && password !== null ? String(password) : ""
    bridge.wifiError = ""
    if (bridge.testMode) {
      var argv = ["nmcli", "dev", "wifi", "connect", target]
      if (pwd.length > 0) argv.push("password", "***")
      bridge.logTestRun(argv)
      bridge.wifiEnabled = true
      bridge.wifiCurrentSsid = target
      var next = []
      for (var i = 0; i < bridge.wifiNetworks.length; i++) {
        var n = bridge.wifiNetworks[i]
        next.push({
          ssid: n.ssid, signal: n.signal, security: n.security,
          active: n.ssid === target,
          saved: n.saved === true || n.ssid === target
        })
      }
      bridge.wifiNetworks = next
      return
    }
    if (wifiActionProc.running) return
    bridge.wifiBusy = true
    wifiActionProc.command = ["python3", "-c", bridge.wifiActionScript, "connect", target, pwd]
    wifiActionProc.running = true
  }

  function disconnectWifi() {
    bridge.wifiError = ""
    if (bridge.testMode) {
      bridge.logTestRun(["nmcli", "dev", "disconnect", bridge.wifiDevice || "wlan0"])
      bridge.wifiCurrentSsid = ""
      bridge.wifiIp = ""
      bridge.wifiGateway = ""
      bridge.wifiDns = ""
      var next = []
      for (var i = 0; i < bridge.wifiNetworks.length; i++) {
        var n = bridge.wifiNetworks[i]
        next.push({ ssid: n.ssid, signal: n.signal, security: n.security, active: false, saved: n.saved === true })
      }
      bridge.wifiNetworks = next
      return
    }
    if (wifiActionProc.running) return
    bridge.wifiBusy = true
    wifiActionProc.command = ["python3", "-c", bridge.wifiActionScript, "disconnect", bridge.wifiDevice || "", ""]
    wifiActionProc.running = true
  }

  function forgetWifi(ssid) {
    var target = String(ssid || "").trim()
    if (!target) return
    bridge.wifiError = ""
    if (bridge.testMode) {
      bridge.logTestRun(["nmcli", "connection", "delete", "id", target])
      if (bridge.wifiCurrentSsid === target) {
        bridge.wifiCurrentSsid = ""
        bridge.wifiIp = ""
        bridge.wifiGateway = ""
        bridge.wifiDns = ""
      }
      var next = []
      for (var i = 0; i < bridge.wifiNetworks.length; i++) {
        var n = bridge.wifiNetworks[i]
        var match = n.ssid === target
        next.push({
          ssid: n.ssid, signal: n.signal, security: n.security,
          active: match ? false : n.active,
          saved: match ? false : (n.saved === true)
        })
      }
      bridge.wifiNetworks = next
      return
    }
    if (wifiActionProc.running) return
    bridge.wifiBusy = true
    wifiActionProc.command = ["python3", "-c", bridge.wifiActionScript, "forget", target, ""]
    wifiActionProc.running = true
  }

  readonly property string wifiScript: [
    "import json, shutil, subprocess, sys",
    "if not shutil.which('nmcli'):",
    "  print(json.dumps({'available': False, 'enabled': False, 'currentSsid': '', 'networks': [], 'ip': '', 'gateway': '', 'dns': '', 'device': ''}))",
    "  raise SystemExit(0)",
    "def split_terse(line):",
    "  out, cur, esc = [], [], False",
    "  for ch in line:",
    "    if esc: cur.append(ch); esc = False",
    "    elif ch == '\\\\': esc = True",
    "    elif ch == ':': out.append(''.join(cur)); cur = []",
    "    else: cur.append(ch)",
    "  out.append(''.join(cur))",
    "  return out",
    "rescan = len(sys.argv) > 1 and sys.argv[1] == '1'",
    "enabled = False",
    "try:",
    "  r = subprocess.run(['nmcli', '-t', '-f', 'WIFI', 'general'], capture_output=True, text=True, timeout=4)",
    "  enabled = r.stdout.strip().lower() == 'enabled'",
    "except Exception: pass",
    "saved_names = set()",
    "try:",
    "  rs = subprocess.run(['nmcli', '-t', '-f', 'NAME,TYPE', 'connection', 'show'], capture_output=True, text=True, timeout=4)",
    "  for line in rs.stdout.splitlines():",
    "    parts = split_terse(line)",
    "    if len(parts) >= 2 and ('wireless' in parts[1].lower() or 'wifi' in parts[1].lower()):",
    "      if parts[0].strip(): saved_names.add(parts[0].strip())",
    "    elif parts and parts[0].strip():",
    "      saved_names.add(parts[0].strip())",
    "except Exception: pass",
    "wifi_dev, ip_addr, gw, dns_list = '', '', '', []",
    "try:",
    "  rd = subprocess.run(['nmcli', '-t', '-f', 'DEVICE,TYPE,STATE', 'dev', 'status'], capture_output=True, text=True, timeout=4)",
    "  for line in rd.stdout.splitlines():",
    "    parts = split_terse(line)",
    "    if len(parts) >= 3 and parts[1].lower() == 'wifi':",
    "      if parts[2].lower() == 'connected' or not wifi_dev:",
    "        wifi_dev = parts[0].strip()",
    "        if parts[2].lower() == 'connected': break",
    "  if enabled and wifi_dev:",
    "    ri = subprocess.run(['nmcli', '-t', '-f', 'IP4.ADDRESS,IP4.GATEWAY,IP4.DNS', 'dev', 'show', wifi_dev], capture_output=True, text=True, timeout=4)",
    "    for line in ri.stdout.splitlines():",
    "      parts = split_terse(line)",
    "      if len(parts) < 2: continue",
    "      key, val = parts[0].strip().upper(), parts[1].strip()",
    "      if not val or val == '--': continue",
    "      if key.startswith('IP4.ADDRESS') and not ip_addr:",
    "        ip_addr = val.split('/', 1)[0]",
    "      elif key == 'IP4.GATEWAY' and not gw:",
    "        gw = val",
    "      elif key.startswith('IP4.DNS') and val not in dns_list:",
    "        dns_list.append(val)",
    "except Exception: pass",
    "nets = {}",
    "current = ''",
    "if enabled:",
    "  try:",
    "    cmd = ['nmcli', '-t', '-f', 'ACTIVE,SSID,SIGNAL,SECURITY', 'dev', 'wifi', 'list']",
    "    if rescan: cmd.extend(['--rescan', 'yes'])",
    "    r = subprocess.run(cmd, capture_output=True, text=True, timeout=14 if rescan else 6)",
    "    for line in r.stdout.splitlines():",
    "      parts = split_terse(line)",
    "      if len(parts) < 4: continue",
    "      active = parts[0].lower() in ('yes', 'sim', '*')",
    "      ssid = parts[1].strip()",
    "      if not ssid: continue",
    "      try: sig = int(parts[2])",
    "      except ValueError: sig = 0",
    "      sec = parts[3].strip()",
    "      if active: current = ssid",
    "      prev = nets.get(ssid)",
    "      if prev is None or active or (not prev['active'] and sig > prev['signal']):",
    "        nets[ssid] = {'ssid': ssid, 'signal': sig, 'security': sec, 'active': active, 'saved': ssid in saved_names}",
    "  except Exception: pass",
    "ordered = sorted(nets.values(), key=lambda x: (0 if x['active'] else 1, -x['signal'], x['ssid'].lower()))",
    "print(json.dumps({",
    "  'available': True, 'enabled': enabled, 'currentSsid': current,",
    "  'networks': ordered[:24], 'ip': ip_addr, 'gateway': gw,",
    "  'dns': ', '.join(dns_list), 'device': wifi_dev",
    "}))"
  ].join("\n")

  readonly property string wifiActionScript: [
    "import json, shutil, subprocess, sys",
    "if not shutil.which('nmcli'):",
    "  print(json.dumps({'ok': False, 'error': 'nmcli not available'}))",
    "  raise SystemExit(0)",
    "action = sys.argv[1] if len(sys.argv) > 1 else ''",
    "arg1 = sys.argv[2] if len(sys.argv) > 2 else ''",
    "arg2 = sys.argv[3] if len(sys.argv) > 3 else ''",
    "def pick_wifi_dev():",
    "  r = subprocess.run(['nmcli', '-t', '-f', 'DEVICE,TYPE,STATE', 'dev', 'status'], capture_output=True, text=True, timeout=4)",
    "  for line in r.stdout.splitlines():",
    "    parts = line.split(':')",
    "    if len(parts) >= 3 and parts[1].lower() == 'wifi' and parts[2].lower() == 'connected':",
    "      return parts[0].strip()",
    "  return ''",
    "try:",
    "  if action == 'connect':",
    "    cmd = ['nmcli', 'dev', 'wifi', 'connect', arg1]",
    "    if arg2: cmd.extend(['password', arg2])",
    "    r = subprocess.run(cmd, capture_output=True, text=True, timeout=25)",
    "  elif action == 'disconnect':",
    "    dev = arg1 or pick_wifi_dev()",
    "    if not dev:",
    "      print(json.dumps({'ok': True, 'error': ''}))",
    "      raise SystemExit(0)",
    "    r = subprocess.run(['nmcli', 'dev', 'disconnect', dev], capture_output=True, text=True, timeout=10)",
    "  elif action == 'forget':",
    "    r = subprocess.run(['nmcli', 'connection', 'delete', 'id', arg1], capture_output=True, text=True, timeout=10)",
    "  else:",
    "    print(json.dumps({'ok': False, 'error': 'Unknown action'}))",
    "    raise SystemExit(0)",
    "  msg = (r.stderr or r.stdout or '').strip()",
    "  if msg: msg = msg.splitlines()[-1].strip()",
    "  print(json.dumps({'ok': r.returncode == 0, 'error': '' if r.returncode == 0 else (msg or 'Operation failed')}))",
    "except Exception as exc:",
    "  print(json.dumps({'ok': False, 'error': str(exc)}))"
  ].join("\n")

  Process {
    id: wifiProc
    command: ["python3", "-c", bridge.wifiScript, "0"]
    stdout: StdioCollector {
      onStreamFinished: {
        bridge.wifiBusy = false
        try {
          var d = JSON.parse(String(text || "{}"))
          bridge.wifiAvailable = d.available !== false
          bridge.wifiEnabled = d.enabled === true
          bridge.wifiCurrentSsid = String(d.currentSsid || "")
          bridge.wifiNetworks = Array.isArray(d.networks) ? d.networks : []
          bridge.wifiIp = String(d.ip || "")
          bridge.wifiGateway = String(d.gateway || "")
          bridge.wifiDns = String(d.dns || "")
          bridge.wifiDevice = String(d.device || "")
        } catch (e) {}
      }
    }
  }

  Process {
    id: wifiActionProc
    stdout: StdioCollector {
      onStreamFinished: {
        bridge.wifiBusy = false
        try {
          var d = JSON.parse(String(text || "{}"))
          bridge.wifiError = d.ok === true ? "" : String(d.error || "Connection failed")
        } catch (e) {
          bridge.wifiError = "Connection failed"
        }
        bridge.refreshWifi(false)
      }
    }
  }

  Timer {
    id: wifiRecheck
    interval: 1600
    onTriggered: if (!bridge.testMode) bridge.refreshWifi(false)
  }

  // ---------------------------------------------------------------- 4. bluetooth
  function refreshBluetooth() {
    if (bridge.testMode) return
    if (btProc.running) return
    bridge.btBusy = true
    btProc.running = true
  }

  function setBluetoothEnabled(enabled) {
    bridge.btEnabled = !!enabled
    bridge.btError = ""
    if (!enabled) {
      bridge.btScanning = false
      bridge.btDiscovered = []
    }
    if (bridge.testMode) {
      bridge.logTestRun(["bluetoothctl", "power", enabled ? "on" : "off"])
      return
    }
    bridge.btBusy = true
    Quickshell.execDetached(["bluetoothctl", "power", enabled ? "on" : "off"])
    btRecheck.restart()
  }

  function startBluetoothScan() {
    bridge.btError = ""
    if (bridge.testMode) {
      bridge.logTestRun(["bluetoothctl", "--timeout", "8", "scan", "on"])
      bridge.btDiscovered = [
        { mac: "02:00:00:00:00:04", name: "Studio Headphones" },
        { mac: "02:00:00:00:00:05", name: "Wireless Mouse" }
      ]
      return
    }
    if (btScanProc.running) return
    bridge.btScanning = true
    btScanProc.running = true
  }

  function pairBluetoothDevice(mac) {
    var addr = String(mac || "").trim()
    if (!addr) return
    bridge.btError = ""
    if (bridge.testMode) {
      bridge.logTestRun(["bluetoothctl", "pair", addr])
      var foundName = addr
      var remDisc = []
      for (var i = 0; i < bridge.btDiscovered.length; i++) {
        var item = bridge.btDiscovered[i]
        if (item.mac === addr) foundName = item.name || addr
        else remDisc.push(item)
      }
      bridge.btDiscovered = remDisc
      var next = bridge.btDevices.slice()
      var exists = false
      for (var j = 0; j < next.length; j++) {
        if (next[j].mac === addr) {
          next[j] = { mac: addr, name: next[j].name || foundName, paired: true, connected: true }
          exists = true
        }
      }
      if (!exists) next.unshift({ mac: addr, name: foundName, paired: true, connected: true })
      bridge.btDevices = next
      return
    }
    if (btActionProc.running) return
    bridge.btBusy = true
    btActionProc.command = ["python3", "-c", bridge.btActionScript, "pair", addr]
    btActionProc.running = true
  }

  function removeBluetoothDevice(mac) {
    var addr = String(mac || "").trim()
    if (!addr) return
    bridge.btError = ""
    if (bridge.testMode) {
      bridge.logTestRun(["bluetoothctl", "remove", addr])
      var next = []
      for (var i = 0; i < bridge.btDevices.length; i++) {
        if (bridge.btDevices[i].mac !== addr) next.push(bridge.btDevices[i])
      }
      bridge.btDevices = next
      return
    }
    if (btActionProc.running) return
    bridge.btBusy = true
    btActionProc.command = ["python3", "-c", bridge.btActionScript, "remove", addr]
    btActionProc.running = true
  }

  function toggleBluetoothDevice(mac, connected) {
    var addr = String(mac || "").trim()
    if (!addr) return
    var verb = connected ? "disconnect" : "connect"
    bridge.btError = ""
    if (bridge.testMode) {
      bridge.logTestRun(["bluetoothctl", verb, addr])
      var next = []
      for (var i = 0; i < bridge.btDevices.length; i++) {
        var dev = bridge.btDevices[i]
        next.push({
          mac: dev.mac, name: dev.name, paired: dev.paired,
          connected: dev.mac === addr ? !connected : dev.connected
        })
      }
      bridge.btDevices = next
      return
    }
    if (btActionProc.running) return
    bridge.btBusy = true
    btActionProc.command = ["python3", "-c", bridge.btActionScript, verb, addr]
    btActionProc.running = true
  }

  readonly property string btScript: [
    "import json, shutil, subprocess",
    "if not shutil.which('bluetoothctl'):",
    "  print(json.dumps({'available': False, 'enabled': False, 'devices': []}))",
    "  raise SystemExit(0)",
    "def run(args):",
    "  try:",
    "    r = subprocess.run(args, capture_output=True, text=True, timeout=4)",
    "    return r.stdout if r.returncode == 0 else ''",
    "  except Exception: return ''",
    "show = run(['bluetoothctl', 'show'])",
    "if not show:",
    "  print(json.dumps({'available': False, 'enabled': False, 'devices': []}))",
    "  raise SystemExit(0)",
    "powered = 'Powered: yes' in show",
    "connected_macs = set()",
    "for line in run(['bluetoothctl', 'devices', 'Connected']).splitlines():",
    "  parts = line.split(None, 2)",
    "  if len(parts) >= 2 and parts[0] == 'Device': connected_macs.add(parts[1])",
    "devs = []",
    "for line in run(['bluetoothctl', 'devices', 'Paired']).splitlines():",
    "  parts = line.split(None, 2)",
    "  if len(parts) >= 3 and parts[0] == 'Device':",
    "    mac, name = parts[1], parts[2].strip()",
    "    devs.append({'mac': mac, 'name': name, 'connected': mac in connected_macs, 'paired': True})",
    "devs.sort(key=lambda d: (0 if d['connected'] else 1, d['name'].lower()))",
    "print(json.dumps({'available': True, 'enabled': powered, 'devices': devs}))"
  ].join("\n")

  readonly property string btScanScript: [
    "import json, shutil, subprocess",
    "if not shutil.which('bluetoothctl'):",
    "  print(json.dumps({'discovered': [], 'error': 'bluetoothctl not available'}))",
    "  raise SystemExit(0)",
    "def run_out(args, timeout=5):",
    "  try:",
    "    r = subprocess.run(args, capture_output=True, text=True, timeout=timeout)",
    "    return r.stdout or ''",
    "  except Exception: return ''",
    "try:",
    "  subprocess.run(['bluetoothctl', '--timeout', '8', 'scan', 'on'], capture_output=True, text=True, timeout=13)",
    "except Exception: pass",
    "paired = set()",
    "for line in run_out(['bluetoothctl', 'devices', 'Paired']).splitlines():",
    "  parts = line.split(None, 2)",
    "  if len(parts) >= 2 and parts[0] == 'Device': paired.add(parts[1])",
    "found = []",
    "seen = set()",
    "for line in run_out(['bluetoothctl', 'devices']).splitlines():",
    "  parts = line.split(None, 2)",
    "  if len(parts) >= 3 and parts[0] == 'Device':",
    "    mac, name = parts[1], parts[2].strip()",
    "    if mac in paired or mac in seen: continue",
    "    if not name or name.replace('-', ':').upper() == mac.upper(): continue",
    "    seen.add(mac)",
    "    found.append({'mac': mac, 'name': name})",
    "found.sort(key=lambda d: d['name'].lower())",
    "print(json.dumps({'discovered': found[:24], 'error': ''}))"
  ].join("\n")

  readonly property string btActionScript: [
    "import json, shutil, subprocess, sys",
    "if not shutil.which('bluetoothctl'):",
    "  print(json.dumps({'ok': False, 'error': 'bluetoothctl not available', 'action': '', 'mac': ''}))",
    "  raise SystemExit(0)",
    "action = sys.argv[1] if len(sys.argv) > 1 else ''",
    "mac = sys.argv[2] if len(sys.argv) > 2 else ''",
    "def run_step(args, timeout=15):",
    "  r = subprocess.run(args, capture_output=True, text=True, timeout=timeout)",
    "  combined = ((r.stderr or '') + '\\n' + (r.stdout or '')).strip()",
    "  err_line = ''",
    "  for ln in reversed(combined.splitlines()):",
    "    s = ln.strip()",
    "    if s: err_line = s; break",
    "  failed = (r.returncode != 0) or ('failed' in combined.lower())",
    "  return not failed, err_line, combined",
    "try:",
    "  if action == 'pair':",
    "    ok, err, raw = run_step(['bluetoothctl', 'pair', mac], 18)",
    "    if not ok and 'already exists' not in raw.lower():",
    "      print(json.dumps({'ok': False, 'error': err or 'Failed to pair', 'action': action, 'mac': mac}))",
    "      raise SystemExit(0)",
    "    subprocess.run(['bluetoothctl', 'trust', mac], capture_output=True, text=True, timeout=6)",
    "    ok2, err2, _ = run_step(['bluetoothctl', 'connect', mac], 15)",
    "    print(json.dumps({'ok': ok2, 'error': '' if ok2 else (err2 or 'Paired, failed to connect'), 'action': action, 'mac': mac}))",
    "  elif action in ('connect', 'disconnect', 'remove'):",
    "    ok, err, _ = run_step(['bluetoothctl', action, mac], 15)",
    "    print(json.dumps({'ok': ok, 'error': '' if ok else (err or ('Failed to ' + action)), 'action': action, 'mac': mac}))",
    "  else:",
    "    print(json.dumps({'ok': False, 'error': 'Unknown action', 'action': action, 'mac': mac}))",
    "except Exception as exc:",
    "  print(json.dumps({'ok': False, 'error': str(exc), 'action': action, 'mac': mac}))"
  ].join("\n")

  Process {
    id: btProc
    command: ["python3", "-c", bridge.btScript]
    stdout: StdioCollector {
      onStreamFinished: {
        bridge.btBusy = false
        try {
          var d = JSON.parse(String(text || "{}"))
          bridge.btAvailable = d.available !== false
          bridge.btEnabled = d.enabled === true
          bridge.btDevices = Array.isArray(d.devices) ? d.devices : []
        } catch (e) {}
      }
    }
  }

  Process {
    id: btScanProc
    command: ["python3", "-c", bridge.btScanScript]
    stdout: StdioCollector {
      onStreamFinished: {
        bridge.btScanning = false
        try {
          var d = JSON.parse(String(text || "{}"))
          if (Array.isArray(d.discovered)) bridge.btDiscovered = d.discovered
          if (d.error) bridge.btError = String(d.error)
        } catch (e) {}
        bridge.refreshBluetooth()
      }
    }
  }

  Process {
    id: btActionProc
    stdout: StdioCollector {
      onStreamFinished: {
        bridge.btBusy = false
        try {
          var d = JSON.parse(String(text || "{}"))
          bridge.btError = d.ok === true ? "" : String(d.error || "Bluetooth error")
          if (d.ok === true && d.action === "pair" && d.mac) {
            var rem = []
            for (var i = 0; i < bridge.btDiscovered.length; i++) {
              if (bridge.btDiscovered[i].mac !== d.mac) rem.push(bridge.btDiscovered[i])
            }
            bridge.btDiscovered = rem
          }
        } catch (e) {
          bridge.btError = "Bluetooth error"
        }
        btRecheck.restart()
      }
    }
  }

  Timer {
    id: btRecheck
    interval: 2200
    onTriggered: if (!bridge.testMode) bridge.refreshBluetooth()
  }

  // ---------------------------------------------------------------- 5. som (PipeWire / PulseAudio)
  property int pendingOutputVol: -1
  property bool pendingOutputUnmute: false
  property int pendingInputVol: -1
  property bool pendingInputUnmute: false

  function refreshAudio() {
    if (bridge.testMode) return
    if (!audioProc.running) audioProc.running = true
  }

  function setOutputVolume(pct) {
    var clamped = Math.max(0, Math.min(100, Math.round(pct)))
    var wasMuted = bridge.outputMuted
    bridge.outputVolume = clamped
    if (clamped > 0 && wasMuted) {
      bridge.outputMuted = false
      bridge.pendingOutputUnmute = true
    }
    if (bridge.testMode) {
      if (clamped > 0 && wasMuted) bridge.logTestRun(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "0"])
      bridge.logTestRun(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", (clamped / 100.0).toFixed(2)])
      bridge.pendingOutputUnmute = false
      return
    }
    bridge.pendingOutputVol = clamped
    outputVolTimer.restart()
  }

  function setOutputMuted(muted) {
    bridge.outputMuted = !!muted
    if (muted) bridge.pendingOutputUnmute = false
    bridge.runDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", muted ? "1" : "0"])
  }

  function setInputVolume(pct) {
    var clamped = Math.max(0, Math.min(100, Math.round(pct)))
    var wasMuted = bridge.inputMuted
    bridge.inputVolume = clamped
    if (clamped > 0 && wasMuted) {
      bridge.inputMuted = false
      bridge.pendingInputUnmute = true
    }
    if (bridge.testMode) {
      if (clamped > 0 && wasMuted) bridge.logTestRun(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "0"])
      bridge.logTestRun(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SOURCE@", (clamped / 100.0).toFixed(2)])
      bridge.pendingInputUnmute = false
      return
    }
    bridge.pendingInputVol = clamped
    inputVolTimer.restart()
  }

  function setInputMuted(muted) {
    bridge.inputMuted = !!muted
    if (muted) bridge.pendingInputUnmute = false
    bridge.runDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", muted ? "1" : "0"])
  }

  function setDefaultOutput(name) {
    var target = String(name || "")
    if (!target) return
    bridge.defaultOutputDevice = target
    var next = []
    for (var i = 0; i < bridge.outputDevices.length; i++) {
      var d = bridge.outputDevices[i]
      next.push({ name: d.name, description: d.description, isDefault: d.name === target })
    }
    bridge.outputDevices = next
    bridge.runDetached(["pactl", "set-default-sink", target])
    if (!bridge.testMode) audioRecheck.restart()
  }

  function setDefaultInput(name) {
    var target = String(name || "")
    if (!target) return
    bridge.defaultInputDevice = target
    var next = []
    for (var i = 0; i < bridge.inputDevices.length; i++) {
      var d = bridge.inputDevices[i]
      next.push({ name: d.name, description: d.description, isDefault: d.name === target })
    }
    bridge.inputDevices = next
    bridge.runDetached(["pactl", "set-default-source", target])
    if (!bridge.testMode) audioRecheck.restart()
  }

  Timer {
    id: outputVolTimer
    interval: 60
    onTriggered: {
      if (bridge.testMode || bridge.pendingOutputVol < 0) return
      var v = (bridge.pendingOutputVol / 100.0).toFixed(2)
      var unmute = bridge.pendingOutputUnmute
      bridge.pendingOutputVol = -1
      bridge.pendingOutputUnmute = false
      if (unmute) {
        Quickshell.execDetached([
          "sh", "-c",
          "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 && wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ \"$1\"",
          "_", v
        ])
      } else {
        Quickshell.execDetached(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", v])
      }
    }
  }

  Timer {
    id: inputVolTimer
    interval: 60
    onTriggered: {
      if (bridge.testMode || bridge.pendingInputVol < 0) return
      var v = (bridge.pendingInputVol / 100.0).toFixed(2)
      var unmute = bridge.pendingInputUnmute
      bridge.pendingInputVol = -1
      bridge.pendingInputUnmute = false
      if (unmute) {
        Quickshell.execDetached([
          "sh", "-c",
          "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 0 && wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SOURCE@ \"$1\"",
          "_", v
        ])
      } else {
        Quickshell.execDetached(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SOURCE@", v])
      }
    }
  }

  Timer {
    id: audioRecheck
    interval: 450
    onTriggered: if (!bridge.testMode) bridge.refreshAudio()
  }

  readonly property string audioScript: [
    "import json, re, shutil, subprocess",
    "if not shutil.which('wpctl') and not shutil.which('pactl'):",
    "  print(json.dumps({'available': False}))",
    "  raise SystemExit(0)",
    "def wp_vol(target):",
    "  try:",
    "    r = subprocess.run(['wpctl', 'get-volume', target], capture_output=True, text=True, timeout=3)",
    "    m = re.search(r'([0-9]+\\.[0-9]+)', r.stdout)",
    "    pct = int(round(float(m.group(1)) * 100)) if m else 50",
    "    return max(0, min(100, pct)), ('[MUTED]' in r.stdout)",
    "  except Exception: return 50, False",
    "out_v, out_m = wp_vol('@DEFAULT_AUDIO_SINK@')",
    "in_v, in_m = wp_vol('@DEFAULT_AUDIO_SOURCE@')",
    "def_sink, def_src = '', ''",
    "sinks, srcs = [], []",
    "if shutil.which('pactl'):",
    "  try:",
    "    info = subprocess.run(['pactl', 'info'], capture_output=True, text=True, timeout=3).stdout",
    "    for line in info.splitlines():",
    "      if line.startswith('Default Sink:'): def_sink = line.split(':', 1)[1].strip()",
    "      elif line.startswith('Default Source:'): def_src = line.split(':', 1)[1].strip()",
    "  except Exception: pass",
    "  def list_devs(kind, default_name, skip_monitor):",
    "    out = []",
    "    try:",
    "      r = subprocess.run(['pactl', '-f', 'json', 'list', kind], capture_output=True, text=True, timeout=3)",
    "      if r.returncode == 0:",
    "        for item in json.loads(r.stdout):",
    "          name = item.get('name', '')",
    "          if not name or (skip_monitor and name.endswith('.monitor')): continue",
    "          desc = item.get('description') or name",
    "          out.append({'name': name, 'description': desc, 'isDefault': name == default_name})",
    "        return out",
    "    except Exception: pass",
    "    try:",
    "      r = subprocess.run(['pactl', 'list', 'short', kind], capture_output=True, text=True, timeout=3)",
    "      for line in r.stdout.splitlines():",
    "        cols = line.split('\\t')",
    "        if len(cols) >= 2:",
    "          name = cols[1].strip()",
    "          if skip_monitor and name.endswith('.monitor'): continue",
    "          out.append({'name': name, 'description': name, 'isDefault': name == default_name})",
    "    except Exception: pass",
    "    return out",
    "  sinks = list_devs('sinks', def_sink, False)",
    "  srcs = list_devs('sources', def_src, True)",
    "print(json.dumps({",
    "  'available': True, 'outputVolume': out_v, 'outputMuted': out_m,",
    "  'inputVolume': in_v, 'inputMuted': in_m,",
    "  'defaultOutput': def_sink, 'defaultInput': def_src,",
    "  'outputDevices': sinks, 'inputDevices': srcs",
    "}))"
  ].join("\n")

  Process {
    id: audioProc
    command: ["python3", "-c", bridge.audioScript]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(text || "{}"))
          bridge.audioAvailable = d.available !== false
          if (d.outputVolume !== undefined) bridge.outputVolume = Number(d.outputVolume)
          if (d.outputMuted !== undefined) bridge.outputMuted = d.outputMuted === true
          if (d.inputVolume !== undefined) bridge.inputVolume = Number(d.inputVolume)
          if (d.inputMuted !== undefined) bridge.inputMuted = d.inputMuted === true
          if (d.defaultOutput !== undefined) bridge.defaultOutputDevice = String(d.defaultOutput)
          if (d.defaultInput !== undefined) bridge.defaultInputDevice = String(d.defaultInput)
          if (Array.isArray(d.outputDevices)) bridge.outputDevices = d.outputDevices
          if (Array.isArray(d.inputDevices)) bridge.inputDevices = d.inputDevices
        } catch (e) {}
      }
    }
  }

  // ---------------------------------------------------------------- 6. notificações (DND)
  function refreshNotifications() {
    if (bridge.testMode) return
    if (!dndProc.running) dndProc.running = true
  }

  function toggleDnd() {
    bridge.dndEnabled = !bridge.dndEnabled
    bridge.runDetached(["omarchy-toggle-notification-silencing"])
    if (!bridge.testMode) dndRecheck.restart()
  }

  function testNotification() {
    bridge.runDetached(["notify-send", "Pomarchy OS", "Notificações funcionando perfeitamente."])
  }

  function dismissAllNotifications() {
    bridge.runDetached(["omarchy-shell", "notifications", "dismissAll"])
  }

  readonly property string dndScript: [
    "import json, shutil, subprocess",
    "if not shutil.which('omarchy-shell'):",
    "  print(json.dumps({'available': False, 'dnd': False}))",
    "  raise SystemExit(0)",
    "try:",
    "  r = subprocess.run(['omarchy-shell', 'notifications', 'isDnd'], capture_output=True, text=True, timeout=3)",
    "  out = r.stdout.strip().lower()",
    "  dnd = out in ('true', '1', 'yes', 'on') or '\"dnd\":true' in out.replace(' ', '')",
    "  print(json.dumps({'available': r.returncode == 0, 'dnd': dnd}))",
    "except Exception:",
    "  print(json.dumps({'available': False, 'dnd': False}))"
  ].join("\n")

  Process {
    id: dndProc
    command: ["python3", "-c", bridge.dndScript]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(text || "{}"))
          bridge.dndAvailable = d.available !== false
          bridge.dndEnabled = d.dnd === true
        } catch (e) {}
      }
    }
  }

  Timer {
    id: dndRecheck
    interval: 800
    onTriggered: if (!bridge.testMode) bridge.refreshNotifications()
  }

  // ---------------------------------------------------------------- 7. telas, modo, escala, rotação, brilho e luz noturna
  property int pendingBrightness: -1

  function refreshDisplays() {
    if (bridge.testMode) return
    if (!displaysProc.running) displaysProc.running = true
  }

  function setBrightness(pct) {
    var clamped = Math.max(5, Math.min(100, Math.round(pct)))
    bridge.brightness = clamped
    if (bridge.testMode) {
      bridge.logTestRun(["brightnessctl", "set", clamped + "%"])
      return
    }
    bridge.pendingBrightness = clamped
    brightnessTimer.restart()
  }

  function toggleNightLight() {
    bridge.nightLightEnabled = !bridge.nightLightEnabled
    bridge.runDetached(["omarchy-toggle-nightlight"])
    if (!bridge.testMode) displaysRecheck.restart()
  }

  function setMonitorScale(name, scale) {
    var mon = bridge.cleanToken(name)
    var sc = Number(scale)
    if (!mon || !isFinite(sc) || sc <= 0) return
    var scStr = String(Math.round(sc * 100) / 100)
    var next = []
    for (var i = 0; i < bridge.monitors.length; i++) {
      var m = Object.assign({}, bridge.monitors[i])
      if (m.name === mon) m.scale = Number(scStr)
      next.push(m)
    }
    bridge.monitors = next
    bridge.runDetached(["omarchy-hyprland-monitor-scaling", "--monitor", mon, scStr])
    if (!bridge.testMode) displaysRecheck.restart()
  }

  function setMonitorMode(name, mode) {
    var mon = bridge.cleanToken(name)
    var modeStr = bridge.cleanToken(mode).replace(/hz$/i, "")
    if (!mon || !modeStr) return
    var parsed = modeStr.match(/^(\d+)x(\d+)(?:@([0-9]+(?:\.[0-9]+)?))?$/)
    var next = []
    for (var i = 0; i < bridge.monitors.length; i++) {
      var m = Object.assign({}, bridge.monitors[i])
      if (m.name === mon) {
        m.currentMode = modeStr
        if (parsed) {
          m.width = Number(parsed[1])
          m.height = Number(parsed[2])
          if (parsed[3]) m.refreshRate = Math.round(Number(parsed[3]))
        }
      }
      next.push(m)
    }
    bridge.monitors = next
    bridge.runDetached(["omarchy-hyprland-monitor-resolution", "--monitor", mon, modeStr])
    if (!bridge.testMode) displaysRecheck.restart()
  }

  function setMonitorRotate(name, transform) {
    var mon = bridge.cleanToken(name)
    if (!mon) return
    var raw = Number(transform)
    var tf = 0
    var deg = 0
    if (raw === 90 || raw === 1) { tf = 1; deg = 90 }
    else if (raw === 180 || raw === 2) { tf = 2; deg = 180 }
    else if (raw === 270 || raw === 3) { tf = 3; deg = 270 }
    var next = []
    for (var i = 0; i < bridge.monitors.length; i++) {
      var m = Object.assign({}, bridge.monitors[i])
      if (m.name === mon) m.transform = tf
      next.push(m)
    }
    bridge.monitors = next
    bridge.runDetached(["omarchy-hyprland-monitor-rotate", "--monitor", mon, String(deg)])
    if (!bridge.testMode) displaysRecheck.restart()
  }

  Timer {
    id: brightnessTimer
    interval: 60
    onTriggered: {
      if (bridge.testMode || bridge.pendingBrightness < 0) return
      var v = bridge.pendingBrightness + "%"
      bridge.pendingBrightness = -1
      Quickshell.execDetached(["brightnessctl", "-c", "backlight", "set", v])
    }
  }

  Timer {
    id: displaysRecheck
    interval: 750
    onTriggered: if (!bridge.testMode) bridge.refreshDisplays()
  }

  readonly property string displaysScript: [
    "import json, re, shutil, subprocess",
    "mons = []",
    "if shutil.which('hyprctl'):",
    "  try:",
    "    r = subprocess.run(['hyprctl', 'monitors', 'all', '-j'], capture_output=True, text=True, timeout=3)",
    "    if r.returncode != 0 or not r.stdout.strip():",
    "      r = subprocess.run(['hyprctl', 'monitors', '-j'], capture_output=True, text=True, timeout=3)",
    "    if r.returncode == 0:",
    "      for m in json.loads(r.stdout):",
    "        w = int(m.get('width', 0))",
    "        h = int(m.get('height', 0))",
    "        hz = int(round(float(m.get('refreshRate', 60))))",
    "        cur_mode = f'{w}x{h}@{hz}' if (w > 0 and h > 0) else ''",
    "        modes = []",
    "        seen = set()",
    "        for raw_m in (m.get('availableModes') or []):",
    "          mm = re.match(r'^(\\d+)x(\\d+)@([0-9]+(?:\\.[0-9]+)?)', str(raw_m).strip())",
    "          if not mm: continue",
    "          fmt = f'{mm.group(1)}x{mm.group(2)}@{int(round(float(mm.group(3))))}'",
    "          if fmt not in seen:",
    "            seen.add(fmt)",
    "            modes.append(fmt)",
    "        if cur_mode and cur_mode not in seen:",
    "          modes.insert(0, cur_mode)",
    "        mons.append({",
    "          'name': m.get('name', ''),",
    "          'description': m.get('description', ''),",
    "          'width': w,",
    "          'height': h,",
    "          'refreshRate': hz,",
    "          'scale': round(float(m.get('scale', 1)), 2),",
    "          'focused': bool(m.get('focused', False)),",
    "          'disabled': bool(m.get('disabled', False)),",
    "          'transform': int(m.get('transform', 0)),",
    "          'currentMode': cur_mode,",
    "          'availableModes': modes",
    "        })",
    "  except Exception: pass",
    "br_avail, br_pct = False, 80",
    "kbd_avail, kbd_pct = False, 0",
    "if shutil.which('brightnessctl'):",
    "  for args in (['brightnessctl', '-c', 'backlight', '-m'], ['brightnessctl', '-m']):",
    "    try:",
    "      r = subprocess.run(args, capture_output=True, text=True, timeout=2)",
    "      if r.returncode == 0 and r.stdout.strip():",
    "        cols = r.stdout.strip().splitlines()[0].split(',')",
    "        if len(cols) >= 4 and cols[3].endswith('%'):",
    "          br_pct = int(cols[3][:-1])",
    "          br_avail = True",
    "          break",
    "    except Exception: pass",
    "  try:",
    "    rk = subprocess.run(['brightnessctl', '-d', '*kbd_backlight*', '-m'], capture_output=True, text=True, timeout=2)",
    "    if rk.returncode == 0 and rk.stdout.strip():",
    "      cols = rk.stdout.strip().splitlines()[0].split(',')",
    "      if len(cols) >= 4 and cols[3].endswith('%'):",
    "        kbd_pct = int(cols[3][:-1])",
    "        kbd_avail = True",
    "  except Exception: pass",
    "nl_avail, nl_on = False, False",
    "if shutil.which('omarchy-toggle-nightlight'):",
    "  nl_avail = True",
    "  try:",
    "    r = subprocess.run(['omarchy-toggle-nightlight', '--status'], capture_output=True, text=True, timeout=2)",
    "    if r.returncode == 0:",
    "      nl_on = bool(json.loads(r.stdout).get('enabled', False))",
    "  except Exception: pass",
    "elif shutil.which('hyprsunset'):",
    "  nl_avail = True",
    "  try:",
    "    r = subprocess.run(['pgrep', '-x', 'hyprsunset'], capture_output=True, timeout=2)",
    "    nl_on = r.returncode == 0",
    "  except Exception: pass",
    "print(json.dumps({",
    "  'monitors': mons, 'brightnessAvailable': br_avail, 'brightness': br_pct,",
    "  'kbdBacklightAvailable': kbd_avail, 'kbdBacklight': kbd_pct,",
    "  'nightLightAvailable': nl_avail, 'nightLight': nl_on",
    "}))"
  ].join("\n")

  Process {
    id: displaysProc
    command: ["python3", "-c", bridge.displaysScript]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(text || "{}"))
          if (Array.isArray(d.monitors)) bridge.monitors = d.monitors
          bridge.brightnessAvailable = d.brightnessAvailable === true
          if (d.brightness !== undefined) bridge.brightness = Number(d.brightness)
          bridge.kbdBacklightAvailable = d.kbdBacklightAvailable === true
          if (d.kbdBacklight !== undefined) bridge.kbdBacklight = Number(d.kbdBacklight)
          bridge.nightLightAvailable = d.nightLightAvailable === true
          bridge.nightLightEnabled = d.nightLight === true
        } catch (e) {}
      }
    }
  }

  // ---------------------------------------------------------------- 8. bateria, limite de carga e energia
  function refreshBattery() {
    if (bridge.testMode) return
    if (!batteryProc.running) batteryProc.running = true
  }

  function setPowerProfile(profile) {
    var safe = String(profile || "")
    if (safe !== "power-saver" && safe !== "balanced" && safe !== "performance") return
    bridge.powerProfile = safe
    if (bridge.testMode) {
      bridge.logTestRun(["omarchy-powerprofiles-set", "autodetect", safe])
      return
    }
    Quickshell.execDetached([
      "sh", "-c",
      "if command -v omarchy-powerprofiles-set >/dev/null 2>&1; then omarchy-powerprofiles-set autodetect \"$1\"; else powerprofilesctl set \"$1\"; fi",
      "_", safe
    ])
    batteryRecheck.restart()
  }

  function setBatteryLimit(mode) {
    var safe = String(mode || "")
    if (safe !== "on" && safe !== "off" && safe !== "once") return
    bridge.batteryLimitMode = safe
    bridge.runDetached(["omarchy-battery-limit", safe])
    if (!bridge.testMode) batteryRecheck.restart()
  }

  Timer {
    id: batteryRecheck
    interval: 700
    onTriggered: if (!bridge.testMode) bridge.refreshBattery()
  }

  readonly property string batteryScript: [
    "import glob, json, os, shutil, subprocess",
    "def read_int(p):",
    "  try:",
    "    with open(p, 'r', encoding='utf-8') as f: return int(f.read().strip())",
    "  except Exception: return None",
    "bats = sorted(glob.glob('/sys/class/power_supply/BAT*'))",
    "avail, pct, status = False, 100, 'Unknown'",
    "power_draw, time_est = '', ''",
    "if bats:",
    "  b = bats[0]",
    "  try:",
    "    cap = read_int(os.path.join(b, 'capacity'))",
    "    if cap is not None: pct = cap",
    "    with open(os.path.join(b, 'status'), 'r', encoding='utf-8') as f: status = f.read().strip()",
    "    avail = True",
    "    p_now = read_int(os.path.join(b, 'power_now'))",
    "    c_now = read_int(os.path.join(b, 'current_now'))",
    "    v_now = read_int(os.path.join(b, 'voltage_now'))",
    "    watts = 0.0",
    "    if p_now and p_now > 0:",
    "      watts = p_now / 1e6",
    "    elif c_now and v_now and c_now > 0 and v_now > 0:",
    "      watts = (c_now * v_now) / 1e12",
    "    if watts > 0.1:",
    "      power_draw = f'{watts:.1f} W'",
    "    hours = None",
    "    e_now = read_int(os.path.join(b, 'energy_now'))",
    "    e_full = read_int(os.path.join(b, 'energy_full'))",
    "    if e_now is not None and p_now and p_now > 0:",
    "      if status == 'Discharging': hours = e_now / p_now",
    "      elif status == 'Charging' and e_full and e_full > e_now: hours = (e_full - e_now) / p_now",
    "    else:",
    "      q_now = read_int(os.path.join(b, 'charge_now'))",
    "      q_full = read_int(os.path.join(b, 'charge_full'))",
    "      if q_now is not None and c_now and c_now > 0:",
    "        if status == 'Discharging': hours = q_now / c_now",
    "        elif status == 'Charging' and q_full and q_full > q_now: hours = (q_full - q_now) / c_now",
    "    if hours is not None and 0.02 < hours < 48.0:",
    "      mins = int(round(hours * 60))",
    "      h, m = divmod(mins, 60)",
    "      time_est = f'{h}h {m:02d}m' if h > 0 else f'{m}m'",
    "  except Exception: pass",
    "pp_avail, pp_cur, pp_list = False, 'balanced', ['power-saver', 'balanced', 'performance']",
    "if shutil.which('powerprofilesctl'):",
    "  try:",
    "    r = subprocess.run(['powerprofilesctl', 'get'], capture_output=True, text=True, timeout=2)",
    "    if r.returncode == 0 and r.stdout.strip():",
    "      pp_cur = r.stdout.strip()",
    "      pp_avail = True",
    "    rl = subprocess.run(['powerprofilesctl', 'list'], capture_output=True, text=True, timeout=2)",
    "    found = []",
    "    for name in ('power-saver', 'balanced', 'performance'):",
    "      if (name + ':') in rl.stdout: found.append(name)",
    "    if found: pp_list = found",
    "  except Exception: pass",
    "lim_avail, lim_mode = False, 'off'",
    "if shutil.which('omarchy-battery-limit'):",
    "  try:",
    "    rlm = subprocess.run(['omarchy-battery-limit', 'status'], capture_output=True, text=True, timeout=3)",
    "    out = rlm.stdout.strip().lower()",
    "    if out in ('on', 'off', 'once'):",
    "      lim_avail = True",
    "      lim_mode = out",
    "  except Exception: pass",
    "print(json.dumps({",
    "  'available': avail, 'percent': pct, 'status': status,",
    "  'powerDraw': power_draw, 'timeEstimate': time_est,",
    "  'batteryLimitAvailable': lim_avail, 'batteryLimitMode': lim_mode,",
    "  'powerProfileAvailable': pp_avail, 'powerProfile': pp_cur, 'powerProfiles': pp_list",
    "}))"
  ].join("\n")

  Process {
    id: batteryProc
    command: ["python3", "-c", bridge.batteryScript]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(text || "{}"))
          bridge.batteryAvailable = d.available === true
          if (d.percent !== undefined) bridge.batteryPercent = Number(d.percent)
          if (d.status !== undefined) bridge.batteryStatus = String(d.status)
          if (d.powerDraw !== undefined) bridge.batteryPowerDraw = String(d.powerDraw)
          if (d.timeEstimate !== undefined) bridge.batteryTimeEstimate = String(d.timeEstimate)
          bridge.batteryLimitAvailable = d.batteryLimitAvailable === true
          if (d.batteryLimitMode) bridge.batteryLimitMode = String(d.batteryLimitMode)
          bridge.powerProfileAvailable = d.powerProfileAvailable === true
          if (d.powerProfile) bridge.powerProfile = String(d.powerProfile)
          if (Array.isArray(d.powerProfiles) && d.powerProfiles.length > 0) bridge.powerProfiles = d.powerProfiles
        } catch (e) {}
      }
    }
  }

  // ---------------------------------------------------------------- 9. tela bloqueada, idle e toggles
  function refreshLock() {
    if (bridge.testMode) return
    shellIdleFile.reload()
    if (!lockStateProc.running) lockStateProc.running = true
  }

  function parseShellIdle(text) {
    try {
      var cfg = JSON.parse(String(text || "{}"))
      if (cfg && cfg.idle && typeof cfg.idle === "object") {
        if (typeof cfg.idle.screensaver === "number") bridge.idleScreensaver = Math.round(cfg.idle.screensaver)
        if (typeof cfg.idle.lock === "number") bridge.idleLock = Math.round(cfg.idle.lock)
      }
    } catch (e) {}
  }

  function toggleStayAwake() {
    bridge.stayAwake = !bridge.stayAwake
    bridge.runDetached(["omarchy-toggle-idle"])
    if (!bridge.testMode) lockRecheck.restart()
  }

  function toggleScreensaver() {
    bridge.screensaverEnabled = !bridge.screensaverEnabled
    bridge.runDetached(["omarchy-toggle-screensaver"])
    if (!bridge.testMode) lockRecheck.restart()
  }

  function toggleSuspend() {
    bridge.suspendEnabled = !bridge.suspendEnabled
    bridge.runDetached(["omarchy-toggle-suspend"])
    if (!bridge.testMode) lockRecheck.restart()
  }

  function previewScreensaver() {
    bridge.runDetached(["omarchy-launch-screensaver"])
  }

  readonly property string lockStateScript: [
    "import json, os",
    "home = os.environ.get('HOME', '')",
    "stay_awake = os.path.isfile(os.path.join(home, '.local/state/omarchy/indicators/stay-awake'))",
    "ss_off = os.path.isfile(os.path.join(home, '.local/state/omarchy/toggles/screensaver-off'))",
    "sus_off = os.path.isfile(os.path.join(home, '.local/state/omarchy/toggles/suspend-off'))",
    "print(json.dumps({'stayAwake': stay_awake, 'screensaverEnabled': not ss_off, 'suspendEnabled': not sus_off}))"
  ].join("\n")

  Process {
    id: lockStateProc
    command: ["python3", "-c", bridge.lockStateScript]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(text || "{}"))
          bridge.stayAwake = d.stayAwake === true
          bridge.screensaverEnabled = d.screensaverEnabled !== false
          bridge.suspendEnabled = d.suspendEnabled !== false
        } catch (e) {}
      }
    }
  }

  Timer {
    id: lockRecheck
    interval: 600
    onTriggered: if (!bridge.testMode) bridge.refreshLock()
  }

  readonly property string writeIdleScript: [
    "import fcntl, json, os, shutil, subprocess, sys, tempfile",
    "field, val = sys.argv[1], int(sys.argv[2])",
    "if field not in ('screensaver', 'lock'): raise SystemExit(2)",
    "home = os.environ.get('HOME', '')",
    "cfg_home = os.environ.get('XDG_CONFIG_HOME') or os.path.join(home, '.config')",
    "state_home = os.environ.get('XDG_STATE_HOME') or os.path.join(home, '.local', 'state')",
    "path = os.path.join(cfg_home, 'omarchy', 'shell.json')",
    "lock_dir = os.path.join(state_home, 'pomar')",
    "os.makedirs(lock_dir, exist_ok=True)",
    "with open(os.path.join(lock_dir, '.shell.lock'), 'a+') as lf:",
    "  fcntl.flock(lf.fileno(), fcntl.LOCK_EX)",
    "  data = {}",
    "  if os.path.isfile(path):",
    "    with open(path, 'r', encoding='utf-8') as f: data = json.load(f)",
    "  if not isinstance(data, dict): raise SystemExit(1)",
    "  idle = data.get('idle')",
    "  if not isinstance(idle, dict): idle = {}",
    "  idle[field] = val",
    "  data['idle'] = idle",
    "  os.makedirs(os.path.dirname(path), exist_ok=True)",
    "  fd, tmp = tempfile.mkstemp(prefix='.shell.', suffix='.tmp', dir=os.path.dirname(path))",
    "  try:",
    "    with os.fdopen(fd, 'w', encoding='utf-8') as f:",
    "      json.dump(data, f, indent=2)",
    "      f.write('\\n')",
    "    os.replace(tmp, path)",
    "  except Exception:",
    "    try: os.unlink(tmp)",
    "    except OSError: pass",
    "    raise",
    "if shutil.which('omarchy-shell'):",
    "  subprocess.run(['omarchy-shell', '-q', 'shell', 'reloadConfig'], capture_output=True, timeout=3)"
  ].join("\n")

  function setIdleTimeout(field, seconds) {
    var safe = String(field || "")
    var secs = Math.max(0, Math.round(Number(seconds) || 0))
    if (safe === "screensaver") bridge.idleScreensaver = secs
    else if (safe === "lock") bridge.idleLock = secs
    else return

    if (bridge.testMode) {
      bridge.logTestRun(["shell-idle-set", safe, String(secs)])
      return
    }
    Quickshell.execDetached(["python3", "-c", bridge.writeIdleScript, safe, String(secs)])
  }

  function lockNow() {
    bridge.runDetached(["omarchy-system-lock"])
  }

  FileView {
    id: shellIdleFile
    path: (Quickshell.env("XDG_CONFIG_HOME") || (bridge.home + "/.config")) + "/omarchy/shell.json"
    watchChanges: !bridge.testMode
    printErrors: false
    onLoaded: if (!bridge.testMode) bridge.parseShellIdle(text())
    onFileChanged: if (!bridge.testMode) reload()
  }

  // ---------------------------------------------------------------- 10. aparência do Omarchy
  function refreshAppearance() {
    if (bridge.testMode) return
    if (!appearanceProc.running) appearanceProc.running = true
  }

  function setTheme(name) {
    var clean = bridge.cleanToken(name)
    if (!clean) return
    bridge.currentTheme = clean
    bridge.runDetached(["omarchy", "theme", "set", clean])
    if (!bridge.testMode) appearanceRecheck.restart()
  }

  function setFont(name) {
    var clean = bridge.cleanToken(name)
    if (!clean) return
    bridge.currentFont = clean
    bridge.runDetached(["omarchy", "font", "set", clean])
    if (!bridge.testMode) appearanceRecheck.restart()
  }

  function setIconTheme(name) {
    var clean = bridge.cleanToken(name)
    if (!clean) return
    bridge.currentIconTheme = clean
    bridge.runDetached(["omarchy", "icons", "set", clean])
    if (!bridge.testMode) appearanceRecheck.restart()
  }

  function toggleAnimations() {
    bridge.animationsEnabled = !bridge.animationsEnabled
    bridge.runDetached(["omarchy-toggle-animations"])
    if (!bridge.testMode) appearanceRecheck.restart()
  }

  function toggleWindowGaps() {
    bridge.windowGapsEnabled = !bridge.windowGapsEnabled
    bridge.runDetached(["omarchy-hyprland-window-gaps-toggle"])
    if (!bridge.testMode) appearanceRecheck.restart()
  }

  function openWallpaperSwitcher() {
    bridge.runDetached(["omarchy-theme-bg-switcher"])
  }

  Timer {
    id: appearanceRecheck
    interval: 1200
    onTriggered: if (!bridge.testMode) bridge.refreshAppearance()
  }

  readonly property string appearanceScript: [
    "import json, os, shutil, subprocess",
    "def run_lines(cmd, fallback_cmd=None, timeout=3):",
    "  for c in (cmd, fallback_cmd):",
    "    if not c or not shutil.which(c[0]): continue",
    "    try:",
    "      r = subprocess.run(c, capture_output=True, text=True, timeout=timeout)",
    "      if r.returncode == 0:",
    "        return [ln.strip() for ln in r.stdout.splitlines() if ln.strip()]",
    "    except Exception: pass",
    "  return []",
    "def run_one(cmd, fallback_cmd=None):",
    "  lines = run_lines(cmd, fallback_cmd, 3)",
    "  return lines[0] if lines else ''",
    "home = os.environ.get('HOME', '')",
    "themes = run_lines(['omarchy-theme-list'], ['omarchy', 'theme', 'list'])",
    "cur_theme = run_one(['omarchy-theme-current'], ['omarchy', 'theme', 'current'])",
    "fonts = run_lines(['omarchy-font-list'], ['omarchy', 'font', 'list'])",
    "cur_font = run_one(['omarchy-font-current'], ['omarchy', 'font', 'current'])",
    "icons = run_lines(['omarchy-icons-list'], ['omarchy', 'icons', 'list'])",
    "cur_icons = run_one(['omarchy-icons-current'], ['omarchy', 'icons', 'current'])",
    "no_anim = os.path.isfile(os.path.join(home, '.local/state/omarchy/toggles/hypr/no-animations.lua'))",
    "no_gaps = os.path.isfile(os.path.join(home, '.local/state/omarchy/toggles/hypr/window-no-gaps.lua'))",
    "print(json.dumps({",
    "  'allThemes': themes, 'currentTheme': cur_theme,",
    "  'allFonts': fonts, 'currentFont': cur_font,",
    "  'allIconThemes': icons, 'currentIconTheme': cur_icons,",
    "  'animationsEnabled': not no_anim, 'windowGapsEnabled': not no_gaps",
    "}))"
  ].join("\n")

  Process {
    id: appearanceProc
    command: ["python3", "-c", bridge.appearanceScript]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(text || "{}"))
          if (Array.isArray(d.allThemes)) bridge.allThemes = d.allThemes
          if (d.currentTheme !== undefined) bridge.currentTheme = String(d.currentTheme)
          if (Array.isArray(d.allFonts)) bridge.allFonts = d.allFonts
          if (d.currentFont !== undefined) bridge.currentFont = String(d.currentFont)
          if (Array.isArray(d.allIconThemes)) bridge.allIconThemes = d.allIconThemes
          if (d.currentIconTheme !== undefined) bridge.currentIconTheme = String(d.currentIconTheme)
          bridge.animationsEnabled = d.animationsEnabled !== false
          bridge.windowGapsEnabled = d.windowGapsEnabled !== false
        } catch (e) {}
      }
    }
  }
}
