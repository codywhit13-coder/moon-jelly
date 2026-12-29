import { readFileSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";
import { createContest, RULES_VERSION } from "../src/contest.js";
import { nodeDatabase } from "../src/database.js";
import { Game } from "../src/rules.js";

export const ADMIN_KEY = "test-admin-key-test-admin-key-test";
const schema = readFileSync(new URL("../schema.sql", import.meta.url), "utf8");

// A contest with its own empty database and a clock the test can move.
export function startContest(time, options = {}) {
  const sqlite = new DatabaseSync(":memory:"), clock = { now: Date.parse(time) }, emails = [];
  sqlite.exec(schema);
  const { handle, tidy } = createContest({
    db: nodeDatabase(sqlite), secret: "test-secret-test-secret-test-secret", adminKey: ADMIN_KEY,
    launchDate: "2027-01-04", prize: "$10", now: () => clock.now, sendCode: async email => { emails.push(email); }, ...options,
  });
  async function call(method, path, { token, body } = {}) {
    const response = await handle(new Request(`https://contest.test${path}`, {
      method, headers: token ? { Authorization: `Bearer ${token}` } : {},
      body: body === undefined ? undefined : typeof body === "string" ? body : JSON.stringify(body),
    }));
    return { status: response.status, ...await response.json() };
  }
  const join = async nickname => (await call("POST", "/v1/join", { body: { nickname, isEligible: true, acceptsRules: RULES_VERSION } })).token;
  const page = token => call("GET", "/v1/contest", { token });
  const start = token => call("POST", "/v1/runs/start", { token });
  const send = (token, body) => call("POST", "/v1/runs", { token, body });
  // Asks for reefs until the test player gets exactly that many points in one, without waiting or sending it.
  async function plan(token, points) {
    for (let i = 0; i < 200; i++) {
      const open = await start(token), run = makeRun(open, points);
      if (run) return run;
    }
    throw new Error(`The test player never got ${points} points`);
  }
  // Plays a real run, waits as long as it took and sends it.
  async function play(token, points) {
    const run = await plan(token, points);
    clock.now += Math.ceil(run.steps * 1000 / 120);
    return { run, ...await send(token, run) };
  }
  return { handle, tidy, sqlite, clock, emails, call, join, page, start, send, plan, play };
}

// A simple player that taps whenever the jelly gets low. Returns null if it crashes early or misses the exact score.
export function makeRun({ week, seed, ticket = "1800000000000-0123456789abcdef" }, points) {
  const game = new Game(BigInt(`0x${seed}`));
  let sinceTap = 99;
  while (game.score < points) {
    const isLow = game.jelly.y + game.jelly.velocity * 0.04 < game.reef.nextRock.gapBottom + 27;
    if (game.phase === "ready" || (isLow && sinceTap > 12)) { game.pulse(); sinceTap = 0; }
    sinceTap++;
    if (game.step() === "crash") return null;
  }
  return game.score === points ? { week, seed, ticket, taps: game.taps, steps: game.stepsPlayed, score: game.score, gaps: game.reef.gapsPassed } : null;
}
