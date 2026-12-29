"use strict";
// The contest's screens, with made-up players and no server. App/ContestBoard.swift, EntryView.swift, ClaimView.swift
// and RulesView.swift draw the same ones. ?now=2027-01-05T18:00:00Z shows another moment.
const contest = { version: 0, launch: 0, prize: "", launchDay: "", rules: null, names: null, name: "", me: null, tab: "weekly", back: null, problem: "", agrees: {}, hasCode: false };
const contestKind = document.getElementById("contest");
const wantedTime = Date.parse(new URLSearchParams(location.search).get("now"));
const clockError = Number.isNaN(wantedTime) ? 0 : wantedTime - Date.now();
const contestTime = () => Date.now() + clockError + (["live", "won"].includes(contestKind.value) && Date.now() + clockError < contest.launch ? 14 * 86_400_000 : 0);
const redraw = () => { contest.version++; };
contestKind.addEventListener("change", () => {
  // A finished week that this player won, once the organizer has checked the run.
  if (contestKind.value === "won") contest.me = { nickname: contest.me?.nickname ?? randomName(), prize: "offered" };
  else if (contest.me) contest.me.prize = null;
  if (sheet === "claim") ContestActions.close();
  redraw(); contestKind.blur();
});
const oneOf = words => words[Math.floor(Math.random() * words.length)];
const randomName = () => `${oneOf(contest.names.first)} ${oneOf(contest.names.second)} ${1 + Math.floor(Math.random() * 68)}`;
// The player has entered, but runs cannot count without the server.
const isMissingOut = () => Boolean(contest.me) && contestKind.value === "offline";
const contestNote = () => isMissingOut() ? `<p class="run-note">This run isn't in the contest</p>` : "";
const hasPrize = () => ["offered", "codeSent"].includes(contest.me?.prize);

const contestReady = Promise.all([
  fetch("/Support/Contest.xcconfig").then(answer => answer.text()), fetch("/assets/OfficialRules.json").then(answer => answer.json()),
  fetch("/assets/ContestNames.json").then(answer => answer.json()),
]).then(([settings, rules, names]) => {
  const read = name => settings.match(new RegExp(`^${name} = (.+)$`, "m"))[1].trim();
  contest.launch = launchTime(read("CONTEST_LAUNCH")); contest.prize = `$${read("CONTEST_PRIZE_DOLLARS")}`; contest.rules = rules; contest.names = names; contest.name = randomName();
  contest.launchDay = new Date(contest.launch).toLocaleDateString("en-US", { timeZone: ZONE, year: "numeric", month: "short", day: "numeric" });
  redraw();
});

// MARK: The clock

function contestPhase() {
  const now = contestTime();
  if (now < contest.launch) return { isPractice: true, end: contest.launch };
  return contestKind.value === "offline" ? null : { isPractice: false, end: weekAt(now).endsAt };
}
function countdown() {
  const phase = contestPhase();
  if (!phase) return "";
  const seconds = Math.max(0, Math.ceil((phase.end - contestTime()) / 1000)), days = Math.floor(seconds / 86_400), hours = Math.floor(seconds % 86_400 / 3600);
  const count = (number, word) => `${number} ${word}${number === 1 ? "" : "s"}`;
  if (days) return `<span>${count(days, "day")}${hours ? `<br>${count(hours, "hour")}` : ""}</span>`;
  // Only the last day has a clock.
  const clock = [seconds / 3600, seconds / 60 % 60, seconds % 60].map(part => String(Math.floor(part)).padStart(2, "0")).join(":");
  return `<b>${[...clock].map(letter => `<i${letter === ":" ? ' class="colon"' : ""}>${letter}</i>`).join("")}</b>`;
}
function contestBanner(announcesPrize = false) {
  const phase = contestPhase();
  if (announcesPrize && hasPrize()) return `<span class="banner"><span>You won ${contest.prize}!<br>Tap here with your parent or guardian.</span></span>`;
  const [first, second] = !phase ? [`Weekly ${contest.prize} contest`, announcesPrize && isMissingOut() ? "Can't reach the contest" : "Connect to the internet to see it"]
    : announcesPrize && isMissingOut() ? [phase.isPractice ? `Weekly ${contest.prize} Cash Leaderboard` : `Weekly ${contest.prize} contest`, "Can't reach the contest"]
    : phase.isPractice ? [`Weekly ${contest.prize} Cash Leaderboard`, `Launches ${contest.launchDay}!`] : [`Weekly ${contest.prize} contest`, "This week ends in"];
  return `<span class="banner"><span>${first}<br>${second}</span><span class="clock" aria-hidden="true"></span></span>`;
}
let wasPractice;
function tickContest() {
  const isPractice = contestPhase()?.isPractice;
  if (isPractice !== wasPractice) { wasPractice = isPractice; redraw(); }
  const text = countdown();
  for (const clock of document.querySelectorAll(".clock")) if (clock.innerHTML !== text) clock.innerHTML = text;
}
setInterval(tickContest, 200);

// MARK: Sheets

const safe = text => String(text).replace(/[&<>"]/g, letter => `&#${letter.charCodeAt(0)};`);
const scoreRow = ({ rank, name, score, isMe, isWinner }) => `<div class="score-row${isMe || isWinner ? " marked" : ""}">${isWinner ? `<img src="/assets/ui/seal-moon.png" alt="Weekly winner">` : `<span>${rank}</span>`}<span>${safe(name)}${isMe ? "<small>You</small>" : ""}</span><span>${score}</span></div>`;
const rulesLink = `<button class="link" data-action="openRules">Official rules and eligibility</button>`;
const sample = (count, first, step) => Array.from({ length: count }, (_, i) => scoreRow({ rank: i + 1, name: `Test player ${i + 1}`, score: first - i * step, isWinner: count === 3 && !i })).join("");
const toggle = (name, words) => `<label class="check"><span>${words}</span><input type="checkbox" role="switch" name="${name}" ${contest.agrees[name] ? "checked" : ""}></label>`;
const problemText = () => contest.problem ? `<p class="problem" role="alert">${contest.problem}</p>` : "";

const ContestSheets = {
  leaderboard() {
    const isWeekly = contest.tab === "weekly", tab = (name, words) => `<button class="${contest.tab === name ? "main held" : ""}" data-action="tab" data-tab="${name}" aria-pressed="${contest.tab === name}"><span>${words}</span></button>`;
    const isLive = contestPhase()?.isPractice === false, gameCenter = `<p class="note">Real scores from Game Center appear here in the iPhone app.</p>`;
    const board = `${contestBanner()}
      ${contest.me?.prize ? `<button class="wide main prize" data-action="openClaim"><span>${hasPrize() ? `You won ${contest.prize}!<small>Get your parent or guardian to claim it.</small>` : `Your ${contest.prize} prize is claimed`}</span></button>` : ""}
      ${contest.me ? `<div class="entry"><span>Playing as ${contest.me.nickname}</span><button data-action="openEntry"><span>My entry</span></button></div>` : `<button class="wide main" data-action="openEntry"><span>Enter for free</span></button>`}
      <h3>${isLive ? "This week" : "Practice scores"}</h3>${sample(25, 174, 6)}${contest.me ? `<p class="dots">…</p>${scoreRow({ rank: 41, name: contest.me.nickname, score: 12, isMe: true })}` : ""}
      ${isLive ? `<h3>Weekly winners</h3><p class="week">Week of ${contest.launchDay}</p>${sample(3, 130, 20)}` : ""}${rulesLink}`;
    return `<h2>Leaderboard</h2><div class="row tabs">${tab("weekly", "This week")}${tab("allTime", "All time")}</div>
      <div class="list">${!isWeekly ? gameCenter : contestKind.value === "offline" ? contestBanner() + rulesLink + gameCenter : board}</div>`;
  },
  entry() {
    return `<h2>${contest.me ? "My entry" : "Enter for free"}</h2><div class="list form">${contest.me ? "" : `<p>The best score each week wins ${contest.prize}. It's free, and you need the internet while you play.</p>`}
      <div class="field">Your player name<output class="name">${contest.name}</output><button class="wide" data-action="anotherName"><span>Pick another name</span></button></div>
      ${contest.me ? `${contest.name === contest.me.nickname ? "" : `<button class="wide main" data-action="rename"><span>Use this name</span></button>`}<button class="link leave" data-action="leave">Leave the contest</button>`
      : `${toggle("isAllowed", "I'm 18 or older, or my parent or guardian says I can enter")}${toggle("agrees", "I agree to the official rules")}
        <button class="wide main" data-action="enter"><span>Enter the contest</span></button>${problemText()}`}${rulesLink}</div>`;
  },
  claim() {
    const field = (name, words, hint, more) => `<label class="field">${words}<input name="${name}" autocomplete="off" ${more}><small>${hint}</small></label>`;
    const help = "<p>Ask your parent or guardian to do this part. If you're 18 or older, you can do it yourself.</p>";
    const steps = {
      offered: () => `${help}${field("email", "Parent or guardian's email", "We'll send a code now and a short form to sign later. We only use this address for this prize.", 'type="email"')}
        ${toggle("isAdult", "I'm 18 or older, and I'm the player or their parent or guardian")}<button class="wide main" data-action="sendCode"><span>Send me a code</span></button>${contest.hasCode ? `<button class="link" data-action="haveCode">I already have a code</button>` : ""}
        <small>Claim it by Jan 25, 2027. After that, it goes to the next player.</small>`,
      codeSent: () => `${help}${field("code", "Code", "We sent 6 digits to your email address. They work for 15 minutes.", 'inputmode="numeric"')}<button class="wide main" data-action="confirm"><span>Claim the prize</span></button><button class="link" data-action="newCode">Get a new code</button>`,
      claimed: () => "<p>The prize is claimed!</p><p>We'll email the adult who claimed it a short form to sign, and then pay them.</p>",
    };
    return `<h2>Claim ${contest.prize}</h2><div class="list form">${steps[contest.me.prize]()}${problemText()}${rulesLink}</div>`;
  },
  rules() {
    const details = { "{launch}": contest.launchDay, "{prize}": contest.prize, "{sponsor}": "the developer named on this game's App Store page", "{contact}": "Use the support link on this game's App Store page." };
    const fill = text => Object.entries(details).reduce((filled, [name, words]) => filled.replaceAll(name, () => words), text);
    return `<h2>Official rules</h2><div class="list rules" tabindex="0">${contest.rules.isDraft ? `<p class="problem">Draft. These rules are not final yet.</p>` : ""}${contest.rules.sections.map(({ title: name, text }) => `<h3>${name}</h3><p>${fill(text)}</p>`).join("")}</div>`;
  },
};

// MARK: Buttons

const typed = name => menus.querySelector(`input[name=${name}]`)?.value.trim() ?? "";
function check(isFine, problem) { contest.problem = isFine ? "" : problem; redraw(); return isFine; }
const readToggles = () => { contest.agrees = Object.fromEntries([...menus.querySelectorAll("input[type=checkbox]")].map(box => [box.name, box.checked])); };
const ContestActions = {
  tab: button => { contest.tab = button.dataset.tab; redraw(); },
  openEntry: () => { contest.back = ["leaderboard"]; contest.problem = ""; contest.name = contest.me?.nickname ?? contest.name; sheet = "entry"; },
  openClaim: () => { contest.back = ["leaderboard"]; contest.problem = ""; sheet = "claim"; },
  openRules: () => { contest.back = [...(contest.back ?? []), sheet]; sheet = "rules"; },
  back: () => { sheet = contest.back.pop(); if (!contest.back.length) contest.back = null; },
  close: () => { sheet = null; contest.back = null; contest.problem = ""; looks.wanted = null; },
  anotherName: () => { readToggles(); contest.name = randomName(); redraw(); },
  enter: () => { readToggles(); if (check(contest.agrees.isAllowed && contest.agrees.agrees, "Turn on both switches to enter.")) contest.me = { nickname: contest.name, prize: null }; },
  rename: () => { contest.me.nickname = contest.name; redraw(); },
  sendCode: () => { readToggles(); if (check(contest.agrees.isAdult, "Only an adult can claim the prize.") && check(/^\S+@\S+\.\S+$/.test(typed("email")), "That doesn't look like an email address.")) { contest.me.prize = "codeSent"; contest.hasCode = true; } },
  haveCode: () => { contest.me.prize = "codeSent"; contest.problem = ""; redraw(); },
  newCode: () => { contest.me.prize = "offered"; contest.problem = ""; redraw(); },
  confirm: () => { if (check(/^\d{6}$/.test(typed("code")), "That code isn't right. Check the email and try again.")) contest.me.prize = "claimed"; },
  leave: () => { if (confirm("Leave the contest? This deletes your name and your contest scores.")) { contest.me = null; contest.agrees = {}; redraw(); } },
};
