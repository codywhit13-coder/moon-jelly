// Runs the contest on Cloudflare. Settings are in wrangler.toml, and secrets are only stored with Cloudflare.
import { createContest } from "./contest.js";
import { cloudflareDatabase } from "./database.js";
import { resendEmail } from "./email.js";

let handle;

export default {
  async fetch(request, env) {
    handle ??= createContest({
      db: cloudflareDatabase(env.DB), secret: env.CONTEST_SECRET, adminKey: env.ADMIN_KEY,
      launchDate: env.LAUNCH_DATE, prize: env.PRIZE, sponsor: env.SPONSOR, contact: env.CONTACT,
      sendCode: resendEmail({ apiKey: env.RESEND_KEY, from: env.MAIL_FROM, gameName: env.GAME_NAME }),
      allow: async (limit, key) => (await env[limit].limit({ key })).success,
    });
    return handle(request);
  },
};
