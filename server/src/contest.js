// The weekly contest. It takes a web request and returns the answer, wherever it is hosted.
import { launchTime, weekAt, weekBefore } from "./calendar.js";
import { isContestName } from "./names.js";
import { problemWith, replay, review } from "./replay.js";
import { hash, makeSecrets, randomCode, randomToken } from "./secrets.js";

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

// Something the player can be told about. The app turns the code into words.
class Refusal extends Error {
  constructor(status, code) { super(code); this.status = status; this.code = code; }
}
const need = (isFine, status, code) => { if (!isFine) throw new Refusal(status, code); };

const answer = (body, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff" },
});

// `db` has one, all and run. `sendCode({ to, code, nickname, prize })` sends an email, and is missing until that is set up.
export function createContest({ db, secret, adminKey, launchDate, prize, sponsor = null, contact = null, sendCode, now = Date.now }) {
  const launchesAt = launchTime(launchDate);
  let secrets;
  const loadSecrets = async () => (secrets ??= await makeSecrets(secret));

  const isContest = week => week.startsAt >= launchesAt;
  const counted = "e.week = ? AND e.is_disqualified = 0 AND p.is_banned = 0";
  const order = "ORDER BY e.score DESC, e.received_at, e.player";

  async function readBody(request) {
    const body = await request.text();
    need(body.length <= MAX_BODY, 413, "too_long");
    try {
      const value = JSON.parse(body);
      need(value && typeof value === "object" && !Array.isArray(value), 400, "bad_request");
      return value;
    } catch (error) {
      if (error instanceof Refusal) throw error;
      throw new Refusal(400, "bad_request");
    }
  }

  const tokenOf = request => request.headers.get("Authorization")?.match(/^Bearer ([0-9a-zA-Z_-]{16,200})$/)?.[1];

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

  // Equal scores rank by which one reached the server first.
  async function standing(week, player) {
    const mine = await db.one(`SELECT e.score, e.received_at FROM entries e JOIN players p ON p.id = e.player WHERE ${counted} AND e.player = ?`, week.id, player.id);
    if (!mine) return { score: null, rank: null };
    const { ahead } = await db.one(
      `SELECT COUNT(*) AS ahead FROM entries e JOIN players p ON p.id = e.player WHERE ${counted}
       AND (e.score > ? OR (e.score = ? AND (e.received_at < ? OR (e.received_at = ? AND e.player < ?))))`,
      week.id, mine.score, mine.score, mine.received_at, mine.received_at, player.id);
    return { score: mine.score, rank: ahead + 1 };
  }

  const lastRun = async (week, player) =>
    (await db.one("SELECT number FROM run_numbers WHERE week = ? AND player = ?", week.id, player.id))?.number ?? 0;

  const publicRow = (row, index, me) => ({ rank: index + 1, nickname: row.nickname, score: row.score, isMe: row.player === me?.id });

  // The player's prize that still has to be claimed or paid.
  const openPrize = (player, time) => db.one(
    `SELECT z.*, c.expires_at FROM prizes z LEFT JOIN email_codes c ON c.player = z.player AND c.week = z.week
     WHERE z.player = ? AND z.paid_at IS NULL AND (z.claimed_at IS NOT NULL OR z.offered_at > ?)
     ORDER BY z.claimed_at IS NOT NULL, z.offered_at LIMIT 1`, player.id, time - CLAIM_TIME);
  async function publicPrize(player, time) {
    const prize = player.is_banned ? null : await openPrize(player, time);
    const state = prize?.claimed_at ? "claimed" : prize?.expires_at > time ? "codeSent" : "offered";
    return prize && { week: prize.week, state, claimBy: prize.offered_at + CLAIM_TIME };
  }

  async function page(request) {
    const time = now(), week = weekAt(time), me = await findPlayer(request);
    const winners = [];
    for (let past = weekBefore(week), i = 0; i < WINNER_WEEKS && isContest(past); past = weekBefore(past), i++) {
      const rows = await top(past, PLACES);
      if (rows.length) winners.push({ week: past.id, top: rows.map((row, index) => publicRow(row, index, me)) });
    }
    return answer({
      now: time, launchesAt, prize, sponsor, contact, rulesVersion: RULES_VERSION, isPractice: !isContest(week),
      week: { ...week, seed: await (await loadSecrets()).weekSeed(week.id) },
      rows: (await top(week, PAGE_LENGTH)).map((row, index) => publicRow(row, index, me)),
      me: me && { nickname: me.nickname, isBanned: Boolean(me.is_banned), ...await standing(week, me), lastRun: await lastRun(week, me), prize: await publicPrize(me, time) },
      winners,
    });
  }

  async function join(request) {
    const { nickname, isEligible, acceptsRules } = await readBody(request);
    // An adult, or a child whose parent agrees. The game never asks which, or how old the player is.
    need(isEligible === true && acceptsRules === RULES_VERSION, 400, "must_accept_rules");
    need(isContestName(nickname), 400, "nickname_not_allowed");
    const token = randomToken();
    const { changes } = await db.run(
      "INSERT INTO players (id, token_hash, nickname, rules_version, joined_at) VALUES (?, ?, ?, ?, ?) ON CONFLICT DO NOTHING",
      crypto.randomUUID(), await hash(token), nickname, RULES_VERSION, now());
    need(changes, 409, "nickname_taken");
    return answer({ token, nickname }, 201);
  }

  async function rename(request) {
    const player = await requirePlayer(request), { nickname } = await readBody(request);
    need(isContestName(nickname), 400, "nickname_not_allowed");
    const { changes } = await db.run(
      "UPDATE players SET nickname = ? WHERE id = ? AND NOT EXISTS (SELECT 1 FROM players WHERE nickname = ? AND id <> ?)",
      nickname, player.id, nickname, player.id);
    need(changes, 409, "nickname_taken");
    return answer({ nickname });
  }

  async function submit(request) {
    const time = now(), player = await requirePlayer(request), run = await readBody(request), week = weekAt(time);
    need(run.week === week.id, 409, "week_is_over");
    const problem = problemWith(run);
    need(!problem, 422, `bad_${problem}`);
    // The run must fit between the start of the week, or joining, and now.
    const available = time - Math.max(week.startsAt, player.joined_at) + TIME_SLACK;
    need(run.steps * 1000 / 120 <= available, 422, "too_fast");

    const seed = BigInt(`0x${await (await loadSecrets()).weekSeed(week.id)}`), result = replay(run, seed);
    need(result && result.score === run.score && result.gaps === run.gaps, 422, "replay_differs");

    const used = await db.run(
      "INSERT INTO run_numbers (week, player, number) VALUES (?, ?, ?) ON CONFLICT (week, player) DO UPDATE SET number = excluded.number WHERE excluded.number > run_numbers.number",
      week.id, player.id, run.number);
    need(used.changes, 409, "already_sent");

    // A score that only equals the player's best keeps the earlier time.
    const recording = JSON.stringify({ number: run.number, steps: run.steps, taps: run.taps, gaps: run.gaps, closePasses: result.closePasses });
    const saved = await db.run(
      `INSERT INTO entries (week, player, score, received_at, run) VALUES (?, ?, ?, ?, ?)
       ON CONFLICT (week, player) DO UPDATE SET score = excluded.score, received_at = excluded.received_at, run = excluded.run
       WHERE excluded.score > entries.score AND entries.is_disqualified = 0`,
      week.id, player.id, result.score, time, recording);
    return answer({ isBest: Boolean(saved.changes), ...await standing(week, player) });
  }

  // MARK: Claiming a prize

  // Only an adult can claim: the winner's parent or guardian, or a winner who is an adult. Nobody else is ever
  // asked for an email address.
  async function startClaim(request) {
    const time = now(), player = await requirePlayer(request), { email, isAdult } = await readBody(request);
    const prizeToClaim = await openPrize(player, time);
    need(prizeToClaim && !prizeToClaim.claimed_at, 403, "no_prize");
    need(isAdult === true, 400, "adult_must_claim");
    const address = typeof email === "string" ? email.trim().toLowerCase() : "";
    need(address.length <= 254 && /^[^\s@<>"',;]+@[^\s@<>"',;]+\.[^\s@<>"',;]{2,}$/.test(address), 400, "email_not_valid");
    need(sendCode, 503, "email_unavailable");
    const { emailHash, codeHash, encrypt } = await loadSecrets(), address_hash = await emailHash(address);

    await forgetOldCodes(time);
    const sent = await db.one(
      `SELECT COUNT(*) AS everyone, COALESCE(SUM(email_hash = ? OR player = ?), 0) AS today,
       COALESCE(SUM((email_hash = ? OR player = ?) AND sent_at > ?), 0) AS recent FROM email_sends`,
      address_hash, player.id, address_hash, player.id, time - HOUR);
    need(sent.recent < CODES_AN_HOUR && sent.today < CODES_A_DAY && sent.everyone < ALL_CODES_A_DAY, 429, "too_many_codes");

    const code = randomCode();
    await db.run("INSERT INTO email_sends (email_hash, player, sent_at) VALUES (?, ?, ?)", address_hash, player.id, time);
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
    const time = now(), player = await requirePlayer(request), { code } = await readBody(request);
    // Counting the try first means many guesses at once cannot get around the limit.
    const { changes } = await db.run(
      "UPDATE email_codes SET tries = tries + 1 WHERE player = ? AND tries < ? AND expires_at > ?", player.id, CODE_TRIES, time);
    need(changes, 410, "code_expired");
    const saved = await db.one("SELECT week, email, code_hash FROM email_codes WHERE player = ?", player.id);
    need(saved.code_hash === await (await loadSecrets()).codeHash(player.id, String(code)), 400, "code_is_wrong");
    await db.run("DELETE FROM email_codes WHERE player = ?", player.id);
    const claimed = await db.run(
      "UPDATE prizes SET claimed_at = ?, email = ? WHERE week = ? AND player = ? AND claimed_at IS NULL AND offered_at > ?",
      time, saved.email, saved.week, player.id, time - CLAIM_TIME);
    need(claimed.changes, 403, "no_prize");
    return answer({ state: "claimed" });
  }

  // An address that was never confirmed goes with its code.
  async function forgetOldCodes(time) {
    await db.run("DELETE FROM email_codes WHERE expires_at < ?", time);
    await db.run("DELETE FROM email_sends WHERE sent_at < ?", time - DAY);
  }

  // Removes everything about the player, including old scores. What stays for a day is a scrambled record that
  // a code was sent, without the player. Otherwise leaving and joining again would get around the limits.
  async function leave(request) {
    const player = await findPlayer(request);
    need(player, 401, "not_joined");
    await db.run("UPDATE email_sends SET player = '' WHERE player = ?", player.id);
    for (const table of ["entries", "run_numbers", "email_codes", "prizes"]) await db.run(`DELETE FROM ${table} WHERE player = ?`, player.id);
    await db.run("DELETE FROM players WHERE id = ?", player.id);
    return answer({ removed: true });
  }

  // MARK: For the organizer

  async function requireAdmin(request) {
    const key = tokenOf(request);
    // Comparing hashes gives away nothing about the real key.
    need(adminKey?.length >= 32 && key && await hash(key) === await hash(adminKey), 404, "not_found");
  }

  // The first three of a week, with what is needed to check the winner and pay their parent.
  async function results(request, url) {
    await requireAdmin(request);
    const time = now();
    await forgetOldCodes(time);
    const week = url.searchParams.get("week") ?? weekBefore(weekAt(time)).id;
    const rows = await db.all(
      `SELECT e.player, e.score, e.received_at, e.run, p.nickname, p.joined_at, z.offered_at, z.claimed_at, z.paid_at, z.email
       FROM entries e JOIN players p ON p.id = e.player LEFT JOIN prizes z ON z.week = e.week AND z.player = e.player
       WHERE ${counted} ${order} LIMIT ?`, week, PLACES);
    const { decrypt } = await loadSecrets(), places = [], day = value => value && new Date(value).toISOString();
    for (const [index, row] of rows.entries()) {
      const run = JSON.parse(row.run);
      places.push({
        rank: index + 1, player: row.player, nickname: row.nickname, score: row.score,
        receivedAt: day(row.received_at), joinedAt: day(row.joined_at),
        prize: row.offered_at && {
          claimBy: day(row.offered_at + CLAIM_TIME), claimedAt: day(row.claimed_at), paidAt: day(row.paid_at),
          email: row.email && await decrypt(row.email),
        },
        review: { ...review(run), gaps: run.gaps, closePasses: run.closePasses },
      });
    }
    return answer({ week, isContest: weekAt(launchesAt).id <= week, places });
  }

  // Tells a player in the game that they won. The organizer does this after checking the run, and again with the
  // next player if nobody claims the prize in time.
  async function offer(request) {
    await requireAdmin(request);
    const time = now(), { week: id, player } = await readBody(request);
    const isOver = typeof id === "string" && id >= weekAt(launchesAt).id && id < weekAt(time).id;
    need(isOver && (await top({ id }, PLACES)).some(row => row.player === player), 400, "not_a_winner");
    const { changes } = await db.run(
      `INSERT INTO prizes (week, player, offered_at) SELECT ?, ?, ?
       WHERE NOT EXISTS (SELECT 1 FROM prizes WHERE week = ? AND (claimed_at IS NOT NULL OR offered_at > ?))
       ON CONFLICT (week, player) DO UPDATE SET offered_at = excluded.offered_at`, id, player, time, id, time - CLAIM_TIME);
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

  // With a week, only that score is removed. Without one, the player is banned.
  async function disqualify(request) {
    await requireAdmin(request);
    const { player, week } = await readBody(request);
    need(typeof player === "string" && (week === undefined || typeof week === "string"), 400, "bad_request");
    const { changes } = week === undefined
      ? await db.run("UPDATE players SET is_banned = 1 WHERE id = ?", player)
      : await db.run("UPDATE entries SET is_disqualified = 1 WHERE player = ? AND week = ?", player, week);
    need(changes, 404, "not_found");
    await db.run("DELETE FROM prizes WHERE player = ? AND paid_at IS NULL AND (? IS NULL OR week = ?)", player, week ?? null, week ?? null);
    return answer({ disqualified: true });
  }

  const routes = {
    "GET /v1/contest": page,
    "POST /v1/join": join,
    "PATCH /v1/me": rename,
    "DELETE /v1/me": leave,
    "POST /v1/me/claim": startClaim,
    "POST /v1/me/claim/code": finishClaim,
    "POST /v1/runs": submit,
    "GET /v1/admin/results": results,
    "POST /v1/admin/offer": offer,
    "POST /v1/admin/paid": paid,
    "POST /v1/admin/disqualify": disqualify,
  };

  return async function handle(request) {
    const url = new URL(request.url), route = routes[`${request.method} ${url.pathname}`];
    try {
      need(route, 404, "not_found");
      return await route(request, url);
    } catch (error) {
      if (error instanceof Refusal) return answer({ error: error.code }, error.status);
      // Never says why, because the reason could include private details.
      console.error("Contest request failed:", request.method, url.pathname, error?.name);
      return answer({ error: "server_problem" }, 500);
    }
  };
}
