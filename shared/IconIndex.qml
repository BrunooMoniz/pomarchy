import QtQuick
import Quickshell
import Quickshell.Io

// Índice próprio de ícones XDG (apps/devices) para todos os plugins do Pomarchy.
//
// No Omarchy 4.6, `shell.appLibrary` só é injetado em plugins com kind "menu",
// deixando `appLibrary === null` em `pomar.dock`, `pomar.launchpad`,
// `pomar.switcher` e `pomar.settings`. Sem este índice, `Quickshell.iconPath`
// não reescaneia `~/.local/share/icons/hicolor` após o início do shell e colide
// com ícones de `actions` (ex.: `calendar`).
//
// Expõe a mesma interface `iconSource(candidates)` esperada por `Apps.js`.
Item {
  id: root

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string xdgDataHome: Quickshell.env("XDG_DATA_HOME") || (home + "/.local/share")
  readonly property string xdgDataDirs: Quickshell.env("XDG_DATA_DIRS") || "/usr/local/share:/usr/share"
  readonly property string stateRevisionPath: home + "/.local/state/omarchy/current/icons.revision"

  property var map: ({})
  property int revision: 0
  property bool ready: false

  function rescan() {
    if (!scanProc.running) scanProc.running = true
  }

  function iconSource(candidates) {
    if (!candidates) return ""
    var list = Array.isArray(candidates) ? candidates : [candidates]
    for (var i = 0; i < list.length; i++) {
      var raw = String(list[i] || "").trim()
      if (!raw) continue
      if (raw.indexOf("file://") === 0) return raw
      if (raw.charAt(0) === "/") return "file://" + raw
      var key = raw.replace(/\.(png|svg|xpm|webp|ico)$/i, "").toLowerCase()
      var hit = root.map[key]
      if (hit) return "file://" + hit
    }
    return ""
  }

  // Script Python leve (~25 ms): varre ~/.local/share/icons, ~/.icons,
  // /usr/share/icons e /usr/share/pixmaps priorizando ícones do usuário,
  // contexto apps/devices, SVG ou maior PNG.
  readonly property string scanScript: [
    "import json, os, re",
    "home = os.environ.get('HOME', '')",
    "xdg_home = os.environ.get('XDG_DATA_HOME') or os.path.join(home, '.local', 'share')",
    "xdg_dirs = [d for d in (os.environ.get('XDG_DATA_DIRS') or '/usr/local/share:/usr/share').split(':') if d]",
    "EXTS = {'.svg': 3, '.png': 2, '.webp': 2, '.xpm': 1}",
    "GOOD_CTX = {'apps': 4, 'devices': 3, 'places': 2, 'categories': 1}",
    "BAD_CTX = {'actions', 'animations', 'emblems', 'emotes', 'intl', 'mimetypes', 'panel', 'status', 'stock'}",
    "best = {}",
    "def size_score(part):",
    "  if part == 'scalable': return 1024",
    "  m = re.match(r'^(\\d+)x(\\d+)(?:@(\\d+))?$', part)",
    "  if m: return int(m.group(1)) * int(m.group(3) or 1)",
    "  if part.isdigit(): return int(part)",
    "  return 0",
    "def consider(name, path, rank):",
    "  k = name.lower()",
    "  prev = best.get(k)",
    "  if prev is None or rank > prev[0]: best[k] = (rank, path)",
    "def scan_theme(root_dir, tier):",
    "  if not os.path.isdir(root_dir): return",
    "  for dirpath, dirnames, filenames in os.walk(root_dir):",
    "    rel = os.path.relpath(dirpath, root_dir)",
    "    parts = [] if rel == '.' else rel.split(os.sep)",
    "    if len(parts) > 3: dirnames[:] = []; continue",
    "    if any(p in BAD_CTX for p in parts): dirnames[:] = []; continue",
    "    ctx = 0; sz = 0",
    "    for p in parts:",
    "      if p in GOOD_CTX: ctx = max(ctx, GOOD_CTX[p])",
    "      sz = max(sz, size_score(p))",
    "    if parts and ctx == 0 and sz == 0: continue",
    "    for fn in filenames:",
    "      stem, ext = os.path.splitext(fn)",
    "      ext_l = ext.lower()",
    "      if ext_l not in EXTS: continue",
    "      if stem.endswith('-symbolic'): continue",
    "      path = os.path.join(dirpath, fn)",
    "      if 'Adwaita' in root_dir and stem == 'application-x-executable' and ext_l == '.svg': continue",
    "      is_svg = 1 if ext_l == '.svg' else 0",
    "      rank = (tier, ctx, sz if not is_svg else 512, is_svg, EXTS[ext_l])",
    "      consider(stem, path, rank)",
    "def scan_flat(root_dir, tier):",
    "  if not os.path.isdir(root_dir): return",
    "  try: entries = os.listdir(root_dir)",
    "  except OSError: return",
    "  for fn in entries:",
    "    stem, ext = os.path.splitext(fn)",
    "    if ext.lower() not in EXTS: continue",
    "    p = os.path.join(root_dir, fn)",
    "    if os.path.isfile(p): consider(stem, p, (tier, 2, 256, 1 if ext.lower()=='.svg' else 0, EXTS[ext.lower()]))",
    "user_icons = os.path.join(xdg_home, 'icons')",
    "scan_theme(os.path.join(user_icons, 'hicolor'), 100)",
    "scan_flat(user_icons, 95)",
    "scan_theme(os.path.join(home, '.icons', 'hicolor'), 90)",
    "scan_flat(os.path.join(home, '.icons'), 85)",
    "for d in xdg_dirs:",
    "  ic = os.path.join(d, 'icons')",
    "  scan_theme(os.path.join(ic, 'hicolor'), 70)",
    "  scan_flat(os.path.join(d, 'pixmaps'), 60)",
    "  scan_theme(os.path.join(ic, 'breeze'), 40)",
    "  scan_theme(os.path.join(ic, 'breeze-dark'), 35)",
    "  scan_theme(os.path.join(ic, 'Adwaita'), 20)",
    "print(json.dumps({k: v[1] for k, v in best.items()}))"
  ].join("\n")

  Process {
    id: scanProc
    command: ["python3", "-c", root.scanScript]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var parsed = JSON.parse(String(text || "{}"))
          if (parsed && typeof parsed === "object") {
            root.map = parsed
            root.ready = true
            root.revision += 1
          }
        } catch (e) {
          root.ready = true
        }
      }
    }
  }

  FileView {
    path: root.stateRevisionPath
    watchChanges: true
    printErrors: false
    onFileChanged: rescanDebounce.restart()
    onLoaded: rescanDebounce.restart()
  }

  Timer {
    id: rescanDebounce
    interval: 250
    onTriggered: root.rescan()
  }

  Component.onCompleted: root.rescan()
}
