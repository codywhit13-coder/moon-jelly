// Prints how much computing time checking a run needs. Cloudflare's free plan allows 10 ms for each request.
import { problemWith, replay } from "../src/replay.js";
import { makeRun } from "./helpers.js";

const week = { id: "2027-01-04", seed: "0123456789abcdef" }, seed = 0x0123456789abcdefn, runs = [];
for (const points of [10, 50, 100, 200, 400, 800, 1600])
  for (let number = 1; number <= 300; number++) {
    try { runs.push(makeRun(week, number, points)); break; } catch { /* The test player crashed, so try another reef. */ }
  }
const time = work => { const start = process.cpuUsage(); work(); const used = process.cpuUsage(start); return (used.user + used.system) / 1000; };
const check = run => { const copy = JSON.parse(JSON.stringify(run)); if (problemWith(copy) || replay(copy, seed)?.score !== run.score) throw new Error("The replay went wrong"); };

console.log("points  minutes  first try ms  warmed up ms");
const cold = runs.map(run => time(() => check(run)));
for (const [index, run] of runs.entries()) {
  const warm = time(() => { for (let i = 0; i < 20; i++) check(run); }) / 20;
  console.log(`${String(run.score).padStart(6)}  ${(run.steps / 7200).toFixed(1).padStart(7)}  ${cold[index].toFixed(1).padStart(12)}  ${warm.toFixed(1).padStart(12)}`);
}
