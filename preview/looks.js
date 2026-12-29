"use strict";
// Stand-in ads and the Skins & themes screen. App/AdManager.swift, TestAds.swift and SkinsView.swift do the same on the phone.
const adKind = document.getElementById("ads");
const Reefs = ["sunset", "moonlight", "kelp", "candy"].map(id => ({ id, name: id[0].toUpperCase() + id.slice(1) }));
const PlainInks = { sunset: ["#43163c", "#3d143a"], moonlight: ["#221c4a", "#1f1945"], kelp: ["#103130", "#0f2e2d"], candy: ["#3f1a58", "#3b1853"] };
// The same limits as in Config.swift. Times are in milliseconds.
const AdRules = { freeRuns: 5, runsBetween: 5, timeBetween: 180_000, freeTime: 120_000, trial: 86_400_000, pause: 1500 };
const saved = (key, other) => { try { return JSON.parse(localStorage.getItem(key)) ?? other; } catch { return other; } };
const save = (key, value) => { try { localStorage.setItem(key, JSON.stringify(value)); } catch {} };
const looks = { reef: saved("reefStyle", "sunset"), owned: saved("ownedReefStyles", []), trial: saved("colorTrial", null), wanted: null, ad: null, left: 0 };
const ads = { runs: saved("finishedRuns", 0), sinceAd: saved("runsSinceAd", 0), lastAd: saved("lastAd", 0), opened: saved("firstOpened", Date.now()) };
save("firstOpened", ads.opened);

const adsOn = () => adKind.value !== "off", adReady = () => adKind.value === "test";
const tries = (id, now = Date.now()) => looks.trial?.color === id && looks.trial.until > now;
const ownsColor = id => best >= Ranks.find(rank => rank.color === id).score || tries(id);
const ownsReef = id => id === "sunset" || !adsOn() || looks.owned.includes(id);
const canShowAd = now => ads.runs > AdRules.freeRuns && ads.sinceAd >= AdRules.runsBetween && now - ads.opened >= AdRules.freeTime && now - ads.lastAd >= AdRules.timeBetween;

function countRun() {
  save("finishedRuns", ++ads.runs); save("runsSinceAd", ++ads.sinceAd);
  // The result can be read first, and Play again works until the ad covers it.
  if (adReady() && canShowAd(Date.now())) waitForMenu(ads.runs);
}
function waitForMenu(run) {
  setTimeout(() => {
    if (currentScreen() !== "gameOver" || ads.runs !== run || sheet || looks.ad) return;
    save("lastAd", ads.lastAd = Date.now()); save("runsSinceAd", ads.sinceAd = 0); openAd("betweenRuns");
  }, Config.restartDelay * 1000 + AdRules.pause);
}
let adTimer;
function openAd(kind) {
  looks.ad = kind; looks.left = 5; clearInterval(adTimer);
  if (kind === "reward") adTimer = setInterval(() => {
    if (--looks.left <= 0) { clearInterval(adTimer); redraw(); } else front.querySelector(".left").textContent = looks.left;
  }, 1000);
  redraw();
}
function closeAd() { looks.ad = null; clearInterval(adTimer); redraw(); }
// A color goes back when its day is over, but never in the middle of a run.
function updateColor() { if (!ownsColor(color)) wear(rankFor(best).color); }

const bannerAd = () => adsOn() ? `<div class="ad-space">${adReady() ? "<span>Test banner ad</span>" : ""}</div>` : "";
const adScreen = () => !looks.ad ? "" : `<div class="ad" role="dialog" aria-label="Test ad"><div class="words"><h2>Test ad</h2><p>A real full-screen ad will be here.</p>${looks.ad === "reward" ? `<p>${looks.left > 0 ? `Your reward is ready in <span class="left">${looks.left}</span>` : "Your reward is ready"}</p>` : ""}</div>
  ${looks.ad === "betweenRuns" ? `<button class="main" data-action="closeAd"><span>Close</span></button>` : looks.left > 0 ? `<button data-action="closeAd"><span>Skip without the reward</span></button>` : `<button class="main" data-action="getReward"><span>Get my reward</span></button>`}</div>`;
const gear = `<button class="gear" data-sheet="settings" aria-label="Settings"><span><svg viewBox="0 0 24 24" aria-hidden="true"><path fill-rule="evenodd" d="M10.2 1h3.6l.6 3a8.3 8.3 0 0 1 2.3 1.3l2.9-1 1.8 3.1-2.3 2a8 8 0 0 1 0 2.6l2.3 2-1.8 3.1-2.9-1a8.3 8.3 0 0 1-2.3 1.3l-.6 3.6h-3.6l-.6-3.6a8.3 8.3 0 0 1-2.3-1.3l-2.9 1-1.8-3.1 2.3-2a8 8 0 0 1 0-2.6l-2.3-2 1.8-3.1 2.9 1A8.3 8.3 0 0 1 9.6 4zM12 7.6a3.4 3.4 0 1 0 0 6.8 3.4 3.4 0 0 0 0-6.8z"/></svg></span></button>`;

const LookSheets = {
  skins() {
    const [kind, id] = looks.wanted ?? [], shownColor = kind === "jelly" ? id : color, shownReef = kind === "reef" ? id : looks.reef;
    const nameOf = list => list.find(item => (item.color ?? item.id) === id), capital = word => word[0].toUpperCase() + word.slice(1);
    const title = kind === "jelly" ? `${capital(id)} jelly` : kind === "reef" ? `${nameOf(Reefs).name} reef` : `${capital(color)} jelly, ${Reefs.find(reef => reef.id === looks.reef).name} reef`;
    const score = kind === "jelly" ? nameOf(Ranks).score : 0, isTrial = !kind && best < Ranks.find(rank => rank.color === color).score && tries(color);
    const detail = kind === "jelly" ? (!adsOn() ? `Reach a score of ${score} to unlock it.` : adReady() ? `Watch an ad to wear it for 24 hours, or reach a score of ${score} to keep it.` : `No ad is ready. A score of ${score} also unlocks it.`)
      : kind === "reef" ? (adReady() ? "Watch an ad to unlock it for good." : "No ad is ready. Try again later.")
      : isTrial ? `This color is yours until ${new Date(looks.trial.until).toLocaleString("en-US", { month: "short", day: "numeric", hour: "numeric", minute: "2-digit" })}.` : "Tap a color or a reef to try it.";
    const tile = (type, value, name, picture, isWorn, isOwned) => `<button class="look ${type}${isWorn ? " worn" : ""}${kind === type && id === value ? " wanted" : ""}" data-action="pickLook" data-look="${type} ${value}" aria-pressed="${isWorn}" aria-label="${name} ${type}${isOwned ? "" : ". Locked"}"><img src="/assets/ui/${picture}" alt=""><small>${isOwned ? "" : lock}${name}</small></button>`;
    return `<h2>Skins &amp; themes</h2><div class="mirror"><img src="/assets/ui/reef-${shownReef}.webp" alt=""><img class="wearer" src="/assets/ui/portrait-${shownColor}.png" alt=""></div>
      <div class="status"><b>${title}</b><p>${detail}</p>${kind && adsOn() ? `<button class="wide main" data-action="watchAd" ${adReady() ? "" : "disabled"}><span>Watch an ad</span></button>` : ""}</div>
      <div class="list"><h3>Jelly colors</h3><div class="looks three">${Ranks.map(rank => tile("jelly", rank.color, capital(rank.color), `portrait-${rank.color}.png`, rank.color === color, ownsColor(rank.color))).join("")}</div>
      <h3>Reef styles</h3><div class="looks">${Reefs.map(reef => tile("reef", reef.id, reef.name, `reef-${reef.id}.webp`, reef.id === looks.reef, ownsReef(reef.id))).join("")}</div></div>`;
  },
};
const lock = `<svg viewBox="0 0 12 14" aria-hidden="true"><path d="M2.5 6V4a3.5 3.5 0 0 1 7 0v2h.5a1 1 0 0 1 1 1v5.5a1 1 0 0 1-1 1H2a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1zm1.8 0h3.4V4a1.7 1.7 0 0 0-3.4 0z"/></svg>`;

function useReef(id) { looks.reef = id; save("reefStyle", id); if (!looks.owned.includes(id)) save("ownedReefStyles", looks.owned = [...looks.owned, id]); }
const LookActions = {
  closeAd, watchAd: () => openAd("reward"),
  pickLook: button => {
    const [type, id] = button.dataset.look.split(" "), isOwned = type === "jelly" ? ownsColor(id) : ownsReef(id);
    looks.wanted = isOwned ? null : [type, id];
    if (isOwned) { if (type === "jelly") wear(id); else useReef(id); }
    redraw();
  },
  getReward: () => {
    const [type, id] = looks.wanted; closeAd(); looks.wanted = null;
    if (type === "jelly") { save("colorTrial", looks.trial = { color: id, until: Date.now() + AdRules.trial }); wear(id); } else useReef(id);
    redraw();
  },
};
adKind.addEventListener("change", () => { if (!ownsReef(looks.reef)) looks.reef = "sunset"; looks.wanted = null; redraw(); adKind.blur(); });
