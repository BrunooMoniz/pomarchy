import QtQuick
import Quickshell

// Reproduz efeitos sonoros curtos estilo macOS (lixeira e alertas) via PipeWire
// (`pw-play`) ou fallback PulseAudio (`paplay`), sem bloquear a interface.
// Em POMAR_TEST=1 só registra no log ("POMAR_SOUND ...") sem tocar áudio real.
Item {
  id: root

  property var settings: null
  readonly property bool testMode: Quickshell.env("POMAR_TEST") === "1"
  readonly property string home: Quickshell.env("HOME") || ""

  function stripFileUrl(url) {
    var s = String(url || "")
    if (s.indexOf("file://") === 0) s = s.slice(7)
    try { return decodeURIComponent(s) } catch (e) { return s }
  }

  function soundCandidates(name) {
    var safe = String(name || "").replace(/[^a-zA-Z0-9._-]/g, "")
    if (!safe) return []
    var list = []
    var envDir = Quickshell.env("POMAR_SOUNDS_DIR")
    if (envDir) list.push(envDir + "/" + safe + ".wav")
    list.push(stripFileUrl(Qt.resolvedUrl("../../../sounds/" + safe + ".wav")))
    list.push(stripFileUrl(Qt.resolvedUrl("../sounds/" + safe + ".wav")))
    if (home) list.push(home + "/.local/share/pomar/current/sounds/" + safe + ".wav")
    if (safe === "trash-empty") list.push("/usr/share/sounds/freedesktop/stereo/trash-empty.oga")
    return list
  }

  function effectiveVolume(overridePct) {
    var raw = overridePct !== undefined && overridePct !== null
      ? Number(overridePct)
      : (settings ? Number(settings.get("sounds.volume", 80)) : 80)
    if (isNaN(raw)) raw = 80
    return Math.max(0, Math.min(100, Math.round(raw)))
  }

  function play(name, overridePct) {
    var safe = String(name || "").replace(/[^a-zA-Z0-9._-]/g, "")
    if (!safe) return
    var volPct = effectiveVolume(overridePct)
    if (volPct <= 0) return
    if (testMode) {
      console.log("POMAR_SOUND " + safe + " vol=" + volPct)
      return
    }
    var candidates = soundCandidates(safe)
    var pwVol = (volPct / 100.0).toFixed(3)
    var paVol = String(Math.round((volPct / 100.0) * 65536))
    // Seleciona o primeiro arquivo existente e dispara pw-play (ou paplay).
    var args = [
      "sh", "-c",
      'pwvol="$1"; pavol="$2"; shift 2; ' +
      'for f in "$@"; do ' +
        'if [ -f "$f" ]; then ' +
          'if command -v pw-play >/dev/null 2>&1; then exec pw-play --media-role=Notification --volume "$pwvol" "$f"; ' +
          'elif command -v paplay >/dev/null 2>&1; then exec paplay "--volume=$pavol" "$f"; fi; ' +
          'exit 0; ' +
        'fi; ' +
      'done',
      "--", pwVol, paVol
    ].concat(candidates)
    Quickshell.execDetached(args)
  }

  function trashSoundEnabled() {
    if (!settings) return true
    if (settings.get("sounds.enabled", true) === false) return false
    if (settings.get("sounds.trash", true) === false) return false
    if (settings.get("dock.trashSound", true) === false) return false
    return true
  }

  function playTrashEmpty(force) {
    if (!force && !trashSoundEnabled()) return
    play("trash-empty")
  }

  function playTrashMove(force) {
    if (!force && !trashSoundEnabled()) return
    play("trash-move")
  }

  function playAlert(alertName, force) {
    if (!force && settings && settings.get("sounds.enabled", true) === false) return
    var chosen = String(alertName || (settings ? settings.get("sounds.alert", "tink") : "tink") || "tink")
    play("alert-" + chosen)
  }
}
