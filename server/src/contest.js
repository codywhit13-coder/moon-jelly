// The weekly contest. It takes a web request and returns the answer, wherever it is hosted.
import { launchTime, weekAt, weekBefore } from "./calendar.js";
import { isContestName } from "./names.js";
import { problemWith, replay, review } from "./replay.js";
import { hash, makeSecrets, randomCode, randomTicket, randomToken } from "./secrets.js";

export const RULES_VERSION = "1";
const PAGE_LENGTH = 25, WINNER_WEEKS = 4, PLACES = 3;
const MAX_BODY = 200_000;
const MINUTE = 60_000, HOUR = 60 * MINUTE, DAY = 24 * HOUR;
// How long the winner's parent has to claim the prize. The official rules say so too.
const CLAIM_TIME = 14 * DAY;
const CODE_LIFE = 15 * MINUTE, CODE_TRIES = 5;
const CODES_AN_HOUR = 3, CODES_A_DAY = 5;
// Resend's free plan sends 100 emails a day and 3,000 a month, and the sponsor's website uses a few of them.
const ALL_CODES_A_DAY = 90;
// Clocks and connections are never perfect.
const TIME_SLACK = 5_000;
// Each run gets its own reef just before it starts. It has to start soon and arrive soon after it ends, so nobody can
// practice a reef or work out the best taps for days. The second time begins when the reef is given, so at least
// 20 minutes are left for pauses and a lost connection. The official rules say so too.
const START_WITHIN = 10 * MINUTE, FINISH_WITHIN = 30 * MINUTE;
// Runs sent in the last second of a week are saved by then.
const SETTLING_TIME = 10 * MINUTE;
// How old the shared part of the page can be, and the number of players with each score.
const PAGE_LIFE = 15_000, COUNTS_LIFE = 5 * MINUTE;
// Keeps the names and the database's free allowance from being used up in one day.
const JOINS_A_DAY = 5_000;
// Entries that never got a score are removed, so their names can be used again.
const UNUSED_ENTRY_LIFE = 7 * DAY;
const RENAME_WAIT = 10 * MINUTE;

// Something the player can be told about. The app turns the code into words.
class Refusal extends Error {
  constructor(status, code) { super(code); this.status = status; this.code = code; }
}
const need = (isFine, status, code) => { if (!isFine) throw new Refusal(status, code); };

const answer = (body, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff" },
});

// `db` has one, all and run. `sendCode({ to, code, nickname, prize })` sends an email, and is missing until that is set up.
// `allow(limit, key)` says whether a request stays within one of the limits in wrangler.toml.
export function createContest({ db, secret, adminKey, launchDate, prize, sponsor = null, contact = null, sendCode, allow = async () => true, now = Date.now }) {
  const launchesAt = launchTime(launchDate);
  let secrets;
  const loadSecrets = async () => (secrets ??= await makeSecrets(secret));

  const isContest = week => week.startsAt >= launchesAt;
  const counted = "e.week = ? AND e.is_disqualified = 0";
  const order = "ORDER BY e.score DESC, e.received_at, e.player";

  async function readText(request) {
    need(Number(request.headers.get("Content-Length") ?? 0) <= MAX_BODY, 413, "too_long");
    const decoder = new TextDecoder();
    let text = "", length = 0;
    // Stops as soon as there is too much, instead of keeping it all in memory.
    for await (const part of request.body ?? []) {
      length += part.length;
      need(length <= MAX_BODY, 413, "too_long");
      text += decoder.decode(part, { stream: true });
    }
    return text + decoder.decode();
  }
  // A body can arrive slowly. Always read the clock after it, or a run could be finished after the deadline.
  async function readBody(request) {
    const body = await readText(request);
    let value;
    try { value = JSON.parse(body); } catch { throw new Refusal(400, "bad_request"); }
    need(value && typeof value === "object" && !Array.isArray(value), 400, "bad_request");
    return value;
  }

  // One connection can have billions of IPv6 addresses. They all share the first four groups.
  function addressOf(request) {
    const address = request.headers.get("CF-Connecting-IP") ?? "unknown";
    if (!address.includes(":")) return address;
    return [...address.split("::")[0].split(":"), "0", "0", "0", "0"].slice(0, 4).join(":");
  }
  const tokenOf = request => request.headers.get("Authorization")?.match(/^Bearer ([0-9a-zA-Z_+/=-]{16,200})$/)?.[1];

  async function findPlayer(request) {
    const token = tokenOf(request);
    return token ? db.one("SELECT * FROM players WHERE token_hash = ?", await hash(token)) : null;
  }
  async function requirePlayer(request) {
    const player = await findPlayer(request);
    need(player, 401, "not_joined");
    need(!player.is_banned, 403, "banned");
    return player;
  }

  const top = (week, count) => db.all(
    `SELECT e.player, e.score, p.nickname FROM entries e JOIN players p ON p.id = e.player WHERE ${counted} ${order} LIMIT ?`, week.id, count);

  // How many players have each score. Reading it now and then costs far less than counting for every request.
  let counts;
  async function scoreCounts(week, time) {
    if (counts?.week === week.id && time - counts.readAt < COUNTS_LIFE) return counts.scores;
    const scores = await db.all(`SELECT e.score, COUNT(*) AS players FROM entries e WHERE ${counted} GROUP BY e.score`, week.id);
    counts = { week: week.id, readAt: time, scores };
    return scores;
  }

  // The players on the page have their exact rank. Further down, equal scores share one that can be a few minutes old.
  async function standing(week, player, rows, time) {
    const mine = await db.one("SELECT score FROM entries WHERE week = ? AND player = ? AND is_disqualified = 0", week.id, player.id);
    if (!mine) return { score: null, rank: null };
    const place = rows.findIndex(row => row.player === player.id);
    if (place >= 0) return { score: mine.score, rank: place + 1 };
    // The rows can be a few seconds older than the score. A good one belongs among them already.
    if (rows.length < PAGE_LENGTH || mine.score > rows.at(-1).score) return { score: mine.score, rank: 1 + rows.filter(row => row.score >= mine.score).length };
    const ahead = (await scoreCounts(week, time)).reduce((sum, { score, players }) => score > mine.score ? sum + players : sum, 0);
    return { score: mine.score, rank: Math.max(rows.length, ahead) + 1 };
  }

  const publicRow = (row, index, me) => ({ rank: index + 1, nickname: row.nickname, score: row.score, isMe: row.player === me?.id });

  // The player's prize that still has to be claimed or paid.
  const openPrize = (player, time) => db.one(
    `SELECT z.*, c.expires_at FROM prizes z LEFT JOIN email_codes c ON c.player = z.player AND c.week = z.week AND c.tries < ${CODE_TRIES}
     WHERE z.player = ? AND z.paid_at IS NULL AND (z.claimed_at IS NOT NULL OR z.offered_at > ?)
     ORDER BY z.claimed_at IS NOT NULL, z.offered_at LIMIT 1`, player.id, time - CLAIM_TIME);
  async function publicPrize(player, time) {
    const prize = player.is_banned ? null : await openPrize(player, time);
    const state = prize?.claimed_at ? "claimed" : prize?.expires_at > time ? "codeSent" : "offered";
    return prize && { week: prize.week, state, claimBy: prize.offered_at + CLAIM_TIME };
  }

  // The same for everyone, so it is only read again when it is old or has changed.
  let shared;
  async function sharedPage(week, time) {
    if (shared?.week === week.id && time - shared.readAt < PAGE_LIFE) return shared;
    const winners = [];
    for (let past = weekBefore(week), i = 0; i < WINNER_WEEKS && isContest(past); past = weekBefore(past), i++) {
      const places = await top(past, PLACES);
      if (places.length) winners.push({ week: past.id, places });
    }
    return shared = { week: week.id, readAt: time, rows: await top(week, PAGE_LENGTH), winners };
  }

  async function page(request) {
    const me = await findPlayer(request), time = now(), week = weekAt(time), { rows, winners } = await sharedPage(week, time);
    const show = list => list.map((row, index) => publicRow(row, index, me));
    return answer({
      now: time, launchesAt, prize, sponsor, contact, rulesVersion: RULES_VERSION, isPractice: !isContest(week), week,
      rows: show(rows),
      me: me && { nickname: me.nickname, isBanned: Boolean(me.is_banned), ...await standing(week, me, rows, time), prize: await publicPrize(me, time) },
      winners: winners.map(({ week: id, places }) => ({ week: id, top: show(places) })),
    });
  }

  async function join(request) {
    need(await allow("JOINS", addressOf(request)), 429, "too_busy");
    const { nickname, isEligible, acceptsRules } = await readBody(request);
    // An adult, or a child whose parent agrees. The game never asks which, or how old the player is.
    need(isEligible === true && acceptsRules === RULES_VERSION, 400, "must_accept_rules");
    need(isContestName(nickname), 400, "nickname_not_allowed");
    const token = randomToken(), token_hash = await hash(token), time = now(), day = Math.floor(time / DAY);
    // Only people who really joined are counted, so asking for taken names does not use up the day.
    const [{ changes }] = await db.batch([
      [`INSERT INTO players (id, token_hash, nickname, rules_version, joined_at) SELECT ?, ?, ?, ?, ?
        WHERE NOT EXISTS (SELECT 1 FROM join_days WHERE day = ? AND joins >= ?) ON CONFLICT DO NOTHING`,
      crypto.randomUUID(), token_hash, nickname, RULES_VERSION, time, day, JOINS_A_DAY],
      [`INSERT INTO join_days (day, joins) SELECT ?, 1 WHERE EXISTS (SELECT 1 FROM players WHERE token_hash = ?)
        ON CONFLICT (day) DO UPDATE SET joins = joins + 1`, day, token_hash],
    ]);
    if (!changes) {
      const isTaken = await db.one("SELECT 1 AS found FROM players WHERE nickname = ?", nickname);
      throw isTaken ? new Refusal(409, "nickname_taken") : new Refusal(429, "full_today");
    }
    return answer({ token, nickname }, 201);
  }

  async function rename(request) {
    const player = await requirePlayer(request), { nickname } = await readBody(request);
    need(isContestName(nickname), 400, "nickname_not_allowed");
    if (nickname === player.nickname) return answer({ nickname });
    const time = now();
    need(player.renamed_at <= time - RENAME_WAIT, 429, "renamed_recently");
    const { changes } = await db.run(
      "UPDATE players SET nickname = ?, renamed_at = ? WHERE id = ? AND renamed_at = ? AND NOT EXISTS (SELECT 1 FROM players WHERE nickname = ?)",
      nickname, time, player.id, player.renamed_at, nickname);
    need(changes, 409, "nickname_taken");
    shared = undefined;
    return answer({ nickname });
  }

  // MARK: Runs

  // Gives the player a reef that nobody has seen before. The app asks for the next one while a run is being played.
  // Nothing is saved. The reef is made from the ticket, the player and the server's secret, so the server can make it
  // again when the run arrives, and nobody can make up a ticket or use another player's.
  async function startRun(request) {
    const player = await requirePlayer(request);
    need(await allow("RUNS", player.id), 429, "too_busy");
    const time = now(), week = weekAt(time), ticket = randomTicket(time);
    return answer({ week: week.id, seed: await (await loadSecrets()).reefSeed(player.id, ticket), ticket, startBy: Math.min(time + START_WITHIN, week.endsAt) }, 201);
  }

  async function submit(request) {
    const run = await readBody(request), player = await requirePlayer(request), problem = problemWith(run);
    need(!problem, 422, `bad_${problem}`);
    need(await allow("RUNS", player.id), 429, "too_busy");
    need(run.seed === await (await loadSecrets()).reefSeed(player.id, run.ticket), 422, "not_your_reef");
    const time = now(), week = weekAt(time), givenAt = Number(run.ticket.split("-")[0]);
    const length = run.steps * 1000 / 120, passed = time - givenAt;
    need(weekAt(givenAt).id === week.id, 409, "week_is_over");
    need(length <= passed + TIME_SLACK, 422, "too_fast");
    need(passed <= length + FINISH_WITHIN, 409, "too_late");
    // Only a better run changes anything, so sending one twice is harmless. An equal score keeps the earlier time.
    const mine = await db.one("SELECT score FROM entries WHERE week = ? AND player = ?", week.id, player.id);
    if (mine?.score >= run.score) return answer({ isBest: false });
    const result = replay(run);
    need(result && result.score === run.score && result.gaps === run.gaps, 422, "replay_differs");

    const recording = JSON.stringify({ seed: run.seed, steps: run.steps, taps: run.taps, gaps: run.gaps, closePasses: result.closePasses, spareSeconds: Math.round((passed - length) / 1000) });
    // The player may have left or been banned a moment ago.
    const { changes } = await db.run(
      `INSERT INTO entries (week, player, score, received_at, run)
       SELECT ?, id, ?, ?, ? FROM players WHERE id = ? AND is_banned = 0
       ON CONFLICT (week, player) DO UPDATE SET score = excluded.score, received_at = excluded.received_at, run = excluded.run
       WHERE excluded.score > entries.score AND entries.is_disqualified = 0`,
      week.id, result.score, time, recording, player.id);
    if (changes) shared = undefined;
    return answer({ isBest: Boolean(changes) });
  }

  // MARK: Claiming a prize

  // Only an adult can claim: the winner's parent or guardian, or a winner who is an adult. Nobody else is ever
  // asked for an email address.
  async function startClaim(request) {
    const { email, isAdult } = await readBody(request), player = await requirePlayer(request), time = now();
    const prizeToClaim = await openPrize(player, time);
    need(prizeToClaim && !prizeToClaim.claimed_at, 403, "no_prize");
    need(isAdult === true, 400, "adult_must_claim");
    const address = typeof email === "string" ? email.trim().toLowerCase() : "";
    need(address.length <= 254 && /^[^\s@<>"',;]+@[^\s@<>"',;]+\.[^\s@<>"',;]{2,}$/.test(address), 400, "email_not_valid");
    need(sendCode, 503, "email_unavailable");
    const { emailHash, codeHash, encrypt } = await loadSecrets(), address_hash = await emailHash(address);

    await forgetOldCodes(time);
    // Counting and adding in one step, so many requests at once cannot get around the limits.
    const mine = "FROM email_sends WHERE (email_hash = ? OR player = ?) AND sent_at > ?";
    const { changes } = await db.run(
      `INSERT INTO email_sends (email_hash, player, sent_at) SELECT ?, ?, ?
       WHERE (SELECT COUNT(*) ${mine}) < ? AND (SELECT COUNT(*) ${mine}) < ? AND (SELECT COUNT(*) FROM email_sends) < ?`,
      address_hash, player.id, time, address_hash, player.id, time - HOUR, CODES_AN_HOUR,
      address_hash, player.id, time - DAY, CODES_A_DAY, ALL_CODES_A_DAY);
    need(changes, 429, "too_many_codes");

    const code = randomCode();
    await db.run(
      `INSERT INTO email_codes (player, week, email, code_hash, expires_at, tries) VALUES (?, ?, ?, ?, ?, 0)
       ON CONFLICT (player) DO UPDATE SET week = excluded.week, email = excluded.email, code_hash = excluded.code_hash, expires_at = excluded.expires_at, tries = 0`,
      player.id, prizeToClaim.week, await encrypt(address), await codeHash(player.id, code), time + CODE_LIFE);
    try {
      await sendCode({ to: address, code, nickname: player.nickname, prize });
    } catch (error) {
      console.error("A code could not be sent:", error?.message);
      await db.run("DELETE FROM email_codes WHERE player = ?", player.id);
      throw new Refusal(503, "email_unavailable");
    }
    return answer({ state: "codeSent" });
  }

  async function finishClaim(request) {
    const { code } = await readBody(request), player = await requirePlayer(request), time = now();
    // Counting the try first means many guesses at once cannot get around the limit.
    const { changes } = await db.run(
      "UPDATE email_codes SET tries = tries + 1 WHERE player = ? AND tries < ? AND expires_at > ?", player.id, CODE_TRIES, time);
    need(changes, 410, "code_expired");
    const saved = await db.one("SELECT week, email, code_hash, tries FROM email_codes WHERE player = ?", player.id);
    need(saved.code_hash === await (await loadSecrets()).codeHash(player.id, String(code)), ...saved.tries < CODE_TRIES ? [400, "code_is_wrong"] : [410, "code_expired"]);
    await db.run("DELETE FROM email_codes WHERE player = ?", player.id);
    const claimed = await db.run(
      `UPDATE prizes SET claimed_at = ?, email = ? WHERE week = ? AND player = ? AND claimed_at IS NULL AND offered_at > ?
       AND NOT EXISTS (SELECT 1 FROM prizes WHERE week = ? AND claimed_at IS NOT NULL)`,
      time, saved.email, saved.week, player.id, time - CLAIM_TIME, saved.week);
    need(claimed.changes, 403, "no_prize");
    return answer({ state: "claimed" });
  }

  // An address that was never confirmed goes with its code.
  async function forgetOldCodes(time) {
    await db.run("DELETE FROM email_codes WHERE expires_at < ?", time);
    await db.run("DELETE FROM email_sends WHERE sent_at < ?", time - DAY);
  }

  // Removes everything about the player, including old scores. Two things stay. A claimed prize keeps its made-up name,
  // or the same week could be paid twice, and its address until it is paid. For a day there is also a scrambled record
  // that a code was sent, without the player. Otherwise leaving and joining again would get around the limits.
  async function leave(request) {
    const player = await findPlayer(request);
    need(player, 401, "not_joined");
    await db.batch([
      ["UPDATE email_sends SET player = '' WHERE player = ?", player.id],
      ["DELETE FROM prizes WHERE player = ? AND claimed_at IS NULL", player.id],
      ...["entries", "email_codes"].map(table => [`DELETE FROM ${table} WHERE player = ?`, player.id]),
      ["DELETE FROM players WHERE id = ?", player.id],
    ]);
    shared = undefined;
    return answer({ removed: true });
  }

  // MARK: For the organizer

  async function requireAdmin(request) {
    const key = tokenOf(request);
    // Comparing hashes gives away nothing about the real key.
    need(adminKey?.length >= 32 && key && await hash(key) === await hash(adminKey), 404, "not_found");
  }

  // The first three of a week, with what is needed to check the winner, and every prize offered for that week.
  // The seed and the taps are enough to watch the run again.
  async function results(request, url) {
    await requireAdmin(request);
    const week = url.searchParams.get("week") ?? weekBefore(weekAt(now())).id;
    const { decrypt } = await loadSecrets(), day = value => value && new Date(value).toISOString();
    const rows = await db.all(
      `SELECT e.player, e.score, e.received_at, e.run, p.nickname, p.joined_at
       FROM entries e JOIN players p ON p.id = e.player WHERE ${counted} ${order} LIMIT ?`, week, PLACES);
    const places = rows.map((row, index) => {
      const run = JSON.parse(row.run), { closePasses, gaps, spareSeconds, seed, steps, taps } = run;
      return {
        rank: index + 1, player: row.player, nickname: row.nickname, score: row.score,
        receivedAt: day(row.received_at), joinedAt: day(row.joined_at),
        review: { ...review(run), gaps, closePasses, spareSeconds }, run: { seed, steps, taps },
      };
    });
    const prizes = [];
    for (const prize of await db.all("SELECT * FROM prizes WHERE week = ? ORDER BY offered_at", week)) prizes.push({
      player: prize.player, nickname: prize.nickname, offeredAt: day(prize.offered_at), claimBy: day(prize.offered_at + CLAIM_TIME),
      claimedAt: day(prize.claimed_at), paidAt: day(prize.paid_at), email: prize.email && await decrypt(prize.email),
    });
    return answer({ week, isContest: weekAt(launchesAt).id <= week, places, prizes });
  }

  // Runs once a day.
  async function tidy() {
    const time = now();
    await forgetOldCodes(time);
    await db.run("DELETE FROM join_days WHERE day < ?", Math.floor(time / DAY));
    await db.run(
      `DELETE FROM players WHERE joined_at < ? AND is_banned = 0 AND id NOT IN (SELECT player FROM entries)
       AND id NOT IN (SELECT player FROM prizes)`, time - UNUSED_ENTRY_LIFE);
  }

  // Tells a player in the game that they won. The organizer does this after checking the run, and again with the
  // next player if nobody claims the prize in time.
  async function offer(request) {
    await requireAdmin(request);
    const { week: id, player } = await readBody(request), time = now();
    const isOver = typeof id === "string" && id >= weekAt(launchesAt).id && id < weekAt(time - SETTLING_TIME).id;
    const winner = isOver && (await top({ id }, PLACES)).find(row => row.player === player);
    need(winner, 400, "not_a_winner");
    const { changes } = await db.run(
      `INSERT INTO prizes (week, player, nickname, offered_at) SELECT ?, ?, ?, ?
       WHERE NOT EXISTS (SELECT 1 FROM prizes WHERE week = ? AND (claimed_at IS NOT NULL OR offered_at > ?))
       ON CONFLICT (week, player) DO UPDATE SET offered_at = excluded.offered_at`, id, player, winner.nickname, time, id, time - CLAIM_TIME);
    need(changes, 409, "already_offered");
    return answer({ claimBy: new Date(time + CLAIM_TIME).toISOString() });
  }

  // Once the prize has been paid, the address is no longer needed.
  async function paid(request) {
    await requireAdmin(request);
    const { week, player } = await readBody(request);
    need(typeof player === "string" && typeof week === "string", 400, "bad_request");
    const { changes } = await db.run(
      "UPDATE prizes SET paid_at = ?, email = NULL WHERE week = ? AND player = ? AND claimed_at IS NOT NULL AND paid_at IS NULL", now(), week, player);
    need(changes, 404, "not_found");
    return answer({ paid: true });
  }

  // With a week, only that score is removed. Without one, the player is banned and all their scores are removed.
  async function disqualify(request) {
    await requireAdmin(request);
    const { player, week } = await readBody(request);
    need(typeof player === "string" && (week === undefined || typeof week === "string"), 400, "bad_request");
    const [where, ...values] = week === undefined ? ["player = ?", player] : ["player = ? AND week = ?", player, week];
    const statements = [
      [`UPDATE entries SET is_disqualified = 1 WHERE ${where}`, ...values],
      [`DELETE FROM email_codes WHERE ${where}`, ...values],
      [`DELETE FROM prizes WHERE paid_at IS NULL AND ${where}`, ...values],
    ];
    if (week === undefined) statements.unshift(["UPDATE players SET is_banned = 1 WHERE id = ?", player]);
    const [found] = await db.batch(statements);
    need(found.changes, 404, "not_found");
    shared = undefined;
    return answer({ disqualified: true });
  }

  const routes = {
    "GET /v1/contest": page,
    "POST /v1/join": join,
    "PATCH /v1/me": rename,
    "DELETE /v1/me": leave,
    "POST /v1/me/claim": startClaim,
    "POST /v1/me/claim/code": finishClaim,
    "POST /v1/runs/start": startRun,
    "POST /v1/runs": submit,
    "GET /v1/admin/results": results,
    "POST /v1/admin/offer": offer,
    "POST /v1/admin/paid": paid,
    "POST /v1/admin/disqualify": disqualify,
  };

  async function handle(request) {
    const url = new URL(request.url), route = routes[`${request.method} ${url.pathname}`];
    try {
      need(route, 404, "not_found");
      need(await allow("REQUESTS", addressOf(request)), 429, "too_busy");
      return await route(request, url);
    } catch (error) {
      if (error instanceof Refusal) return answer({ error: error.code }, error.status);
      // Never says why, because the reason could include private details.
      console.error("Contest request failed:", request.method, url.pathname, error?.name);
      return answer({ error: "server_problem" }, 500);
    }
  }
  return { handle, tidy };
}
