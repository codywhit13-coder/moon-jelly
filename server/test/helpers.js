import { readFileSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";
import { createContest, RULES_VERSION } from "../src/contest.js";
import { nodeDatabase } from "../src/database.js";
import { Game, runSeed } from "../src/rules.js";

export const ADMIN_KEY = "test-admin-key-test-admin-key-test";
const schema = readFileSync(new URL("../schema.sql", import.meta.url), "utf8");

// A contest with its own empty database and a clock the test can move.
export function startContest(time, options = {}) {
  const sqlite = new DatabaseSync(":memory:"), clock = { now: Date.parse(time) }, emails = [];
  sqlite.exec(schema);
  const handle = createContest({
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
  // Plays a real run of at least `points`, waits as long as it took and sends it.
  async function play(token, points, number = 1) {
    const { week } = await page(), run = makeRun(week, number, points);
    clock.now += Math.ceil(run.steps * 1000 / 120);
    return { run, ...await call("POST", "/v1/runs", { token, body: run }) };
  }
  return { sqlite, clock, emails, call, join, page, play };
}

// A simple player that taps whenever the jelly gets low.
export function makeRun(week, number, points) {
  const game = new Game(runSeed(BigInt(`0x${week.seed}`), number));
  let sinceTap = 99;
  while (game.score < points) {
    const isLow = game.jelly.y + game.jelly.velocity * 0.04 < game.reef.nextRock.gapBottom + 27;
    if (game.phase === "ready" || (isLow && sinceTap > 12)) { game.pulse(); sinceTap = 0; }
    sinceTap++;
    if (game.step() === "crash") throw new Error(`The test player crashed at ${game.score}`);
  }
  return { week: week.id, number, taps: game.taps, steps: game.stepsPlayed, score: game.score, gaps: game.reef.gapsPassed };
}
