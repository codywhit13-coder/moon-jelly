// Draws every picture in the game as a sunset woodblock print: ink outlines, carved shading marks, layered color.
// Open /preview/art.html on the preview server to redraw them all into assets/. Any PNG there can be replaced by hand.
// Units are play-area units and y points up, as in the rules.
const INK = "#34122f";
const TILE = 480, TILE_WIDTH = TILE + 2;
const ROCK = { pad: 6, width: 58, height: 720 };

const JELLY_COLORS = {
  turquoise: { light: "#c9fff0", base: "#45d3c4", shade: "#158f97", arm: "#8ff0dc" },
  blue: { light: "#d7eeff", base: "#5b9df0", shade: "#2b56b8", arm: "#a6d0ff" },
  lime: { light: "#fbffc9", base: "#b5dc4c", shade: "#5f9a2b", arm: "#e2f58d" },
  violet: { light: "#ecdfff", base: "#9b78ec", shade: "#5a36b4", arm: "#a685f2", tip: "#ecdfff", trim: "#d9c6ff", iris: "#7a4fe0" },
  pink: { light: "#ffdcf0", base: "#f268b2", shade: "#b52a80", arm: "#f782c2", tip: "#ffe6f4", trim: "#ffc4e2", iris: "#c02c86" },
  pearl: { light: "#ffffff", base: "#e6def9", shade: "#9c8fd6", arm: "#fbf6ff", tip: "#f6cf72", trim: "#f6cf72", iris: "#6f62c4" },
};
const CRASHED = { light: "#f4f6f1", base: "#bccbc9", shade: "#7d9198", arm: "#d8e2df" };
const RANKS = [["drifter", "turquoise"], ["ripple", "blue"], ["current", "lime"], ["tide", "violet"], ["undertow", "pink"], ["moon", "pearl"]];

function randomFrom(seed) {
  return (low = 0, high = 1) => { seed = seed * 16807 % 2147483647; return low + (high - low) * seed / 2147483647; };
}

function picture(width, height, scale, draw) {
  const image = document.createElement("canvas");
  image.width = Math.round(width * scale); image.height = Math.round(height * scale);
  const c = image.getContext("2d");
  c.setTransform(scale, 0, 0, -scale, 0, image.height);
  c.lineCap = c.lineJoin = "round";
  draw(c);
  return image;
}

// MARK: Marks and shapes

// One cut of the carving tool: thin at both ends, thick in the middle.
function gouge(c, x, y, length, angle, width, bend = 0) {
  const dx = Math.cos(angle), dy = Math.sin(angle), middleX = x + dx * length * 0.45, middleY = y + dy * length * 0.45;
  c.beginPath(); c.moveTo(x, y);
  c.quadraticCurveTo(middleX - dy * (bend + width), middleY + dx * (bend + width), x + dx * length, y + dy * length);
  c.quadraticCurveTo(middleX - dy * (bend - width), middleY + dx * (bend - width), x, y);
  c.fill();
}
function smooth(points) {
  const path = new Path2D(), count = points.length;
  const middle = i => [(points[i % count][0] + points[(i + 1) % count][0]) / 2, (points[i % count][1] + points[(i + 1) % count][1]) / 2];
  path.moveTo(...middle(0));
  for (let i = 1; i <= count; i++) path.quadraticCurveTo(...points[i % count], ...middle(i));
  path.closePath();
  return path;
}
function circle(x, y, radius, radiusY = radius, turn = 0) {
  const path = new Path2D(); path.ellipse(x, y, radius, radiusY, turn, 0, Math.PI * 2); return path;
}
// Fills a shape, shades inside it, then inks its outline.
function inked(c, path, fill, width, shade, ink = INK) {
  c.fillStyle = fill; c.fill(path);
  if (shade) { c.save(); c.clip(path); shade(); c.restore(); }
  if (width) { c.strokeStyle = ink; c.lineWidth = width; c.stroke(path); }
}
function gradient(c, x0, y0, x1, y1, stops) {
  const paint = c.createLinearGradient(x0, y0, x1, y1);
  stops.forEach(([at, color]) => paint.addColorStop(at, color));
  return paint;
}
// Lines with an ink edge, for coral branches and tentacles.
function inkedLines(c, lines, color, ink, edge) {
  const stroke = (paint, extra) => {
    c.strokeStyle = paint;
    for (const line of lines) { c.lineWidth = line.width + extra; c.beginPath(); c.moveTo(...line.points[0]); line.points.slice(1).forEach(p => c.lineTo(...p)); c.stroke(); }
  };
  stroke(ink, edge * 2); stroke(color, 0);
}
function branchLines(random, x, y, length, angle, width, depth, lines = []) {
  const bend = angle + random(-0.2, 0.2), endX = x + Math.sin(bend) * length, endY = y + Math.cos(bend) * length;
  lines.push({ width, points: [[x, y], [endX, endY]] });
  if (depth > 0) for (const turn of [random(-0.75, -0.4), random(0.35, 0.7)]) branchLines(random, endX, endY, length * random(0.62, 0.8), angle + turn, width * 0.78, depth - 1, lines);
  return lines;
}

// MARK: Backgrounds

const SKY = { bottom: -140, top: 716, width: 360 };
function drawWater(c) {
  c.translate(0, -SKY.bottom);
  c.fillStyle = gradient(c, 0, -20, 0, 580, [[0, "#8f2c5c"], [0.16, "#c4456a"], [0.38, "#ee7566"], [0.66, "#fba273"], [0.88, "#ffc98f"], [1, "#ffdca9"]]);
  c.fillRect(0, SKY.bottom, 360, SKY.top - SKY.bottom);
  const random = randomFrom(11), sunX = 252, sunY = 336;

  // Rings of light, printed one over another.
  for (const [radius, alpha] of [[262, 0.1], [204, 0.12], [150, 0.15], [104, 0.2]]) {
    const points = [];
    for (let i = 0; i < 40; i++) { const a = i / 40 * Math.PI * 2, r = radius + random(-3, 3); points.push([sunX + Math.cos(a) * r, sunY + Math.sin(a) * r]); }
    c.fillStyle = `rgba(255,236,196,${alpha})`; c.fill(smooth(points));
  }
  inked(c, circle(sunX, sunY, 66), "#fff3d6", 0, () => {
    c.fillStyle = gradient(c, 0, sunY - 70, 0, sunY + 40, [[0, "rgba(255,170,120,0.75)"], [0.6, "rgba(255,215,160,0.25)"], [1, "rgba(255,243,214,0)"]]);
    c.fillRect(sunX - 70, sunY - 70, 140, 140);
  });
  // Water lines cut across the light.
  for (let i = 0; i < 120; i++) {
    const y = random(40, 556), near = Math.max(0, 1 - Math.abs(y - sunY) / 260), x = random(-40, 360), length = random(18, 74) * (0.6 + near);
    c.fillStyle = random() < 0.62 ? `rgba(255,240,206,${random(0.2, 0.5)})` : `rgba(180,50,96,${random(0.1, 0.24)})`;
    gouge(c, x, y, length, random(-0.02, 0.02), random(0.8, 1.9), random(-1.5, 1.5));
  }
  // The sun breaks up toward the sea floor.
  for (let i = 0; i < 26; i++) {
    const y = sunY - 62 - i * 7.5, half = 54 * (1 - i / 34) * random(0.35, 1);
    c.fillStyle = `rgba(255,243,214,${0.72 - i * 0.022})`;
    gouge(c, sunX - half + random(-10, 10), y, half * 2, 0, random(1.4, 2.8), random(-1, 1));
  }

  // The sky above the surface, seen on tall screens.
  c.fillStyle = gradient(c, 0, 574, 0, SKY.top, [[0, "#ffe3b0"], [0.45, "#ffc48c"], [1, "#f58b73"]]);
  c.fillRect(0, 574, 360, SKY.top - 574);
  const cloud = (x, y, bars) => {
    const path = new Path2D();
    bars.forEach(([dx, dy, width]) => path.roundRect(x + dx, y + dy, width, 11, 5.5));
    c.strokeStyle = "#c4506b"; c.lineWidth = 3; c.stroke(path);
    c.fillStyle = "#fff1d2"; c.fill(path);
    c.fillStyle = "rgba(244,140,112,0.55)"; bars.forEach(([dx, dy, width]) => gouge(c, x + dx + 8, y + dy + 3, width - 18, 0, 0.9));
  };
  cloud(-30, 634, [[0, 0, 120], [22, 10, 128], [60, 20, 62]]);
  cloud(214, 664, [[30, 0, 150], [0, 10, 120], [34, 20, 60]]);
  cloud(150, 602, [[0, 0, 84], [26, 10, 92]]);
  cloud(20, 694, [[0, 0, 110], [40, 10, 110]]);

  // Wood grain from the printing block.
  c.lineWidth = 0.6;
  for (let y = SKY.bottom; y < SKY.top; y += random(5, 13)) {
    c.strokeStyle = `rgba(120,30,70,${random(0.03, 0.08)})`; c.beginPath();
    const wave = random(0, 6);
    for (let x = -4; x <= 364; x += 12) c.lineTo(x, y + Math.sin(x / 70 + wave) * 2.4);
    c.stroke();
  }
}

// Far away: pale sea mountains with mist at their feet.
const FAR_HEIGHT = 250;
function drawFar(c) {
  const layer = (height, size, phase, top, bottom, seed) => {
    const random = randomFrom(seed), wave = 2 * Math.PI / TILE;
    const ridge = x => height + size * (0.6 * Math.sin(x * wave * 2 + phase) + 0.45 * Math.sin(x * wave * 5 + phase * 2) + 0.12 * Math.sin(x * wave * 13 + phase));
    c.beginPath(); c.moveTo(-6, 0); for (let x = -6; x <= TILE_WIDTH + 6; x += 4) c.lineTo(x, ridge(x)); c.lineTo(TILE_WIDTH + 6, 0); c.closePath();
    c.fillStyle = gradient(c, 0, height + size, 0, 20, [[0, top], [1, bottom]]); c.fill();
    c.save(); c.clip();
    for (let i = 0; i < 70; i++) {
      const x = random(0, TILE), drop = random(3, 46), length = random(8, 22), light = random() < 0.5;
      c.fillStyle = light ? "rgba(255,214,164,0.4)" : "rgba(170,48,92,0.22)";
      for (const shift of [-TILE, 0, TILE]) gouge(c, x + shift, ridge(x) - drop, length, light ? -0.9 : -2.2, random(0.6, 1.4));
    }
    c.restore();
  };
  layer(150, 44, 1, "#ee7f6c", "rgba(238,127,108,0)", 4);
  layer(98, 34, 3.4, "#dd6169", "rgba(214,86,104,0.5)", 9);
}

// Middle distance: kelp, fans and sponges in rose ink.
const MID_HEIGHT = 210;
function drawMid(c) {
  const random = randomFrom(23), ink = "#7e2452", wave = 2 * Math.PI / TILE;
  const ground = x => 54 + 11 * Math.sin(x * wave * 2 + 1) + 5 * Math.sin(x * wave * 7);
  const paint = (low, high) => gradient(c, 0, low, 0, high, [[0, "#9c3159"], [0.55, "#bd4767"], [1, "#e0716c"]]);
  const plants = {
    kelp(x, y, size) {
      for (const [dx, reach, lean] of [[-7, 0.8, -7], [0, 1.2, 5], [7, 0.94, 9]]) {
        const height = size * reach * 1.5, points = [], back = [];
        for (let i = 0; i <= 10; i++) {
          const t = i / 10, middle = x + dx + lean * t * t + Math.sin(t * 7 + dx) * 4 * t, half = 4.6 * Math.sin(Math.PI * Math.min(1, 0.22 + t * 0.78)) + 0.4;
          points.push([middle - half, y - 8 + height * t]); back.unshift([middle + half, y - 8 + height * t]);
        }
        inked(c, smooth(points.concat(back)), paint(y, y + height), 1.5, () => {
          c.fillStyle = "rgba(255,196,150,0.55)"; for (let i = 2; i < 10; i++) gouge(c, x + dx + lean * (i / 10) ** 2 + Math.sin(i * 0.7 + dx) * 0.4 * i, y - 8 + height * i / 10, 7, 0.9, 0.7);
        }, ink);
      }
    },
    fan(x, y, size) {
      const points = [[x, y - 8]];
      for (let i = 0; i <= 12; i++) { const a = -1.15 + i / 12 * 2.3, r = size * (i % 2 ? 1 : 0.92); points.push([x + Math.sin(a) * r, y - 6 + Math.cos(a) * r]); }
      inked(c, smooth(points), paint(y, y + size), 1.6, () => {
        c.fillStyle = ink; for (let i = -5; i <= 5; i++) gouge(c, x, y - 8, size * 0.96, Math.PI / 2 + i * 0.2, 0.75);
        c.strokeStyle = "rgba(255,196,150,0.6)"; c.lineWidth = 1;
        for (const r of [0.45, 0.66, 0.86]) { c.beginPath(); c.arc(x, y - 6, size * r, 0.45, Math.PI - 0.45); c.stroke(); }
      }, ink);
    },
    tubes(x, y, size) {
      for (const [dx, reach, width] of [[-0.42, 0.72, 0.15], [0.44, 0.56, 0.15], [0.16, 0.9, 0.16], [-0.13, 1.16, 0.17]]) {
        const half = size * width, left = x + dx * size - half, top = y + size * reach, tube = new Path2D();
        tube.roundRect(left, y - 12, half * 2, top - y + 12, half * 0.8);
        inked(c, tube, paint(y, top), 1.6, () => {
          c.fillStyle = "rgba(255,196,150,0.55)"; for (let h = y; h < top - 8; h += 6) gouge(c, left + half * 1.25, h, half * 0.9, 0.25, 0.7);
          c.fillStyle = "rgba(90,20,66,0.35)"; c.fillRect(left, y - 12, half * 0.55, top - y + 12);
        }, ink);
        inked(c, circle(left + half, top - 2, half * 0.98, half * 0.46), "#6b1c49", 1.4, null, ink);
      }
    },
    mound(x, y, size) {
      inked(c, circle(x, y - 6, size * 0.72, size * 0.62), paint(y - 10, y + size * 0.6), 1.6, () => {
        c.strokeStyle = "rgba(255,196,150,0.5)"; c.lineWidth = 1.2;
        for (let i = 0; i < 5; i++) { c.beginPath(); c.ellipse(x + size * 0.12, y - 8, size * (0.62 - i * 0.13), size * (0.52 - i * 0.11), 0, 0.2, Math.PI - 0.5); c.stroke(); }
      }, ink);
    },
    branch(x, y, size) {
      const lines = branchLines(randomFrom(Math.round(x * 7) + 3), x, y - 6, size * 0.42, 0, size * 0.13, 3);
      inkedLines(c, lines, "#c94f68", ink, 1.4);
      c.fillStyle = "rgba(255,196,150,0.7)";
      for (const line of lines) { const [[ax, ay], [bx, by]] = line.points; gouge(c, ax + line.width * 0.18, ay, Math.hypot(bx - ax, by - ay), Math.atan2(by - ay, bx - ax), line.width * 0.12); }
    },
  };
  const kinds = ["kelp", "fan", "mound", "tubes", "kelp", "branch", "fan", "kelp", "tubes", "branch"];
  kinds.forEach((kind, i) => {
    const x = (i + random(0.25, 0.75)) * TILE / kinds.length, size = random(38, 58) * (kind === "mound" ? 0.7 : 1);
    for (const shift of [-TILE, 0, TILE]) plants[kind](x + shift, ground(x), size);
  });
  const hill = new Path2D(); hill.moveTo(-10, -10);
  for (let x = -10; x <= TILE_WIDTH + 10; x += 4) hill.lineTo(x, ground(x)); hill.lineTo(TILE_WIDTH + 10, -10); hill.closePath();
  inked(c, hill, gradient(c, 0, 72, 0, 0, [[0, "#b04264"], [0.5, "#8d2c58"], [1, "#7a234f"]]), 1.8, () => {
    for (let i = 0; i < 90; i++) {
      const x = random(0, TILE), drop = random(2, 26), length = random(8, 26);
      c.fillStyle = drop < 12 ? "rgba(240,130,112,0.55)" : "rgba(80,16,62,0.35)";
      for (const shift of [-TILE, 0, TILE]) gouge(c, x + shift, ground(x) - drop, length, random(-0.08, 0.08), random(0.6, 1.3), 1);
    }
  }, ink);
}

// The water surface, which is as high as the jelly can go.
const SURFACE_HEIGHT = 26;
function drawSurface(c) {
  const crest = x => 10 + 3.4 * Math.abs(Math.sin(x / TILE * 10 * Math.PI)) + 1.2 * Math.sin(x / TILE * 6 * Math.PI);
  const band = (lift, color) => {
    c.fillStyle = color; c.beginPath(); c.moveTo(-4, crest(-4) + lift);
    for (let x = -4; x <= TILE_WIDTH + 4; x += 2) c.lineTo(x, crest(x) + lift);
    for (let x = TILE_WIDTH + 4; x >= -4; x -= 2) c.lineTo(x, 7 - 2 * Math.sin(x / TILE * 20 * Math.PI) - lift * 0.4);
    c.fill();
  };
  band(2, "#b8456a"); band(0, "#fff3d6");
  c.fillStyle = "#49cdbd";
  for (let i = 0; i < 10; i++) gouge(c, i * 48 + 8, 9.4, 32, 0, 1.2, 1.6);
}

// The sea floor, which moves with the rocks.
const SAND_DEPTH = 150;
function drawSand(c) {
  const random = randomFrom(77), top = SAND_DEPTH - 2, edge = x => top - 1.6 + 1.3 * Math.sin(x / TILE * 12 * Math.PI) + 0.5 * Math.sin(x / TILE * 34 * Math.PI);
  const ground = new Path2D(); ground.moveTo(-10, -10);
  for (let x = -10; x <= TILE_WIDTH + 10; x += 3) ground.lineTo(x, edge(x)); ground.lineTo(TILE_WIDTH + 10, -10); ground.closePath();
  const tiled = (x, draw) => { for (const shift of [-TILE, 0, TILE]) draw(x + shift); };
  inked(c, ground, gradient(c, 0, top, 0, 0, [[0, "#f39a78"], [0.07, "#e07a70"], [0.2, "#b04a68"], [0.5, "#7c2c58"], [1, "#43163c"]]), 2.6, () => {
    // Ripples carved in rows. They get longer and darker with depth.
    for (let row = 0; row < 15; row++) {
      const depth = 7 + row * 5 + row * row * 0.42, count = 13 - Math.floor(row / 2.5), start = random(0, 40);
      for (let i = 0; i < count; i++) {
        const x = start + i * TILE / count + random(-7, 7), length = TILE / count * random(0.55, 0.9), width = random(0.9, 1.7);
        const light = row < 3 ? "rgba(255,218,168,0.9)" : row < 7 ? "rgba(243,140,118,0.6)" : "rgba(206,86,112,0.35)";
        tiled(x, at => {
          c.fillStyle = "rgba(70,16,58,0.42)"; gouge(c, at, edge(x) - depth - 2, length, 0, width * 1.1, 3);
          c.fillStyle = light; gouge(c, at + 2, edge(x) - depth, length * 0.9, 0, width, 3);
        });
      }
    }
    const stone = (x, depth, size, color) => tiled(x, at => inked(c, smooth([[at - size, top - depth], [at - size * 0.6, top - depth + size * 0.7], [at + size * 0.5, top - depth + size * 0.8], [at + size * 1.1, top - depth + size * 0.1], [at + size * 0.5, top - depth - size * 0.6], [at - size * 0.6, top - depth - size * 0.5]]), color, 1.5, () => {
      c.fillStyle = "rgba(255,240,206,0.6)"; gouge(c, at - size * 0.2, top - depth + size * 0.42, size * 0.9, -0.2, size * 0.13);
      c.fillStyle = "rgba(52,18,47,0.32)"; c.fillRect(at - size * 1.3, top - depth - size, size * 0.8, size * 2);
    }));
    for (let i = 0; i < 24; i++) stone((i + random(0.1, 0.9)) * 20, random(13, 118), random(2.4, 6), ["#8d3a63", "#6d2653", "#a94f6c", "#c96a72"][i % 4]);
    // A few finds: starfish and shells.
    const star = (x, depth, size, color, turn) => tiled(x, at => {
      const points = [];
      for (let i = 0; i < 10; i++) { const a = turn + i * Math.PI / 5, r = i % 2 ? size * 0.42 : size * 1.15; points.push([at + Math.sin(a) * r, top - depth + Math.cos(a) * r * 0.72]); }
      inked(c, smooth(points), color, 1.7, () => { c.fillStyle = "rgba(255,243,214,0.75)"; for (let i = 0; i < 5; i++) { const a = turn + i * Math.PI * 0.4; gouge(c, at, top - depth, size * 0.8, Math.PI / 2 - a, size * 0.07); } });
    });
    star(74, 20, 9, "#ffb27a", 0.3); star(318, 24, 8, "#3fc7b8", 0.9); star(212, 88, 12, "#e8746c", 0.1);
    const shell = (x, depth, size, color) => tiled(x, at => {
      const points = [[at, top - depth - size * 0.6]];
      for (let i = 0; i <= 8; i++) { const a = -1.1 + i / 8 * 2.2, r = size * (i % 2 ? 1.08 : 0.94); points.push([at + Math.sin(a) * r, top - depth - size * 0.4 + Math.cos(a) * r]); }
      inked(c, smooth(points), color, 1.6, () => { c.fillStyle = "rgba(142,44,92,0.75)"; for (let i = -3; i <= 3; i++) gouge(c, at, top - depth - size * 0.5, size * 1.3, Math.PI / 2 + i * 0.27, 0.5); });
    });
    shell(172, 19, 8, "#ffe6bd"); shell(424, 26, 9, "#ffd3a6"); shell(20, 70, 10, "#f6b08c");
  });
}

// MARK: Rocks

const TURQUOISE = { light: "#c4ffe9", base: "#3ccdbd", shade: "#13808a" }, CORAL = { light: "#ffe0b8", base: "#ff8f70", shade: "#c2405f" };
function polyp(c, x, y, radius, paint, squash = 1) {
  inked(c, circle(x, y, radius, radius * squash), paint.shade, 1.7, () => {
    c.fillStyle = paint.base; c.fill(circle(x + radius * 0.2, y + radius * 0.22, radius * 0.94, radius * squash * 0.9));
    c.fillStyle = paint.light; gouge(c, x + radius * 0.02, y + radius * squash * 0.62, radius * 0.8, -0.55, radius * 0.17);
    c.fillStyle = paint.shade; for (const [dx, dy] of [[-0.25, 0.1], [0.3, -0.1], [0.05, -0.45]]) c.fill(circle(x + dx * radius, y + dy * radius, radius * 0.1));
  });
}

// `isLower` rocks grow up from the sea floor. The others hang down. The collision shape is always covered.
function drawRock(c, seed, isLower) {
  const random = randomFrom(seed), left = ROCK.pad, right = ROCK.pad + ROCK.width, lip = isLower ? ROCK.height - ROCK.pad : ROCK.pad, away = isLower ? -1 : 1;
  const sides = [[], []];
  for (let d = 4; d < ROCK.height + 20; d += random(10, 18)) { sides[0].push([left - random(0.2, 3.6), lip + away * d]); sides[1].push([right + random(0.2, 3.6), lip + away * d]); }
  const body = new Path2D();
  const run = points => { for (let i = 0; i + 1 < points.length; i++) body.quadraticCurveTo(...points[i], (points[i][0] + points[i + 1][0]) / 2, (points[i][1] + points[i + 1][1]) / 2); };
  body.moveTo(left - 1, lip + away * 2); run(sides[0]); body.lineTo(right + 1, lip + away * (ROCK.height + 20)); run(sides[1].reverse()); body.lineTo(right + 1, lip + away * 2); body.closePath();

  inked(c, body, "#2a0d29", 2.6, () => {
    // Broken blocks of reef rock, lit from the right by the sun.
    const block = corners => {
      const path = new Path2D(), count = corners.length;
      corners.forEach(([x, y], i) => {
        const [nextX, nextY] = corners[(i + 1) % count], [lastX, lastY] = corners[(i + count - 1) % count];
        path[i ? "lineTo" : "moveTo"](x + (lastX - x) * 0.14, y + (lastY - y) * 0.14);
        path.quadraticCurveTo(x, y, x + (nextX - x) * 0.14, y + (nextY - y) * 0.14);
      });
      path.closePath(); return path;
    };
    const drawBlock = (x0, x1, low, high) => {
      const width = x1 - x0, height = high - low, lean = random(-3, 3);
      const light = x => (Math.min(right, Math.max(left, x)) - left) / ROCK.width;
      const shape = block([[x0 + random(0, 3), low + random(0, 3)], [x0 - random(0, 2), low + height * random(0.4, 0.7)], [x0 + random(1, 5), high - random(0, 4)], [x0 + width * random(0.4, 0.6), high + random(-1, 1.5)], [x1 - random(1, 4), high - random(0, 5)], [x1 + random(0, 1), low + height * random(0.3, 0.6)], [x1 - random(0, 4), low + random(0, 3)], [x0 + width * 0.5 + lean, low - random(0, 1.5)]]);
      const tones = ["#491a44", "#5e2654", "#7d3562", "#a94e69"], tone = at => tones[Math.min(3, Math.floor(at * 3.99))];
      inked(c, shape, gradient(c, x0, 0, x1, 0, [[0, tone(light(x0))], [1, tone(light(x1))]]), 2.2, () => {
        // Three planes: a lit top, a front and a shadowed foot.
        const strength = 0.35 + 0.65 * light(x1), fold = high - Math.min(15, height * 0.3), foldX = x0 + width * random(0.35, 0.65);
        c.fillStyle = gradient(c, x0, 0, x1, 0, [[0, "rgba(186,84,112,0.25)"], [1, `rgba(238,132,112,${strength})`]]);
        c.beginPath(); c.moveTo(x0 - 4, high + 6); c.lineTo(x0 - 4, fold + 6); c.lineTo(foldX, fold - 1); c.lineTo(x1 + 4, fold - random(3, 9)); c.lineTo(x1 + 4, high + 6); c.fill();
        c.fillStyle = "rgba(45,12,42,0.5)";
        c.beginPath(); c.moveTo(x0 - 4, low - 4); c.lineTo(x0 - 4, fold); c.lineTo(x0 + width * 0.2, fold - 4); c.lineTo(x0 + width * 0.3, low + height * 0.28); c.lineTo(x1 + 4, low + random(3, 7)); c.lineTo(x1 + 4, low - 4); c.fill();
        c.fillStyle = "rgba(45,12,42,0.75)";
        for (let x = x0 + width * 0.24, i = 0; x < x1 - 6; x += random(4, 7), i++) gouge(c, x, low + height * 0.2, random(5, 12), random(0.9, 1.3), random(0.5, 1));
        c.fillStyle = `rgba(255,201,150,${0.35 + strength * 0.6})`;
        gouge(c, foldX + 1, high - random(3.5, 5), Math.max(6, (x1 - foldX) * 0.75), random(-0.06, 0.03), 1);
        if (x1 > right - 8) for (let i = 0; i < 3; i++) gouge(c, x1 - 3.5, low + height * (0.3 + i * 0.14), random(4, 8), Math.PI / 2 + random(-0.1, 0.1), 0.8);
        c.fillStyle = "rgba(45,12,42,0.55)"; for (let i = 0; i < 3; i++) c.fill(circle(random(x0 + width * 0.35, x1 - 5), random(low + 8, fold - 4), random(0.7, 1.7), random(0.6, 1.1)));
      });
    };
    let high = ROCK.height + 14, wasSplit = false;
    while (high > -20) {
      const height = random(30, 52), low = high - height, isSplit = !wasSplit && random() < 0.72;
      if (isSplit) {
        const middle = left + random(20, 38), step = random(-7, 7);
        drawBlock(left - 3, middle, low + 0.8, high - 0.8 + Math.min(0, step)); drawBlock(middle + 0.6, right + 3, low + 0.8, high - 0.8 - Math.max(0, step));
      } else drawBlock(left - 3, right + 3, low + 0.8, high - 0.8);
      wasSplit = isSplit && random() < 0.6; high = low;
    }
  });

  // Growths, kept off the edges so the shape stays clear.
  let coral = random() < 0.5;
  for (let d = random(46, 62); d < ROCK.height - 30; d += random(66, 108)) {
    const x = left + random(16, 42), y = lip + away * d, paint = coral ? CORAL : TURQUOISE, kind = random();
    coral = !coral;
    if (kind < 0.45) {
      const lines = branchLines(random, x, y - 8, 7, random(-0.2, 0.2), 3, 2);
      inkedLines(c, lines, paint.base, INK, 1.4);
      c.fillStyle = paint.light; for (const line of lines) { const [[ax, ay], [bx, by]] = line.points; gouge(c, ax + 0.6, ay, Math.hypot(bx - ax, by - ay), Math.atan2(by - ay, bx - ax), 0.4); }
    } else for (const [dx, dy, radius] of [[-6, 2, 3.4], [6.5, 1, 3.8], [1, 7, 3], [0, -1.5, 5]]) polyp(c, x + dx, y + dy, radius, paint, 0.9);
  }

  // The crown marks the edge of the opening. Its dark base covers the whole collision edge.
  const base = new Path2D(); base.roundRect(left - 3, isLower ? lip - 13 : lip - 0.6, ROCK.width + 6, 13.6, 5);
  c.fillStyle = INK; c.fill(base);
  const row = (count, depth, size, paint, offset) => {
    for (let i = 0; i < count; i++) {
      const radius = size + (i % 2 ? 1.5 : -1.3) + random(-0.7, 0.7), x = left - 1 + offset + radius * 0.7 + i * (ROCK.width + 2 - radius * 1.4 - offset * 2) / (count - 1);
      polyp(c, x, lip + away * (depth + radius - 2.6), radius, paint, 0.94);
    }
  };
  row(5, 11, 4.6, CORAL, 5); row(6, 0, 7.6, TURQUOISE, 0);
}

// Reef walls beside the play area on wide screens. x is the distance from the play area.
const WALL = { width: 240, height: SKY.top - SKY.bottom };
function drawWall(c) {
  const random = randomFrom(31);
  const layers = [[-6, 5, "#a53f64", "#c85a6c"], [24, 9, "#7f2c58", "#b04a68"], [66, 12, "#5a1f4b", "#8d3a63"], [124, 16, "#3d143a", "#66274f"]];
  layers.forEach(([start, wave, color, light], index) => {
    const edge = y => start + wave * Math.sin(y / 38 + index * 2) + wave * 0.45 * Math.sin(y / 13 + index);
    const path = new Path2D(); path.moveTo(WALL.width + 10, -10);
    for (let y = -10; y <= WALL.height + 10; y += 5) path.lineTo(edge(y), y); path.lineTo(WALL.width + 10, WALL.height + 10); path.closePath();
    inked(c, path, color, index ? 2.6 : 0, () => {
      for (let i = 0; i < 230; i++) {
        const y = random(0, WALL.height), inset = random(1, 60), near = inset < 20;
        c.fillStyle = near ? light : "rgba(40,10,38,0.5)"; gouge(c, edge(y) + inset, y, random(8, near ? 20 : 30), random(-0.3, 0.3), random(0.7, 1.6), 1);
      }
    });
    if (!index) { c.fillStyle = INK; c.fillRect(0, -10, 2.4, WALL.height + 20); return; }
    for (let y = random(20, 60); y < WALL.height - 20; y += random(80, 150)) {
      const x = edge(y) + random(14, 30), paint = random() < 0.45 ? CORAL : TURQUOISE;
      if (random() < 0.5) inkedLines(c, branchLines(random, x, y, 11, random(-0.3, 0.3), 4, 2), paint.base, INK, 1.5);
      else for (const [dx, dy, radius] of [[-8, 3, 4.6], [9, 1, 5.2], [1, 9, 4], [0, -2, 6.6]]) polyp(c, x + dx, y + dy, radius, paint, 0.9);
    }
  });
}

// MARK: Jelly

const JELLY = { size: 64, centerY: 36 };
// The three drawings of one pulse: resting, squeezed, and gliding with the skirt thrown open.
const POSES = [
  { half: 17.5, top: 17.5, rim: 16, low: -9, flare: 0 },
  { half: 15.4, top: 20, rim: 11.8, low: -12, flare: -2 },
  { half: 18.4, top: 15.6, rim: 20, low: -6.5, flare: 3.4 },
];
// Colors with a `design` are rewards for high scores, and have more to look at.
function drawJelly(c, paint, pose, { crashed = false, still = false, design = null } = {}) {
  c.translate(JELLY.size / 2, JELLY.centerY);
  const { half, top, rim, low, flare } = pose;
  // The game draws moving tentacles behind the bell. Pictures that stand still get their own.
  if (still) {
    const lines = [-12, -4.6, 4.6, 12].map((root, i) => {
      const points = [[root, -3]], length = i % 3 ? 24 : 18;
      for (let n = 0; n <= 12; n++) { const t = n / 12; points.push([root - t * t * 7 + Math.sin(1.2 + i * 0.3 - t * 4.6) * 2.4 * t, -9 - t * length]); }
      return { width: 2.4, points };
    });
    inkedLines(c, lines, paint.arm, INK, 1.4);
    if (paint.tip) inkedLines(c, lines.map(line => ({ ...line, points: line.points.slice(8) })), paint.tip, paint.tip, 0);
  }
  if (design) drawFrill(c, paint, pose, design);

  const bell = new Path2D(), scallops = 5;
  bell.moveTo(-rim, low);
  bell.bezierCurveTo(-half * 1.12, low + (top - low) * 0.5, -half * 0.68, top, 0, top);
  bell.bezierCurveTo(half * 0.68, top, half * 1.12, low + (top - low) * 0.5, rim, low);
  for (let i = 0; i < scallops; i++) {
    const from = rim - i * 2 * rim / scallops, to = from - 2 * rim / scallops, lift = Math.abs((from + to) / 2) / rim * flare;
    bell.bezierCurveTo(from + 0.6, low - 5.4 + lift, to - 0.6, low - 5.4 + lift, to, low);
  }
  bell.closePath();
  if (design) drawDesign(c, bell, paint, pose, design);
  else inked(c, bell, gradient(c, 0, top, 0, low - 5, [[0, paint.light], [0.34, paint.base], [0.78, paint.base], [1, paint.shade]]), 2.2, () => {
    // Shadow side, carved.
    c.fillStyle = paint.shade; c.globalAlpha = 0.55; c.beginPath(); c.moveTo(-30, 30); c.quadraticCurveTo(-half * 0.2, 0, -half * 0.75, low - 8); c.lineTo(-30, low - 8); c.fill(); c.globalAlpha = 1;
    for (let i = 0; i < 5; i++) gouge(c, -half * 1.05, low + 3 + i * 4, 8.6 - i, 0.25, 0.7);
    // Moon jellies carry a clover of rings.
    c.strokeStyle = paint.shade; c.lineWidth = 1.3; c.globalAlpha = 0.8;
    for (const [x, y, turn] of [[-5.6, top - 7.6, 0.5], [1, top - 5.4, 0], [7.2, top - 7.8, -0.5]]) { c.beginPath(); c.ellipse(x, y, 2.5, 2, turn, -0.5, Math.PI + 0.5); c.stroke(); }
    c.globalAlpha = 1;
    // Light on the sunny side and along the skirt.
    c.fillStyle = "#fffdf0"; gouge(c, half * 0.5, top - 4.2, 11, -1.02, 1.1, 1.8);
    c.fillStyle = paint.light; for (let i = 0; i < scallops; i++) gouge(c, -rim + (i + 0.3) * 2 * rim / scallops, low - 1.2, 2 * rim / scallops * 0.62, 0, 0.7, -0.9);
  });

  const faceY = (top + low) / 2 - 5.4;
  if (design && !crashed) { drawBrightFace(c, paint, faceY, half); return; }
  c.fillStyle = "#ff8f7a"; c.fill(circle(-4.4, faceY - 3.2, 2.7, 1.8)); c.fill(circle(Math.min(13, half - 3.9), faceY - 3.2, 2.1, 1.8));
  c.strokeStyle = c.fillStyle = INK;
  for (const eye of [0, 8.6]) {
    if (crashed) {
      c.lineWidth = 1.9; c.beginPath(); c.moveTo(eye - 2.2, faceY + 2.6); c.lineTo(eye + 2.2, faceY - 1.6); c.moveTo(eye - 2.2, faceY - 1.6); c.lineTo(eye + 2.2, faceY + 2.6); c.stroke();
    } else {
      c.fillStyle = INK; c.fill(circle(eye, faceY + 0.4, 2.7, 3.3));
      c.fillStyle = "#fffdf0"; c.fill(circle(eye + 0.9, faceY + 1.7, 1.15)); c.fill(circle(eye - 0.8, faceY - 1, 0.55));
    }
  }
  c.lineWidth = 1.6; c.beginPath();
  if (crashed) c.ellipse(4.6, faceY - 4.8, 1.8, 1.4, 0, 0, Math.PI * 2); else c.arc(4.6, faceY - 2.4, 2.5, Math.PI * 1.12, Math.PI * 1.88);
  c.stroke();
}

// MARK: Reward jellies: a wave at 50, blossoms at 75 and the moon at 100

const DESIGNS = { violet: "wave", pink: "blossom", pearl: "moon" };

// A second, softer skirt that peeks out below the bell.
function drawFrill(c, paint, { rim, low, flare }, design) {
  const folds = design === "blossom" ? 6 : 4, wide = rim * 0.9, drop = design === "blossom" ? 7.6 : 6.8, frill = new Path2D();
  frill.moveTo(-wide, low + 3); frill.lineTo(wide, low + 3);
  for (let i = 0; i <= folds; i++) {
    const x = wide - i * 2 * wide / folds, y = low - drop + Math.abs(x) / wide * (flare * 0.7 + 1.6);
    if (i === 0) frill.lineTo(x, y); else frill.quadraticCurveTo(x + wide / folds, y - 5.4, x, y);
  }
  frill.closePath();
  inked(c, frill, gradient(c, 0, low, 0, low - drop - 3, [[0, paint.shade], [0.5, paint.base], [1, paint.light]]), 1.7, () => {
    c.strokeStyle = paint.shade; c.lineWidth = 0.7; c.globalAlpha = 0.6;
    for (let i = 1; i < folds; i++) { const x = wide - i * 2 * wide / folds; c.beginPath(); c.moveTo(x * 0.9, low); c.lineTo(x, low - drop + 1); c.stroke(); }
    c.globalAlpha = 1;
  });
}
function blossom(c, x, y, size, turn, paint, heart) {
  const petal = i => { const a = turn + i * Math.PI * 2 / 5, at = (away, off) => [x + Math.cos(a + off) * size * away, y + Math.sin(a + off) * size * away], path = new Path2D(); path.moveTo(x, y); path.bezierCurveTo(...at(0.5, 0.75), ...at(1.05, 0.55), ...at(1, 0.16)); path.lineTo(...at(0.84, 0)); path.lineTo(...at(1, -0.16)); path.bezierCurveTo(...at(1.05, -0.55), ...at(0.5, -0.75), x, y); return path; };
  for (let i = 0; i < 5; i++) { c.strokeStyle = heart; c.lineWidth = 1; c.stroke(petal(i)); }
  for (let i = 0; i < 5; i++) { c.fillStyle = paint; c.fill(petal(i)); }
  c.strokeStyle = heart; c.lineWidth = size * 0.09;
  for (let i = 0; i < 5; i++) { const a = turn + i * Math.PI * 2 / 5; c.beginPath(); c.moveTo(x, y); c.lineTo(x + Math.cos(a) * size * 0.5, y + Math.sin(a) * size * 0.5); c.stroke(); }
  c.fillStyle = "#ffd36e"; c.fill(circle(x, y, size * 0.2));
}
function drawDesign(c, bell, paint, { half, top, rim, low }, design) {
  const tall = top - low, at = (x, y) => [x * half, low + y * tall];
  inked(c, bell, gradient(c, 0, top, 0, low - 5, [[0, paint.light], [0.42, paint.base], [0.8, paint.base], [1, paint.shade]]), 0, () => {
    // Light shines through from the inside.
    const lit = (x, y, radius, color) => { const [a, b] = at(x, y), g = c.createRadialGradient(a, b, 0, a, b, radius); g.addColorStop(0, color); g.addColorStop(1, color.slice(0, 7) + "00"); c.fillStyle = g; c.fillRect(-32, -32, 64, 64); };
    if (design === "wave") {
      lit(0.35, 0.95, 20, paint.light + "ee");
      // The wave rises on the left and curls over the face.
      const wave = new Path2D(); wave.moveTo(-40, -30);
      wave.lineTo(...at(-1.3, 0.5)); wave.bezierCurveTo(...at(-0.9, 0.72), ...at(-0.42, 0.93), ...at(0.08, 0.85)); wave.bezierCurveTo(...at(0.42, 0.8), ...at(0.56, 0.66), ...at(0.38, 0.57));
      wave.bezierCurveTo(...at(0.4, 0.66), ...at(0.14, 0.71), ...at(-0.1, 0.62)); wave.bezierCurveTo(...at(-0.42, 0.53), ...at(-0.46, 0.25), ...at(-0.3, -0.2)); wave.closePath();
      c.fillStyle = gradient(c, -half, 0, half * 0.5, 0, [[0, "#4b2aa6"], [1, "#7c56dc"]]); c.fill(wave);
      c.save(); c.clip(wave); c.strokeStyle = "#a88af4"; c.lineWidth = 1.15;
      for (const [shift, reach] of [[0, 0.14], [0.17, -0.02], [0.34, -0.2]]) { c.beginPath(); c.moveTo(...at(-0.52 - shift, -0.1)); c.bezierCurveTo(...at(-0.66 - shift, 0.36), ...at(-0.5 - shift * 0.8, 0.66 - shift * 0.2), ...at(reach, 0.76 - shift * 0.2)); c.stroke(); }
      c.restore();
      // Foam along the crest.
      c.strokeStyle = "#ffffff"; c.lineWidth = 1.5; c.beginPath(); c.moveTo(...at(-1.2, 0.42)); c.bezierCurveTo(...at(-0.9, 0.72), ...at(-0.42, 0.93), ...at(0.08, 0.85)); c.bezierCurveTo(...at(0.42, 0.8), ...at(0.56, 0.66), ...at(0.38, 0.57)); c.stroke();
      c.fillStyle = "#ffffff"; for (const [x, y, r] of [[-0.6, 0.71, 1.1], [-0.36, 0.81, 1.5], [-0.08, 0.86, 1.8], [0.2, 0.82, 2], [0.42, 0.72, 1.9], [0.44, 0.61, 1.4], [0.33, 0.56, 1], [0.64, 0.78, 0.85], [0.7, 0.62, 0.6], [0.42, 0.89, 0.6]]) c.fill(circle(...at(x, y), r));
      c.fillStyle = paint.light; gouge(c, ...at(-0.1, 0.07), half * 0.95, 0.04, 0.55, 0.8);
    } else if (design === "blossom") {
      lit(0.3, 0.3, 17, "#ff9ccfcc");
      // The current that carries the blossoms.
      for (const [x, y, reach, color, width] of [[-1.1, 0.12, 0, "#c93a8f", 1.5], [-1.1, 0.27, 0.05, "#d9489b", 1.3], [-1.05, 0.45, 0.1, "#ffc4e2", 1.1]]) { c.strokeStyle = color; c.lineWidth = width; c.beginPath(); c.moveTo(...at(x, y)); c.bezierCurveTo(...at(-0.7, y + 0.34), ...at(-0.1 + reach, y + 0.6), ...at(1.05, y + 0.4 + reach)); c.stroke(); }
      blossom(c, ...at(-0.34, 0.66), 6.2, 0.5, "#fff4fa", "#d14b98"); blossom(c, ...at(0.38, 0.74), 4.2, 1.1, "#ffe0f0", "#d14b98"); blossom(c, ...at(-0.74, 0.3), 3.6, 0.1, "#ffe0f0", "#d14b98");
      c.fillStyle = "#fff4fa"; for (const [x, y, turn] of [[0.03, 0.93, 0.6], [0.8, 0.56, -0.9], [-0.5, 0.1, 0.3]]) c.fill(circle(...at(x, y), 1.5, 0.85, turn));
    } else {
      // Mother of pearl.
      for (const [x, y, radius, color] of [[-0.7, 0.35, 13, "#c9b8ff"], [-0.35, 0.95, 12, "#ffcfe6"], [0.75, 0.75, 13, "#bff3ec"], [0.8, 0.1, 12, "#ffd9e8"], [-0.2, 0.05, 11, "#c4ecff"], [0.25, 0.55, 10, "#fffbe6"]]) lit(x, y, radius, color);
      c.strokeStyle = "#ffffff"; c.globalAlpha = 0.75; c.lineWidth = 0.9; for (let i = 0; i < 3; i++) { c.beginPath(); c.moveTo(...at(-1.02, 0.12 + i * 0.15)); c.bezierCurveTo(...at(-0.72, 0.42 + i * 0.13), ...at(-0.5, 0.4 + i * 0.15), ...at(-0.34, 0.24 + i * 0.13)); c.stroke(); } c.globalAlpha = 1;
      // A crescent and stars in gold.
      const [x, y] = at(-0.22, 0.7), moon = new Path2D(); moon.arc(x, y, 5.1, 0.75, Math.PI * 2 - 0.35); moon.quadraticCurveTo(x - 2.6, y - 0.6, x + Math.cos(0.75) * 5.1, y + Math.sin(0.75) * 5.1); moon.closePath();
      inked(c, moon, gradient(c, x, y + 5, x, y - 5, [[0, "#fff0b0"], [0.5, "#f6cf72"], [1, "#d99a3a"]]), 0.9, null, "#a8702a");
      const star = (x, y, r) => { const s = new Path2D(); s.moveTo(x, y + r); for (const [a, b] of [[r, 0], [0, -r], [-r, 0], [0, r]]) s.quadraticCurveTo(x, y, x + a, y + b); inked(c, s, "#f6c860", 0.5, null, "#a8702a"); };
      star(...at(0.26, 0.75), 3.2); star(...at(0.62, 0.62), 2.3); star(...at(-0.7, 0.5), 2.2);
    }
    // Shadow side, carved.
    c.fillStyle = paint.shade; c.globalAlpha = design === "moon" ? 0.28 : 0.35; c.beginPath(); c.moveTo(-30, 30); c.quadraticCurveTo(-half * 0.5, 0, -half * 0.85, low - 8); c.lineTo(-30, low - 8); c.fill(); c.globalAlpha = 1;
    // A bright rim inside the outline, and a gleam on the sunny side.
    c.strokeStyle = paint.trim; c.lineWidth = design === "moon" ? 5.6 : 4.8; c.stroke(bell);
    if (design === "moon") { c.strokeStyle = "#b67a2c"; c.lineWidth = 0.6; c.save(); c.translate(0, (top + low) / 2); c.scale(0.855, 0.87); c.translate(0, -(top + low) / 2); c.stroke(bell); c.restore(); }
    c.fillStyle = "#ffffff"; gouge(c, half * 0.42, top - 4.4, 10.5, -0.98, 1, 1.9); c.fill(circle(half * 0.27, top - 3.4, 0.9));
  });
  c.strokeStyle = INK; c.lineWidth = 2.2; c.stroke(bell);
  // Pearls hang where the scallops meet.
  if (design === "moon") for (let i = 0; i <= 5; i++) { const x = -rim + i * 2 * rim / 5; inked(c, circle(x * 0.98, low - 0.4, 1.75), "#fffdf6", 1.1, () => { c.fillStyle = "#d9cdf2"; c.fill(circle(x * 0.98 - 0.7, low - 1.3, 1.1)); }); }
}
// Big eyes with a colored glow.
function drawBrightFace(c, paint, faceY, half) {
  const blush = (x, wide) => { const g = c.createRadialGradient(x, 0, 0, x, 0, wide); g.addColorStop(0, "#ff7d8ce6"); g.addColorStop(0.55, "#ff7d8cb0"); g.addColorStop(1, "#ff7d8c00"); c.save(); c.translate(0, faceY - 3.3); c.scale(1, 0.68); c.fillStyle = g; c.fill(circle(x, 0, wide)); c.restore(); };
  blush(-4.2, 3.1); blush(Math.min(12, half - 5.4), 2.2);
  for (const eye of [0, 8.6]) {
    const shape = circle(eye, faceY + 0.5, 2.95, 3.6);
    inked(c, shape, "#1d0a26", 0, () => { c.fillStyle = paint.iris; c.fill(circle(eye, faceY - 1.9, 2.5, 2.1)); c.fillStyle = paint.light; c.globalAlpha = 0.55; c.fill(circle(eye, faceY - 2.8, 1.5, 0.9)); c.globalAlpha = 1; });
    c.fillStyle = "#ffffff"; c.fill(circle(eye + 0.95, faceY + 1.9, 1.3)); c.fill(circle(eye - 1, faceY - 0.7, 0.6));
  }
  c.strokeStyle = INK; c.lineWidth = 1.6; c.beginPath(); c.arc(4.6, faceY - 2.4, 2.5, Math.PI * 1.12, Math.PI * 1.88); c.stroke();
}

// MARK: Effects

const EFFECT = 24;
const effects = {
  bubble(c) {
    inked(c, circle(12, 12, 8.6), "rgba(255,243,214,0.35)", 0, () => { c.fillStyle = "rgba(60,205,189,0.35)"; c.fill(circle(9, 9, 8)); });
    c.strokeStyle = INK; c.globalAlpha = 0.75; c.lineWidth = 1.6; c.stroke(circle(12, 12, 8.8)); c.globalAlpha = 1;
    c.strokeStyle = "#fff6e0"; c.lineWidth = 1.8; c.beginPath(); c.arc(12, 12, 6.2, 0.3, 1.5); c.stroke();
    c.fillStyle = "#fff6e0"; c.fill(circle(8.4, 8.6, 1.1));
  },
  puff(c) {
    const lobes = [[8, 9, 5.6], [15.6, 9.4, 5.2], [12, 15, 5.8]];
    c.fillStyle = INK; for (const [x, y, r] of lobes) c.fill(circle(x, y, r + 1.7));
    c.fillStyle = "#ffbf92"; for (const [x, y, r] of lobes) c.fill(circle(x, y, r));
    c.fillStyle = "#fff3d6"; for (const [x, y, r] of lobes) c.fill(circle(x + 0.9, y + 1.2, r - 1.3));
  },
  spark(c) {
    const star = new Path2D(); star.moveTo(12, 23);
    for (const [x, y] of [[23, 12], [12, 1], [1, 12], [12, 23]]) star.quadraticCurveTo(12 + (x + (x === 12 ? 0 : 0) - 12) * 0.16, 12 + (y - 12) * 0.16, x, y);
    star.closePath(); inked(c, star, "#fff3b8", 1.6, () => { c.fillStyle = "#fffdf0"; c.fill(circle(12, 12, 3.4)); });
  },
  shard(c) {
    inked(c, smooth([[4, 6], [10, 20], [19, 16], [20, 8], [12, 3]]), "#793460", 1.8, () => { c.fillStyle = "#e58070"; c.fill(smooth([[12, 22], [22, 18], [21, 9], [15, 14]])); });
  },
};
const IMPACT = 96;
function drawImpact(c) {
  const burst = (outer, inner, turn) => {
    const path = new Path2D(), random = randomFrom(5);
    for (let i = 0; i < 26; i++) { const a = turn + i * Math.PI / 13, r = (i % 2 ? inner : outer) * random(0.86, 1.06); path.lineTo(48 + Math.cos(a) * r, 48 + Math.sin(a) * r); }
    path.closePath(); return path;
  };
  inked(c, burst(44, 26, 0), "#ff8f70", 2.6); inked(c, burst(33, 19, 0.1), "#fff3d6", 0);
}

// MARK: Menus

// Each rank is a seal showing the moon a little fuller than the last.
const SEAL = 96;
function drawSeal(c, index) {
  const [, color] = RANKS[index], paint = JELLY_COLORS[color], x = 48, y = 48, random = randomFrom(index + 2);
  const notched = (radius, notch, count) => {
    const path = new Path2D();
    for (let i = 0; i <= 180; i++) { const a = i / 180 * Math.PI * 2, r = radius + notch * Math.cos(a * count); path.lineTo(x + Math.cos(a) * r, y + Math.sin(a) * r); }
    path.closePath(); return path;
  };
  c.fillStyle = INK; c.fill(notched(44, 2.6, 13)); c.save(); c.translate(0, -2.6); c.fill(notched(43, 2.6, 13)); c.restore();
  inked(c, notched(41, 2.6, 13), gradient(c, 20, 84, 76, 14, [[0, paint.light], [0.45, paint.base], [1, paint.shade]]), 0, () => {
    c.fillStyle = paint.light; for (let i = 0; i < 40; i++) { const a = i / 40 * Math.PI * 2; gouge(c, x + Math.cos(a) * 33, y + Math.sin(a) * 33, 6.5, a, 0.6); }
  });
  inked(c, circle(x, y, 31), gradient(c, 0, 80, 0, 18, [[0, "#6a2658"], [1, "#2f0f36"]]), 2.6, () => {
    if (index === 5) { c.fillStyle = "#ffd59b"; for (let i = 0; i < 28; i++) gouge(c, x, y, 34, i / 28 * Math.PI * 2, 1.3); }
    // The unlit side of the moon, then the lit part.
    c.fillStyle = "#87386a"; c.fill(circle(x, y, 21.5));
    const lit = [0.12, 0.32, 0.5, 0.72, 0.88, 1][index], bulge = 21.5 * (1 - 2 * lit), moon = new Path2D();
    moon.arc(x, y, 21.5, Math.PI / 2, -Math.PI / 2, true); moon.ellipse(x, y, Math.abs(bulge), 21.5, 0, -Math.PI / 2, Math.PI / 2, bulge < 0); moon.closePath();
    inked(c, moon, "#fff1cf", 1.8, () => {
      c.fillStyle = "#f3bd8c"; for (const [dx, dy, r] of [[7, 7, 4.2], [12, -6, 3], [-3, -9, 4.4], [-10, 5, 3.4], [2, 15, 2.2]]) { c.fill(circle(x + dx, y + dy, r, r * 0.86)); }
      c.fillStyle = "#fffdf0"; for (const [dx, dy, r] of [[7, 7, 4.2], [12, -6, 3], [-3, -9, 4.4], [-10, 5, 3.4]]) gouge(c, x + dx - r * 0.7, y + dy - r * 0.8, r * 1.5, 0.1, 0.5, -0.8);
    });
    c.fillStyle = "#fff1cf"; for (let i = 0; i < 7; i++) { const a = random(0, 6.28); c.fill(circle(x + Math.cos(a) * 26, y + Math.sin(a) * 26, random(0.6, 1.2))); }
  });
}

// Panels and buttons stretch in the middle. Corners stay as drawn: `slice` units on each side.
const SLICE = { size: 72, slice: 26 };
function cutCorners(x, y, width, height, r) {
  const path = new Path2D(), right = x + width, top = y + height, k = r * 0.32;
  path.moveTo(x + r, y); path.lineTo(right - r, y); path.quadraticCurveTo(right - k, y + k * 0.8, right, y + r);
  path.lineTo(right, top - r); path.quadraticCurveTo(right - k * 0.8, top - k, right - r, top);
  path.lineTo(x + r, top); path.quadraticCurveTo(x + k, top - k * 0.8, x, top - r);
  path.lineTo(x, y + r); path.quadraticCurveTo(x + k * 0.8, y + k, x + r, y); path.closePath();
  return path;
}
function drawPanel(c) {
  c.fillStyle = INK; c.fill(cutCorners(1, 1, 70, 68, 15)); c.fill(cutCorners(1, 3, 70, 68, 15));
  inked(c, cutCorners(4, 7.5, 64, 60.5, 13), "#fff0d3", 0);
  c.strokeStyle = "#e58070"; c.lineWidth = 1.3; c.stroke(cutCorners(7.5, 11, 57, 53.5, 11));
}
function drawButton(c, fill, light, shade, isPressed) {
  const drop = isPressed ? 4.5 : 0;
  c.fillStyle = INK; c.fill(cutCorners(1, 1, 70, 64 - drop + 5, 15));
  inked(c, cutCorners(3.8, 9.6 - drop, 64.4, 56.6, 12.8), fill, 0, () => {
    c.fillStyle = shade; c.fillRect(0, 0, 72, 14 - drop);
    c.fillStyle = light; c.fillRect(16, 61.6 - drop, 40, 1.9); c.fill(circle(16, 62.55 - drop, 0.95)); c.fill(circle(56, 62.55 - drop, 0.95));
  });
}

// MARK: Reef styles

// The same pictures printed with other inks. The first row is the sunset, and every other color is about as light as
// the one above it, so the rocks are as easy to see in every style. Turquoise stays, because it marks the openings.
const INKS = {
  sunset: ["#2a0d29", "#5e2654", "#b04a68", "#ee7566", "#ffc98f", "#fff3d6"],
  moonlight: ["#150f2e", "#332d70", "#5069b4", "#6f9fd8", "#bfdcee", "#fdf3dc"],
  kelp: ["#0b1f24", "#17493f", "#2f8062", "#63b070", "#c9de8c", "#fbf6d0"],
  candy: ["#2b0f3d", "#5a287c", "#b54394", "#f06fae", "#ffc4d2", "#fff6d8"],
};
const channels = color => [1, 3, 5].map(at => parseInt(color.slice(at, at + 2), 16));
const lightness = ([r, g, b]) => 0.299 * r + 0.587 * g + 0.114 * b;

// Returns a function that changes [red, green, blue] from the sunset to another style.
function inkFor(style) {
  const from = INKS.sunset.map(channels).map(lightness), to = INKS[style].map(channels);
  const table = Array.from({ length: 256 }, (_, light) => {
    let i = 0; while (i < from.length - 2 && light > from[i + 1]) i++;
    const t = Math.min(1, Math.max(0, (light - from[i]) / (from[i + 1] - from[i])));
    return to[i].map((low, k) => low + (to[i + 1][k] - low) * t);
  });
  return color => {
    const inked = table[Math.round(lightness(color))], kept = Math.min(1, Math.max(0, (color[1] - color[0]) / 36));
    return inked.map((value, k) => Math.round(value + (color[k] - value) * kept));
  };
}
function reprint(image, style) {
  const copy = document.createElement("canvas"), ink = inkFor(style), known = new Map();
  copy.width = image.width; copy.height = image.height;
  const c = copy.getContext("2d"); c.drawImage(image, 0, 0);
  const pixels = c.getImageData(0, 0, copy.width, copy.height), data = pixels.data;
  for (let i = 0; i < data.length; i += 4) {
    const key = data[i] << 16 | data[i + 1] << 8 | data[i + 2];
    if (!known.has(key)) known.set(key, ink([data[i], data[i + 1], data[i + 2]]));
    [data[i], data[i + 1], data[i + 2]] = known.get(key);
  }
  c.putImageData(pixels, 0, 0);
  return copy;
}

// A small view of the reef, for choosing a style.
const VIEW = { width: 300, height: 150 };
function drawView(c, pictures) {
  const put = (name, x, y, width, height) => { c.save(); c.translate(x, y + height); c.scale(1, -1); c.drawImage(pictures[name], 0, 0, width, height); c.restore(); };
  c.imageSmoothingQuality = "high";
  put("water", -60, SKY.bottom - 236, SKY.width, SKY.top - SKY.bottom);
  put("far", -30, -74, TILE_WIDTH, FAR_HEIGHT); put("mid", -150, -34, TILE_WIDTH, MID_HEIGHT);
  put("rock-lower-2", 206, 38 - 714, 70, ROCK.height); put("rock-upper-1", 206, 112 - 6, 70, ROCK.height);
  put("sand", -60, 14 - SAND_DEPTH, TILE_WIDTH, SAND_DEPTH);
}

// MARK: List of files

// Almost gray, for a jelly that has crashed.
function faded(image) {
  const copy = document.createElement("canvas"); copy.width = image.width; copy.height = image.height;
  const c = copy.getContext("2d"); c.filter = "saturate(0.3) brightness(1.05)"; c.drawImage(image, 0, 0); return copy;
}
function allPictures() {
  const files = [
    ["backgrounds/water.png", picture(SKY.width, SKY.top - SKY.bottom, 3, drawWater)],
    ["backgrounds/far.png", picture(TILE_WIDTH, FAR_HEIGHT, 3, drawFar)],
    ["backgrounds/mid.png", picture(TILE_WIDTH, MID_HEIGHT, 4, drawMid)],
    ["backgrounds/surface.png", picture(TILE_WIDTH, SURFACE_HEIGHT, 4, drawSurface)],
    ["backgrounds/sand.png", picture(TILE_WIDTH, SAND_DEPTH, 4, drawSand)],
    ["backgrounds/wall.png", picture(WALL.width, WALL.height, 3, drawWall)],
    ["sprites/impact.png", picture(IMPACT, IMPACT, 5, drawImpact)],
    ["ui/panel.png", picture(SLICE.size, SLICE.size, 5, drawPanel)],
  ];
  for (let i = 1; i <= 3; i++) {
    files.push([`sprites/rock-lower-${i}.png`, picture(ROCK.width + ROCK.pad * 2, ROCK.height, 4, c => drawRock(c, i * 37, true))]);
    files.push([`sprites/rock-upper-${i}.png`, picture(ROCK.width + ROCK.pad * 2, ROCK.height, 4, c => drawRock(c, i * 53 + 5, false))]);
  }
  for (const [name, paint] of Object.entries(JELLY_COLORS)) POSES.forEach((pose, i) => files.push([`sprites/jelly-${name}-${i + 1}.png`, picture(JELLY.size, JELLY.size, 6, c => drawJelly(c, paint, pose, { design: DESIGNS[name] }))]));
  for (const [name, paint] of Object.entries(JELLY_COLORS)) files.push([`ui/portrait-${name}.png`, picture(JELLY.size, JELLY.size, 6, c => drawJelly(c, paint, POSES[0], { still: true, design: DESIGNS[name] }))]);
  files.push(["sprites/jelly-crashed.png", picture(JELLY.size, JELLY.size, 6, c => drawJelly(c, CRASHED, POSES[0], { crashed: true }))]);
  for (const [name, design] of Object.entries(DESIGNS)) files.push([`sprites/jelly-${name}-crashed.png`, faded(picture(JELLY.size, JELLY.size, 6, c => drawJelly(c, JELLY_COLORS[name], POSES[0], { crashed: true, design })))]);
  for (const name in effects) files.push([`sprites/${name}.png`, picture(EFFECT, EFFECT, 6, effects[name])]);
  RANKS.forEach(([name], i) => files.push([`ui/seal-${name}.png`, picture(SEAL, SEAL, 5, c => drawSeal(c, i))]));
  for (const [name, ...paint] of [["main", "#45d3c4", "#d5fff0", "#1fa39f"], ["plain", "#ffe3b8", "#fffaf0", "#f0a67f"]])
    for (const isPressed of [false, true]) files.push([`ui/button-${name}${isPressed ? "-pressed" : ""}.png`, picture(SLICE.size, SLICE.size, 5, c => drawButton(c, ...paint, isPressed))]);
  // Rocks, water and the rest of the scenery in every style.
  const scenery = files.filter(([name]) => name.startsWith("backgrounds/") || name.includes("/rock-"));
  for (const style in INKS) {
    const pictures = {};
    for (const [name, image] of scenery) {
      const id = name.split("/")[1].replace(".png", "");
      pictures[id] = style === "sunset" ? image : reprint(image, style);
      if (style !== "sunset") files.push([name.replace(".png", `-${style}.webp`), pictures[id]]);
    }
    files.push([`ui/reef-${style}.webp`, picture(VIEW.width, VIEW.height, 4, c => drawView(c, pictures))]);
  }
  return files;
}
