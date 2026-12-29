// Everything secret is made from CONTEST_SECRET, which is only ever stored with the hosting company.
// Changing it makes saved email addresses unreadable.
const text = new TextEncoder();
const hex = bytes => [...new Uint8Array(bytes)].map(byte => byte.toString(16).padStart(2, "0")).join("");
const fromHex = value => Uint8Array.from(value.match(/../g) ?? [], pair => parseInt(pair, 16));

const randomHex = length => hex(crypto.getRandomValues(new Uint8Array(length)));
export const randomToken = () => randomHex(32);
// Says when a player got a reef, and tells it apart from every other one.
export const randomTicket = time => `${time}-${randomHex(8)}`;
export const hash = async value => hex(await crypto.subtle.digest("SHA-256", text.encode(value)));

// Six digits, each equally likely.
export function randomCode() {
  const value = new Uint32Array(1);
  do crypto.getRandomValues(value); while (value[0] >= 4_294_000_000);
  return String(value[0] % 1_000_000).padStart(6, "0");
}

export async function makeSecrets(secret) {
  if (!secret || secret.length < 32) throw new Error("CONTEST_SECRET must have at least 32 characters");
  const master = await crypto.subtle.importKey("raw", text.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const sign = async (purpose, value) => crypto.subtle.sign("HMAC", master, text.encode(`${purpose}:${value}`));
  const emailKey = await crypto.subtle.importKey("raw", await sign("email-key", ""), "AES-GCM", false, ["encrypt", "decrypt"]);
  return {
    // 16 hex digits that decide where every rock of one run is.
    reefSeed: async (player, ticket) => hex(await sign("reef", `${player}:${ticket}`)).slice(0, 16),
    emailHash: async email => hex(await sign("email", email)),
    codeHash: async (player, code) => hex(await sign("code", `${player}:${code}`)),
    async encrypt(value) {
      const start = crypto.getRandomValues(new Uint8Array(12));
      return `${hex(start)}.${hex(await crypto.subtle.encrypt({ name: "AES-GCM", iv: start }, emailKey, text.encode(value)))}`;
    },
    async decrypt(value) {
      const [start, data] = value.split(".").map(fromHex);
      return new TextDecoder().decode(await crypto.subtle.decrypt({ name: "AES-GCM", iv: start }, emailKey, data));
    },
  };
}
