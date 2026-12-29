// Runs the contest on Cloudflare. Settings are in wrangler.toml, and secrets are only stored with Cloudflare.
import { createContest } from "./contest.js";
import { cloudflareDatabase } from "./database.js";

let handle;

export default {
  async fetch(request, env) {
    handle ??= createContest({
      db: cloudflareDatabase(env.DB), secret: env.CONTEST_SECRET, adminKey: env.ADMIN_KEY,
      launchDate: env.LAUNCH_DATE, prize: env.PRIZE, sponsor: env.SPONSOR,
    });
    return handle(request);
  },
};
