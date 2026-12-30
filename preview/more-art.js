// More pictures, drawn with the tools in art.js: the still parts of the premium jellies, their stardust, the seals of
// the last ranks, and everything that lives in the background. y points up.

// MARK: Premium jellies

// The seals' colors.
const SEAL_COLORS = {
  tempest: { light: "#e6f0ff", base: "#5b78e0", shade: "#232c78" }, leviathan: { light: "#fff0b0", base: "#22b892", shade: "#0b5a5e" }, eclipse: { light: "#fff0b8", base: "#f08a30", shade: "#7a1430" },
};
// What is where in the bell, for the drawing that runs on the graphics chip: red is the inside, green the bright line
// around it, and blue the dark ink.
function bellPath({ half, top, rim, low, flare }) {
  const path = new Path2D(); path.moveTo(-rim, low);
  path.bezierCurveTo(-half * 1.12, low + (top - low) * 0.5, -half * 0.68, top, 0, top);
  path.bezierCurveTo(half * 0.68, top, half * 1.12, low + (top - low) * 0.5, rim, low);
  for (let i = 0; i < 5; i++) {
    const from = rim - i * 2 * rim / 5, to = from - 2 * rim / 5, lift = Math.abs((from + to) / 2) / rim * flare;
    path.bezierCurveTo(from + 0.6, low - 5.4 + lift, to - 0.6, low - 5.4 + lift, to, low);
  }
  path.closePath(); return path;
}
function drawMask(c, pose) {
  c.fillStyle = "#000"; c.fillRect(0, 0, 64, 64); c.translate(32, JELLY.centerY); c.lineJoin = "round";
  const path = bellPath(pose);
  c.strokeStyle = "#00f"; c.lineWidth = 3; c.stroke(path); c.fillStyle = "#f00"; c.fill(path);
  c.strokeStyle = "#00f"; c.lineWidth = 2.6; c.stroke(path); c.strokeStyle = "#0f0"; c.lineWidth = 1.15; c.stroke(path);
}
// A face that shines on dark jellies, or one in ink for pale ones.
function drawFace(c, { top, low }, isPale, crashed) {
  c.translate(32, JELLY.centerY);
  const y = (top + low) / 2 - 5.4, line = crashed ? "#a99cd0" : isPale ? "#2a1238" : "#f3fdff";
  if (!isPale) { const shade = c.createRadialGradient(4.3, y - 0.6, 2, 4.3, y - 0.6, 12); shade.addColorStop(0, "rgba(10,2,28,0.62)"); shade.addColorStop(1, "rgba(10,2,28,0)"); c.fillStyle = shade; c.fillRect(-10, y - 14, 30, 28); }
  if (isPale && !crashed) { c.fillStyle = "#ff9d8a"; c.fill(circle(-4.4, y - 3.2, 2.6, 1.7)); c.fill(circle(12.9, y - 3.2, 2, 1.7)); }
  c.strokeStyle = c.fillStyle = line;
  for (const eye of [0, 8.6]) {
    if (crashed) { c.lineWidth = 1.8; c.beginPath(); c.moveTo(eye - 2.1, y + 2.5); c.lineTo(eye + 2.1, y - 1.5); c.moveTo(eye - 2.1, y - 1.5); c.lineTo(eye + 2.1, y + 2.5); c.stroke(); continue; }
    c.fillStyle = line; c.fill(circle(eye, y + 0.4, 2.65, 3.3));
    if (isPale) { c.fillStyle = "#fffdf0"; c.fill(circle(eye + 0.9, y + 1.7, 1.15)); c.fill(circle(eye - 0.8, y - 1, 0.55)); }
    else { c.fillStyle = "#160838"; c.fill(circle(eye + 0.35, y + 0.1, 1.75, 2.35)); c.fillStyle = "#c4f6ff"; c.fill(circle(eye + 0.95, y + 1.25, 0.85)); }
  }
  c.strokeStyle = line; c.lineWidth = 1.6; c.beginPath();
  if (crashed) c.ellipse(4.6, y - 4.8, 1.8, 1.4, 0, 0, Math.PI * 2); else c.arc(4.6, y - 2.4, 2.45, Math.PI * 1.12, Math.PI * 1.88);
  c.stroke();
}
const white = alpha => `rgba(255,255,255,${alpha})`;
// Light without a color. The game tints it.
function drawSoft(c) {
  const light = c.createRadialGradient(32, 32, 0, 32, 32, 32);
  for (let i = 0; i <= 12; i++) { const t = i / 12; light.addColorStop(t, white(((1 - t) ** 2.2).toFixed(3))); }
  c.fillStyle = light; c.fillRect(0, 0, 64, 64);
}
function drawRing(c) { for (const [width, alpha] of [[5, 0.25], [2.2, 1]]) { c.strokeStyle = white(alpha); c.lineWidth = width; c.stroke(circle(48, 18, 44, 14)); } }
function drawRays(c) {
  c.translate(64, 64); const random = randomFrom(9);
  for (let i = 0; i < 26; i++) {
    const long = random(38, 62), wide = random(0.05, 0.11), light = c.createRadialGradient(0, 0, 14, 0, 0, long);
    light.addColorStop(0, white(0.8)); light.addColorStop(1, white(0)); c.fillStyle = light; c.save(); c.rotate(i / 26 * Math.PI * 2 + random(-0.09, 0.09));
    c.beginPath(); c.moveTo(12, -12 * wide); c.lineTo(long, 0); c.lineTo(12, 12 * wide); c.fill(); c.restore();
  }
}
// Stardust, one kind for each mood. It has an ink edge, so it shows against the sun.
const DUST = {
  points(list, fill, edge = INK) { return c => { const path = new Path2D(); list.forEach(p => path.lineTo(...p)); path.closePath(); c.lineJoin = "round"; c.strokeStyle = edge; c.lineWidth = 3; c.stroke(path); c.fillStyle = fill; c.fill(path); }; },
  twinkle(count, long, wide, fill, edge) { return c => { const path = new Path2D(); for (let i = 0; i < count * 2; i++) { const a = i * Math.PI / count, r = i % 2 ? wide : long; path.lineTo(12 + Math.sin(a) * r, 12 + Math.cos(a) * r); } path.closePath(); c.strokeStyle = edge; c.lineWidth = 2.4; c.stroke(path); c.fillStyle = fill; c.fill(path); }; },
};
const DUSTS = {
  glint: DUST.twinkle(4, 10.5, 2.4, "#9eeeff", "#3a0f6b"), star: DUST.twinkle(5, 9.5, 4.2, "#fff1c4", "#5a2a72"), flare: DUST.twinkle(8, 10.5, 3.6, "#fff0b0", "#8c2a18"),
  bolt: DUST.points([[14, 23], [5, 11], [11, 11.5], [9, 1], [19, 14], [13, 13.5]], "#fdf6b8", "#27307e"),
  drop: DUST.points([[12, 22], [8.5, 12], [9, 7], [12, 5], [15, 7], [15.5, 12]], "#b9d8ff", "#27307e"),
  ember(c) { c.fillStyle = "#7a1a10"; c.fill(circle(12, 12, 6)); c.fillStyle = "#ff8a2a"; c.fill(circle(12, 12, 4.6)); c.fillStyle = "#ffe89a"; c.fill(circle(12.6, 12.8, 2.4)); },
  flame(c) { inked(c, smooth([[12, 1], [5, 7], [8, 14], [11, 23], [14, 16], [19, 9]]), "#ff6a1a", 1.6, () => { c.fillStyle = "#ffe27a"; c.fill(smooth([[12, 0], [8.5, 6], [12, 14], [15.5, 7]])); }, "#7a1a10"); },
  petal(c) { inked(c, smooth([[12, 2], [4, 10], [6, 20], [11, 22], [12, 18], [13, 22], [18, 20], [20, 10]]), "#ffc2d2", 1.6, () => { c.fillStyle = "#ff8fae"; gouge(c, 12, 3, 14, 1.57, 1.6); }, "#a83a5e"); },
  leaf(c) { inked(c, smooth([[4, 6], [6, 17], [15, 21], [20, 12], [13, 4]]), "#ffcf4a", 1.7, () => { c.fillStyle = "#fff4c0"; gouge(c, 7, 9, 12, 0.7, 2.2); }, "#8a5410"); },
  scale(c) { inked(c, smooth([[3, 17], [6, 6], [12, 2], [18, 6], [21, 17], [12, 21]]), "#25c79c", 1.7, () => { c.fillStyle = "#ffe07a"; gouge(c, 5, 8, 14, -0.1, 2.2, -4); }, "#0b4a50"); },
  snow(c) { for (const [paint, width] of [["#2f6d8c", 4], ["#effcff", 2]]) { c.strokeStyle = paint; c.lineWidth = width; c.lineCap = "round"; for (let i = 0; i < 3; i++) { const a = i * Math.PI / 3; c.beginPath(); c.moveTo(12 - Math.sin(a) * 9, 12 - Math.cos(a) * 9); c.lineTo(12 + Math.sin(a) * 9, 12 + Math.cos(a) * 9); c.stroke(); } } },
};

// The seals of the last three ranks.
function drawPremiumSeal(c, name) {
  const paint = SEAL_COLORS[name], x = 48, y = 48, notched = radius => { const path = new Path2D(); for (let i = 0; i <= 240; i++) { const a = i / 240 * Math.PI * 2, r = radius + 3.2 * Math.abs(Math.cos(a * 8)); path.lineTo(x + Math.cos(a) * r, y + Math.sin(a) * r); } path.closePath(); return path; };
  c.fillStyle = INK; c.fill(notched(42.5)); c.save(); c.translate(0, -2.6); c.fill(notched(41.5)); c.restore();
  inked(c, notched(39.4), gradient(c, 20, 84, 76, 14, [[0, paint.light], [0.45, paint.base], [1, paint.shade]]), 0, () => { c.fillStyle = paint.light; for (let i = 0; i < 32; i++) { const a = i / 32 * Math.PI * 2; gouge(c, x + Math.cos(a) * 32.5, y + Math.sin(a) * 32.5, 7.5, a, 0.9); } });
  const random = randomFrom(name.length), sky = { tempest: ["#4a5ab8", "#141a4a"], leviathan: ["#0e6a6e", "#052a34"], eclipse: ["#7a1a34", "#1c0412"] }[name];
  inked(c, circle(x, y, 31), gradient(c, 0, 80, 0, 18, [[0, sky[0]], [1, sky[1]]]), 2.6, () => {
    if (name === "tempest") {
      inked(c, circle(x + 3, y + 5, 19), "#fff1cf", 1.8, null);
      inked(c, smooth([[14, 40], [20, 52], [32, 54], [42, 62], [56, 58], [66, 54], [84, 50], [84, 34], [48, 36], [14, 32]]), "#8b9be8", 2, () => { c.fillStyle = "#dfe8ff"; for (const [gx, gy] of [[22, 48], [40, 56], [60, 51]]) gouge(c, gx, gy, 15, 0.1, 1.6, 2); });
      const bolt = new Path2D(); [[52, 46], [36, 27], [45, 28], [38, 10], [62, 34], [52, 33], [60, 46]].forEach(p => bolt.lineTo(...p)); bolt.closePath(); inked(c, bolt, "#fff27a", 2, null);
    } else if (name === "leviathan") {
      inked(c, circle(x + 12, y + 14, 12), "#fff1cf", 1.6, null);
      for (const [cx, r] of [[66, 11], [46, 15]]) { const coil = new Path2D(); coil.arc(cx, 30, r + 5, 0, Math.PI); coil.arc(cx, 30, r - 5, Math.PI, 0, true); coil.closePath(); inked(c, coil, "#2fc79c", 2, () => { c.fillStyle = "#ffe07a"; for (let i = 0; i < 9; i++) { const a = i / 8 * Math.PI; gouge(c, cx + Math.cos(a) * (r - 4), 30 + Math.sin(a) * (r - 4), 7, a, 0.9); } }); }
      inked(c, smooth([[21, 20], [19, 40], [22, 54], [16, 60], [26, 66], [38, 62], [44, 55], [34, 51], [30, 44], [31, 20]]), "#2fc79c", 2, () => { c.fillStyle = "#ffe07a"; for (let i = 0; i < 5; i++) gouge(c, 21, 26 + i * 6, 9, 0.2, 1); }); c.fillStyle = INK; c.fill(circle(31, 60, 1.8));
      inked(c, smooth([[10, 10], [10, 27], [24, 31], [38, 26], [52, 31], [68, 26], [88, 30], [88, 10]]), "#127f86", 2, () => { c.fillStyle = "#9af0dc"; for (const [gx, gy] of [[17, 25], [42, 25], [62, 24]]) gouge(c, gx, gy, 14, 0.05, 1.3, 2); });
    } else {
      c.fillStyle = "#ffb04a"; for (let i = 0; i < 32; i++) { const a = i / 32 * Math.PI * 2; gouge(c, x + Math.cos(a) * 15, y + Math.sin(a) * 15, i % 2 ? 11 : 17, a, 1.8); }
      c.fillStyle = "#fff0b8"; c.fill(circle(x, y, 18.6)); inked(c, circle(x, y, 16.4), "#12020c", 0, null); c.fillStyle = "#fffdf0"; c.fill(circle(x + 12.5, y + 12.5, 4.4));
    }
    c.fillStyle = "#fff1cf"; for (let i = 0; i < 6; i++) { const a = random(0.2, 3), r = random(24, 28); c.fill(circle(x + Math.cos(a) * r, y + Math.sin(a) * r, random(0.6, 1.2))); }
  });
}

// MARK: The living background

const REEF_INKS = {
  sunset: { ink: "#8b2c58", far: "#e58070", base: "#d2606a", shade: "#a63c62", light: "#ffc79c", red: "#d8504f", kelp: ["#db6e6c", "#c4536b"] },
  moonlight: { ink: "#2f3f8c", far: "#8fb4e0", base: "#6f93d3", shade: "#4a66b4", light: "#d8ecff", red: "#8f78cc", kelp: ["#6f95d2", "#4d6bb8"] },
  kelp: { ink: "#1f5a50", far: "#8cc286", base: "#62a678", shade: "#3b7d66", light: "#e4f5b4", red: "#c9804f", kelp: ["#5fa673", "#3a8263"] },
  candy: { ink: "#7a2f86", far: "#f0a0cc", base: "#d97cc0", shade: "#a653a8", light: "#ffe0ee", red: "#e8588e", kelp: ["#d67cc2", "#a857ac"] },
};
const shapeOf = points => { const path = new Path2D(); points.forEach(p => path.lineTo(...p)); path.closePath(); return path; };
function drawKelp(c, color, inks) {
  const height = 300, count = 17, points = [], path = new Path2D(), veins = new Path2D();
  for (let i = 0; i <= count; i++) { const t = i / count; points.push([Math.sin(t * 5 + 0.4) * 3 * t, height * t]); }
  for (let i = 1; i < count; i++) {
    const [px, py] = points[i], side = i % 2 ? 1 : -1, long = 20 + 13 * Math.sin(i / count * Math.PI), lift = 0.55 + 0.2 * Math.sin(i * 1.9), dx = Math.cos(lift) * side, dy = Math.sin(lift), w = 7.4;
    path.moveTo(px, py); path.quadraticCurveTo(px + dx * long * 0.45 - dy * side * w, py + dy * long * 0.45 + w, px + dx * long, py + dy * long); path.quadraticCurveTo(px + dx * long * 0.5 + dy * side * w, py + dy * long * 0.5 - w, px, py);
    veins.moveTo(px + dx * 3, py + dy * 3); veins.lineTo(px + dx * long * 0.72, py + dy * long * 0.72);
  }
  const stem = (paint, width) => { c.strokeStyle = paint; c.lineWidth = width; c.beginPath(); points.forEach(p => c.lineTo(...p)); c.stroke(); };
  c.strokeStyle = inks.ink; c.lineWidth = 2.2; c.stroke(path); stem(inks.ink, 4.4); c.fillStyle = color; c.fill(path); stem(color, 2.4);
  c.globalAlpha = 0.5; c.strokeStyle = inks.light; c.lineWidth = 0.8; c.stroke(veins); c.globalAlpha = 1;
}
// Name: [width, height, height of the foot in the picture, drawing]. Everything stands in the middle of its width.
const LIVING = {
  arch: [230, 206, 14, (c, inks) => {
    const r = randomFrom(7), path = new Path2D(); path.moveTo(-96, -10);
    for (const p of [[-104, 50, -92, 104], [-84, 168, -30, 178], [34, 196, 72, 150], [104, 112, 92, 52], [98, 20, 94, -10]]) path.quadraticCurveTo(...p);
    path.lineTo(48, -10); for (const p of [[52, 58, 34, 92], [10, 128, -22, 112], [-54, 92, -48, 44], [-50, 14, -44, -10]]) path.quadraticCurveTo(...p); path.closePath();
    inked(c, path, gradient(c, 0, 190, 0, 0, [[0, inks.far], [0.5, inks.base], [1, inks.shade]]), 2, () => {
      for (let i = 0; i < 90; i++) { const x = r(-100, 98), y = r(0, 185); c.fillStyle = r() < 0.5 ? inks.shade : inks.light; c.globalAlpha = r(0.25, 0.6); gouge(c, x, y, r(10, 26), r(-0.35, 0.1), r(0.7, 1.7), 1.5); }
      c.globalAlpha = 1;
    }, inks.ink);
    for (const [x, y, s] of [[-64, 158, 15], [-40, 176, 11], [44, 170, 14], [66, 150, 10]]) inked(c, smooth([[x - s, y], [x - s * 0.7, y + s * 0.8], [x + s * 0.6, y + s * 0.9], [x + s, y], [x, y - s * 0.3]]), inks.red, 1.5, () => { c.fillStyle = inks.light; gouge(c, x - s * 0.4, y + s * 0.5, s, 0.1, 1.2); }, inks.ink);
  }],
  spires: [170, 226, 14, (c, inks) => {
    const r = randomFrom(38);
    for (const [x, height, half] of [[-48, 130, 22], [40, 158, 24], [-6, 208, 28]]) {
      const left = [], right = [];
      for (let i = 0; i <= 8; i++) { const t = i / 8, w = half * (1 - t * 0.72) * r(0.86, 1.14); left.push([x - w, -14 + height * t]); right.unshift([x + w, -14 + height * t]); }
      inked(c, smooth(left.concat(right)), gradient(c, 0, height, 0, 0, [[0, inks.far], [0.55, inks.base], [1, inks.shade]]), 2, () => {
        for (let y = 4; y < height; y += 9) { c.fillStyle = inks.shade; c.globalAlpha = 0.55; gouge(c, x - half, y, half * 1.1, -0.2, 1.8, 2); c.fillStyle = inks.light; c.globalAlpha = 0.5; gouge(c, x + 2, y + 3, half * 0.8, -0.25, 1.2, 2); }
        c.globalAlpha = 1;
      }, inks.ink);
    }
  }],
  gate: [236, 222, 14, (c, inks) => {
    const r = randomFrom(38), wood = (top, bottom) => gradient(c, 0, top, 0, bottom, [[0, inks.red], [1, inks.shade]]);
    for (const side of [-1, 1]) inked(c, shapeOf([[side * 62 - 8, -14], [side * 62 + 8, -14], [side * 52 + 7, 170], [side * 52 - 7, 170]]), wood(170, 0), 2.2, () => {
      c.fillStyle = inks.light; c.globalAlpha = 0.5; for (let y = 10; y < 160; y += 13) gouge(c, side * 56 + 1, y, 15, 1.57, 1); c.globalAlpha = 0.45; c.fillStyle = inks.ink; c.fillRect(side * 58 - 12, -20, 8, 200); c.globalAlpha = 1;
    }, inks.ink);
    inked(c, shapeOf([[-80, 122], [80, 122], [80, 135], [-80, 135]]), wood(140, 110), 2.2, () => { c.fillStyle = inks.light; c.globalAlpha = 0.45; for (let i = 0; i < 14; i++) gouge(c, -80 + r(0, 150), 124 + r(0, 8), r(10, 24), 0, 0.9); c.globalAlpha = 1; }, inks.ink);
    inked(c, shapeOf([[-9, 135], [9, 135], [9, 162], [-9, 162]]), inks.shade, 2, null, inks.ink);
    const roof = new Path2D(); roof.moveTo(-104, 184); roof.quadraticCurveTo(0, 150, 104, 184); roof.lineTo(110, 203); roof.quadraticCurveTo(0, 168, -110, 203); roof.closePath();
    const under = new Path2D(); under.moveTo(-90, 172); under.quadraticCurveTo(0, 146, 90, 172); under.lineTo(94, 184); under.quadraticCurveTo(0, 158, -94, 184); under.closePath();
    inked(c, under, wood(186, 150), 2.2, null, inks.ink); inked(c, roof, inks.shade, 2.4, () => { c.fillStyle = inks.light; c.globalAlpha = 0.6; gouge(c, -100, 196, 98, -0.24, 1.6, -4); gouge(c, 4, 174, 98, 0.24, 1.6, -4); c.globalAlpha = 1; }, inks.ink);
    // The sea has moved in.
    for (const [x, y, s] of [[-58, 126, 9], [66, 130, 8], [-84, 182, 9], [48, 170, 7], [-66, 12, 13], [60, 8, 12]]) inked(c, circle(x, y + s * 0.6, s, s * 0.75), inks.base, 1.5, () => { c.fillStyle = inks.light; gouge(c, x - s * 0.4, y + s * 0.9, s, 0.1, 1.1); }, inks.ink);
    c.strokeStyle = inks.ink; c.lineWidth = 1.4; for (const x of [-40, -24, 28, 42]) { c.beginPath(); c.moveTo(x, 122); c.quadraticCurveTo(x - 4, 108, x + 1, 122 - r(16, 30)); c.stroke(); }
  }],
  lantern: [64, 122, 14, (c, inks) => {
    const stone = gradient(c, 0, 100, 0, 0, [[0, inks.far], [0.6, inks.base], [1, inks.shade]]);
    inked(c, shapeOf([[-20, -12], [20, -12], [16, 8], [-16, 8]]), stone, 2, null, inks.ink); inked(c, shapeOf([[-8, 8], [8, 8], [6.5, 42], [-6.5, 42]]), stone, 2, () => { c.fillStyle = inks.shade; c.fillRect(-9, 0, 6, 50); }, inks.ink);
    inked(c, shapeOf([[-17, 42], [17, 42], [13, 50], [-13, 50]]), stone, 2, null, inks.ink); inked(c, shapeOf([[-13, 50], [13, 50], [13, 74], [-13, 74]]), stone, 2, null, inks.ink);
    inked(c, shapeOf([[-7, 54], [7, 54], [7, 70], [-7, 70]]), "#ffe9ae", 1.6, null, inks.ink);
    const roof = new Path2D(); roof.moveTo(-28, 78); roof.quadraticCurveTo(-10, 82, -6, 95); roof.lineTo(6, 95); roof.quadraticCurveTo(10, 82, 28, 78); roof.lineTo(22, 72); roof.lineTo(-22, 72); roof.closePath();
    inked(c, roof, stone, 2, () => { c.fillStyle = inks.light; gouge(c, 6, 90, 20, -0.7, 1.3); }, inks.ink); inked(c, circle(0, 99, 5, 6), stone, 1.8, null, inks.ink);
  }],
  pagoda: [206, 240, 14, (c, inks) => {
    c.rotate(0.09);
    for (const [y, half] of [[0, 74], [66, 58], [126, 44]]) {
      const body = new Path2D(); body.rect(-half * 0.62, y - 16, half * 1.24, 56);
      inked(c, body, gradient(c, 0, y + 40, 0, y - 10, [[0, inks.red], [1, inks.shade]]), 2, () => { c.fillStyle = inks.ink; c.globalAlpha = 0.6; for (let i = -2; i <= 2; i++) c.fillRect(i * half * 0.25 - half * 0.07, y - 2, half * 0.14, 24); c.globalAlpha = 1; }, inks.ink);
      const roof = new Path2D(), top = y + 38; roof.moveTo(-half * 1.25, top + 4); roof.quadraticCurveTo(-half * 0.6, top + 2, -half * 0.42, top + 26); roof.lineTo(half * 0.42, top + 26); roof.quadraticCurveTo(half * 0.6, top + 2, half * 1.25, top + 4); roof.quadraticCurveTo(half * 0.6, top - 8, 0, top - 8); roof.quadraticCurveTo(-half * 0.6, top - 8, -half * 1.25, top + 4); roof.closePath();
      inked(c, roof, gradient(c, 0, top + 26, 0, top - 8, [[0, inks.far], [1, inks.base]]), 2.2, () => { c.fillStyle = inks.shade; for (let i = -5; i <= 5; i++) gouge(c, i * half * 0.085, top + 25, 30, -1.57 + i * 0.13, 1); }, inks.ink);
    }
    c.strokeStyle = inks.ink; c.lineWidth = 3; c.beginPath(); c.moveTo(0, 188); c.lineTo(0, 218); c.stroke();
  }],
  // The game bends these in the current.
  "weed-far": [130, 316, 8, (c, inks) => drawKelp(c, inks.kelp[0], inks)],
  "weed-near": [130, 316, 8, (c, inks) => drawKelp(c, inks.kelp[1], inks)],
  // Swimming to the right, around their middles.
  whale: [250, 110, 55, (c, inks) => {
    const body = new Path2D();
    body.moveTo(-84, 3); body.bezierCurveTo(-40, 22, 20, 36, 66, 26); body.bezierCurveTo(96, 20, 108, 4, 100, -6); body.bezierCurveTo(84, -30, 20, -32, -20, -16); body.bezierCurveTo(-46, -8, -66, -4, -84, -3);
    body.quadraticCurveTo(-98, -8, -120, -16); body.quadraticCurveTo(-108, 0, -122, 18); body.quadraticCurveTo(-98, 10, -84, 3);
    inked(c, body, gradient(c, 0, 34, 0, -30, [[0, inks.shade], [0.5, inks.base], [0.62, inks.light], [1, inks.light]]), 1.8, () => { c.fillStyle = inks.shade; for (let i = 0; i < 6; i++) gouge(c, 98 - i * 4, -8 - i * 3.6, 70, 3.2, 0.9, 3); c.fillStyle = inks.light; c.globalAlpha = 0.5; for (let i = 0; i < 7; i++) gouge(c, -50 + i * 18, 14 + i % 2 * 5, 15, 0.12, 0.9); c.globalAlpha = 1; }, inks.ink);
    inked(c, smooth([[44, -14], [30, -20], [6, -44], [2, -50], [26, -38], [54, -20]]), inks.shade, 1.6, null, inks.ink); c.fillStyle = inks.ink; c.fill(circle(72, -3, 2));
  }],
  turtle: [66, 34, 16, (c, inks) => {
    inked(c, circle(25, 2, 7, 5.4), inks.base, 1.7, null, inks.ink); c.fillStyle = inks.ink; c.fill(circle(27.5, 3, 1.1));
    inked(c, smooth([[-22, -4], [-16, 9], [0, 14], [15, 9], [22, -1], [10, -8], [-10, -8]]), inks.shade, 1.9, () => { c.strokeStyle = inks.light; c.globalAlpha = 0.7; c.lineWidth = 1.2; for (const x of [-10, 0, 10]) { c.beginPath(); c.moveTo(x - 3, -10); c.lineTo(x, 3); c.lineTo(x - 4, 16); c.stroke(); } c.beginPath(); c.moveTo(-24, 3); c.lineTo(24, 3); c.stroke(); c.globalAlpha = 1; }, inks.ink);
  }],
  // Hangs from the top.
  paddle: [22, 30, 27, (c, inks) => inked(c, smooth([[-4, 0], [-3, -14], [-8, -24], [2, -19], [6, -2]]), inks.base, 1.6, null, inks.ink)],
  "fish-near": [28, 16, 8, (c, inks) => drawFish(c, 10, inks.red, inks)], "fish-far": [20, 12, 6, (c, inks) => drawFish(c, 7, inks.shade, null, inks.light)],
};
function drawFish(c, s, color, inks, shine = inks.light) {
  const path = new Path2D(); path.moveTo(s, 0); path.quadraticCurveTo(s * 0.2, s * 0.62, -s * 0.75, 0); path.lineTo(-s * 1.2, s * 0.42); path.lineTo(-s * 1.02, 0); path.lineTo(-s * 1.2, -s * 0.42); path.lineTo(-s * 0.75, 0); path.quadraticCurveTo(s * 0.2, -s * 0.62, s, 0);
  c.lineJoin = "round"; if (inks) { c.strokeStyle = inks.ink; c.lineWidth = 2; c.stroke(path); }
  c.fillStyle = color; c.fill(path); c.fillStyle = shine; c.beginPath(); c.moveTo(s * 0.7, -s * 0.02); c.quadraticCurveTo(s * 0.1, -s * 0.36, -s * 0.6, -s * 0.02); c.fill();
}
// Dark weed that passes close by, out of focus.
function drawBlur(c) {
  c.filter = "blur(8px)"; const r = randomFrom(38); c.fillStyle = "rgba(42,13,44,0.92)";
  for (let i = 0; i < 9; i++) gouge(c, 75 + r(-46, 46), 0, r(66, 112), 1.57 + r(-0.42, 0.42), r(5, 9), r(-12, 12));
  c.fill(circle(75, 0, 52, 24));
}
// A sunbeam without a color. It leans, and fades toward the bottom.
function drawBeam(c) {
  const light = c.createLinearGradient(0, 300, 0, 0); light.addColorStop(0, white(1)); light.addColorStop(0.6, white(0.55)); light.addColorStop(1, white(0));
  c.fillStyle = light; c.fill(shapeOf([[104, 300], [120, 300], [44, 0], [4, 0]]));
}
function drawGlower(c) {
  c.translate(20, 30); c.fillStyle = c.strokeStyle = "#fff"; c.lineWidth = 1.5;
  c.beginPath(); c.ellipse(0, 0, 14, 12, 0, 0, Math.PI); c.quadraticCurveTo(0, 4, 14, 0); c.fill();
  for (const x of [-8.4, 0, 8.4]) { c.beginPath(); c.moveTo(x, 0); c.quadraticCurveTo(x + 3, -13, x - 3, -26); c.stroke(); }
}

function morePictures() {
  const files = [];
  POSES.forEach((pose, i) => {
    files.push([`sprites/premium-mask-${i + 1}.png`, picture(64, 64, 6, c => drawMask(c, pose))]);
    for (const isPale of [false, true]) files.push([`sprites/premium-face-${isPale ? "pale" : "dark"}-${i + 1}.png`, picture(64, 64, 6, c => drawFace(c, pose, isPale))]);
  });
  files.push(["sprites/premium-face-crashed.png", picture(64, 64, 6, c => drawFace(c, POSES[0], false, true))]);
  files.push(["sprites/soft.png", picture(64, 64, 4, drawSoft)], ["sprites/ring.png", picture(96, 36, 5, drawRing)], ["sprites/rays.png", picture(128, 128, 5, drawRays)]);
  for (const name in DUSTS) files.push([`sprites/dust-${name}.png`, picture(24, 24, 5, DUSTS[name])]);
  for (const name of ["tempest", "leviathan", "eclipse"]) files.push([`ui/seal-${name}.png`, picture(SEAL, SEAL, 5, c => drawPremiumSeal(c, name))]);
  files.push(["backgrounds/beam.png", picture(124, 300, 2, drawBeam)], ["backgrounds/glower.png", picture(40, 44, 5, drawGlower)], ["backgrounds/blur.png", picture(150, 120, 3, drawBlur)]);
  for (const [style, inks] of Object.entries(REEF_INKS)) for (const [name, [width, height, foot, draw]] of Object.entries(LIVING))
    files.push([`backgrounds/${name}${style === "sunset" ? ".png" : `-${style}.webp`}`, picture(width, height, name.startsWith("fish") ? 6 : 3.5, c => { c.translate(width / 2, foot); draw(c, inks); })]);
  return files;
}
