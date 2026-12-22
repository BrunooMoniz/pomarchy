.pragma library

// Formato de cada ícone de app, medido uma vez pelo canal alfa (64x64):
// - "full": já é um squircle ou quadrado arredondado cheio (ex.: Obsidian,
//   T3 Code, WhatsApp Business, Ajustes do Pomarchy); recebe a máscara
//   squircle contínua do macOS sem distorção e sem cortar bordas anti-aliased;
// - "free": redondo, pasta assimétrica, formato livre ou quadrado com moldura
//   e padding externo (ex.: Chrome, WhatsApp, Slack, Folio, Foot); vai para
//   dentro de uma placa squircle elegante no estilo do macOS.
// O resultado fica guardado por caminho de ícone enquanto o shell viver.

var shapes = ({})
var FULL_BOX = { x0: 0, y0: 0, x1: 1, y1: 1 }

function known(src) {
  return Object.prototype.hasOwnProperty.call(shapes, String(src || ""))
}

function lookup(src, version) {
  var entry = shapes[String(src || "")]
  return entry ? entry.shape : "unknown"
}

function box(src, version) {
  var entry = shapes[String(src || "")]
  return entry && entry.box ? entry.box : FULL_BOX
}

function alphaAt(data, n, x, y) {
  var cx = x < 0 ? 0 : (x >= n ? n - 1 : x)
  var cy = y < 0 ? 0 : (y >= n ? n - 1 : y)
  return data[(cy * n + cx) * 4 + 3]
}

// data: RGBA de n x n pixels (Canvas.getImageData().data; padrão 64x64).
function classify(data, n) {
  var minX = n, minY = n, maxX = -1, maxY = -1
  var solidMinX = n, solidMinY = n, solidMaxX = -1, solidMaxY = -1
  var alphaSum = 0

  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      var a = data[(y * n + x) * 4 + 3]
      if (a > 32) {
        if (x < minX) minX = x
        if (x > maxX) maxX = x
        if (y < minY) minY = y
        if (y > maxY) maxY = y
      }
      if (a > 128) {
        if (x < solidMinX) solidMinX = x
        if (x > solidMaxX) solidMaxX = x
        if (y < solidMinY) solidMinY = y
        if (y > solidMaxY) solidMaxY = y
      }
      if (a > 16) alphaSum += a / 255.0
    }
  }

  if (maxX < minX || solidMaxX < solidMinX) return { shape: "free", box: FULL_BOX }

  var w = maxX - minX + 1
  var h = maxY - minY + 1
  var fill = alphaSum / (w * h)
  var cover = Math.min(w, h) / n
  var aspect = Math.min(w, h) / Math.max(w, h)

  // Verifica continuidade nas 4 bordas centrais (28%..72% de cada lado):
  // rejeita pastas com aba (folio.svg) e formatos assimétricos.
  var inset = Math.max(1, Math.round(n / 32))
  var xStart = minX + Math.floor(w * 0.28)
  var xEnd = maxX - Math.floor(w * 0.28)
  var yStart = minY + Math.floor(h * 0.28)
  var yEnd = maxY - Math.floor(h * 0.28)

  var topHits = 0, botHits = 0, xCount = Math.max(1, xEnd - xStart + 1)
  for (var xi = xStart; xi <= xEnd; xi++) {
    if (alphaAt(data, n, xi, minY + inset) > 128) topHits++
    if (alphaAt(data, n, xi, maxY - inset) > 128) botHits++
  }
  var leftHits = 0, rightHits = 0, yCount = Math.max(1, yEnd - yStart + 1)
  for (var yi = yStart; yi <= yEnd; yi++) {
    if (alphaAt(data, n, minX + inset, yi) > 128) leftHits++
    if (alphaAt(data, n, maxX - inset, yi) > 128) rightHits++
  }
  var minEdge = Math.min(topHits / xCount, botHits / xCount, leftHits / yCount, rightHits / yCount)

  // Cantos externos (4% de recuo): quadrados retos com moldura/padding (como foot.svg)
  // têm os 4 cantos opacos; squircles reais têm os 4 cantos externos transparentes.
  var dx4 = Math.max(1, Math.floor(w * 0.04))
  var dy4 = Math.max(1, Math.floor(h * 0.04))
  var sharpCorners = 0
  if (alphaAt(data, n, minX + dx4, minY + dy4) > 160) sharpCorners++
  if (alphaAt(data, n, maxX - dx4, minY + dy4) > 160) sharpCorners++
  if (alphaAt(data, n, minX + dx4, maxY - dy4) > 160) sharpCorners++
  if (alphaAt(data, n, maxX - dx4, maxY - dy4) > 160) sharpCorners++

  // Cantos internos do squircle (14% de recuo): squircles e quadrados têm os 4
  // opacos; círculos (Chrome, Discord, WhatsApp) têm 0 ou 1.
  var dx14 = Math.max(1, Math.floor(w * 0.14))
  var dy14 = Math.max(1, Math.floor(h * 0.14))
  var squircleCorners = 0
  if (alphaAt(data, n, minX + dx14, minY + dy14) > 160) squircleCorners++
  if (alphaAt(data, n, maxX - dx14, minY + dy14) > 160) squircleCorners++
  if (alphaAt(data, n, minX + dx14, maxY - dy14) > 160) squircleCorners++
  if (alphaAt(data, n, maxX - dx14, maxY - dy14) > 160) squircleCorners++

  // Quadrado de cantos quase retos com padding externo significativo (ex.: foot.svg,
  // omarchy-terminal) vai para a placa "free" em vez de sofrer zoom na moldura e ter
  // os cantos da moldura amputados pela máscara squircle.
  var sharpPadded = sharpCorners === 4 && cover < 0.90

  var full = aspect >= 0.92
    && minEdge >= 0.85
    && squircleCorners === 4
    && fill >= 0.88
    && cover >= 0.78
    && !sharpPadded

  var measuredBox
  if (cover >= 0.95 && aspect >= 0.95) {
    // Já ocupa o canvas todo: nunca recortar para preservar bordas anti-aliased.
    measuredBox = FULL_BOX
  } else if (full) {
    // Squircle com margem externa (ex.: grid HIG 824/1024): usa os limites sólidos
    // para encostar na máscara squircle sem fresta transparente.
    measuredBox = {
      x0: solidMinX / n,
      y0: solidMinY / n,
      x1: (solidMaxX + 1) / n,
      y1: (solidMaxY + 1) / n
    }
  } else {
    measuredBox = {
      x0: minX / n,
      y0: minY / n,
      x1: (maxX + 1) / n,
      y1: (maxY + 1) / n
    }
  }

  return { shape: full ? "full" : "free", box: measuredBox }
}

function remember(src, data, n) {
  shapes[String(src || "")] = classify(data, n)
  return shapes[String(src || "")]
}
