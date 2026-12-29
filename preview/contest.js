"use strict";
// The contest's screens, with made-up players and no server. App/ContestBoard.swift, EntryView.swift and
// RulesView.swift draw the same ones. ?now=2027-01-05T18:00:00Z shows another moment.
const contest = { version: 0, launch: 0, prize: "", launchDay: "", rules: null, me: null, tab: "weekly", back: null, problem: "", agrees: {} };
const contestKind = document.getElementById("contest");
const wantedTime = Date.parse(new URLSearchParams(location.search).get("now"));
const clockError = Number.isNaN(wantedTime) ? 0 : wantedTime - Date.now();
const contestTime = () => Date.now() + clockError + (contestKind.value === "live" && Date.now() + clockError < contest.launch ? 14 * 86_400_000 : 0);
const redraw = () => { contest.version++; };
contestKind.addEventListener("change", () => { redraw(); contestKind.blur(); });

const contestReady = Promise.all([
  fetch("/Support/Contest.xcconfig").then(answer => answer.text()), fetch("/assets/OfficialRules.json").then(answer => answer.json()),
]).then(([settings, rules]) => {
  const read = name => settings.match(new RegExp(`^${name} = (.+)$`, "m"))[1].trim();
  contest.launch = launchTime(read("CONTEST_LAUNCH")); contest.prize = `$${read("CONTEST_PRIZE_DOLLARS")}`; contest.rules = rules;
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
  const seconds = Math.max(0, Math.ceil((phase.end - contestTime()) / 1000)), days = Math.floor(seconds / 86_400), rest = seconds % 86_400;
  const clock = [rest / 3600, rest / 60 % 60, rest % 60].map(part => String(Math.floor(part)).padStart(2, "0")).join(":");
  return `${days ? `<small>${days} ${days === 1 ? "day" : "days"}</small>` : ""}<b>${[...clock].map(letter => `<i${letter === ":" ? ' class="colon"' : ""}>${letter}</i>`).join("")}</b>`;
}
function contestBanner() {
  const phase = contestPhase();
  const [first, second] = !phase ? [`Weekly ${contest.prize} contest`, "Connect to the internet to see it"]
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
const scoreRow = ({ rank, name, score, isMe, isWinner }) => `<div class="score-row${isMe || isWinner ? " marked" : ""}">${isWinner ? `<img src="/assets/ui/seal-moon.png" alt="Weekly winner">` : `<span>${rank}</span>`}<span>${safe(name)}${isMe ? " (you)" : ""}</span><span>${score}</span></div>`;
const rulesLink = `<button class="link" data-action="openRules">Official rules and eligibility</button>`;
const sample = (count, first, step) => Array.from({ length: count }, (_, i) => scoreRow({ rank: i + 1, name: `Test player ${i + 1}`, score: first - i * step, isWinner: count === 3 && !i })).join("");
const problemText = () => contest.problem ? `<p class="problem" role="alert">${contest.problem}</p>` : "";

const ContestSheets = {
  leaderboard() {
    const isWeekly = contest.tab === "weekly", tab = (name, words) => `<button class="${contest.tab === name ? "main held" : ""}" data-action="tab" data-tab="${name}" aria-pressed="${contest.tab === name}"><span>${words}</span></button>`;
    const isLive = contestPhase()?.isPractice === false, gameCenter = `<p class="note">Real scores from Game Center appear here in the iPhone app.</p>`;
    const board = `${contestBanner()}
      ${contest.me ? `<div class="entry"><span>Playing as ${safe(contest.me.nickname)}<small>${contest.me.email === "verified" ? "" : "Add an email so we can reach you if you win."}</small></span><button data-action="openEntry"><span>My entry</span></button></div>` : `<button class="wide main" data-action="openEntry"><span>Enter for free</span></button>`}
      <h3>${isLive ? "This week" : "Practice scores"}</h3>${sample(25, 174, 6)}${contest.me ? `<p class="dots">…</p>${scoreRow({ rank: 41, name: contest.me.nickname, score: 12, isMe: true })}` : ""}
      ${isLive ? `<h3>Weekly winners</h3><p class="week">Week of ${contest.launchDay}</p>${sample(3, 130, 20)}` : ""}${rulesLink}`;
    return `<h2>Leaderboard</h2><div class="row tabs">${tab("weekly", "This week")}${tab("allTime", "All time")}</div>
      <div class="list">${!isWeekly ? gameCenter : contestKind.value === "offline" ? contestBanner() + rulesLink + gameCenter : board}</div>`;
  },
  entry() {
    const toggle = (name, words) => `<label class="check"><span>${words}</span><input type="checkbox" role="switch" name="${name}" ${contest.agrees[name] ? "checked" : ""}></label>`;
    const field = (name, words, hint, more = "") => `<label class="field">${words}<input name="${name}" autocomplete="off" ${more}><small>${hint}</small></label>`;
    const nickname = field("nickname", "Nickname", "Everyone can see it. Don't use your real name.", contest.me ? `placeholder="${safe(contest.me.nickname)}"` : "");
    return `<h2>${contest.me ? "My entry" : "Enter for free"}</h2><div class="list form">${contest.me
      ? `${nickname}<button class="wide main" data-action="rename"><span>Change nickname</span></button>
        ${contest.me.email === "verified" ? `<p>Contact email<small>Confirmed. We'll only use it if you win.</small></p>` : `${field("email", "Contact email (optional)", "Only used to reach you if you win. Without it, we can't send you the prize.", 'type="email"')}<button class="wide main" data-action="sendCode"><span>${contest.me.email === "none" ? "Send me a code" : "Send a new code"}</span></button>
        ${contest.me.email === "unverified" ? `${field("code", "Code", "We sent 6 digits to your address.", 'inputmode="numeric"')}<button class="wide main" data-action="confirm"><span>Confirm email</span></button>` : ""}`}
        ${problemText()}<button class="link leave" data-action="leave">Leave the contest</button>`
      : `<p>The best score each week wins ${contest.prize}. Everyone swims the same reefs, and it's free.</p>${nickname}
        ${toggle("isAdult", "I'm 18 or older, and contests like this are allowed where I live")}<small>Under 18? The contest isn't open to you, but everything else in the game is.</small>${toggle("agrees", "I agree to the official rules")}
        <button class="wide main" data-action="enter"><span>Enter the contest</span></button>${problemText()}`}${rulesLink}</div>`;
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
const validName = name => /^[A-Za-z0-9][A-Za-z0-9 _.-]{1,12}[A-Za-z0-9]$/.test(name);
const NAME_PROBLEM = "That nickname can't be used. Pick 3 to 14 letters or numbers.";
const ContestActions = {
  tab: button => { contest.tab = button.dataset.tab; redraw(); },
  openEntry: () => { contest.back = ["leaderboard"]; contest.problem = ""; sheet = "entry"; },
  openRules: () => { contest.back = [...(contest.back ?? []), sheet]; sheet = "rules"; },
  back: () => { sheet = contest.back.pop(); if (!contest.back.length) contest.back = null; },
  close: () => { sheet = null; contest.back = null; contest.problem = ""; },
  enter: () => {
    const name = typed("nickname");
    contest.agrees = Object.fromEntries([...menus.querySelectorAll("input[type=checkbox]")].map(box => [box.name, box.checked]));
    if (check(contest.agrees.isAdult && contest.agrees.agrees, "You need to be 18 or older and agree to the rules.") && check(validName(name), NAME_PROBLEM)) contest.me = { nickname: name, email: "none" };
  },
  rename: () => { const name = typed("nickname"); if (check(validName(name), NAME_PROBLEM)) contest.me.nickname = name; },
  sendCode: () => { if (check(/^\S+@\S+\.\S+$/.test(typed("email")), "That doesn't look like an email address.")) contest.me.email = "unverified"; },
  confirm: () => { if (check(/^\d{6}$/.test(typed("code")), "That code isn't right. Check the email and try again.")) contest.me.email = "verified"; },
  leave: () => { if (confirm("Leave the contest? This deletes your nickname, your contest scores and your email address.")) { contest.me = null; contest.agrees = {}; redraw(); } },
};
