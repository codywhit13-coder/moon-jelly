// Players pick one of the game's own names, such as "Coral Comet 27". Nothing can be typed, so no real name,
// address or rude word ever reaches the leaderboard.
import words from "../../assets/ContestNames.json" with { type: "json" };

export function isContestName(value) {
  if (typeof value !== "string") return false;
  const [first, second, number, ...more] = value.split(" ");
  return !more.length && words.first.includes(first) && words.second.includes(second)
    && /^[1-9][0-9]?$/.test(number) && number !== "69";
}
