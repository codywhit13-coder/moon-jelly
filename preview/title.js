"use strict";
// The game's name as a title, cut and printed letter by letter. App/TitleView.swift draws the same one.
// The letters climb like an elevator, and the last o is the moon.

const Title = { width: 330, height: 200, line: 292, size: 88, spacing: 0.98, rise: 30, lineHeight: 0.9, cap: 0.73, turns: [0.05, -0.04, 0.03, -0.03] };

async function gameName() {
  const settings = await fetch("/Support/Name.xcconfig").then(response => response.text());
  return settings.match(/^GAME_NAME = (.+)$/m)[1].trim();
}

function titlePicture(name, scale) {
  const canvas = document.createElement("canvas"), c = canvas.getContext("2d");
  canvas.width = Title.width * scale; canvas.height = Title.height * scale; c.scale(scale, scale);
  const lines = name.split(" "), wide = (text, size) => { c.font = `${size}px "Potta One"`; return c.measureText(text).width; };
  const lineWidth = (line, size) => [...line].reduce((sum, letter) => sum + wide(letter, size) * Title.spacing, 0);
  const size = Math.min(Title.size, 150 / (Title.lineHeight * lines.length), ...lines.map(line => Title.line / lineWidth(line, 1))), unit = size / 88;
  const letters = [], moonAt = name.replaceAll(" ", "").lastIndexOf("o");
  lines.forEach((line, row) => {
    const count = [...line].length;
    let x = (Title.width - lineWidth(line, size)) / 2;
    const middle = Title.height / 2 + (row - (lines.length - 1) / 2) * size * Title.lineHeight;
    [...line].forEach((letter, i) => {
      const advance = wide(letter, size) * Title.spacing;
      letters.push({ letter, x: x + advance / 2, y: middle + Title.cap * size / 2 + Title.rise / lines.length * (0.5 - (count > 1 ? i / (count - 1) : 0.5)), turn: Title.turns[letters.length % 4], isMoon: letters.length === moonAt });
      x += advance;
    });
  });
  const each = draw => letters.forEach(item => { c.save(); c.translate(item.x, item.y); c.rotate(item.turn); c.scale(unit, unit); draw(item); c.restore(); });
  const circle = (x, y, r, squash = 1) => { c.beginPath(); c.ellipse(x, y, r, r * squash, 0, 0, Math.PI * 2); };
  c.textAlign = "center"; c.lineJoin = "round";
  const moon = { y: -30, radius: 25 };
  // Thin lines stay thick enough to see when a long name makes the letters small.
  const outline = (width, color, down = 0) => each(item => {
    c.font = '88px "Potta One"'; c.strokeStyle = c.fillStyle = color; c.lineWidth = width / unit;
    if (item.isMoon) { circle(0, moon.y + down / unit, moon.radius + width / unit / 2); c.fill(); } else c.strokeText(item.letter, 0, down / unit);
  });
  outline(16, "#34122f", 5); outline(16, "#34122f"); outline(5, "#38c5b6", 1);
  each(item => {
    if (item.isMoon) {
      c.fillStyle = "#fff3d6"; circle(0, moon.y, moon.radius); c.fill(); c.clip();
      c.fillStyle = "#ffbf92"; for (const [x, y, r] of [[-8, 8, 6], [9, -3, 7], [-6, -11, 4.4], [6, 14, 3.4]]) { circle(x, moon.y + y, r, 0.88); c.fill(); }
      return;
    }
    const paint = c.createLinearGradient(0, -66, 0, 14);
    [[0, "#fff8e4"], [0.5, "#ffe9be"], [0.78, "#ffb988"], [1, "#fb8d74"]].forEach(([at, color]) => paint.addColorStop(at, color));
    c.font = '88px "Potta One"'; c.fillStyle = paint; c.fillText(item.letter, 0, 0);
  });
  return canvas.toDataURL();
}
