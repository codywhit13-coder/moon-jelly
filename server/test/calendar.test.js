import assert from "node:assert/strict";
import { test } from "node:test";
import { launchTime, weekAt, weekBefore } from "../src/calendar.js";

const at = text => weekAt(Date.parse(text));
const iso = time => new Date(time).toISOString();

test("a week begins on Monday at midnight in Chicago", () => {
  assert.equal(iso(launchTime("2027-01-04")), "2027-01-04T06:00:00.000Z");
  assert.equal(at("2027-01-04T05:59:59.999Z").id, "2026-12-28");
  assert.equal(at("2027-01-04T06:00:00.000Z").id, "2027-01-04");
  assert.equal(at("2027-01-11T05:59:59.999Z").id, "2027-01-04");
  assert.equal(weekBefore(at("2027-01-05T00:00:00Z")).id, "2026-12-28");
});

test("weeks follow summer time", () => {
  const spring = at("2027-03-10T12:00:00Z"), autumn = at("2027-11-03T12:00:00Z");
  assert.deepEqual([spring.id, iso(spring.startsAt), iso(spring.endsAt)], ["2027-03-08", "2027-03-08T06:00:00.000Z", "2027-03-15T05:00:00.000Z"]);
  assert.deepEqual([autumn.id, iso(autumn.startsAt), iso(autumn.endsAt)], ["2027-11-01", "2027-11-01T05:00:00.000Z", "2027-11-08T06:00:00.000Z"]);
});

test("weeks join up with no gaps for three years", () => {
  let week = at("2029-12-31T12:00:00Z");
  for (let i = 0; i < 156; i++) {
    const before = weekBefore(week);
    assert.equal(before.endsAt, week.startsAt);
    assert.equal(new Date(`${before.id}T00:00:00Z`).getUTCDay(), 1);
    week = before;
  }
});

test("the launch must be a Monday", () => {
  assert.throws(() => launchTime("2027-01-05"), /Monday/);
  assert.throws(() => launchTime("soon"), /Not a date/);
});
