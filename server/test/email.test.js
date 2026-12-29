import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { resendEmail } from "../src/email.js";

const settings = { apiKey: "test-key", from: "Contest <contest@example.com>", gameName: "Test Game" };

test("a code is sent the way Resend asks for it", async () => {
  const sent = [];
  const sendCode = resendEmail({ ...settings, send: async (url, request) => { sent.push([url, request]); return new Response(`{"id":"1"}`); } });
  await sendCode({ to: "parent@example.com", code: "012345", nickname: "Coral Comet 2", prize: "$10" });
  const [[url, request]] = sent, body = JSON.parse(request.body);
  assert.equal(sent.length, 1);
  assert.equal(url, "https://api.resend.com/emails");
  assert.equal(request.method, "POST");
  assert.equal(request.headers.Authorization, "Bearer test-key");
  assert.ok(request.headers["User-Agent"]);
  assert.deepEqual([body.from, body.to], [settings.from, ["parent@example.com"]]);
  assert.match(body.subject, /Test Game.*012345/);
  for (const words of ["012345", "Coral Comet 2 won $10", "parent or guardian"]) assert.ok(body.text.includes(words), words);
});

test("a refusal is reported without the address or the key", async () => {
  const sendCode = resendEmail({ ...settings, send: async () => new Response(`{"message":"winner@example.com"}`, { status: 429 }) });
  await assert.rejects(sendCode({ to: "winner@example.com", code: "012345" }), { message: "Resend answered 429" });
});

test("email stays off until it is set up", () => {
  assert.equal(resendEmail({ ...settings, apiKey: undefined }), undefined);
  assert.equal(resendEmail({ ...settings, from: "" }), undefined);
});

test("the server and the app use the same name for the game", () => {
  const find = (file, pattern) => readFileSync(new URL(`../${file}`, import.meta.url), "utf8").match(pattern)[1].trim();
  assert.equal(find("wrangler.toml", /^GAME_NAME = "(.+)"$/m), find("../Support/Name.xcconfig", /^GAME_NAME = (.+)$/m));
});
