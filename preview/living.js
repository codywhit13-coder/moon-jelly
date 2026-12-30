// The living background. The scene changes along the way, and nothing here affects the rules.
// App/LivingReef.swift does the same on the phone, with the same pictures. y points up.
const Living = (() => {
  const PLACES = ["The shallows", "Kelp forest", "Sunken gates", "Moonlit deep"];
  // The color of mist and sunbeams in each style, and of the night, which darkens everything it covers.
  const TINTS = { sunset: ["255,190,140", "#8d80dc"], moonlight: ["190,220,250", "#4a50a8"], kelp: ["215,240,180", "#2f7488"], candy: ["255,205,230", "#7a4cc0"] };
  // Width, height and height of the foot, in play-area units. preview/more-art.js draws them.
  const SIZES = { arch: [230, 206, 14], spires: [170, 226, 14], gate: [236, 222, 14], lantern: [64, 122, 14], pagoda: [206, 240, 14], "weed-far": [130, 316, 8], "weed-near": [130, 316, 8], whale: [250, 110, 55], turtle: [66, 34, 16], paddle: [22, 30, 27], "fish-near": [28, 16, 8], "fish-far": [20, 12, 6] };
  const SURFACE = 564, TAU = Math.PI * 2;
  const random = (low, high) => low + Math.random() * (high - low), pick = list => list[Math.floor(Math.random() * list.length)];
  const ease = t => t * t * (3 - 2 * t), clamp = t => Math.min(1, Math.max(0, t));
  let images = {}, mist = "", nightColor = "", reef = "sunset", place = 0, night = 0, sign = 9, sway = 0, lookY = 288, lights = [], tints = new Map();
  const picture = name => images[reef === "sunset" ? name : `${name}-${reef}`];

  async function load() {
    const names = ["beam.png", "glower.png", "blur.png", "../sprites/soft.png", ...Object.keys(SIZES).flatMap(name => [`${name}.png`, ...["moonlight", "kelp", "candy"].map(style => `${name}-${style}.webp`)])];
    await Promise.all(names.map(async name => { const image = new Image(); image.src = `/assets/backgrounds/${name}`; await image.decode(); images[name.split("/").at(-1).split(".")[0]] = image; }));
  }
  // A white picture in one color.
  function tinted(name, color) {
    const key = name + color;
    if (!tints.has(key)) { const copy = document.createElement("canvas"), image = images[name]; copy.width = image.width; copy.height = image.height; const c = copy.getContext("2d"); c.drawImage(image, 0, 0); c.globalCompositeOperation = "source-in"; c.fillStyle = color; c.fillRect(0, 0, copy.width, copy.height); tints.set(key, copy); }
    return tints.get(key);
  }
  function put(c, image, x, y, width, height, { alpha = 1, turn = 0, isLight = false, foot = height / 2, isMirrored = false } = {}) {
    c.save(); c.translate(x, y); c.rotate(turn); c.scale(isMirrored ? -1 : 1, -1); c.globalAlpha = Math.max(0, Math.min(1, alpha)); if (isLight) c.globalCompositeOperation = "lighter"; c.drawImage(image, -width / 2, foot - height, width, height); c.restore();
  }

  // MARK: Layers. Slower ones are farther away.

  const layer = (speed, spacing, make) => ({ speed, spacing, make, items: [], next: null });
  const layers = {
    marks: layer(0.15, [150, 215], () => ({ kind: pick([["arch", "spires", "spires"], ["spires", "arch"], ["gate", "pagoda", "gate", "lantern"], ["gate", "lantern", "arch", "lantern"]][place]), size: random(0.8, 1.05) })),
    stones: layer(0.24, [120, 210], () => place > 1 ? { kind: "lantern", size: random(0.62, 0.8) } : null),
    kelpBack: layer(0.2, [26, 60], () => place === 1 || Math.random() < 0.16 ? { height: random(230, 430), phase: random(0, 6) } : null),
    kelpFront: layer(0.4, [46, 100], () => place === 1 ? { height: random(200, 470), phase: random(0, 6) } : Math.random() < 0.3 ? { height: random(90, 150), phase: random(0, 6) } : null),
    near: layer(1.45, [190, 380], () => ({ size: random(0.75, 1.05) })),
  };
  function fill(part, distance) {
    const seen = distance * part.speed; part.next ??= seen - 150;
    while (part.next < seen + 510) { const item = part.make(); if (item) part.items.push({ ...item, x: part.next }); part.next += random(...part.spacing); }
    part.items = part.items.filter(item => item.x > seen - 160);
    return part.items.map(item => [item, item.x - seen]);
  }

  // One strand of kelp. The current bends the top more than the foot. The phone bends it on the graphics chip.
  function kelp(c, name, item, x, foot, time) {
    const image = picture(name), [width, tall, below] = SIZES[name], s = item.height / 300, wide = Math.min(1.25, Math.max(0.7, s)), slices = 80;
    for (let i = 0; i < slices; i++) {
      const t = (i + 0.5) / slices, bend = Math.sin(time * 0.9 + item.phase - t * 3.4) * 15 * t * s + sway * 10 * t * t;
      c.save(); c.translate(x + bend, foot - below * s + tall * s * (i + 1) / slices); c.scale(1, -1);
      c.drawImage(image, 0, image.height * (1 - (i + 1) / slices), image.width, image.height / slices, -width * wide / 2, 0, width * wide, tall * s / slices + 0.4); c.restore();
    }
  }

  // MARK: Animals

  let schools = [], whale = null, turtle = null, startled = 0;
  function newSchool(depth, anywhere) {
    const way = Math.random() < 0.7 ? 1 : -1, near = depth > 0.2;
    return { depth, way, near, x: anywhere ? random(40, 340) : way > 0 ? -90 : 450, y: random(190, 480), pace: random(near ? 26 : 14, near ? 40 : 22), wait: anywhere ? 0 : random(0, 5), phase: random(0, 6),
      fish: Array.from({ length: near ? 11 : 20 }, () => ({ dx: random(-1, 1) * (near ? 46 : 58), dy: random(-1, 1) * (near ? 20 : 24), size: random(near ? 7 : 4, near ? 10 : 6), phase: random(0, 6) })) };
  }
  function moveAnimals(passed, speed) {
    startled *= Math.exp(-passed * 1.8);
    schools = schools.map(school => {
      if (school.wait > 0) { school.wait -= passed; return school; }
      school.x += (school.way * school.pace * (1 + startled * 2.4) - speed * school.depth) * passed;
      return school.x < -130 || school.x > 490 ? newSchool(school.depth) : school;
    });
    // During a run they come toward the jelly. Before it they swim along.
    const way = speed > 100 ? -1 : 1;
    if (whale) { whale.x += (whale.way * 9 - speed * 0.1) * passed; if (whale.x > 520 || whale.x < -170) whale = null; }
    else if (place !== 1 && Math.random() < passed * (place === 3 ? 0.5 : 0.06)) whale = { x: speed > 100 ? 500 : -160, y: random(290, 400), size: random(0.85, 1.1), way };
    if (turtle) { turtle.x += (turtle.way * 22 - speed * 0.3) * passed; if (turtle.x > 420 || turtle.x < -60) turtle = null; }
    else if (place < 2 && Math.random() < passed * 0.14) turtle = { x: speed > 100 ? 410 : -50, y: random(230, 430), way };
  }
  function drawSchool(c, { x, y, way, near, fish, phase, wait }, time) {
    if (wait > 0) return;
    const name = near ? "fish-near" : "fish-far", image = picture(name), [width, height] = SIZES[name], open = 1 + startled * 0.9;
    for (const { dx, dy, size, phase: beat } of fish) {
      const s = size / (near ? 10 : 7), flick = Math.sin(time * (9 + startled * 10) + beat);
      put(c, image, x + dx * open + Math.sin(time * 0.8 + beat) * 5, y + Math.sin(time * 0.5 + phase) * 16 + dy * open + Math.sin(time * 1.1 + beat) * 4, width * s * (1 - 0.08 * flick), height * s, { alpha: near ? 1 : 0.62, turn: flick * 0.09, isMirrored: way < 0 });
    }
  }
  function drawWhale(c, time) {
    if (!whale) return;
    const image = picture("whale"), [width, height] = SIZES.whale, slices = 32;
    c.save(); c.translate(whale.x, whale.y + Math.sin(time * 0.4) * 6); c.scale(whale.size * whale.way, whale.size); c.rotate(0.05 + Math.sin(time * 0.4) * 0.03); c.globalAlpha = 0.85; c.scale(1, -1);
    // Its tail beats up and down.
    for (let i = 0; i < slices; i++) { const t = (i + 0.5) / slices, back = Math.max(0, 0.62 - t) / 0.62; c.drawImage(image, image.width * i / slices, 0, image.width / slices, image.height, -width / 2 + width * i / slices, -height / 2 - Math.sin(time * 1.1 + back * 0.6) * 13 * back * back, width / slices + 0.4, height); }
    c.restore();
  }
  function drawTurtle(c, time) {
    if (!turtle) return;
    const row = Math.sin(time * 2.2), [width, height, foot] = SIZES.turtle, [wide, tall, top] = SIZES.paddle;
    c.save(); c.translate(turtle.x, turtle.y + row * 3); c.scale(turtle.way, 1); c.rotate(0.12 + row * 0.04);
    put(c, picture("paddle"), -15, -3, wide * 0.5, tall * 0.5, { turn: -0.7 - row * 0.3, foot: top * 0.5 }); put(c, picture("paddle"), 12, -3, wide, tall, { turn: -0.35 + row * 0.75, foot: top });
    put(c, picture("turtle"), 0, 0, width, height, { foot }); c.restore();
  }
  const glow = (c, x, y, radius, color, alpha) => put(c, tinted("soft", color), x, y, radius * 2, radius * 2, { alpha, isLight: true });
  // Far-off jellies that light up as it gets dark.
  function drawGlowers(c, time, distance) {
    for (let i = 0; i < 6; i++) {
      const depth = 0.07 + i % 3 * 0.05, size = 6 + i % 3 * 3.4, x = ((i * 97 + 40 - distance * depth) % 440 + 440) % 440 - 40, beat = Math.sin(time * 1.6 + i * 1.9), y = 170 + (i * 131) % 300 + Math.sin(time * 0.35 + i) * 22;
      glow(c, x, y, size * 4, i % 2 ? "#6eebe6" : "#ff96d2", night * (0.8 + beat * 0.15));
      put(c, tinted("glower", i % 2 ? "#a8fff2" : "#ffc4e6"), x, y, size * 2.86 * (1 - beat * 0.12), size * 3.14, { alpha: night * 0.85, foot: size * 2.14, isLight: true });
    }
  }

  // MARK: Light

  function shafts(c, time, distance) {
    for (let i = 0; i < 7; i++) {
      const x = ((i * 74 + 60 - distance * 0.06) % 520 + 520) % 520 - 20, breath = 0.5 + 0.5 * Math.sin(time * 0.45 + i * 2.1), tall = 474 - i % 2 * 90, wide = 124 * (0.9 + i % 3 * 0.75);
      // Turns around its top end, at the surface.
      c.save(); c.translate(x, SURFACE); c.rotate(-Math.sin(time * 0.16 + i) * 0.05 - 0.09); put(c, tinted("beam", `rgb(${mist})`), -wide * 0.4, 0, wide, tall, { alpha: (0.14 + 0.2 * breath) * (1 - night * 0.45), isLight: true, foot: tall }); c.restore();
    }
  }
  function motes(c, time, distance, isNear) {
    for (let i = 0; i < 34; i++) {
      const depth = 0.3 + (i * 0.37) % 1; if (depth > 0.95 !== isNear) continue;
      const x = ((i * 67.3 - distance * depth) % 400 + 400) % 400 - 20, y = 80 + (i * 149.7 + time * (3 + i % 4 * 2)) % 480 + Math.sin(time * 0.7 + i) * 6, size = 0.6 + depth * 1.1;
      if (night > 0.3 && i % 3 === 0) glow(c, x, y, size * 6, "#78ffeb", night);
      c.globalAlpha = 0.35 + 0.35 * Math.sin(time * 1.3 + i * 2); c.fillStyle = "#fff6e0"; c.beginPath(); c.arc(x, y, size, 0, TAU); c.fill();
    }
    c.globalAlpha = 1;
  }

  // MARK: The scene

  function stand(c, item, x, foot) {
    const [width, height, below] = SIZES[item.kind], s = item.size;
    put(c, picture(item.kind), x, foot, width * s, height * s, { foot: below * s });
    if (item.kind === "lantern") lights.push([x, foot + 62 * s, s, item.x]);
  }
  function update(passed, { score, isRunning, jellyY, speed }) {
    const next = forced ?? (isRunning ? Config.placeScores.findLastIndex(least => score >= least) : place);
    if (next !== place) { place = next; sign = 0; }
    sign += passed; night += ((place === 3 ? 1 : place === 2 ? 0.38 : 0) - night) * (1 - Math.exp(-passed * 0.7));
    lookY += (jellyY - lookY) * (1 - Math.exp(-passed * 3)); sway += (clamp(speed / 190) - sway) * (1 - Math.exp(-passed)); moveAnimals(passed, speed);
  }
  // `show(name, scrolled, y, height)` draws one of the pictures the game already has.
  function drawBack(c, { time, distance, reef: style, show, calm }) {
    reef = style; [mist, nightColor] = TINTS[reef]; lights = [];
    // Looking up and down: near things move more than far ones.
    const tilt = calm ? 0 : (288 - lookY) / 288, shifted = (amount, draw) => { c.save(); c.translate(0, tilt * amount); draw(); c.restore(); };
    show("water");
    // The sun goes down: a sunset reef turns pink, then to moonlight. Orange straight to blue would pass through gray.
    const dusk = reef === "sunset" ? [["candy", clamp(night / 0.38)], ["moonlight", clamp((night - 0.38) / 0.6)]].filter(([, amount]) => amount > 0.01) : [];
    const setting = (...picture) => { for (const [style, amount] of dusk) { c.globalAlpha = amount; show(...picture, style); } c.globalAlpha = 1; };
    setting("water", 0, 0, 0);
    shafts(c, time, distance);
    shifted(3, () => drawWhale(c, time));
    shifted(4, () => { show("far", distance * 0.08, 24, 250); setting("far", distance * 0.08, 24, 250); });
    shifted(6, () => schools.filter(s => !s.near).forEach(s => drawSchool(c, s, time)));
    shifted(9, () => { for (const [item, x] of fill(layers.marks, distance)) stand(c, item, x, 58); });
    // Mist between the layers keeps far things pale.
    const haze = c.createLinearGradient(0, 40, 0, 330); haze.addColorStop(0, `rgba(${mist},${0.5 - night * 0.3})`); haze.addColorStop(1, `rgba(${mist},0)`); c.fillStyle = haze; c.fillRect(-4, 30, 368, 300);
    shifted(11, () => { for (const [item, x] of fill(layers.kelpBack, distance)) kelp(c, "weed-far", item, x, 46, time); });
    shifted(14, () => { for (const [item, x] of fill(layers.stones, distance)) stand(c, item, x, 62); show("mid", distance * 0.25, 8, 210); drawTurtle(c, time); schools.filter(s => s.near).forEach(s => drawSchool(c, s, time)); });
    shifted(20, () => { for (const [item, x] of fill(layers.kelpFront, distance)) kelp(c, "weed-near", item, x, 44, time); });
    if (night > 0.02) {
      c.save(); c.globalCompositeOperation = "multiply"; c.globalAlpha = night * 0.72; c.fillStyle = nightColor; c.fillRect(-4, -140, 368, 860); c.restore();
      shifted(11, () => { drawGlowers(c, time, distance); for (const [x, y, s, seed] of lights) glow(c, x, y, 64 * s, "#ffc46e", night * (0.9 + 0.08 * Math.sin(time * 7 + seed))); });
    }
    motes(c, time, distance, false);
  }
  // Light from the waves plays over the sand, and dark weed passes close by.
  function drawFront(c, { time, distance, floor, bottom }) {
    c.save(); c.globalCompositeOperation = "lighter"; c.fillStyle = `rgba(${mist},${0.34 * (1 - night * 0.6)})`;
    for (let i = 0; i < 30; i++) { const row = i % 5, x = ((i * 53 + row * 17 - distance) % 440 + 440) % 440 - 40, pulse = Math.sin(time * 1.5 + i * 1.7); if (pulse > -0.3) { c.beginPath(); c.ellipse(x + 8 + Math.sin(time * 0.8 + i) * 5, floor - 8 - row * 9, 8 + 8 * pulse, 0.5 + 0.6 * (1 + pulse), Math.sin(i) * 0.12, 0, TAU); c.fill(); } }
    c.restore(); motes(c, time, distance, true);
    // It grows from below the screen, so short screens have none.
    const room = floor - bottom - 6;
    if (room > 60) for (const [item, x] of fill(layers.near, distance)) put(c, images.blur, x, bottom - 4, 150 * item.size * room / 104, 120 * item.size * room / 104, { foot: 0 });
  }
  let forced = null;
  function restart(isNew) { sign = isNew ? 0 : 9; place = forced ?? 0; night = [0, 0, 0.38, 1][place]; whale = turtle = null; schools = [newSchool(0.09, true), newSchool(0.3, true), newSchool(0.09)]; for (const part of Object.values(layers)) { part.items = []; part.next = null; } }
  const go = index => { forced = index; restart(true); };
  restart(false);
  const meet = () => { whale = { x: 210, y: 350, size: 1, way: -1 }; turtle = { x: 250, y: 250, way: -1 }; };
  return { load, meet, update, drawBack, drawFront, restart, go, places: PLACES, startle: () => { startled = Math.min(1, startled + 0.45); }, sign: () => sign < 2.4 ? { name: PLACES[place], alpha: ease(clamp(sign / 0.35)) * ease(clamp((2.4 - sign) / 0.6)) } : null };
})();
