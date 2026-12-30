// The premium jellies. App/PremiumJelly.swift does the same on the phone, with the same pictures and the same
// assets/shaders/premium.txt. They are the same size as every other jelly, and nothing here affects the rules.
const Premium = (() => {
  // Colors of the arms from top to bottom, of the light, and of what the jelly leaves behind.
  // `isRising` dust goes up, and other dust sinks. App/PremiumLook.swift has the same list.
  const LOOKS = {
    tempest: { name: "Tempest", score: 125, arms: ["#8fb4ff", "#4a6cff", "#e6f6ff"], halo: "#0a1240", glow: "#4a7dff", bead: "#f2fbff", ring: "#a8ccff", dust: ["bolt", "drop"], skirt: 0.5 },
    leviathan: { name: "Leviathan", score: 150, arms: ["#ffd66b", "#22c79a", "#0f8f96"], halo: "#052a2c", glow: "#1fd6a4", bead: "#fff0a8", ring: "#7dffd2", dust: ["scale", "bubble"], isRising: true, skirt: 0.25 },
    eclipse: { name: "Eclipse", score: 200, arms: ["#fff0b8", "#ff8a2a", "#8c1530"], halo: "#26040f", glow: "#ff8a30", bead: "#fffbe0", ring: "#ffd070", dust: ["flare", "ember"], hasRays: true, skirt: 0.4 },
    midnight: { name: "Midnight Zone", arms: ["#ff4fa8", "#8a4dff", "#35e4ff"], halo: "#140430", glow: "#7828ff", bead: "#c8f8ff", ring: "#c9a2ff", dust: ["glint", "star"], skirt: 0.6 },
    dragonfire: { name: "Dragonfire", arms: ["#ffe27a", "#ff6a1a", "#b3180f"], halo: "#300604", glow: "#ff5210", bead: "#fff6c0", ring: "#ffb050", dust: ["flame", "ember"], isRising: true, skirt: 0.25 },
    koi: { name: "Koi Pond", arms: ["#ffffff", "#ff7a4a", "#27b3b8"], halo: "#04283a", glow: "#38d8d8", bead: "#ffffff", ring: "#c8fff8", dust: ["petal", "bubble"], skirt: 0.2 },
    kintsugi: { name: "Kintsugi", arms: ["#ffffff", "#c8d6f4", "#e0a430"], halo: "#3a2a10", glow: "#ffcf60", bead: "#fff2b0", ring: "#ffe39a", dust: ["leaf", "glint"], isPale: true, skirt: 0.12 },
    aurora: { name: "Northern Lights", arms: ["#9dffd0", "#2fd6b0", "#9a5cff"], halo: "#04182e", glow: "#38f0b0", bead: "#e8fff8", ring: "#a8ffe0", dust: ["snow", "star"], skirt: 0.25 },
  };
  const DARK = "#0c0322", TAU = Math.PI * 2, BANDS = 12;
  const mix = (a, b, t) => a + (b - a) * t, random = (low, high) => low + Math.random() * (high - low);
  const rgb = color => [1, 3, 5].map(i => parseInt(color.slice(i, i + 2), 16));
  const blend = (list, t) => { const at = t * (list.length - 1), i = Math.min(list.length - 2, Math.floor(at)), a = rgb(list[i]), b = rgb(list[i + 1]); return `rgb(${a.map((v, k) => Math.round(mix(v, b[k], at - i)))})`; };
  const names = [1, 2, 3].flatMap(i => [`premium-mask-${i}`, `premium-face-dark-${i}`, `premium-face-pale-${i}`]).concat(["premium-face-crashed", "soft", "ring", "rays", "bubble"], ["glint", "star", "flare", "bolt", "drop", "ember", "flame", "petal", "leaf", "scale", "snow"].map(name => `dust-${name}`));
  let images = {}, parts = null, glass = null, gl = null, programs = {}, masks = [], tints = new Map(), specks = [], rings = [], owed = 0;

  // `pictures` may give them already drawn. The art page does this before they are saved.
  async function load(pictures = {}) {
    const text = await (await fetch("/assets/shaders/premium.txt")).text();
    parts = Object.fromEntries(text.split(/^\/\/# /m).slice(1).map(part => [part.slice(0, part.indexOf("\n")), part.slice(part.indexOf("\n"))]));
    await Promise.all(names.map(async name => { if (pictures[name]) { images[name] = pictures[name]; return; } const image = new Image(); image.src = `/assets/sprites/${name}.png`; await image.decode(); images[name] = image; }));
  }

  // MARK: The graphics chip

  function start() {
    glass = document.createElement("canvas"); glass.width = glass.height = 384;
    gl = glass.getContext("webgl", { premultipliedAlpha: true, preserveDrawingBuffer: true });
    if (!gl) throw new Error("This browser cannot show premium skins (no WebGL).");
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0); gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true);
    masks = [1, 2, 3].map(i => { const texture = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, texture); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, images[`premium-mask-${i}`]); for (const [key, value] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, key, value); return texture; });
  }
  function programFor(skin) {
    if (programs[skin]) return programs[skin];
    const program = gl.createProgram();
    for (const [kind, text] of [[gl.VERTEX_SHADER, "attribute vec2 at; varying vec2 v_tex_coord; void main() { v_tex_coord = at * 0.5 + 0.5; gl_Position = vec4(at, 0.0, 1.0); }"],
      [gl.FRAGMENT_SHADER, `precision highp float;\nvarying vec2 v_tex_coord; uniform sampler2D u_texture; uniform float p_time; uniform float p_power; uniform float p_skirt;\n${parts.tools}${parts[skin]}${parts.bell}`]]) {
      const shader = gl.createShader(kind); gl.shaderSource(shader, text); gl.compileShader(shader);
      if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw new Error(`${skin}: ${gl.getShaderInfoLog(shader)}`);
      gl.attachShader(program, shader);
    }
    gl.bindAttribLocation(program, 0, "at"); gl.linkProgram(program); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
    return programs[skin] = { program, ...Object.fromEntries(["p_time", "p_power", "p_skirt"].map(name => [name, gl.getUniformLocation(program, name)])) };
  }
  function paint(skin, pose, time, power) {
    if (!gl) start();
    const { program, p_time, p_power, p_skirt } = programFor(skin);
    gl.viewport(0, 0, glass.width, glass.height); gl.useProgram(program); gl.bindTexture(gl.TEXTURE_2D, masks[pose]);
    gl.uniform1f(p_time, time); gl.uniform1f(p_power, power); gl.uniform1f(p_skirt, LOOKS[skin].skirt); gl.drawArrays(gl.TRIANGLES, 0, 3);
  }

  // MARK: The jelly

  function trace(c, points) { c.beginPath(); c.moveTo(...points[0]); for (const point of points.slice(1)) c.lineTo(...point); c.stroke(); }
  function tentacles(velocity, squash, time, reach = 1) {
    return [-12, -4.6, 4.6, 12].map((root, i) => {
      const points = [[root * (1 - squash), -3]], length = (i % 3 ? 33 : 26) + velocity * 7;
      for (let n = 0; n <= BANDS * 2; n++) { const t = n / (BANDS * 2); points.push([root * (1 - velocity * 0.35 * t) * (1 - squash) - t * t * 11 * reach + Math.sin(time * 5.5 + i * 0.9 - t * 4) * 3.4 * t, -9 - t * length * reach]); }
      return points;
    });
  }
  // A white picture in one color.
  function tinted(name, color) {
    const key = name + color;
    if (!tints.has(key)) { const copy = document.createElement("canvas"), image = images[name]; copy.width = image.width; copy.height = image.height; const c = copy.getContext("2d"); c.drawImage(image, 0, 0); c.globalCompositeOperation = "source-in"; c.fillStyle = color; c.fillRect(0, 0, copy.width, copy.height); tints.set(key, copy); }
    return tints.get(key);
  }
  function put(c, image, x, y, width, height, alpha = 1, isLight = false, turn = 0) {
    c.save(); c.translate(x, y); c.rotate(turn); c.scale(1, -1); c.globalAlpha = Math.min(1, alpha); if (isLight) c.globalCompositeOperation = "lighter"; c.drawImage(image, -width / 2, -height / 2, width, height); c.restore();
  }

  // Draws the jelly with its center at 0, 0. y points up.
  function draw(c, { skin = "midnight", time, velocity = 0, squash = 0, pose = 0, since = 9, crashed = false, isPicture = false }) {
    const look = LOOKS[skin], flash = crashed ? 0 : Math.exp(-since * 5);
    paint(skin, pose, time, crashed ? 0.12 : 1 + flash * 0.9);
    c.save(); c.lineCap = c.lineJoin = "round";
    // A dark halo keeps the light readable against a bright sunset.
    if (!isPicture) put(c, tinted("soft", look.halo), 0, 0, 104, 104, crashed ? 0.3 : 0.8);
    if (!crashed && !isPicture) put(c, tinted("soft", look.glow), 0, 2, 92 + flash * 24, 92 + flash * 24, 0.6 + flash * 0.35, true);
    if (!crashed && !isPicture && look.hasRays) for (const [turn, size] of [[time * 0.12, 1], [-time * 0.09 + 1, 0.86]]) put(c, tinted("rays", "#ffc860"), 0, 3, 104 * size, 104 * size, 0.6 + 0.12 * Math.sin(time * 2.1 + size * 9), true, turn);

    const lines = tentacles(velocity, squash, time, isPicture ? 0.72 : 1);
    c.strokeStyle = DARK; c.lineWidth = 5.4; for (const line of lines) trace(c, line);
    // The color changes in bands along each arm.
    for (let band = 0; band < BANDS; band++) {
      c.strokeStyle = crashed ? "#5d5180" : blend(look.arms, band / (BANDS - 1)); c.lineWidth = 2.7;
      for (const line of lines) trace(c, line.slice(band ? band * 2 + 1 : 0, band * 2 + 4));
    }
    // Beads of light run down each arm, and a brighter one after every pulse.
    if (!crashed) lines.forEach((line, i) => {
      for (const [at, strength] of [[(time * 0.55 + i * 0.27) % 1, 0.8], [since * 2.6, 1]]) {
        if (at >= 1) continue;
        const [x, y] = line[1 + Math.floor(at * BANDS * 2)]; put(c, tinted("soft", look.glow), x, y, 15, 15, strength, true); put(c, tinted("soft", look.bead), x, y, 7, 7, 1);
      }
    });
    c.scale(1 - squash, 1 + squash);
    put(c, glass, 0, -4, 64, 64);
    put(c, images[crashed ? "premium-face-crashed" : `premium-face-${look.isPale ? "pale" : "dark"}-${pose + 1}`], 0, -4, 64, 64);
    c.restore();
  }

  // MARK: Stardust and rings, in play-area units

  function pulse(x, y, skin = "midnight") {
    rings.push({ x, y: y - 8, age: 0, skin });
    for (let i = 0; i < 7; i++) speck(skin, 0, { x: x + random(-9, 7), y: y - 12, vx: random(-60, 20), vy: random(-110, -30), life: random(0.45, 0.8), size: random(5, 8) });
  }
  const speck = (skin, kind, item) => { const { dust, isRising } = LOOKS[skin]; specks.push({ name: dust[kind], lift: isRising ? 60 : -26, spin: random(-2, 2), turn: random(0, TAU), age: 0, ...item }); };
  function move(passed, x, y, speed, skin = "midnight", isOver = false) {
    owed = isOver ? 0 : owed + passed * 22;
    for (; owed >= 1; owed--) speck(skin, Math.random() < 0.4 ? 0 : 1, { x: x + random(-14, 2), y: y + random(-16, 10), vx: random(-14, 4), vy: random(-14, 10), life: random(0.6, 1.4), size: random(3, 6.5) });
    for (const item of [...specks, ...rings]) item.age += passed;
    for (const item of specks) { item.vy += item.lift * passed; item.x += (item.vx - speed) * passed; item.y += item.vy * passed; item.turn += item.spin * passed; }
    for (const item of rings) item.x -= speed * passed;
    specks = specks.filter(item => item.age < item.life); rings = rings.filter(item => item.age < 0.5);
  }
  function drawTrail(c) {
    for (const { x, y, age, skin } of rings) { const t = age / 0.5, out = 1 - (1 - t) ** 3; put(c, tinted("ring", LOOKS[skin].ring), x, y - out * 10, mix(18, 74, out), mix(7, 27, out), (1 - t) * 0.95); }
    for (const { name, x, y, age, life, size, turn } of specks) { const t = age / life, s = size * (1 - t * 0.4); put(c, images[name === "bubble" ? name : `dust-${name}`], x, y, s, s, (1 - t) * 1.8, false, turn); }
  }
  const clear = () => { specks = []; rings = []; };
  // A picture for the menus.
  function portrait(skin) {
    const image = document.createElement("canvas"); image.width = image.height = 384; const c = image.getContext("2d"), time = { tempest: 5.9, koi: 1.1, dragonfire: 2.2 }[skin] ?? 3;
    c.setTransform(6, 0, 0, -6, 192, 28 * 6);
    draw(c, { skin, time, isPicture: true }); return image;
  }
  return { LOOKS, load, draw, portrait, tentacles, trace, pulse, move, drawTrail, clear };
})();
