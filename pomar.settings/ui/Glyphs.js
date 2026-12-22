.pragma library

// Glifos próprios do Pomarchy, numa grade de 24 unidades. Cada um tem a parte
// traçada ("stroke") e a parte preenchida ("fill", regra par-ímpar: um
// subcaminho dentro de outro vira furo). Nada copiado de ícones da Apple.

function f(n) {
  return Math.round(n * 100) / 100
}

function roundRect(x, y, w, h, r) {
  return "M" + f(x + r) + " " + f(y) + " H" + f(x + w - r)
    + " A" + f(r) + " " + f(r) + " 0 0 1 " + f(x + w) + " " + f(y + r)
    + " V" + f(y + h - r)
    + " A" + f(r) + " " + f(r) + " 0 0 1 " + f(x + w - r) + " " + f(y + h)
    + " H" + f(x + r)
    + " A" + f(r) + " " + f(r) + " 0 0 1 " + f(x) + " " + f(y + h - r)
    + " V" + f(y + r)
    + " A" + f(r) + " " + f(r) + " 0 0 1 " + f(x + r) + " " + f(y) + " Z "
}

function circle(cx, cy, r) {
  return "M" + f(cx + r) + " " + f(cy)
    + " A" + f(r) + " " + f(r) + " 0 1 0 " + f(cx - r) + " " + f(cy)
    + " A" + f(r) + " " + f(r) + " 0 1 0 " + f(cx + r) + " " + f(cy) + " Z "
}

// Engrenagem gerada: dentes trapezoidais sobre um aro, furo no meio.
function gear() {
  var teeth = 8
  var outer = 10.4
  var root = 8.0
  var step = Math.PI * 2 / teeth
  var tip = 0.15
  var base = 0.25
  var d = ""
  for (var i = 0; i < teeth; i++) {
    var a = i * step - Math.PI / 2
    var p = [
      [a - base, root], [a - tip, outer], [a + tip, outer], [a + base, root]
    ]
    for (var k = 0; k < p.length; k++) {
      var x = 12 + Math.cos(p[k][0]) * p[k][1]
      var y = 12 + Math.sin(p[k][0]) * p[k][1]
      d += (i === 0 && k === 0 ? "M" : "L") + f(x) + " " + f(y) + " "
    }
    var next = (i + 1) * step - Math.PI / 2 - base
    d += "A" + f(root) + " " + f(root) + " 0 0 1 " + f(12 + Math.cos(next) * root) + " " + f(12 + Math.sin(next) * root) + " "
  }
  d += "Z "
  return d + circle(12, 12, 3.4)
}

var GLYPHS = {
  gear: { fill: gear() },
  dock: {
    stroke: roundRect(3, 4.5, 18, 14.5, 3),
    fill: roundRect(6.5, 14, 11, 2.6, 1.3)
  },
  menubar: {
    stroke: roundRect(3, 4.5, 18, 14.5, 3),
    fill: "M3 7.5 A3 3 0 0 1 6 4.5 H18 A3 3 0 0 1 21 7.5 V9.2 H3 Z"
  },
  mission: {
    fill: roundRect(2.5, 3.5, 5.6, 3.6, 1) + roundRect(9.2, 3.5, 5.6, 3.6, 1) + roundRect(15.9, 3.5, 5.6, 3.6, 1)
      + roundRect(2.5, 9.5, 8.8, 10.5, 1.8) + roundRect(12.7, 9.5, 8.8, 10.5, 1.8)
  },
  trackpad: {
    stroke: roundRect(3, 5, 18, 14, 3),
    fill: circle(9.6, 10.6, 1.7) + circle(14.4, 10.6, 1.7)
  },
  keyboard: {
    stroke: roundRect(2, 6, 20, 12.5, 2.6),
    fill: roundRect(5, 8.7, 2.1, 1.9, 0.5) + roundRect(8.4, 8.7, 2.1, 1.9, 0.5) + roundRect(11.8, 8.7, 2.1, 1.9, 0.5)
      + roundRect(15.2, 8.7, 2.1, 1.9, 0.5) + roundRect(5, 11.6, 2.1, 1.9, 0.5) + roundRect(8.4, 11.6, 2.1, 1.9, 0.5)
      + roundRect(11.8, 11.6, 2.1, 1.9, 0.5) + roundRect(15.2, 11.6, 2.1, 1.9, 0.5) + roundRect(7.4, 14.5, 9.2, 1.9, 0.9)
  },
  leaf: {
    stroke: "M4.2 20.6 L8.6 16.2",
    fill: "M6.4 18.2 C4.6 11.4 9.4 4.9 20 4 C20.6 14.4 14.6 20 6.4 18.2 Z "
      + "M7.6 16.6 L15.8 8.4 L16.5 9.1 L8.3 17.3 Z"
  },
  launchpad: {
    fill: roundRect(3.5, 3.5, 4.6, 4.6, 1.3) + roundRect(9.7, 3.5, 4.6, 4.6, 1.3) + roundRect(15.9, 3.5, 4.6, 4.6, 1.3)
      + roundRect(3.5, 9.7, 4.6, 4.6, 1.3) + roundRect(9.7, 9.7, 4.6, 4.6, 1.3) + roundRect(15.9, 9.7, 4.6, 4.6, 1.3)
      + roundRect(3.5, 15.9, 4.6, 4.6, 1.3) + roundRect(9.7, 15.9, 4.6, 4.6, 1.3) + roundRect(15.9, 15.9, 4.6, 4.6, 1.3)
  },
  wifi: {
    stroke: "M3 9.2 A13.2 13.2 0 0 1 21 9.2 M6.2 12.6 A8.6 8.6 0 0 1 17.8 12.6 M9.4 16 A4.2 4.2 0 0 1 14.6 16",
    fill: circle(12, 19.2, 1.6)
  },
  bluetooth: {
    stroke: "M7.2 7.6 L16.8 16.4 L12 20.4 V3.6 L16.8 7.6 L7.2 16.4"
  },
  sound: {
    fill: "M4 9.5 H7.8 L12.6 5.2 V18.8 L7.8 14.5 H4 A1.2 1.2 0 0 1 2.8 13.3 V10.7 A1.2 1.2 0 0 1 4 9.5 Z",
    stroke: "M15.6 8.8 A4.5 4.5 0 0 1 15.6 15.2 M18.2 6.2 A8 8 0 0 1 18.2 17.8"
  },
  mute: {
    fill: "M4 9.5 H7.8 L12.6 5.2 V18.8 L7.8 14.5 H4 A1.2 1.2 0 0 1 2.8 13.3 V10.7 A1.2 1.2 0 0 1 4 9.5 Z",
    stroke: "M16 9.2 L20.8 14.8 M20.8 9.2 L16 14.8"
  },
  mic: {
    stroke: "M7.5 11 A4.5 4.5 0 0 0 16.5 11 M12 15.5 V19.5 M9 19.5 H15",
    fill: roundRect(9.2, 4, 5.6, 9, 2.8)
  },
  bell: {
    fill: "M12 3.5 A5.5 5.5 0 0 0 6.5 9 V13.6 L4.6 16.2 A0.8 0.8 0 0 0 5.3 17.5 H18.7 A0.8 0.8 0 0 0 19.4 16.2 L17.5 13.6 V9 A5.5 5.5 0 0 0 12 3.5 Z",
    stroke: "M9.8 19.4 A2.3 2.3 0 0 0 14.2 19.4"
  },
  appearance: {
    stroke: circle(12, 12, 8.2),
    fill: "M12 3.8 A8.2 8.2 0 0 1 12 20.2 Z"
  },
  wallpaper: {
    stroke: roundRect(3, 4.5, 18, 15, 2.8),
    fill: circle(8.4, 9.2, 1.8) + "M5.2 17.5 L10 12.2 L13.4 15.5 L16 12.8 L19 17.5 Z"
  },
  display: {
    stroke: roundRect(2.8, 4.2, 18.4, 12.2, 2.2) + "M12 16.4 V19.8 M8.2 19.8 H15.8"
  },
  lock: {
    stroke: "M8.2 10.6 V7.8 A3.8 3.8 0 0 1 15.8 7.8 V10.6",
    fill: roundRect(5.2, 10.6, 13.6, 9.8, 2.4) + circle(12, 15.3, 1.5)
  },
  battery: {
    stroke: roundRect(2.5, 6.8, 16.5, 10.4, 2.4),
    fill: roundRect(5.2, 9.4, 10.2, 5.2, 1.1) + roundRect(19.8, 10, 1.8, 4, 0.8)
  },
  bolt: {
    fill: "M13.4 3 L6.2 13 H11.4 L10.6 21 L17.8 11 H12.6 Z"
  },
  search: {
    stroke: circle(10.5, 10.5, 6.1) + "M15.1 15.1 L20 20"
  },
  user: {
    fill: circle(12, 8.2, 3.8) + "M4.8 19.8 C5.2 15.4 8.2 13.5 12 13.5 C15.8 13.5 18.8 15.4 19.2 19.8 Z"
  },
  play: {
    fill: "M7.6 5.4 L18.8 12 L7.6 18.6 Z"
  },
  plus: {
    stroke: "M12 5.5 V18.5 M5.5 12 H18.5"
  },
  cpu: {
    stroke: roundRect(6.5, 6.5, 11, 11, 2)
      + "M9.5 3.5 V6.5 M14.5 3.5 V6.5 M9.5 17.5 V20.5 M14.5 17.5 V20.5 "
      + "M3.5 9.5 H6.5 M3.5 14.5 H6.5 M17.5 9.5 H20.5 M17.5 14.5 H20.5",
    fill: roundRect(9.5, 9.5, 5, 5, 0.9)
  },
  expand: {
    stroke: "M7 17 L17 7 M11.5 7 H17 V12.5 M12.5 17 H7 V11.5"
  },
  refresh: {
    stroke: "M18.6 11 A6.8 6.8 0 1 0 17.2 16.6 M19 5.8 V11.2 H13.6"
  },
  globe: {
    stroke: circle(12, 12, 8.2) + "M4 12 H20 M12 3.8 C15 6.5 15 17.5 12 20.2 C9 17.5 9 6.5 12 3.8"
  },
  laptop: {
    stroke: roundRect(4.2, 5.2, 15.6, 10.6, 1.8) + "M2.4 18.2 H21.6"
  },
  clock: {
    stroke: circle(12, 12, 8.2) + "M12 7.2 V12.2 L15.4 14.2"
  },
  trash: {
    stroke: "M4.5 7 H19.5 M9.5 7 V5.2 A1 1 0 0 1 10.5 4.2 H13.5 A1 1 0 0 1 14.5 5.2 V7 M6.5 7 L7.4 18.6 A1.6 1.6 0 0 0 9 20 H15 A1.6 1.6 0 0 0 16.6 18.6 L17.5 7 M10.2 10.5 V16.5 M13.8 10.5 V16.5"
  },
  close: { stroke: "M7 7 L17 17 M17 7 L7 17" },
  minus: { stroke: "M6.5 12 H17.5" },
  check: { stroke: "M5.5 12.6 L10 17 L18.6 7.6" },
  chevronLeft: { stroke: "M14.5 6 L8.5 12 L14.5 18" },
  chevronRight: { stroke: "M9.5 6 L15.5 12 L9.5 18" },
  chevronDown: { stroke: "M6 9.5 L12 15.5 L18 9.5" },
  chevronUpDown: { stroke: "M7.8 9.2 L12 5 L16.2 9.2 M7.8 14.8 L12 19 L16.2 14.8" },
  arrowUp: { stroke: "M12 19.5 V5 M6.5 10.5 L12 5 L17.5 10.5" },
  arrowDown: { stroke: "M12 4.5 V19 M6.5 13.5 L12 19 L17.5 13.5" },
  arrowLeft: { stroke: "M19.5 12 H5 M10.5 6.5 L5 12 L10.5 17.5" },
  arrowRight: { stroke: "M4.5 12 H19 M13.5 6.5 L19 12 L13.5 17.5" },
  external: { stroke: "M13.5 4.5 H19.5 V10.5 M19.5 4.5 L11.5 12.5 M17.5 14 V17.5 A2 2 0 0 1 15.5 19.5 H6.5 A2 2 0 0 1 4.5 17.5 V8.5 A2 2 0 0 1 6.5 6.5 H10" },
  pointer: {
    stroke: "M6 2.8 L6 19.6 L10.3 15.7 L13.1 21.7 L15.9 20.4 L13.1 14.5 L18.9 14.3 Z",
    fill: "M6 2.8 L6 19.6 L10.3 15.7 L13.1 21.7 L15.9 20.4 L13.1 14.5 L18.9 14.3 Z"
  },
  sun: {
    stroke: "M12 2.8 V4.6 M12 19.4 V21.2 M2.8 12 H4.6 M19.4 12 H21.2 M5.5 5.5 L6.8 6.8 M17.2 17.2 L18.5 18.5 M5.5 18.5 L6.8 17.2 M17.2 6.8 L18.5 5.5",
    fill: circle(12, 12, 4.6)
  },
  moon: { fill: "M15.6 3.4 A8.8 8.8 0 1 0 20.6 16.2 A7.2 7.2 0 0 1 15.6 3.4 Z" },
  sparkle: { fill: "M12 3 C12.8 8.4 15.6 11.2 21 12 C15.6 12.8 12.8 15.6 12 21 C11.2 15.6 8.4 12.8 3 12 C8.4 11.2 11.2 8.4 12 3 Z" },
  mouse: {
    stroke: roundRect(6.5, 3, 11, 18, 5.5),
    fill: roundRect(11, 6.4, 2, 4.2, 1)
  },
  copy: {
    stroke: roundRect(8.5, 8.5, 11.5, 11.5, 2.2)
      + "M15.5 8.5 V6.2 A2.2 2.2 0 0 0 13.3 4 H6.2 A2.2 2.2 0 0 0 4 6.2 V13.3 A2.2 2.2 0 0 0 6.2 15.5 H8.5"
  },
  shield: {
    stroke: "M12 3.2 L19.2 6.2 V11.6 C19.2 16.2 16 19.6 12 21 C8 19.6 4.8 16.2 4.8 11.6 V6.2 Z"
  },
  font: {
    stroke: "M5.5 19 L11 5 H13 L18.5 19 M7.8 14.4 H16.2"
  },
  sliders: {
    stroke: "M4 7 H7.4 M12.6 7 H20 M4 12 H13.4 M18.6 12 H20 M4 17 H9.4 M14.6 17 H20",
    fill: circle(10, 7, 2.1) + circle(16, 12, 2.1) + circle(12, 17, 2.1)
  },
  apps: {
    fill: roundRect(3.8, 3.8, 7, 7, 1.8) + roundRect(13.2, 3.8, 7, 7, 1.8)
      + roundRect(3.8, 13.2, 7, 7, 1.8) + roundRect(13.2, 13.2, 7, 7, 1.8)
  },
  harddrive: {
    stroke: roundRect(3, 6.2, 18, 11.6, 2.6) + "M3 13.4 H21",
    fill: circle(17, 15.6, 1.1) + circle(13.8, 15.6, 1.1)
  },
  power: {
    stroke: "M12 3.8 V11.5 M7.2 6.8 A7.5 7.5 0 1 0 16.8 6.8"
  },
  wifiOff: {
    stroke: "M3.8 3.8 L20.2 20.2 M8.8 7.1 A13.2 13.2 0 0 1 21 9.2 M3 9.2 A13.2 13.2 0 0 1 5.6 7.8 M11.6 11.2 A8.6 8.6 0 0 1 17.8 12.6 M6.2 12.6 A8.6 8.6 0 0 1 8.4 11.3 M9.4 16 A4.2 4.2 0 0 1 14.6 16",
    fill: circle(12, 19.2, 1.6)
  },
  disconnect: {
    stroke: "M9.5 14.5 L7.2 16.8 A3.2 3.2 0 0 1 2.7 12.3 L5 10 M14.5 9.5 L16.8 7.2 A3.2 3.2 0 0 1 21.3 11.7 L19 14 M7.8 7.8 L5.6 5.6 M18.4 18.4 L16.2 16.2"
  }
}

function get(name) {
  return GLYPHS[name] || {}
}
