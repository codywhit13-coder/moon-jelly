import { Config, Game } from "./rules.js";

// An hour is far longer than anyone has played, and keeps the work for one request small.
export const MAX_STEPS = 60 * 60 * 120;
// Faster than two thumbs can tap.
const MAX_TAPS_A_SECOND = 25;

const isWhole = (value, low, high) => Number.isInteger(value) && value >= low && value <= high;

// Says what is wrong with a recording, or returns null if it could be real.
export function problemWith(run) {
  if (typeof run?.seed !== "string" || !/^[0-9a-f]{16}$/.test(run.seed)) return "seed";
  if (typeof run.ticket !== "string" || !/^\d{13}-[0-9a-f]{16}$/.test(run.ticket)) return "ticket";
  if (!isWhole(run.steps, 1, MAX_STEPS)) return "steps";
  if (!isWhole(run.score, 1, MAX_STEPS) || !isWhole(run.gaps, 1, MAX_STEPS)) return "score";
  const { taps } = run;
  if (!Array.isArray(taps) || taps[0] !== 0 || taps.length > run.steps) return "taps";
  for (let i = 0; i < taps.length; i++) {
    if (!isWhole(taps[i], 0, run.steps - 1) || (i && taps[i] <= taps[i - 1])) return "taps";
    if (i >= MAX_TAPS_A_SECOND && taps[i] - taps[i - MAX_TAPS_A_SECOND] < 1 / Config.timestep) return "taps";
  }
  return null;
}

// Plays a recording from the start. Returns null if it could not have gone on for as long as it says.
export function replay(run) {
  const game = new Game(BigInt(`0x${run.seed}`));
  let next = 0, closePasses = 0;
  for (let step = 0; step < run.steps; step++) {
    if (run.taps[next] === step) { game.pulse(); next++; }
    const event = game.step();
    if (event === "closeShave") closePasses++;
    if (event === "crash" && step !== run.steps - 1) return null;
  }
  return { score: game.score, gaps: game.reef.gapsPassed, closePasses };
}

// Numbers that help a person decide whether a winner was a bot. People never tap with a perfect rhythm.
export function review(run) {
  const counts = new Map(), seconds = run.steps * Config.timestep;
  for (let i = 1; i < run.taps.length; i++) { const wait = run.taps[i] - run.taps[i - 1]; counts.set(wait, (counts.get(wait) ?? 0) + 1); }
  return {
    seconds: Math.round(seconds), taps: run.taps.length, tapsPerSecond: Number((run.taps.length / seconds).toFixed(2)),
    mostRepeatedWait: run.taps.length > 1 ? Number((Math.max(...counts.values()) / (run.taps.length - 1)).toFixed(2)) : 0,
  };
}
