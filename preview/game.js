// Draws the game with the pictures in assets/. App/GameScene.swift does the same on the phone. y points up.
const Ranks = ["Drifter", "Ripple", "Current", "Tide", "Undertow", "Moon", "Tempest", "Leviathan", "Eclipse"].map((name, i) => ({ name, id: name.toLowerCase(), score: Config.rankScores[i], color: ["turquoise", "blue", "lime", "violet", "pink", "pearl", "tempest", "leviathan", "eclipse"][i] }));
const rankFor = score => Ranks.findLast(rank => score >= rank.score);
const nextRank = score => Ranks.find(rank => rank.score > score);

// How the game feels. None of this affects the rules. App/Juice.swift has the same numbers.
const Juice = {
  farSpeed: 0.08, midSpeed: 0.25,
  squeezeTime: 0.1, glideTime: 0.32,
  riseTilt: 0.32, diveTilt: 0.85, riseRate: 26, diveRate: 5.5,
  hitStop: 0.06, shakeTime: 0.45, shakeSize: 8,
};
const TILE = 480, TILE_WIDTH = 482, SKY_BOTTOM = -140, SKY_HEIGHT = 856, WALL_WIDTH = 240;
const Ink = "#34122f", Paper = "#fff0d3";

const canvas = document.getElementById("game"), context = canvas.getContext("2d");
const stage = document.getElementById("stage"), device = document.getElementById("device");
const screenBox = document.getElementById("screen"), menus = document.getElementById("menus"), front = document.getElementById("front");
const calmQuery = matchMedia("(prefers-reduced-motion: reduce)");

// Some viewers block saved data. The preview then remembers the best score until it is closed.
let storage = null;
try { storage = window.localStorage; } catch {}
const game = new Game();
let best = Number(storage?.getItem("bestScore")) || 0, color = storage?.getItem("jellyColor") || rankFor(best).color;
let isNewBest = false, newRank = null, sheet = null, shownScreen = "";
let distance = 0, seconds = 0, sincePulse = 9, sinceCrash = 9, sincePoint = 9, tilt = 0, freeze = 0, fall = 0;
let particles = [], popups = [], wasOver = false;
let leftover = 0, lastTime = null, paused = false, screenSize = { width: 440, height: 956 };

// index.html?skin=koi wears a premium skin at once.
if (Premium.LOOKS[new URLSearchParams(location.search).get("skin")]) color = new URLSearchParams(location.search).get("skin");
const premiumSkin = () => Premium.LOOKS[color] ? color : null;
document.getElementById("controls").hidden = new URLSearchParams(location.search).has("plain");
const images = {};
let title = null;
function loadImages() {
  const names = ["backgrounds/water", "backgrounds/far", "backgrounds/mid", "backgrounds/surface", "backgrounds/sand", "backgrounds/wall", "sprites/impact", "sprites/jelly-crashed", "sprites/bubble", "sprites/puff", "sprites/spark", "sprites/shard"];
  for (let i = 1; i <= 3; i++) names.push(`sprites/rock-lower-${i}`, `sprites/rock-upper-${i}`, ...Ranks.filter(rank => !Premium.LOOKS[rank.color]).map(rank => `sprites/jelly-${rank.color}-${i}`));
  for (const color in ArmTips) names.push(`sprites/jelly-${color}-crashed`);
  const styled = names.filter(name => /back|rock/.test(name)).flatMap(name => ["moonlight", "kelp", "candy"].map(style => `${name}-${style}.webp`));
  return Promise.all([...names.map(name => `${name}.png`), ...styled].map(async name => { const image = new Image(); image.src = `/assets/${name}`; await image.decode(); images[name.split("/")[1].split(".")[0]] = image; }));
}
// Rocks and scenery in the chosen style.
const reefImage = name => images[looks.reef === "sunset" ? name : `${name}-${looks.reef}`];

// MARK: Input

function input() {
  if (sheet || looks.ad) return;
  if (paused) { paused = false; leftover = 0; }
  const couldPlay = game.phase !== "over" || game.canRestart, isStart = game.phase !== "running";
  game.pulse();
  if (!couldPlay) return;
  sincePulse = 0; sinceCrash = 9; fall = 0;
  if (isStart && game.score === 0 && wasOver) Living.restart(true);
  wasOver = false;
  if (calmQuery.matches) return;
  if (premiumSkin()) return Premium.pulse(Config.jellyX, jellyY(), color);
  for (let i = 0; i < 2; i++) emit("puff", { x: random(-9, 5), y: -15, vx: random(-90, -40), vy: random(-90, -40), size: random(9, 13), life: 0.42, grow: 0.7 });
  for (let i = 0; i < 3; i++) emit("bubble", { x: random(-8, 8), y: -18, vx: random(-85, -45), vy: random(-40, 30), size: random(4, 8), life: 0.8, lift: 90 });
}
function pause() { if (game.phase === "running") paused = true; }
function goHome() { if (game.phase === "running") finish(); updateColor(); game.reset(); paused = false; sincePulse = 9; sinceCrash = 9; fall = 0; tilt = 0; particles = []; popups = []; Premium.clear(); Living.restart(false); wasOver = false; }
function finish() {
  const oldRank = rankFor(best);
  isNewBest = game.score > best;
  if (isNewBest) { best = game.score; storage?.setItem("bestScore", best); }
  newRank = rankFor(best) === oldRank ? null : rankFor(best);
  if (newRank) wear(newRank.color);
  updateColor(); countRun();
}
function wear(name) { color = name; storage?.setItem("jellyColor", name); }

// MARK: Effects

const random = (low, high) => low + Math.random() * (high - low);
const jellyY = () => game.jelly.y;
// A small picture that flies away from the jelly.
function emit(name, { x = 0, y = 0, vx = 0, vy = 0, size, life, lift = 0, grow = 0, spin = 0 }) {
  particles.push({ name, x: Config.jellyX + x, y: jellyY() + y, vx, vy, size, life, lift, grow, spin, turn: random(0, 6.28), age: 0 });
}
function burst(name, count, speed, options) {
  const start = random(0, 6.28);
  for (let i = 0; i < count; i++) { const angle = start + i / count * 6.283 + random(-0.2, 0.2), v = speed * random(0.6, 1.1); emit(name, { vx: Math.cos(angle) * v, vy: Math.sin(angle) * v, ...options() }); }
}
function respond(event) {
  if (!event) return;
  const calm = calmQuery.matches;
  if (event === "crash") {
    finish(); sinceCrash = 0; popups = []; wasOver = true;
    if (calm) return;
    freeze = Juice.hitStop;
    burst("shard", 9, 190, () => ({ size: random(7, 13), life: 0.6, lift: -520, spin: random(-9, 9) }));
    burst("bubble", 7, 80, () => ({ size: random(5, 10), life: 0.9, lift: 90 }));
    return;
  }
  const isClose = event === "closeShave";
  sincePoint = 0;
  popups.push({ text: isClose ? `Close! +${Config.closeGapPoints}` : `+${Config.gapPoints}`, isClose, age: 0 });
  if (!calm) burst("spark", isClose ? 10 : 5, isClose ? 130 : 95, () => ({ size: isClose ? random(10, 17) : random(8, 13), life: 0.5, spin: random(-5, 5) }));
}

// MARK: Frame loop

function step(passed) {
  seconds += passed; sincePulse += passed; sinceCrash += passed; sincePoint += passed;
  const calm = calmQuery.matches;
  if (game.phase === "ready" && !calm) distance += passed * 26;
  for (const item of particles) { item.age += passed; item.vy += item.lift * passed; item.x += item.vx * passed; item.y += item.vy * passed; item.turn += item.spin * passed; }
  particles = particles.filter(item => item.age < item.life);
  popups.forEach(item => { item.age += passed; }); popups = popups.filter(item => item.age < 0.75);

  if (premiumSkin() && !calm) Premium.move(passed, Config.jellyX, jellyY(), game.phase === "ready" ? 26 : game.phase === "over" ? 0 : game.reef.speed, color, game.phase === "over");

  leftover += passed;
  while (leftover >= Config.timestep) {
    if (game.phase === "running") distance += game.reef.speed * Config.timestep;
    respond(game.step()); leftover -= Config.timestep;
    if (freeze > 0) { leftover = 0; break; }
  }
  Living.update(passed, { score: game.score, isRunning: game.phase === "running", jellyY: jellyY(), speed: calm || game.phase === "over" ? 0 : game.phase === "ready" ? 26 : game.reef.speed });
  // Nose up at once after a pulse, then a slow lean into the dive.
  const speed = game.jelly.velocity / Config.maxFallSpeed, isOver = game.phase === "over";
  const target = isOver ? 1.15 : game.phase === "ready" ? 0.1 : speed > 0 ? speed * Juice.riseTilt : -Math.pow(-speed, 1.3) * Juice.diveTilt;
  tilt += (target - tilt) * (1 - Math.exp(-passed * (isOver ? 7 : target > tilt ? Juice.riseRate : Juice.diveRate)));
  // After a crash the jelly drops to the sea floor.
  if (isOver && sinceCrash > 0.16) fall = Math.min(fall + 380 * Math.min(1, (sinceCrash - 0.16) * 2.6) * passed, Math.max(0, jellyY() - Config.floorHeight - 12));
}

function frame(time) {
  const passed = lastTime === null ? 0 : Math.min(Math.max((time - lastTime) / 1000, 0), Config.maxFrameTime);
  lastTime = time;
  if (!paused) { if (freeze > 0) freeze -= passed; else step(passed); }
  draw(); showMenu(); drawWearer();
  requestAnimationFrame(frame);
}

// MARK: Drawing

function resize() {
  const [width, height] = device.value.split("x").map(Number);
  screenSize = { width, height };
  const fit = Math.min((stage.clientWidth - 24) / width, (stage.clientHeight - 12) / height), ratio = window.devicePixelRatio || 1;
  screenBox.style.width = canvas.style.width = `${width * fit}px`;
  screenBox.style.height = canvas.style.height = `${height * fit}px`;
  // Points of the real screen, and the room under the home menu. Short iPads need a little more for the banner.
  const unit = Math.min(width / Config.playWidth, height / Config.playHeight), inset = width === 375 ? 6 : width === 440 ? 34 : 20, margin = (height - Config.playHeight * unit) / 2;
  screenBox.style.setProperty("--p", `${fit}px`); screenBox.style.setProperty("--inset", `${inset * fit}px`);
  screenBox.style.setProperty("--below", `${(adsOn() ? inset + 64 : Math.max(20, inset + 6)) * fit}px`);
  screenBox.style.setProperty("--above", `${margin * fit}px`); screenBox.style.setProperty("--head", `${((width === 440 ? 62 : width === 375 ? 8 : 24) + 2 * unit) * fit}px`);
  screenBox.style.setProperty("--u", `${Math.min(width / Config.playWidth, height / Config.playHeight) * fit}px`);
  canvas.width = Math.max(1, Math.round(width * fit * ratio));
  canvas.height = Math.max(1, Math.round(height * fit * ratio));
}

// Pictures are resized once per screen size, because shrinking them in every frame is slow.
let sized = new Map(), sizedFor = 0;
function fitted(image, width, height) {
  const pixels = canvas.width / screenSize.width * Math.min(screenSize.width / Config.playWidth, screenSize.height / Config.playHeight);
  if (pixels !== sizedFor) { sized = new Map(); sizedFor = pixels; }
  if (!sized.has(image)) {
    const copy = document.createElement("canvas"); copy.width = Math.round(width * pixels); copy.height = Math.round(height * pixels);
    const c = copy.getContext("2d"); c.imageSmoothingQuality = "high"; c.drawImage(image, 0, 0, copy.width, copy.height); sized.set(image, copy);
  }
  return sized.get(image);
}
function place(image, x, y, width, height, isFlipped = false) {
  context.save(); context.translate(x + (isFlipped ? width : 0), y + height); context.scale(isFlipped ? -1 : 1, -1);
  context.drawImage(fitted(image, width, height), 0, 0, width, height); context.restore();
}
function placeTiles(image, scrolled, y, height) {
  const start = -(scrolled % TILE);
  place(image, start, y, TILE_WIDTH, height);
  if (start + TILE < Config.playWidth) place(image, start + TILE, y, TILE_WIDTH, height);
}
function centered(image, x, y, size, turn = 0) {
  context.save(); context.translate(x, y); context.rotate(turn); context.scale(1, -1);
  context.drawImage(image, -size / 2, -size / 2, size, size); context.restore();
}
const Words = 'ui-rounded, "SF Pro Rounded", "Arial Rounded MT Bold", system-ui, sans-serif';
function outlined(text, x, y, size, fill = Paper, edge = size * 0.24, { font = '"Potta One"', weight = 400, ink = Ink, drop = size * 0.05 } = {}) {
  context.save(); context.translate(x, y); context.scale(1, -1);
  context.font = `${weight} ${size}px ${font}`; context.textAlign = "center"; context.textBaseline = "middle"; context.lineJoin = "round";
  context.strokeStyle = context.fillStyle = ink; context.lineWidth = edge; context.strokeText(text, 0, 0);
  context.translate(0, drop); context.strokeText(text, 0, 0); context.fillText(text, 0, 0); context.translate(0, -drop);
  context.fillStyle = fill; context.fillText(text, 0, 0); context.restore();
}

function draw() {
  const { width, height } = screenSize, calm = calmQuery.matches;
  const scale = Math.min(width / Config.playWidth, height / Config.playHeight);
  const side = (width / scale - Config.playWidth) / 2, above = (height / scale - Config.playHeight) / 2, pixels = canvas.width / width * scale;
  // A shake that dies away.
  const shake = calm || paused || sinceCrash > Juice.shakeTime || freeze > 0 ? 0 : Juice.shakeSize * Math.exp(-sinceCrash * 8);
  const shakeX = shake * 0.4 * Math.sin(sinceCrash * 71), shakeY = shake * Math.cos(sinceCrash * 58);
  context.setTransform(1, 0, 0, 1, 0, 0); context.fillStyle = PlainInks[looks.reef][0]; context.fillRect(0, 0, canvas.width, canvas.height);
  context.setTransform(pixels, 0, 0, -pixels, (side + shakeX) * pixels, (above + Config.playHeight + shakeY) * pixels);

  const blend = game.phase === "running" ? leftover / Config.timestep : 1;
  const behind = game.reef.speed * Config.timestep * (1 - blend), scrolled = Math.max(0, distance - behind), scenery = calm ? 0 : scrolled;
  const living = { time: calm ? 3 : seconds, distance: scenery, reef: looks.reef, pixels, calm, floor: Config.floorHeight, bottom: -above };
  Living.drawBack(context, { ...living, show: (name, moved, y, tall, style) => { const image = style ? images[`${name}-${style}`] : reefImage(name); name === "water" ? place(image, 0, SKY_BOTTOM, Config.playWidth, SKY_HEIGHT) : placeTiles(image, moved, y, tall); } });
  if (!calm) for (let i = 0; i < 6; i++) {
    const rise = (seconds * (16 + i * 4) + i * 97) % 600, x = ((i * 83 - scrolled * 0.35) % 380 + 380) % 380 - 10 + Math.sin(seconds + i) * 4;
    context.globalAlpha = 0.6; centered(images.bubble, x, rise, 5 + i % 3 * 3);
  }
  context.globalAlpha = 1;
  placeTiles(reefImage("surface"), scenery * 0.4, Config.playHeight - 12, 26);

  for (const rock of game.reef.rocks) {
    const kind = rock.number % 3 + 1, x = rock.left + behind - 6;
    place(reefImage(`rock-lower-${kind}`), x, rock.gapBottom - 714, 70, 720);
    place(reefImage(`rock-upper-${kind}`), x, rock.gapTop - 6, 70, 720);
  }
  placeTiles(reefImage("sand"), scrolled, Config.floorHeight + 2.5 - 150, 150);

  Living.drawFront(context, living);
  const back = particles.filter(item => item.name !== "shard" && item.name !== "spark"), front = particles.filter(item => !back.includes(item));
  const drawParticles = list => { for (const item of list) { const t = item.age / item.life; context.globalAlpha = Math.min(1, (1 - t) * 2); centered(images[item.name], item.x, item.y, item.size * (1 + item.grow * t) * (item.name === "spark" ? Math.sin(Math.PI * Math.min(1, t + 0.25)) : 1), item.turn); } context.globalAlpha = 1; };
  drawParticles(back);
  drawJelly(game.previousY + (game.jelly.y - game.previousY) * blend, calm);
  drawParticles(front);
  if (sinceCrash < 0.2 && !calm) {
    const t = sinceCrash / 0.2; context.globalAlpha = 1 - t * t;
    centered(images.impact, Config.jellyX + 10, jellyY(), 62 + 40 * t, 0.2); context.globalAlpha = 1;
  }

  const extra = side + 12;
  if (side > 0.5) { place(reefImage("wall"), -WALL_WIDTH, SKY_BOTTOM, WALL_WIDTH, SKY_HEIGHT, true); place(reefImage("wall"), Config.playWidth, SKY_BOTTOM, WALL_WIDTH, SKY_HEIGHT); }
  if (extra > WALL_WIDTH) { context.fillStyle = PlainInks[looks.reef][1]; context.fillRect(-extra, SKY_BOTTOM, extra - WALL_WIDTH, SKY_HEIGHT); context.fillRect(Config.playWidth + WALL_WIDTH, SKY_BOTTOM, extra - WALL_WIDTH, SKY_HEIGHT); }

  if (game.phase === "running" || (game.phase === "over" && !game.canRestart)) {
    const pop = calm ? 1 : 1 + 0.32 * Math.exp(-sincePoint * 11);
    outlined(String(game.score), Config.playWidth / 2, Config.playHeight - 40, 52 * pop, "#fff", 6, { font: Words, weight: 900, ink: "#3b2219", drop: 4 });
    const next = nextRank(game.score);
    if (next && !paused) outlined(`${next.name} at ${next.score}`, Config.playWidth / 2, Config.playHeight - 78, 16, "#ffd9a3", 4.8, { font: Words, weight: 700 });
    const sign = !paused && Living.sign();
    if (sign) { context.globalAlpha = sign.alpha; outlined(sign.name, Config.playWidth / 2, Config.playHeight - 112, 25, "#8ff5df", 6); context.globalAlpha = 1; }
  }
  for (const item of popups) {
    context.globalAlpha = Math.min(1, (0.75 - item.age) / 0.25);
    const size = (item.isClose ? 23 : 21) * (calm ? 1 : 1 + 0.4 * Math.exp(-item.age * 16));
    outlined(item.text, Config.jellyX + (item.isClose ? 6 : 26), Math.min(jellyY() + 34 + (calm ? 0 : 22 * (1 - Math.exp(-item.age * 5))), Config.playHeight - 104), size, item.isClose ? "#8ff5df" : Paper);
    context.globalAlpha = 1;
  }
}

// The jellies for 50, 75 and 100 points have a second color at the end of each tentacle.
const ArmTips = { violet: "#ecdfff", pink: "#ffe6f4", pearl: "#f6cf72" };

function drawJelly(y, calm) {
  const isOver = game.phase === "over", velocity = game.jelly.velocity / Config.maxFallSpeed;
  const idle = game.phase === "ready" ? seconds % 1.9 : 9, since = Math.min(sincePulse, idle);
  const pose = isOver ? 0 : since < Juice.squeezeTime ? 2 : since < Juice.glideTime ? 3 : 1;
  const bob = calm ? 0 : game.phase === "ready" ? 5 * Math.sin(seconds * 3.3) : 0;
  const knock = isOver && freeze <= 0 && !calm ? 12 * (1 - Math.exp(-sinceCrash * 14)) : 0;
  const squash = calm ? 0 : isOver ? -0.2 * Math.exp(-sinceCrash * 12) : Math.exp(-since * 9) * Math.cos(since * 18) * 0.13;
  Premium.drawTrail(context);
  context.save();
  context.translate(Config.jellyX - knock, y + bob - (isOver ? fall : 0)); context.rotate(calm && !isOver ? 0 : tilt);
  if (premiumSkin()) { Premium.draw(context, { skin: color, time: calm ? 3 : seconds, velocity, squash, pose: pose && pose - 1, since: calm ? 9 : since, crashed: isOver }); context.restore(); return; }
  // The tentacles trail behind the bell.
  const lines = [-12, -4.6, 4.6, 12].map((root, i) => {
    const points = [[root * (1 - squash), -3]], length = (i % 3 ? 33 : 26) + velocity * 7, time = calm ? 0 : seconds;
    for (let n = 0; n <= 8; n++) { const t = n / 8; points.push([root * (1 - velocity * 0.35 * t) * (1 - squash) - t * t * 11 + Math.sin(time * 5.5 + i * 0.9 - t * 4) * 3.4 * t, -9 - t * length]); }
    return points;
  });
  context.lineCap = context.lineJoin = "round";
  for (const [paint, thick, from = 0] of [[Ink, 5.2], [isOver ? "#d8e2df" : { turquoise: "#8ff0dc", blue: "#a6d0ff", lime: "#e2f58d", violet: "#a685f2", pink: "#f782c2", pearl: "#fbf6ff" }[color], 2.4], ...!isOver && ArmTips[color] ? [[ArmTips[color], 2.4, 6]] : []]) {
    context.strokeStyle = paint; context.lineWidth = thick;
    for (const points of lines) { context.beginPath(); context.moveTo(...points[from]); points.slice(from + 1).forEach(p => context.lineTo(...p)); context.stroke(); }
  }
  context.scale(1 - squash, 1 + squash); context.scale(1, -1);
  context.drawImage(isOver ? images[ArmTips[color] ? `jelly-${color}-crashed` : "jelly-crashed"] : images[`jelly-${color}-${pose}`], -32, -28, 64, 64);
  context.restore();
}

// MARK: Menus

const Menus = {
  home() {
    const rank = rankFor(best), next = nextRank(best);
    return `<img class="title" src="${title.picture}" alt="${title.name}">
      ${isContestOn() ? `<button class="contest" data-sheet="leaderboard">${contestBanner(true)}</button><button class="rules-link" data-sheet="rules">Official rules</button>` : ""}<div class="space"></div><p class="prompt">Tap to swim</p>
      <div class="row"><button class="rank" data-sheet="ranks"><span><img src="/assets/ui/seal-${rank.id}.png" alt=""><span><b>${rank.name}</b>${best ? ` <small>Best ${best}</small>` : ""}${next ? `<br><small>Next: ${next.name} at ${next.score}</small>` : ""}</span></span></button>${gear}</div>
      <div class="row"><button class="gold" data-sheet="leaderboard"><span>Leaderboard</span></button><button data-sheet="skins"><span class="long">Skins &amp; themes</span></button></div>`;
  },
  playing: () => `<button class="pause" data-action="pause" aria-label="Pause"><span><i></i><i></i></span></button>`,
  paused: () => `<div class="card" style="align-self:flex-end; margin-top:calc(92 * var(--u)); width:calc(180 * var(--u)); padding:calc(13 * var(--u)) 0 calc(18 * var(--u))"><div><h2>Paused</h2></div></div><div class="space"></div><div class="buttons"><button class="wide main" data-action="play"><span>Keep swimming</span></button>
      <div class="row"><button data-action="home"><span>Home</span></button><button data-sheet="settings"><span>Settings</span></button></div></div>`,
  gameOver() {
    const next = nextRank(best);
    return `<div class="card has-seal"><img class="seal" src="/assets/ui/seal-${rankFor(game.score).id}.png" alt="${rankFor(game.score).name} seal"><div><div class="score">${game.score}</div>
      <div class="result${isNewBest ? " new" : ""}">${newRank ? `New rank: ${newRank.name}` : isNewBest ? "New best!" : `Best ${best}`}</div>
      ${next ? `<div class="meter"><i style="width:${Math.min(100, best / next.score * 100)}%"></i></div><div class="next">Next: ${next.name} at ${next.score}</div>` : ""}</div></div>
      <div class="buttons"><button class="wide main" data-action="play"><span>Play again</span></button>
      <div class="row"><button class="gold" data-sheet="leaderboard"><span>Leaderboard</span></button><button data-sheet="skins"><span class="long">Skins &amp; themes</span></button></div>
      <div class="row"><button data-sheet="ranks"><span>Ranks</span></button><button data-action="home"><span>Home</span></button></div>${contestNote()}</div>${gear.replace("gear", "gear corner")}`;
  },
};
const Sheets = {
  ...ContestSheets, ...LookSheets,
  ranks() {
    const pill = rank => rank.color === color ? '<span class="pill teal">✓ Equipped</span>' : best >= rank.score ? '<span class="pill gold">Equip</span>' : `<span class="pill">${lock} ${rank.score}</span>`;
    const row = rank => `<button class="item${rank.color === color ? " worn" : ""}" data-wear="${rank.color}" ${best >= rank.score ? "" : "disabled"}><img src="/assets/ui/seal-${rank.id}.png" alt=""><span>${rank.name}<small>${rank.score ? `Score ${rank.score}` : "First rank"}</small></span><img src="/assets/ui/portrait-${rank.color}.png" alt=""><div class="state">${pill(rank)}</div></button>`;
    return `<h2>Ranks</h2><div class="list"><p class="note">Reach a score to earn its rank and skin.</p>${Ranks.slice(0, 6).map(row).join("")}<h3>Premium ranks</h3>${Ranks.slice(6).map(row).join("")}</div>`;
  },
  settings: () => `<h2>Settings</h2><div class="list">Sound and vibration switches are here in the iPhone app.</div>`,
};
function currentScreen() {
  if (paused) return "paused";
  return { ready: "home", running: "playing", over: game.canRestart ? "gameOver" : "crashing" }[game.phase];
}
function showMenu() {
  const screen = currentScreen(), key = [screen, sheet, color, contest.version].join();
  if (key === shownScreen) return;
  const isNew = !shownScreen.startsWith(`${screen},`);
  shownScreen = key;
  // Drawing again must not move the list the player is reading.
  const list = menus.querySelector(".sheet .list"), place = list && [menus.querySelector(".sheet").dataset.name, list.scrollTop];
  menus.innerHTML = (Menus[screen] && !sheet ? `<div class="menu ${screen}${isNew ? " enter" : ""}">${Menus[screen]()}</div>` : "") + (sheet ? `<div class="sheet" data-name="${sheet}">${Sheets[sheet]()}<div class="sheet-end">${contest.back ? `<button class="back" data-action="back"><span>Back</span></button>` : ""}<button data-action="close"><span>Done</span></button></div>${sheet === "leaderboard" ? bannerAd() : ""}</div>` : "");
  if (place && place[0] === sheet) menus.querySelector(".sheet .list").scrollTop = place[1];
  // The banner sits on the sea floor, under the menu. Full-screen ads cover everything.
  front.innerHTML = (screen === "home" && !sheet ? bannerAd() : "") + adScreen();
  tickContest();
}
for (const area of [menus, front]) area.addEventListener("click", event => {
  const button = event.target.closest("button");
  if (!button) return;
  const { sheet: opened, action, wear: worn } = button.dataset;
  if (opened) sheet = opened;
  if (worn) wear(worn);
  if (action) ({ pause, play: input, home: goHome, close: () => { sheet = null; }, ...ContestActions, ...LookActions })[action](button);
});

canvas.addEventListener("pointerdown", event => { event.preventDefault(); device.blur(); input(); });
window.addEventListener("keydown", event => {
  if (event.code !== "Space" || event.target.closest("select, button, input")) return;
  event.preventDefault();
  if (!event.repeat) input();
});
window.addEventListener("blur", pause);
document.addEventListener("visibilitychange", () => { if (document.hidden) pause(); });
window.addEventListener("resize", resize);
device.addEventListener("change", () => { pause(); resize(); device.blur(); });
adKind.addEventListener("change", resize);
Promise.all([loadImages(), gameName(), contestReady, document.fonts.load('40px "Potta One"'), Living.load(), Premium.load()]).then(([, name]) => { title = { name, picture: titlePicture(name, 5) }; document.title = `${name} preview`; resize(); requestAnimationFrame(frame); });
