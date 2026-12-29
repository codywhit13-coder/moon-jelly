// Prints how much computing time checking a run needs. Cloudflare's free plan allows 10 ms for each request.
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { problemWith, replay } from "../src/replay.js";

const seed = 0x0123456789abcdefn;
const time = work => { const start = process.cpuUsage(); work(); const used = process.cpuUsage(start); return (used.user + used.system) / 1000; };
function check(text) {
  const run = JSON.parse(text);
  if (problemWith(run) || replay(run, seed)?.score !== run.score) throw new Error("The replay went wrong");
}

if (process.argv[2]) {
  // A fresh process, like a server that has just started: once cold, then the average of 20 more.
  const text = readFileSync(process.argv[2], "utf8");
  const cold = time(() => check(text)), warm = time(() => { for (let i = 0; i < 20; i++) check(text); }) / 20;
  console.log(JSON.stringify([cold, warm]));
} else {
  const { makeRun } = await import("./helpers.js");
  const week = { id: "2027-01-04", seed: seed.toString(16).padStart(16, "0") }, folder = mkdtempSync(join(tmpdir(), "runs-"));
  const lines = [];
  for (const points of [10, 50, 100, 200, 400, 800, 1600]) {
    let run;
    // The test player sometimes crashes, so it may need another reef.
    for (let number = 1; number <= 300 && !run; number++) try { run = makeRun(week, number, points); } catch { /* crashed */ }
    if (!run) { lines.push(`${points} points: the test player never got this far`); continue; }
    const file = join(folder, `${points}.json`);
    writeFileSync(file, JSON.stringify(run));
    const [cold, warm] = JSON.parse(execFileSync(process.execPath, [fileURLToPath(import.meta.url), file], { encoding: "utf8" }));
    lines.push(`${run.score} points, ${(run.steps / 7200).toFixed(1)} minutes: ${cold.toFixed(1)} ms on a cold start, ${warm.toFixed(1)} ms after that`);
  }
  console.log(lines.join("\n"));
  // Also shown on the run's page on GitHub.
  if (process.env.GITHUB_ACTIONS) console.log(`::notice title=Time to check a run::${lines.join("%0A")}`);
}
