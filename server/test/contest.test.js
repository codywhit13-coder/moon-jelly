import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";
import { test } from "node:test";
import { RULES_VERSION } from "../src/contest.js";
import { nodeDatabase } from "../src/database.js";
import { replay } from "../src/replay.js";
import { ADMIN_KEY, startContest } from "./helpers.js";

const PRACTICE = "2026-12-30T18:00:00Z", CONTEST = "2027-01-05T18:00:00Z";
const MINUTE = 60_000, DAY = 86_400_000;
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
  board = await page(token);
  assert.equal(board.isPractice, false);
  assert.deepEqual(board.rows, []);
  assert.deepEqual(board.winners, [], "Practice weeks have no winners.");
  assert.deepEqual([board.me.score, board.me.rank], [null, null]);
});

test("the best run counts, and equal scores rank by who was first", async () => {
  const { join, page, play } = startContest(CONTEST);
  const [ana, ben, cy] = [await join("Coral Comet 2"), await join("Lunar Otter 2"), await join("Sunny Star 2")];
  const place = async token => { const { me } = await page(token); return [me.score, me.rank]; };
  assert.equal((await play(ana, 8)).isBest, true);
  assert.deepEqual(await place(ana), [8, 1]);
  await play(ben, 8);
  assert.deepEqual(await place(ben), [8, 2]);
  await play(cy, 14);
  assert.deepEqual(await place(cy), [14, 1]);
  assert.equal((await play(ana, 3)).isBest, false);
  assert.deepEqual(await place(ana), [8, 2]);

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
  const { sqlite, clock, call, send, start, plan, join, page } = startContest(CONTEST), token = await join("Quick Squid 5"), other = await join("Lucky Orca 5");
  const run = await plan(token, 12);
  refused(await send(token, run), 422, "too_fast");
  clock.now += 10 * MINUTE;

  refused(await send(token, { ...run, score: run.score + 1 }), 422, "replay_differs");
  refused(await send(token, { ...run, score: 9999, gaps: 9999 }), 422, "replay_differs");
  refused(await send(token, { ...run, gaps: run.gaps - 1 }), 422, "replay_differs");
  refused(await send(token, { ...run, taps: [0], score: 1, gaps: 1 }), 422, "replay_differs");
  refused(await send(token, { ...run, steps: 120 * 60 * 9 }), 422, "replay_differs");
  refused(await send(token, { ...run, taps: run.taps.map(String) }), 422, "bad_taps");
  refused(await send(token, { ...run, seed: undefined }), 422, "bad_seed");
  refused(await send(token, { ...run, seed: "00000000000000ff" }), 422, "not_your_reef");
  refused(await send(token, { ...run, ticket: run.ticket.replace(/^\d+/, clock.now - 5 * MINUTE) }), 422, "not_your_reef");
  const { seed, ticket } = await start(token);
  refused(await send(token, { ...run, seed, ticket }), 422, "too_fast");
  clock.now += 5 * MINUTE;
  refused(await send(token, { ...run, seed, ticket }), 422, "replay_differs");
  refused(await send(token, { ...run, ticket }), 422, "not_your_reef");
  refused(await send(other, run), 422, "not_your_reef");
  refused(await send("0".repeat(64), run), 401, "not_joined");
  refused(await send("' OR 1=1 --", run), 401, "not_joined");
  refused(await send(token, "nonsense"), 400, "bad_request");
  refused(await send(token, "[]"), 400, "bad_request");
  refused(await send(token, " ".repeat(200_001)), 413, "too_long");
  refused(await call("POST", "/v1/runs/start"), 401, "not_joined");
  assert.equal(sqlite.prepare("SELECT COUNT(*) AS count FROM entries").get().count, 0);

  const both = await Promise.all([send(token, run), send(token, run)]);
  assert.deepEqual(both.map(answer => answer.isBest).sort(), [false, true], "The same run only counts once.");
  const saved = sqlite.prepare("SELECT * FROM entries").all();
  clock.now += MINUTE;
  assert.deepEqual([await send(token, run)].map(({ status, isBest }) => [status, isBest]), [[200, false]]);
  assert.deepEqual(sqlite.prepare("SELECT * FROM entries").all(), saved, "Its time stays the same too.");
  assert.equal((await page(token)).me.score, 12);
});

test("no reef can be known early or practiced for long", async () => {
  const { clock, start, send, plan, join, page } = startContest(CONTEST), token = await join("Quick Squid 5");
  assert.deepEqual(Object.keys((await page(token)).week).sort(), ["endsAt", "id", "startsAt"], "The page gives nothing away.");
  const seeds = new Set();
  for (let i = 0; i < 6; i++) seeds.add((await start(token)).seed);
  assert.equal(seeds.size, 6);

  const late = await plan(token, 5), onTime = await plan(token, 6);
  assert.equal(late.week, "2027-01-04");
  clock.now += onTime.steps * 1000 / 120 + 30 * MINUTE;
  assert.equal((await send(token, onTime)).status, 200);
  refused(await send(token, late), 409, "too_late");
});

// Sends the start of a request, moves the clock and then sends the rest.
async function sendSlowly(contest, path, token, body, wait) {
  let finish;
  const waiting = new Promise(done => { finish = done; }), text = new TextEncoder();
  const stream = new ReadableStream({ async start(sender) { sender.enqueue(text.encode(" ")); await waiting; sender.enqueue(text.encode(JSON.stringify(body))); sender.close(); } });
  const answer = contest.handle(new Request(`https://contest.test${path}`, { method: "POST", headers: { Authorization: `Bearer ${token}` }, body: stream, duplex: "half" }));
  await new Promise(done => setTimeout(done, 10));
  contest.clock.now += wait;
  finish();
  const response = await answer;
  return { status: response.status, ...await response.json() };
}

test("a run cannot be finished after the week by sending it slowly", async () => {
  const contest = startContest("2027-01-11T05:59:00Z"), token = await contest.join("Quick Squid 5"), run = await contest.plan(token, 3);
  contest.clock.now += 50_000;
  refused(await sendSlowly(contest, "/v1/runs", token, run, 15_000), 409, "week_is_over");
  assert.deepEqual((await contest.page()).winners, []);
  assert.equal((await contest.start(token)).week, "2027-01-11");
});

test("a run is not lost when saving it goes wrong halfway", async context => {
  context.mock.method(console, "error", () => {});
  const { sqlite, clock, plan, send, join } = startContest(CONTEST), token = await join("Quick Squid 5"), run = await plan(token, 9);
  clock.now += MINUTE;
  sqlite.exec("CREATE TRIGGER broken BEFORE INSERT ON entries BEGIN SELECT RAISE(ABORT, 'broken'); END");
  refused(await send(token, run), 500, "server_problem");
  sqlite.exec("DROP TRIGGER broken");
  assert.equal((await send(token, run)).isBest, true);
});

test("requests are limited by address, joining more strictly, and runs by player", async () => {
  const asked = [], full = new Set();
  const { call, join, start, page } = startContest(CONTEST, { allow: async (limit, key) => { asked.push([limit, key]); return !full.has(limit); } });
  const token = await join("Quick Squid 5");
  await start(token);
  assert.deepEqual(asked.map(([limit]) => limit), ["REQUESTS", "JOINS", "REQUESTS", "RUNS"]);
  full.add("JOINS").add("RUNS");
  refused(await call("POST", "/v1/join", { body: {} }), 429, "too_busy");
  refused(await start(token), 429, "too_busy");
  assert.equal((await page(token)).status, 200);
  full.add("REQUESTS");
  refused(await page(token), 429, "too_busy");
});

test("entries without a score are removed after a week, and nobody else", async () => {
  const { clock, tidy, join, play, page } = startContest(CONTEST), [quiet, keen] = [await join("Quiet Shell 5"), await join("Quick Squid 5")];
  await play(keen, 3);
  clock.now += 8 * DAY;
  await tidy();
  assert.equal((await page(quiet)).me, null);
  assert.equal((await page(keen)).me.nickname, "Quick Squid 5");
  assert.ok(await join("Quiet Shell 5"), "The name is free again.");
});

test("asking for reefs saves nothing, and new ones never push out the run being played", async () => {
  const { sqlite, clock, join, plan, start, send } = startContest("2027-01-11T05:56:00Z"), token = await join("Quick Squid 5"), run = await plan(token, 9);
  const changes = () => sqlite.prepare("SELECT total_changes() AS count").get().count, before = changes();
  for (let i = 0; i < 40; i++) { clock.now += 5_000; await start(token); }
  assert.equal(changes(), before);
  assert.equal((await send(token, run)).isBest, true);
});

test("a run that is still being checked is not saved once the player has left or is banned", async () => {
  for (const change of ["DELETE FROM players", "UPDATE players SET is_banned = 1"]) {
    const sqlite = new DatabaseSync(":memory:"), db = nodeDatabase(sqlite);
    sqlite.exec(readFileSync(new URL("../schema.sql", import.meta.url), "utf8"));
    // Happens after the server has checked the player, and just before it saves the run.
    const run = async (sql, ...values) => { if (sql.startsWith("INSERT INTO entries")) sqlite.exec(change); return db.run(sql, ...values); };
    const { join, play } = startContest(CONTEST, { db: { ...db, run } });
    assert.equal((await play(await join("Quick Squid 5"), 5)).isBest, false);
    assert.equal(sqlite.prepare("SELECT COUNT(*) AS count FROM entries").get().count, 0);
  }
});

test("joining stops for the day before the free allowance is used up", async () => {
  const { sqlite, clock, call, join } = startContest(CONTEST);
  await join("Coral Comet 2");
  for (let i = 0; i < 3; i++) await join("Coral Comet 2");
  assert.equal(sqlite.prepare("SELECT joins FROM join_days").get().joins, 1, "Taken names do not count.");
  sqlite.exec("UPDATE join_days SET joins = 5000");
  refused(await call("POST", "/v1/join", { body: { nickname: "Coral Comet 3", isEligible: true, acceptsRules: RULES_VERSION } }), 429, "full_today");
  clock.now += DAY;
  assert.ok(await join("Coral Comet 3"));
});

test("everyone on one IPv6 connection shares its limit", async () => {
  const keys = [], { handle } = startContest(CONTEST, { allow: async (limit, key) => { keys.push(key); return true; } });
  for (const address of ["203.0.113.7", "2001:db8:1:2:3:4:5:6", "2001:db8:1:2:ffff::1", "2001:db8::1"])
    await handle(new Request("https://contest.test/v1/contest", { headers: { "CF-Connecting-IP": address } }));
  assert.deepEqual(keys, ["203.0.113.7", "2001:db8:1:2", "2001:db8:1:2", "2001:db8:0:0"]);
});

test("players below the page still see their rank", async () => {
  const { sqlite, clock, join, play, page } = startContest(CONTEST), token = await join("Coral Comet 2");
  await play(token, 3);
  const add = sqlite.prepare("INSERT INTO entries (week, player, score, received_at, run) VALUES ('2027-01-04', ?, ?, 0, '{}')"), name = sqlite.prepare("INSERT INTO players VALUES (?, ?, ?, '1', 0, 0, 0)");
  for (let i = 0; i < 40; i++) { name.run(`p${i}`, `h${i}`, `n${i}`); add.run(`p${i}`, i < 30 ? 50 : 1); }
  clock.now += 6 * MINUTE;
  const { me, rows } = await page(token);
  assert.deepEqual([rows.length, me.score, me.rank], [25, 3, 31]);
});

test("the page is shared between requests but never old for long", async () => {
  const { sqlite, clock, join, play, page } = startContest(CONTEST), [ana, ben] = [await join("Coral Comet 2"), await join("Lunar Otter 2")];
  await play(ana, 5);
  assert.equal((await page(ben)).rows.length, 1);
  await play(ben, 6);
  assert.deepEqual((await page(ben)).rows.map(row => row.isMe), [true, false], "A new score shows at once.");
  assert.deepEqual((await page(ana)).rows.map(row => row.isMe), [false, true]);
  // Another copy of the server changed something.
  sqlite.exec("UPDATE entries SET score = 50 WHERE score = 5");
  assert.equal((await page(ana)).rows[0].score, 6);
  // Someone's first score reached that copy too, so the rows here do not have it yet.
  const cy = await join("Sunny Star 2");
  sqlite.exec("INSERT INTO entries (week, player, score, received_at, run) SELECT '2027-01-04', id, 40, 0, '{}' FROM players WHERE nickname = 'Sunny Star 2'");
  assert.equal((await page(cy)).me.rank, 1);
  clock.now += 15_000;
  assert.equal((await page(ana)).rows[0].score, 50);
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
  const { clock, call, join, page } = startContest(CONTEST), token = await join("Coral Comet 1");
  await join("Coral Comet 2");
  const rename = nickname => call("PATCH", "/v1/me", { token, body: { nickname } });
  refused(await rename("Coral Comet 2"), 409, "nickname_taken");
  refused(await rename("Emma"), 400, "nickname_not_allowed");
  assert.equal((await rename("Coral Comet 1")).status, 200);
  assert.equal((await rename("Lucky Turtle 8")).status, 200);
  assert.equal((await page(token)).me.nickname, "Lucky Turtle 8");
  clock.now += 9 * MINUTE;
  refused(await rename("Lucky Turtle 9"), 429, "renamed_recently");
  clock.now += MINUTE;
  assert.equal((await rename("Lucky Turtle 9")).status, 200);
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
    ...contest, startRun: contest.start, ana, ben, week, results, admin, first: places[0].player, second: places[1].player,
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
  assert.equal((await results()).prizes[0].email, null, "Nobody has confirmed the address yet.");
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
  assert.equal((await results()).prizes[0].email, address);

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
  const { sqlite, clock, tidy, ana, ben, first, second, admin, start, finish, prize } = await finishWeek();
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

  // An address that was never confirmed does not stay. (The organizer takes the prize back first.)
  await admin("disqualify", { player: second });
  assert.equal(await prize(ben), null);
  await admin("offer", { player: first });
  await start(ana, "never@example.com");
  clock.now += DAY;
  await tidy();
  assert.equal(sqlite.prepare("SELECT COUNT(*) AS count FROM email_codes").get().count, 0);
});

test("codes run out, cannot be guessed, and are limited", async () => {
  const { clock, emails, ana, ben, first, admin, start, finish, wrong } = await finishWeek();
  await admin("offer", { player: first });
  await start(ana, "one@example.com");
  for (let i = 0; i < 4; i++) refused(await finish(ana, wrong()), 400, "code_is_wrong");
  refused(await finish(ana, wrong()), 410, "code_expired");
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

test("many claims at once do not get around the limits", async () => {
  const { emails, ana, first, admin, start } = await finishWeek();
  await admin("offer", { player: first });
  await Promise.all(Array.from({ length: 20 }, (_, i) => start(ana, `parent${i}@example.com`)));
  assert.equal(emails.length, 3);
});

test("a wrong address or five wrong codes do not block the next try", async () => {
  const { ana, first, admin, start, finish, wrong, prize } = await finishWeek();
  await admin("offer", { player: first });
  await start(ana, "typo@example.com");
  for (let i = 0; i < 5; i++) await finish(ana, wrong());
  assert.equal((await prize(ana)).state, "offered", "The code no longer works, so the app asks for an address again.");
  await start(ana, "parent@example.com");
  assert.equal((await finish(ana)).state, "claimed");
});

test("a week's prize is claimed once, even when two players try", async () => {
  const contest = await finishWeek(), { sqlite, clock, emails, ana, ben, first, second, admin, start, finish, prize } = contest;
  await admin("offer", { player: first });
  clock.now += 14 * DAY - MINUTE;
  await start(ana, "ana@example.com");
  const code = emails.at(-1).code, late = sendSlowly(contest, "/v1/me/claim/code", ana, { code }, 2 * MINUTE);
  refused(await late, 403, "no_prize");
  await admin("offer", { player: second });
  await start(ben, "ben@example.com");
  assert.equal((await finish(ben)).state, "claimed");
  // Even if the first offer were somehow still open.
  sqlite.prepare("UPDATE prizes SET offered_at = ? WHERE player = ?").run(clock.now, first);
  await start(ana, "ana2@example.com");
  refused(await finish(ana), 403, "no_prize");
  assert.equal((await prize(ben)).state, "claimed");
  assert.throws(() => sqlite.prepare("UPDATE prizes SET claimed_at = 1 WHERE player = ?").run(first), /UNIQUE/);
});

test("leaving after a claim does not let the same week be paid twice", async () => {
  for (const isPaid of [false, true]) {
    const { ana, first, second, admin, start, finish, call, results, sqlite } = await finishWeek();
    await admin("offer", { player: first });
    await start(ana, "parent@example.com");
    await finish(ana);
    if (isPaid) await admin("paid", { player: first });
    await call("DELETE", "/v1/me", { token: ana });
    refused(await admin("offer", { player: second }), 409, "already_offered");
    const [kept] = (await results()).prizes;
    assert.deepEqual([kept.nickname, kept.email, Boolean(kept.paidAt)], ["Coral Comet 2", isPaid ? null : "parent@example.com", isPaid]);
    assert.equal((await admin("paid", { player: first })).status, isPaid ? 404 : 200);
    assert.equal(sqlite.prepare("SELECT email FROM prizes").get().email, null);
  }
});

test("a prize cannot be offered while last-second runs are being saved", async () => {
  const { clock, call, join, play } = startContest("2027-01-11T05:55:00Z"), token = await join("Coral Comet 2");
  await play(token, 5);
  clock.now = Date.parse("2027-01-11T06:05:00Z");
  const { week, places } = await call("GET", "/v1/admin/results", { token: ADMIN_KEY }), offer = () => call("POST", "/v1/admin/offer", { token: ADMIN_KEY, body: { week, player: places[0].player } });
  refused(await offer(), 400, "not_a_winner");
  clock.now += 5 * MINUTE;
  assert.equal((await offer()).status, 200);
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
  const { ana, ben, first, second, week, results, admin, page, play, startRun: start, call, prize } = await finishWeek();
  for (const token of [undefined, ana, `${ADMIN_KEY}x`]) {
    refused(await call("GET", "/v1/admin/results", { token }), 404, "not_found");
    for (const path of ["offer", "paid", "disqualify"]) refused(await call("POST", `/v1/admin/${path}`, { token, body: { week, player: first } }), 404, "not_found");
  }
  const { isContest, places, prizes } = await results();
  assert.deepEqual([week, isContest, places.length], ["2027-01-04", true, 2]);
  assert.deepEqual([places[0].nickname, prizes], ["Coral Comet 2", []]);
  const { run, score } = places[0];
  assert.equal(replay(run).score, score, "The organizer can watch the run again.");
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
  refused(await start(ana), 403, "banned");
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
  for (const [table, column] of [["players", "id"], ["entries", "player"], ["email_codes", "player"], ["prizes", "player"], ["email_sends", "player"]])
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
  const { ana, ben, first, admin, start, finish, startRun, page, play } = await finishWeek({ sponsor: "Example Co LLC", contact: "contest@example.com" });
  await play(ben, 8);
  await play(ana, 5);
  await admin("offer", { player: first });
  await start(ana, "parent@example.com");
  await finish(ana);
  const { status, ...real } = await page(ana), example = JSON.parse(readFileSync(new URL("page.json", import.meta.url), "utf8"));
  const shape = value => Array.isArray(value) ? value.slice(0, 1).map(shape)
    : value && typeof value === "object" ? Object.fromEntries(Object.keys(value).sort().map(key => [key, shape(value[key])])) : typeof value;
  assert.equal(status, 200);
  assert.deepEqual(shape(real), shape(example));
  assert.equal((await page(ben)).me.prize, null);
  const { status: started, ...open } = await startRun(ben), openExample = JSON.parse(readFileSync(new URL("open-run.json", import.meta.url), "utf8"));
  assert.equal(started, 201);
  assert.deepEqual(shape(open), shape(openExample));
});

test("the app shows the same version of the rules that the server asks for", () => {
  const rules = JSON.parse(readFileSync(new URL("../../assets/OfficialRules.json", import.meta.url), "utf8"));
  assert.equal(rules.version, RULES_VERSION);
});
