// Prints how much computing time checking a run needs. Cloudflare's free plan allows 10 ms for each request.
// It uses the runs saved by the Swift tests: SWIFT_RUNS=<file> node test/timing.js
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { problemWith, replay } from "../src/replay.js";

const recordings = JSON.parse(readFileSync(process.env.SWIFT_RUNS, "utf8"));
const time = work => { const start = process.cpuUsage(); work(); const used = process.cpuUsage(start); return (used.user + used.system) / 1000; };

if (process.argv[2]) {
  // A fresh process, like a server that has just started: once cold, then the average of 20 more.
  const { weekSeed, run } = recordings[process.argv[2]], text = JSON.stringify(run), seed = BigInt(weekSeed);
  const check = () => { const copy = JSON.parse(text); if (problemWith(copy) || replay(copy, seed)?.score !== run.score) throw new Error("The replay went wrong"); };
  const cold = time(check), warm = time(() => { for (let i = 0; i < 20; i++) check(); }) / 20;
  console.log(JSON.stringify([cold, warm]));
} else {
  const lines = [];
  for (const wanted of [10, 50, 100, 200, 400]) {
    const index = recordings.reduce((best, { run }, i) => Math.abs(run.gaps - wanted) < Math.abs(recordings[best].run.gaps - wanted) ? i : best, 0);
    const measured = [1, 2, 3, 4, 5].map(() => JSON.parse(execFileSync(process.execPath, [fileURLToPath(import.meta.url), String(index)], { encoding: "utf8" })));
    const middle = part => measured.map(pair => pair[part]).sort((a, b) => a - b)[2].toFixed(1), { run } = recordings[index];
    lines.push(`${run.score} points, ${(run.steps / 7200).toFixed(1)} minutes: ${middle(0)} ms on a cold start, ${middle(1)} ms after that`);
  }
  console.log(lines.join("\n"));
  // Also shown on the run's page on GitHub.
  if (process.env.GITHUB_ACTIONS) console.log(`::notice title=Time to check a run::${lines.join("%0A")}`);
}
