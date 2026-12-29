import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { RULES_VERSION } from "../src/contest.js";
import { ADMIN_KEY, makeRun, startContest } from "./helpers.js";

const PRACTICE = "2026-12-30T18:00:00Z", CONTEST = "2027-01-05T18:00:00Z";
const refused = (response, status, error) => assert.deepEqual([response.status, response.error], [status, error]);

test("practice turns into the contest at midnight, and the scores start again", async () => {
  const { clock, join, page, play } = startContest(PRACTICE), token = await join("Coral Kid");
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
  const [ana, ben, cy] = [await join("Ana 1"), await join("Ben 1"), await join("Cy 1")];
  const first = await play(ana, 8);
  assert.deepEqual([first.status, first.isBest, first.score, first.rank], [200, true, first.run.score, 1]);
  assert.equal((await play(ben, 8)).rank, 2);
  assert.equal((await play(cy, 14)).rank, 1);
  const worse = await play(ana, 3, 2);
  assert.deepEqual([worse.isBest, worse.score, worse.rank], [false, first.run.score, 2]);

  const board = await page(ben);
  assert.deepEqual(board.rows.map(row => [row.rank, row.nickname, row.isMe]), [[1, "Cy 1", false], [2, "Ana 1", false], [3, "Ben 1", true]]);
  assert.equal(board.me.rank, 3);
});

test("the first three of each finished week are kept", async () => {
  const { clock, join, page, play } = startContest(CONTEST);
  const names = ["Wave", "Tidal", "Foam", "Brine"];
  for (const [index, points] of [6, 12, 9, 3].entries()) await play(await join(names[index]), points);
  clock.now += 7 * 86_400_000;
  const { rows, winners } = await page();
  assert.deepEqual(rows, []);
  assert.equal(winners.length, 1);
  assert.equal(winners[0].week, "2027-01-04");
  assert.deepEqual(winners[0].top.map(row => row.nickname), ["Tidal", "Foam", "Wave"]);
});

test("cheating attempts are refused", async () => {
  const { sqlite, clock, call, join, page } = startContest(CONTEST), token = await join("Sneaky");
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
  clock.now += 7 * 86_400_000;
  refused(await send(run), 409, "week_is_over");
});

test("a run cannot be longer than the time since the player joined", async () => {
  const { clock, call, join, page } = startContest(CONTEST);
  const { week } = await page(), run = makeRun(week, 1, 12), token = await join("Late Joiner");
  clock.now += run.steps * 1000 / 120 - 10_000;
  refused(await call("POST", "/v1/runs", { token, body: run }), 422, "too_fast");
  clock.now += 10_000;
  assert.equal((await call("POST", "/v1/runs", { token, body: run })).status, 200);
});

test("joining needs an allowed nickname and an answer to the rules", async () => {
  const { call } = startContest(CONTEST, { sponsor: "Example Co LLC" });
  const join = (nickname, more = {}) => call("POST", "/v1/join", { body: { nickname, isEligible: true, acceptsRules: RULES_VERSION, ...more } });
  refused(await join("Reef Fan", { isEligible: false }), 400, "must_accept_rules");
  refused(await join("Reef Fan", { acceptsRules: "0" }), 400, "must_accept_rules");
  for (const name of ["ab", "", " ", null, 7, "a".repeat(15), "<b>hi</b>", "me@example.com", "Sh1t head", "Admin", "Jellivator", "Example Co", "3xample Co"])
    refused(await join(name), 400, "nickname_not_allowed");
  assert.equal((await join("  Reef   Fan ")).nickname, "Reef Fan");
  refused(await join("reef_fan"), 409, "nickname_taken");
  assert.equal((await join("Grape Soda")).status, 201);
  assert.equal((await join("Pineapple")).status, 201);
});

test("a nickname can be changed, but not to someone else's", async () => {
  const { call, join, page } = startContest(CONTEST), token = await join("First Name");
  await join("Other Name");
  const rename = nickname => call("PATCH", "/v1/me", { token, body: { nickname } });
  refused(await rename("OTHER NAME"), 409, "nickname_taken");
  assert.equal((await rename("first name")).status, 200);
  assert.equal((await page(token)).me.nickname, "first name");
});

test("an email address is verified with a code and never shown or stored openly", async () => {
  const { sqlite, emails, call, join, page, play } = startContest(CONTEST), token = await join("Mailer"), address = "winner@example.com";
  const start = email => call("POST", "/v1/me/email", { token, body: { email } });
  const finish = code => call("POST", "/v1/me/email/code", { token, body: { code } });
  for (const email of ["", "nobody", "a@b", "a@b.com, c@d.com", "a b@c.com", null]) refused(await start(email), 400, "email_not_valid");
  assert.equal((await start(` ${address.toUpperCase()} `)).email, "unverified");
  assert.equal(emails[0].to, address);
  assert.match(emails[0].code, /^\d{6}$/);
  refused(await finish(emails[0].code === "000000" ? "111111" : "000000"), 400, "code_is_wrong");
  assert.equal((await finish(emails[0].code)).email, "verified");
  refused(await finish(emails[0].code), 410, "code_expired");
  await play(token, 5);

  const everything = JSON.stringify(["players", "email_codes", "email_sends", "entries"].map(table => sqlite.prepare(`SELECT * FROM ${table}`).all()));
  for (const secret of [address, emails[0].code, token]) assert.ok(!everything.includes(secret), "Private details are only stored encrypted.");
  assert.ok(!JSON.stringify([await page(), await page(token)]).includes("example.com"));
});

test("codes run out, cannot be guessed, and are limited", async () => {
  const { clock, emails, call, join } = startContest(CONTEST), token = await join("Guesser"), other = await join("Other One");
  const start = (as, email) => call("POST", "/v1/me/email", { token: as, body: { email } });
  const finish = (as, code) => call("POST", "/v1/me/email/code", { token: as, body: { code } });
  const wrong = () => emails.at(-1).code === "000000" ? "111111" : "000000";
  await start(token, "one@example.com");
  for (let i = 0; i < 5; i++) refused(await finish(token, wrong()), 400, "code_is_wrong");
  refused(await finish(token, emails.at(-1).code), 410, "code_expired");

  await start(token, "one@example.com");
  refused(await finish(other, emails.at(-1).code), 410, "code_expired");
  clock.now += 15 * 60_000;
  refused(await finish(token, emails.at(-1).code), 410, "code_expired");
  await start(token, "one@example.com");
  refused(await start(token, "one@example.com"), 429, "too_many_codes");
  refused(await start(other, "one@example.com"), 429, "too_many_codes");
  assert.equal((await finish(token, emails.at(-1).code)).email, "verified");

  clock.now += 2 * 3_600_000;
  await start(other, "one@example.com");
  refused(await finish(other, emails.at(-1).code), 409, "email_in_use");
});

test("without an email service, the rest of the contest still works", async () => {
  const { call, join, play } = startContest(CONTEST, { sendCode: undefined }), token = await join("No Mail");
  refused(await call("POST", "/v1/me/email", { token, body: { email: "a@example.com" } }), 503, "email_unavailable");
  assert.equal((await play(token, 4)).status, 200);
});

test("only the organizer sees the winners' details, and can disqualify", async () => {
  const { clock, emails, call, join, page, play } = startContest(CONTEST), [ana, ben] = [await join("Ana 1"), await join("Ben 1")];
  await call("POST", "/v1/me/email", { token: ana, body: { email: "ana@example.com" } });
  await call("POST", "/v1/me/email/code", { token: ana, body: { code: emails[0].code } });
  await play(ana, 12);
  await play(ben, 6);
  clock.now += 7 * 86_400_000;

  const results = token => call("GET", "/v1/admin/results", { token });
  for (const token of [undefined, ana, `${ADMIN_KEY}x`]) refused(await results(token), 404, "not_found");
  refused(await call("POST", "/v1/admin/disqualify", { token: ana, body: { player: "x" } }), 404, "not_found");
  const { week, isContest, places } = await results(ADMIN_KEY);
  assert.deepEqual([week, isContest, places.length], ["2027-01-04", true, 2]);
  assert.deepEqual([places[0].nickname, places[0].email, places[1].email], ["Ana 1", "ana@example.com", null]);
  assert.ok(places[0].review.taps > 5 && places[0].review.seconds > 5);

  const remove = body => call("POST", "/v1/admin/disqualify", { token: ADMIN_KEY, body });
  assert.equal((await remove({ player: places[0].player, week })).disqualified, true);
  assert.deepEqual((await page()).winners[0].top.map(row => row.nickname), ["Ben 1"]);
  assert.equal((await play(ana, 4)).status, 200, "Only that week's score was removed.");
  await remove({ player: places[0].player });
  refused(await play(ana, 5, 2), 403, "banned");
  assert.deepEqual((await page()).rows, []);
});

test("an organizer key that is missing or short never works", async () => {
  for (const adminKey of [undefined, "", "short-key-short-key"])
    refused(await startContest(CONTEST, { adminKey }).call("GET", "/v1/admin/results", { token: adminKey || "undefinedundefined" }), 404, "not_found");
});

test("leaving removes everything about the player", async () => {
  const { sqlite, call, join, page, play } = startContest(CONTEST), token = await join("Leaver");
  await call("POST", "/v1/me/email", { token, body: { email: "leaver@example.com" } });
  await play(token, 5);
  assert.equal((await call("DELETE", "/v1/me", { token })).removed, true);
  for (const table of ["players", "entries", "run_numbers", "email_codes"])
    assert.equal(sqlite.prepare(`SELECT COUNT(*) AS count FROM ${table}`).get().count, 0, table);
  assert.equal((await page(token)).me, null);
  assert.deepEqual(sqlite.prepare("SELECT player FROM email_sends").all().map(row => row.player), [""]);
});

test("leaving and joining again does not get around the email limits", async () => {
  const { sqlite, clock, call, join } = startContest(CONTEST);
  const start = (token, email) => call("POST", "/v1/me/email", { token, body: { email } });
  for (let i = 0; i < 3; i++) {
    const token = await join("Again");
    assert.equal((await start(token, "target@example.com")).status, 200);
    await call("DELETE", "/v1/me", { token });
  }
  const token = await join("Again");
  refused(await start(token, "target@example.com"), 429, "too_many_codes");

  // The whole contest stays within Resend's free plan.
  for (let i = 0; i < 87; i++) sqlite.prepare("INSERT INTO email_sends VALUES (?, '', ?)").run(`other ${i}`, clock.now);
  refused(await start(token, "new@example.com"), 429, "too_many_codes");
  clock.now += 86_400_001;
  assert.equal((await start(token, "new@example.com")).status, 200);
});

test("the player is told when a code could not be sent", async context => {
  context.mock.method(console, "error", () => {});
  const { call, join } = startContest(CONTEST, { sendCode: async () => { throw new Error("Resend answered 429"); } });
  refused(await call("POST", "/v1/me/email", { token: await join("No Luck"), body: { email: "a@example.com" } }), 503, "email_unavailable");
  assert.ok(!JSON.stringify(console.error.mock.calls.map(item => item.arguments)).includes("example.com"));
});

test("problems never reveal private details", async context => {
  context.mock.method(console, "error", () => {});
  const { sqlite, call, join } = startContest(CONTEST), token = await join("Unlucky");
  sqlite.exec("DROP TABLE entries");
  assert.deepEqual(await call("GET", "/v1/contest", { token }), { status: 500, error: "server_problem" });
  assert.ok(!JSON.stringify(console.error.mock.calls.map(item => item.arguments)).includes(token));
  refused(await call("GET", "/v1/nothing"), 404, "not_found");
  refused(await call("DELETE", "/v1/contest"), 404, "not_found");
});

// The app reads page.json in its own tests, so both sides agree on every name and type.
test("the page has exactly what the app expects", async () => {
  const { clock, emails, call, join, page, play } = startContest(CONTEST, { sponsor: "Example Co LLC", contact: "contest@example.com" });
  const [ana, ben] = [await join("Ana 1"), await join("Ben 1")];
  await play(ana, 12);
  clock.now += 7 * 86_400_000;
  await play(ben, 8);
  await play(ana, 5, 3);
  await call("POST", "/v1/me/email", { token: ana, body: { email: "ana@example.com" } });
  await call("POST", "/v1/me/email/code", { token: ana, body: { code: emails[0].code } });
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
