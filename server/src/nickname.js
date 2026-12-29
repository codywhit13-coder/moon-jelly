// A short list for the worst words. Anything else can be banned by hand.
const BLOCKED = ["fuck", "shit", "cunt", "nigg", "fagg", "bitch", "whore", "rapist", "nazi", "hitler", "porn", "penis", "dick", "pussy"];
// Names that could pass for the people running the contest.
const RESERVED = /^(admin|moderator|official|support|apple$|gamecenter|jellivator)/;
const LOOKALIKES = { 0: "o", 1: "i", 3: "e", 4: "a", 5: "s", 7: "t" };

// `sponsor` is the business that runs the contest, whose name is reserved too.
// Returns the nickname and the form used to compare it with others, or null if it is not allowed.
export function checkNickname(value, sponsor = "") {
  if (typeof value !== "string") return null;
  const nickname = value.trim().replace(/ +/g, " ");
  if (!/^[A-Za-z0-9][A-Za-z0-9 _.-]{1,12}[A-Za-z0-9]$/.test(nickname)) return null;
  const key = nickname.toLowerCase().replace(/[^a-z0-9]/g, "");
  const plain = key.replace(/[013457]/g, digit => LOOKALIKES[digit]);
  const business = sponsor.toLowerCase().replace(/\b(llc|inc)\b|[^a-z0-9]/g, "");
  if (business && (key.includes(business) || plain.includes(business))) return null;
  if (key.length < 3 || BLOCKED.some(word => plain.includes(word)) || RESERVED.test(plain)) return null;
  return { nickname, key };
}
