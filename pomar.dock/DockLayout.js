.pragma library
.import "shared/Tokens.js" as Tokens

// Geometria do Dock no eixo principal (horizontal em "bottom", vertical em
// "left" e "right"): onde cada item fica e de que tamanho, com a ampliação
// do Mac. O Dock é uma fila de segmentos (margem, itens, vãos de arrasto,
// margem). Cada item ocupa `tamanho + respiro`, multiplicado pela presença
// (0 a 1), que anima a entrada e a saída de itens sem salto.
//
// A ampliação mede a distância do cursor até o centro de REPOUSO de cada
// ícone, em coordenadas da janela ao longo do eixo principal. Como o repouso
// não depende da ampliação, não há retroalimentação e nada treme. A fila
// ampliada é então ancorada no cursor: o ponto sob ele continua na mesma
// fração do mesmo segmento, então o ícone sob o cursor não foge dele e o Dock
// cresce para os dois lados.

function clamp(value, low, high) {
  return Math.max(low, Math.min(high, value))
}

// flow: [{ key, kind, presence }], kind = app | launchpad | settings | minimized | trash | separator | gap
// dims: { iconSize, magnifiedSize, gap, edge, sepWidth, center (ou centerX), span, vertical?, maxLength? }
// pointer: { pos (ou x / y), zoom }
function compute(flow, dims, pointer) {
  var s = dims.iconSize
  var m = Math.max(s, dims.magnifiedSize)
  var zoom = clamp(pointer && pointer.zoom !== undefined ? pointer.zoom : 0, 0, 1)
  var centerPos = dims.center !== undefined ? dims.center : (dims.centerX || 0)
  var pointerPos = 0
  if (pointer) {
    if (pointer.pos !== undefined) pointerPos = pointer.pos
    else if (dims.vertical) pointerPos = pointer.y !== undefined ? pointer.y : (pointer.x || 0)
    else pointerPos = pointer.x || 0
  }

  var segs = [{ pad: true, r: dims.edge }]
  for (var i = 0; i < flow.length; i++) {
    var item = flow[i]
    var presence = clamp(item.presence, 0, 1)
    var base = item.kind === "separator" ? dims.sepWidth : s + dims.gap
    segs.push({ item: item, presence: presence, r: base * presence })
  }
  segs.push({ pad: true, r: dims.edge })

  // Repouso: fila centrada ao longo do eixo principal.
  var restTotal = 0
  for (var a = 0; a < segs.length; a++) restTotal += segs[a].r
  var restStart = centerPos - restTotal / 2
  var cursor = restStart
  for (var b = 0; b < segs.length; b++) {
    segs[b].L = cursor
    segs[b].c = cursor + segs[b].r / 2
    cursor += segs[b].r
  }
  var restEnd = cursor

  // Tamanho ampliado de cada item pela curva em sino cos^2.
  var magTotal = 0
  for (var c = 0; c < segs.length; c++) {
    var seg = segs[c]
    if (seg.pad) { seg.size = 0; seg.M = seg.r; magTotal += seg.M; continue }
    if (seg.item.kind === "separator") { seg.size = dims.sepWidth; seg.M = seg.r; magTotal += seg.M; continue }
    var f = zoom > 0 ? Tokens.magnify(Math.abs(pointerPos - seg.c), dims.span) * zoom : 0
    seg.size = s + (m - s) * f
    var itemGap = dims.gap + (seg.size - s) * 0.12
    seg.M = (seg.size + itemGap) * seg.presence
    magTotal += seg.M
  }

  // Âncora: segmento de repouso sob o cursor e a fração dentro dele.
  var P = clamp(pointerPos, restStart, restEnd)
  var k = segs.length - 1
  for (var d = 0; d < segs.length; d++) {
    if (P < segs[d].L + segs[d].r) { k = d; break }
  }
  var t = segs[k].r > 0 ? clamp((P - segs[k].L) / segs[k].r, 0, 1) : 0
  var before = 0
  for (var e = 0; e < k; e++) before += segs[e].M
  var start = zoom > 0 ? P - t * segs[k].M - before : restStart

  // Se a fila ampliada encostar na borda útil da tela, segura dentro dela.
  if (dims.maxLength > 0 && magTotal <= dims.maxLength - 12) {
    start = clamp(start, 6, dims.maxLength - 6 - magTotal)
  }

  var out = {
    items: ({}),
    order: [],
    left: start,
    right: start,
    start: start,
    end: start,
    restLeft: restStart,
    restRight: restEnd,
    restStart: restStart,
    restEnd: restEnd,
    maxSize: s
  }
  var pos = start
  for (var g = 0; g < segs.length; g++) {
    var sg = segs[g]
    if (!sg.pad) {
      out.items[sg.item.key] = {
        key: sg.item.key,
        kind: sg.item.kind,
        center: pos + sg.M / 2,
        size: sg.size,
        slotLeft: pos,
        slotWidth: sg.M,
        slotStart: pos,
        slotSize: sg.M,
        restCenter: sg.c,
        presence: sg.presence
      }
      out.order.push(sg.item.key)
      if (sg.item.kind !== "separator" && sg.item.kind !== "gap") out.maxSize = Math.max(out.maxSize, sg.size)
    }
    pos += sg.M
  }
  out.right = pos
  out.end = pos
  return out
}

// Item cujo segmento contém pos (os segmentos são contíguos). Ignora vãos.
function keyAt(layout, pos) {
  if (!layout || pos < layout.start || pos > layout.end) return ""
  var best = ""
  var bestDistance = Infinity
  for (var i = 0; i < layout.order.length; i++) {
    var slot = layout.items[layout.order[i]]
    if (slot.kind === "gap" || slot.presence < 0.5) continue
    if (pos >= slot.slotStart && pos < slot.slotStart + slot.slotSize) return slot.key
    var distance = Math.abs(pos - slot.center)
    if (distance < bestDistance) { bestDistance = distance; best = slot.key }
  }
  return best
}
