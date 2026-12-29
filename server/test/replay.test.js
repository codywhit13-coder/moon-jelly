import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { problemWith, replay } from "../src/replay.js";
import { makeRun } from "./helpers.js";

const run = Array.from({ length: 99 }, (_, i) => makeRun({ week: "2027-01-04", seed: String(i).padStart(16, "0") }, 25)).find(Boolean);

test("a real run is accepted and scores the same", () => {
  assert.equal(problemWith(run), null);
  const result = replay(run);
  assert.equal(result.score, run.score);
  assert.equal(result.gaps, run.gaps);
});

test("the same taps in another reef do not give the same run", () => {
  const others = ["a", "b", "c", "d", "e"].map(digit => replay({ ...run, seed: digit.repeat(16) }));
  assert.ok(others.every(result => result === null || result.score !== run.score));
});

test("broken recordings are refused before they are replayed", () => {
  const last = run.taps.length - 1;
  const broken = {
    ticket: [{ ticket: undefined }, { ticket: "" }, { ticket: "1800000000000" }, { ticket: "-1-0123456789abcdef" }, { ticket: 1800000000000 }],
    seed: [{ seed: 7 }, { seed: "" }, { seed: "0x23456789abcdef" }, { seed: "0123456789ABCDEF" }, { seed: "0123456789abcdef0" }, { seed: ["0123456789abcdef"] }],
    steps: [{ steps: 0 }, { steps: 1e9 }, { steps: Infinity }, { steps: null }],
    score: [{ score: 0 }, { score: -5 }, { score: "9" }, { gaps: 0.5 }],
    taps: [
      { taps: null }, { taps: [] }, { taps: [5, 90] }, { taps: [0, 90, 90] }, { taps: [0, 90, 80] },
      { taps: [0, 1.5] }, { taps: [0, "90"] }, { taps: [...run.taps.slice(0, last), run.steps] },
      { taps: Array.from({ length: 60 }, (_, i) => i * 2) },
    ],
  };
  for (const [problem, changes] of Object.entries(broken))
    for (const change of changes) assert.equal(problemWith({ ...run, ...change }), problem, JSON.stringify(change).slice(0, 80));
  for (const nothing of [null, undefined, 3, "run", []]) assert.equal(problemWith(nothing), "seed");
});

// Written by the Swift tests just before this one. The phone and the server must always agree.
test("runs played by the iPhone app's own rules score exactly the same here", { skip: !process.env.SWIFT_RUNS && !process.env.CI }, () => {
  const recordings = JSON.parse(readFileSync(process.env.SWIFT_RUNS, "utf8"));
  let points = 0, drifting = 0;
  for (const run of recordings) {
    const result = replay(run);
    assert.deepEqual({ score: result?.score, gaps: result?.gaps }, { score: run.score, gaps: run.gaps }, `seed ${run.seed}`);
    // One step more is impossible, because the run ended in a crash.
    assert.equal(replay({ ...run, steps: run.steps + 1 }), null);
    points += run.score; drifting += run.gaps > 60 ? 1 : 0;
  }
  assert.ok(recordings.length >= 300 && points > 3000 && drifting >= 30, `${recordings.length} runs, ${points} points, ${drifting} long ones`);
  console.log(`${recordings.length} Swift runs replayed, ${points} points in all.`);
});
