// Contest weeks begin on Monday at midnight in Chicago. That is 06:00 UTC in winter and 05:00 UTC in summer.
export const ZONE = "America/Chicago";
const DAY = 86_400_000;
const parts = new Intl.DateTimeFormat("en-US", {
  timeZone: ZONE, hourCycle: "h23", year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit", second: "2-digit",
});

// The time on a Chicago clock, written as if it were UTC.
function clockTime(time) {
  const p = Object.fromEntries(parts.formatToParts(time).map(part => [part.type, Number(part.value)]));
  return Date.UTC(p.year, p.month - 1, p.day, p.hour, p.minute, p.second);
}

// Midnight in Chicago at the start of a day such as "2027-01-04".
export function midnight(date) {
  const wanted = Date.parse(`${date}T00:00:00Z`);
  if (!/^\d{4}-\d\d-\d\d$/.test(date) || Number.isNaN(wanted)) throw new Error(`Not a date: ${date}`);
  // Six hours after midnight UTC it is midnight or one in the morning in Chicago. Correct by the difference.
  const guess = wanted + 6 * 3_600_000;
  return guess + (wanted - clockTime(guess));
}

const dateText = time => new Date(time).toISOString().slice(0, 10);

function weekOf(monday) {
  return { id: dateText(monday), startsAt: midnight(dateText(monday)), endsAt: midnight(dateText(monday + 7 * DAY)) };
}

export function weekAt(time) {
  const today = Math.floor(clockTime(time) / DAY) * DAY;
  const daysSinceMonday = (new Date(today).getUTCDay() + 6) % 7;
  return weekOf(today - daysSinceMonday * DAY);
}

export const weekBefore = week => weekAt(week.startsAt - DAY);

// When the contest begins. It must be a Monday, so that the first week is a full one.
export function launchTime(date) {
  const time = midnight(date);
  if (weekAt(time).startsAt !== time) throw new Error(`The contest must launch on a Monday, and ${date} is not one`);
  return time;
}
