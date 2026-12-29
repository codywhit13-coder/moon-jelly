import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { RULES_VERSION } from "../src/contest.js";
import { ADMIN_KEY, makeRun, startContest } from "./helpers.js";

const PRACTICE = "2026-12-30T18:00:00Z", CONTEST = "2027-01-05T18:00:00Z";
const DAY = 86_400_000;
const refused = (response, status, error) => assert.deepEqual([response.status, response.error], [status, error]);

test("practice turns into the contest at midnight, and the scores start again", async () => {
  const { clock, join, page, play } = startContest(PRACTICE), token = await join("Coral Reef 5");
  await play(token, 5);
  let board = await page(token);
  assert.equal(board.isPractice, true);
  assert.equal(board.launchesAt, Date.parse("2027-01-04T06:00:00Z"));
  assert.equal(board.rows.length, 1);

  clock.now = board.launchesAt - 1;
  assert.equal((await page()).isPractice, true);
  clock.now = board.launchesAt;
  const seed = board.week.seed;
  board = await page(token);
  assert.equal(board.isPractice, false);
  assert.deepEqual(board.rows, []);
  assert.deepEqual(board.winners, [], "Practice weeks have no winners.");
  assert.deepEqual([board.me.score, board.me.rank], [null, null]);
  assert.notEqual(board.week.seed, seed, "Each week has its own reefs.");
});

test("the best run counts, and equal scores rank by who was first", async () => {
  const { join, page, play } = startContest(CONTEST);
  const [ana, ben, cy] = [await join("Coral Comet 2"), await join("Lunar Otter 2"), await join("Sunny Star 2")];
  const first = await play(ana, 8);
  assert.deepEqual([first.status, first.isBest, first.score, first.rank], [200, true, first.run.score, 1]);
  assert.equal((await play(ben, 8)).rank, 2);
  assert.equal((await play(cy, 14)).rank, 1);
  const worse = await play(ana, 3, 2);
  assert.deepEqual([worse.isBest, worse.score, worse.rank], [false, first.run.score, 2]);

  const board = await page(ben);
  assert.deepEqual(board.rows.map(row => [row.rank, row.nickname, row.isMe]), [[1, "Sunny Star 2", false], [2, "Coral Comet 2", false], [3, "Lunar Otter 2", true]]);
  assert.equal(board.me.rank, 3);
});

test("the first three of each finished week are kept", async () => {
  const { clock, join, page, play } = startContest(CONTEST);
  const names = ["Wavy Pearl 1", "Tidal Orca 2", "Foamy Kelp 3", "Misty Seal 4"];
  for (const [index, points] of [6, 12, 9, 3].entries()) await play(await join(names[index]), points);
  clock.now += 7 * DAY;
  const { rows, winners } = await page();
  assert.deepEqual(rows, []);
  assert.equal(winners.length, 1);
  assert.equal(winners[0].week, "2027-01-04");
  assert.deepEqual(winners[0].top.map(row => row.nickname), ["Tidal Orca 2", "Foamy Kelp 3", "Wavy Pearl 1"]);
});

test("cheating attempts are refused", async () => {
  const { sqlite, clock, call, join, page } = startContest(CONTEST), token = await join("Quick Squid 5");
  const send = (body, as = token) => call("POST", "/v1/runs", { token: as, body });
  const { week } = await page(), run = makeRun(week, 1, 12);
  refused(await send(run), 422, "too_fast");
  clock.now += 3_600_000;

  refused(await send({ ...run, score: run.score + 1 }), 422, "replay_differs");
  refused(await send({ ...run, score: 9999, gaps: 9999 }), 422, "replay_differs");
  refused(await send({ ...run, gaps: run.gaps - 1 }), 422, "replay_differs");
  refused(await send({ ...run, taps: [0], score: 1, gaps: 1 }), 422, "replay_differs");
  refused(await send({ ...run, number: 2 }), 422, "replay_differs");
  refused(await send({ ...run, steps: 120 * 60 * 59 }), 422, "replay_differs");
  refused(await send({ ...run, taps: run.taps.map(String) }), 422, "bad_taps");
  refused(await send({ ...run, week: "2026-12-28" }), 409, "week_is_over");
  refused(await send(run, "0".repeat(64)), 401, "not_joined");
  refused(await send(run, "' OR 1=1 --"), 401, "not_joined");
  refused(await send("nonsense"), 400, "bad_request");
  refused(await send("[]"), 400, "bad_request");
  refused(await send(" ".repeat(200_001)), 413, "too_long");
  assert.equal(sqlite.prepare("SELECT COUNT(*) AS count FROM entries").get().count, 0);

  assert.equal((await send(run)).status, 200);
  refused(await send(run), 409, "already_sent");
  clock.now += 7 * DAY;
  refused(await send(run), 409, "week_is_over");
});

test("a run cannot be longer than the time since the player joined", async () => {
  const { clock, call, join, page } = startContest(CONTEST);
  const { week } = await page(), run = makeRun(week, 1, 12), token = await join("Dreamy Whale 5");
  clock.now += run.steps * 1000 / 120 - 10_000;
  refused(await call("POST", "/v1/runs", { token, body: run }), 422, "too_fast");
  clock.now += 10_000;
  assert.equal((await call("POST", "/v1/runs", { token, body: run })).status, 200);
});

test("joining needs one of the game's names and an answer to the rules", async () => {
  const { call } = startContest(CONTEST);
  const join = (nickname, more = {}) => call("POST", "/v1/join", { body: { nickname, isEligible: true, acceptsRules: RULES_VERSION, ...more } });
  refused(await join("Coral Comet 27", { isEligible: false }), 400, "must_accept_rules");
  refused(await join("Coral Comet 27", { acceptsRules: "0" }), 400, "must_accept_rules");
  for (const name of ["", "Emma", "Emma Smith 9", "Coral Comet", "Coral Comet 0", "Coral Comet 100", "Coral Comet 07", "Coral Comet 69", "coral comet 27", " Coral Comet 27", "Coral Comet 27 Emma", "Comet Coral 27", null, 7, ["Coral Comet 27"]])
    refused(await join(name), 400, "nickname_not_allowed");
  assert.equal((await join("Coral Comet 27")).nickname, "Coral Comet 27");
  refused(await join("Coral Comet 27"), 409, "nickname_taken");
  assert.equal((await join("Coral Comet 28")).status, 201);
});

test("a name can be changed, but not to someone else's", async () => {
  const { call, join, page } = startContest(CONTEST), token = await join("Coral Comet 1");
  await join("Coral Comet 2");
  const rename = nickname => call("PATCH", "/v1/me", { token, body: { nickname } });
  refused(await rename("Coral Comet 2"), 409, "nickname_taken");
  refused(await rename("Emma"), 400, "nickname_not_allowed");
  assert.equal((await rename("Coral Comet 1")).status, 200);
  assert.equal((await rename("Lucky Turtle 8")).status, 200);
  assert.equal((await page(token)).me.nickname, "Lucky Turtle 8");
});

// Two players finish a contest week, and the organizer looks at the results.
async function finishWeek(options) {
  const contest = startContest(CONTEST, options), { clock, call, join, play } = contest;
  const [ana, ben] = [await join("Coral Comet 2"), await join("Lunar Otter 2")];
  await play(ana, 12);
  await play(ben, 6);
  clock.now += 7 * DAY;
  const results = (token = ADMIN_KEY) => call("GET", "/v1/admin/results", { token });
  const { week, places } = await results();
  const admin = (path, body, token = ADMIN_KEY) => call("POST", `/v1/admin/${path}`, { token, body: { week, ...body } });
  return {
    ...contest, ana, ben, week, results, admin, first: places[0].player, second: places[1].player,
    start: (token, email, isAdult = true) => call("POST", "/v1/me/claim", { token, body: { email, isAdult } }),
    finish: (token, code = contest.emails.at(-1).code) => call("POST", "/v1/me/claim/code", { token, body: { code } }),
    wrong: () => contest.emails.at(-1).code === "000000" ? "111111" : "000000",
    prize: async token => (await contest.page(token)).me.prize,
  };
}

test("an adult claims a checked prize with a code, and the address is never shown or stored openly", async () => {
  const { sqlite, clock, emails, ana, first, week, results, admin, start, finish, wrong, prize, page } = await finishWeek(), address = "parent@example.com";
  assert.equal(await prize(ana), null, "The organizer checks the run first.");
  refused(await start(ana, address), 403, "no_prize");
  const offered = clock.now;
  assert.equal((await admin("offer", { player: first })).status, 200);
  assert.deepEqual(await prize(ana), { week, state: "offered", claimBy: offered + 14 * DAY });

  refused(await start(ana, address, false), 400, "adult_must_claim");
  for (const email of ["", "nobody", "a@b", "a@b.com, c@d.com", "a b@c.com", null]) refused(await start(ana, email), 400, "email_not_valid");
  assert.equal((await start(ana, ` ${address.toUpperCase()} `)).state, "codeSent");
  assert.deepEqual({ ...emails[0], code: null }, { to: address, code: null, nickname: "Coral Comet 2", prize: "$10" });
  assert.match(emails[0].code, /^\d{6}$/);
  assert.equal((await prize(ana)).state, "codeSent");
  assert.equal((await results()).places[0].prize.email, null, "Nobody has confirmed the address yet.");
  refused(await finish(ana, wrong()), 400, "code_is_wrong");

  const secrets = [address, "example.com", emails[0].code, ana];
  const stored = () => JSON.stringify(["players", "prizes", "email_codes", "email_sends", "entries"].map(table => sqlite.prepare(`SELECT * FROM ${table}`).all()));
  for (const secret of secrets) assert.ok(!stored().includes(secret), "Private details are only stored encrypted.");
  assert.equal((await finish(ana)).state, "claimed");
  for (const secret of secrets) assert.ok(!stored().includes(secret), "Private details are only stored encrypted.");
  assert.ok(!JSON.stringify([await page(), await page(ana)]).includes("example.com"));
  assert.equal((await prize(ana)).state, "claimed");
  refused(await finish(ana), 410, "code_expired");
  refused(await start(ana, "other@example.com"), 403, "no_prize");
  assert.equal((await results()).places[0].prize.email, address);

  // The claim does not run out, and the address goes once the prize is paid.
  clock.now += 30 * DAY;
  assert.equal((await prize(ana)).state, "claimed");
  refused(await admin("offer", { player: first }), 409, "already_offered");
  assert.equal((await admin("paid", { player: first })).paid, true);
  refused(await admin("paid", { player: first }), 404, "not_found");
  assert.equal(await prize(ana), null);
  assert.equal(sqlite.prepare("SELECT email FROM prizes").get().email, null);
});

test("a prize nobody claims in 14 days can go to the next player", async () => {
  const { sqlite, clock, ana, ben, first, second, results, admin, start, finish, prize } = await finishWeek();
  refused(await admin("offer", { player: first, week: "2027-01-11" }), 400, "not_a_winner");
  refused(await admin("offer", { player: first, week: "2026-12-28" }), 400, "not_a_winner");
  refused(await admin("offer", { player: "nobody" }), 400, "not_a_winner");
  await admin("offer", { player: first });
  refused(await admin("offer", { player: second }), 409, "already_offered");
  refused(await admin("paid", { player: first }), 404, "not_found");
  assert.equal(await prize(ben), null);

  clock.now += 14 * DAY - 60_000;
  await start(ana, "late@example.com");
  clock.now += 60_000;
  refused(await finish(ana), 403, "no_prize");
  assert.equal(await prize(ana), null);
  assert.equal((await admin("offer", { player: second })).status, 200);
  assert.equal((await prize(ben)).state, "offered");
  await start(ben, "parent@example.com");
  assert.equal((await finish(ben)).state, "claimed");

  // An address that was never confirmed does not stay.
  await admin("disqualify", { player: second });
  assert.equal(await prize(ben), null);
  await admin("offer", { player: first });
  await start(ana, "never@example.com");
  clock.now += DAY;
  await results();
  assert.equal(sqlite.prepare("SELECT COUNT(*) AS count FROM email_codes").get().count, 0);
});

test("codes run out, cannot be guessed, and are limited", async () => {
  const { clock, emails, ana, ben, first, admin, start, finish, wrong } = await finishWeek();
  await admin("offer", { player: first });
  await start(ana, "one@example.com");
  for (let i = 0; i < 5; i++) refused(await finish(ana, wrong()), 400, "code_is_wrong");
  refused(await finish(ana), 410, "code_expired");
  await start(ana, "one@example.com");
  refused(await finish(ben), 410, "code_expired");
  clock.now += 15 * 60_000;
  refused(await finish(ana), 410, "code_expired");
  await start(ana, "one@example.com");
  refused(await start(ana, "one@example.com"), 429, "too_many_codes");
  refused(await start(ana, "two@example.com"), 429, "too_many_codes");
  assert.equal(emails.length, 3);
  assert.equal((await finish(ana)).state, "claimed");
});

test("all codes together stay within Resend's free plan", async () => {
  const { sqlite, clock, ana, first, admin, start } = await finishWeek();
  await admin("offer", { player: first });
  for (let i = 0; i < 90; i++) sqlite.prepare("INSERT INTO email_sends VALUES (?, '', ?)").run(`other ${i}`, clock.now);
  refused(await start(ana, "new@example.com"), 429, "too_many_codes");
  clock.now += DAY + 1;
  assert.equal((await start(ana, "new@example.com")).status, 200);
});

test("without an email service, the rest of the contest still works", async () => {
  const { ana, first, admin, start, play } = await finishWeek({ sendCode: undefined });
  await admin("offer", { player: first });
  refused(await start(ana, "a@example.com"), 503, "email_unavailable");
  assert.equal((await play(ana, 4)).status, 200);
});

test("only the organizer sees who won and can offer, pay or disqualify", async () => {
  const { ana, ben, first, second, week, results, admin, page, play, call, prize } = await finishWeek();
  for (const token of [undefined, ana, `${ADMIN_KEY}x`]) {
    refused(await call("GET", "/v1/admin/results", { token }), 404, "not_found");
    for (const path of ["offer", "paid", "disqualify"]) refused(await call("POST", `/v1/admin/${path}`, { token, body: { week, player: first } }), 404, "not_found");
  }
  const { isContest, places } = await results();
  assert.deepEqual([week, isContest, places.length], ["2027-01-04", true, 2]);
  assert.deepEqual([places[0].nickname, places[0].prize], ["Coral Comet 2", null]);
  assert.ok(places[0].review.taps > 5 && places[0].review.seconds > 5);

  await admin("offer", { player: first });
  assert.equal((await admin("disqualify", { player: first })).disqualified, true);
  assert.equal(await prize(ana), null);
  refused(await admin("offer", { player: first }), 400, "not_a_winner");
  assert.equal((await admin("offer", { player: second })).status, 200);
  assert.equal((await prize(ben)).state, "offered");
  assert.deepEqual((await page()).winners[0].top.map(row => row.nickname), ["Lunar Otter 2"]);
  assert.equal((await play(ana, 4)).status, 200, "Only that week's score was removed.");
  await admin("disqualify", { player: first, week: undefined });
  refused(await play(ana, 5, 2), 403, "banned");
  assert.deepEqual((await page()).rows, []);
});

test("an organizer key that is missing or short never works", async () => {
  for (const adminKey of [undefined, "", "short-key-short-key"])
    refused(await startContest(CONTEST, { adminKey }).call("GET", "/v1/admin/results", { token: adminKey || "undefinedundefined" }), 404, "not_found");
});

test("leaving removes everything about the player", async () => {
  const { sqlite, call, ana, first, admin, start, page } = await finishWeek();
  await admin("offer", { player: first });
  await start(ana, "leaver@example.com");
  assert.equal((await call("DELETE", "/v1/me", { token: ana })).removed, true);
  for (const [table, column] of [["players", "id"], ["entries", "player"], ["run_numbers", "player"], ["email_codes", "player"], ["prizes", "player"], ["email_sends", "player"]])
    assert.equal(sqlite.prepare(`SELECT COUNT(*) AS count FROM ${table} WHERE ${column} = ?`).get(first).count, 0, table);
  assert.equal((await page(ana)).me, null);
});

test("the adult is told when a code could not be sent", async context => {
  context.mock.method(console, "error", () => {});
  const { ana, first, admin, start, prize } = await finishWeek({ sendCode: async () => { throw new Error("Resend answered 429"); } });
  await admin("offer", { player: first });
  refused(await start(ana, "a@example.com"), 503, "email_unavailable");
  assert.equal((await prize(ana)).state, "offered");
  assert.ok(!JSON.stringify(console.error.mock.calls.map(item => item.arguments)).includes("example.com"));
});

test("problems never reveal private details", async context => {
  context.mock.method(console, "error", () => {});
  const { sqlite, call, join } = startContest(CONTEST), token = await join("Dizzy Conch 5");
  sqlite.exec("DROP TABLE entries");
  assert.deepEqual(await call("GET", "/v1/contest", { token }), { status: 500, error: "server_problem" });
  assert.ok(!JSON.stringify(console.error.mock.calls.map(item => item.arguments)).includes(token));
  refused(await call("GET", "/v1/nothing"), 404, "not_found");
  refused(await call("DELETE", "/v1/contest"), 404, "not_found");
});

// The app reads page.json in its own tests, so both sides agree on every name and type.
test("the page has exactly what the app expects", async () => {
  const { ana, ben, first, admin, start, finish, page, play } = await finishWeek({ sponsor: "Example Co LLC", contact: "contest@example.com" });
  await play(ben, 8);
  await play(ana, 5, 3);
  await admin("offer", { player: first });
  await start(ana, "parent@example.com");
  await finish(ana);
  const { status, ...real } = await page(ana), example = JSON.parse(readFileSync(new URL("page.json", import.meta.url), "utf8"));
  const shape = value => Array.isArray(value) ? value.slice(0, 1).map(shape)
    : value && typeof value === "object" ? Object.fromEntries(Object.keys(value).sort().map(key => [key, shape(value[key])])) : typeof value;
  assert.equal(status, 200);
  assert.deepEqual(shape(real), shape(example));
  assert.equal(real.me.lastRun, 3);
  assert.equal((await page(ben)).me.lastRun, 1);
});

test("the app shows the same version of the rules that the server asks for", () => {
  const rules = JSON.parse(readFileSync(new URL("../../assets/OfficialRules.json", import.meta.url), "utf8"));
  assert.equal(rules.version, RULES_VERSION);
});
