// A copy of Packages/MoonJellyRules. The contest server uses it to replay runs, and the preview to play them.
// Every sum is in the same order as in Swift, so both reach exactly the same score. The tests compare them.
export const Config = {
  playWidth: 360, playHeight: 576, floorHeight: 36,
  timestep: 1 / 120, maxFrameTime: 0.1,
  jellyX: 96, jellyRadius: 13, gravity: 1500, pulseSpeed: 430, maxFallSpeed: 470,
  rockWidth: 58, rockSpacing: 208, firstRockX: 420, minRockLength: 30, maxGapShift: 150,
  rampGaps: 60, startSpeed: 128, endSpeed: 190, startGapHeight: 168, endGapHeight: 122,
  driftStartGap: 20, maxDrift: 24, driftPeriod: 4,
  gapPoints: 1, closeGapPoints: 2, closeDistance: 9, restartDelay: 0.35, rankScores: [0, 10, 25, 50, 100, 200],
};
const START_Y = (Config.floorHeight + Config.playHeight) / 2;
const BACK_OF_JELLY = Config.jellyX - Config.jellyRadius;

// SplitMix64.
export class SeededRandom {
  constructor(seed) { this.state = BigInt.asUintN(64, seed); }
  next() {
    this.state = BigInt.asUintN(64, this.state + 0x9e3779b97f4a7c15n);
    let z = this.state;
    z = BigInt.asUintN(64, (z ^ (z >> 30n)) * 0xbf58476d1ce4e5b9n);
    z = BigInt.asUintN(64, (z ^ (z >> 27n)) * 0x94d049bb133111ebn);
    return z ^ (z >> 31n);
  }
  unit() { return Number(this.next() >> 11n) * 2 ** -53; }
}

// Everyone's first run of a week has the same reef, everyone's second run has the same one, and so on.
export const runSeed = (weekSeed, number) => new SeededRandom(weekSeed ^ BigInt(number)).next();

const clamp01 = value => Math.min(Math.max(value, 0), 1);
export const Difficulty = {
  speed: gaps => Config.startSpeed + (Config.endSpeed - Config.startSpeed) * clamp01(gaps / Config.rampGaps),
  gapHeight: gap => Config.startGapHeight + (Config.endGapHeight - Config.startGapHeight) * clamp01(gap / Config.rampGaps),
  drift: gap => Config.maxDrift * clamp01((gap - Config.driftStartGap) / (Config.rampGaps - Config.driftStartGap)),
};

function squaredDistance(rock, x, y) {
  const dx = x - Math.min(Math.max(x, rock.left), rock.left + Config.rockWidth);
  const dy = Math.min(Math.max(0, y - rock.gapBottom), Math.max(0, rock.gapTop - y));
  return dx * dx + dy * dy;
}
const clearance = (rock, x, y, radius) => Math.sqrt(squaredDistance(rock, x, y)) - radius;

function moveJelly(jelly) {
  const old = jelly.velocity;
  jelly.velocity = Math.max(old - Config.gravity * Config.timestep, -Config.maxFallSpeed);
  jelly.y += (old + jelly.velocity) / 2 * Config.timestep;
  const highest = Config.playHeight - Config.jellyRadius;
  if (jelly.y > highest) { jelly.y = highest; jelly.velocity = Math.min(jelly.velocity, 0); }
}

export class Reef {
  constructor(seed) { this.random = new SeededRandom(seed); this.rocks = []; this.time = 0; this.addRocks(); this.nextRock = this.rocks[0]; }

  get gapsPassed() { return this.nextRock.number; }
  get speed() { return Difficulty.speed(this.gapsPassed); }

  step() {
    const distance = this.speed * Config.timestep, rocks = this.rocks;
    this.time += Config.timestep;
    for (let i = 0; i < rocks.length; i++) { rocks[i].left -= distance; if (rocks[i].drift > 0) this.moveOpening(rocks[i]); }
    if (rocks[0].left + Config.rockWidth <= 0) rocks.shift();
    if (rocks[rocks.length - 1].left < Config.playWidth) this.addRocks();
    // The first column the jelly has not fully cleared.
    let next = 0;
    while (rocks[next].left + Config.rockWidth <= BACK_OF_JELLY) next++;
    this.nextRock = rocks[next];
  }

  hits(y, radius) { return squaredDistance(this.nextRock, Config.jellyX, y) < radius * radius; }

  moveOpening(rock) {
    rock.gapCenter = rock.drift > 0
      ? rock.restingCenter + rock.drift * Math.sin(2 * Math.PI * this.time / Config.driftPeriod + rock.driftPhase)
      : rock.restingCenter;
    rock.gapBottom = rock.gapCenter - rock.gapHeight / 2;
    rock.gapTop = rock.gapCenter + rock.gapHeight / 2;
  }

  addRocks() {
    let last = this.rocks[this.rocks.length - 1];
    while (!last || last.left < Config.playWidth) {
      const number = last ? last.number + 1 : 0;
      const gapHeight = Difficulty.gapHeight(number), drift = Difficulty.drift(number);
      const maxShift = Config.maxGapShift - drift - (last ? last.drift : 0);
      const previous = last ? last.restingCenter : START_Y;
      const margin = Config.minRockLength + gapHeight / 2 + drift;
      const low = Math.max(Config.floorHeight + margin, previous - maxShift);
      const high = Math.min(Config.playHeight - margin, previous + maxShift);
      last = {
        number, gapHeight, drift,
        left: last ? last.left + Config.rockSpacing : Config.firstRockX,
        restingCenter: low + this.random.unit() * (high - low),
        driftPhase: 2 * Math.PI * this.random.unit(),
        gapCenter: 0, gapBottom: 0, gapTop: 0,
      };
      this.moveOpening(last);
      this.rocks.push(last);
    }
  }
}

const anySeed = () => BigInt(Math.floor(Math.random() * 2 ** 53));

export class Game {
  constructor(seed = anySeed()) { this.reset(seed); }

  reset(seed = this.seed + 1n) {
    this.seed = seed;
    this.phase = "ready";
    this.jelly = { y: START_Y, velocity: 0 };
    this.previousY = START_Y;
    this.reef = new Reef(seed);
    this.score = 0;
    this.stepsPlayed = 0;
    this.taps = [];
    this.closest = Infinity;
    this.stepsSinceCrash = 0;
  }

  get canRestart() {
    return this.phase === "over" && this.stepsSinceCrash * Config.timestep >= Config.restartDelay;
  }
  get isWaitingToStart() { return this.phase === "ready" || this.canRestart; }

  // `newSeed` chooses the rocks if this tap starts a run. Otherwise it is ignored.
  pulse(newSeed) {
    if (this.phase === "over") {
      if (!this.canRestart) return;
      this.reset(newSeed);
    } else if (this.phase === "ready" && newSeed !== undefined) this.reset(newSeed);
    this.phase = "running";
    this.jelly.velocity = Config.pulseSpeed;
    // Two taps in one timestep do the same as one.
    if (this.taps[this.taps.length - 1] !== this.stepsPlayed) this.taps.push(this.stepsPlayed);
  }

  step() {
    if (this.phase === "over") this.stepsSinceCrash++;
    if (this.phase !== "running") return null;

    this.stepsPlayed++;
    const gapsBefore = this.reef.gapsPassed;
    this.previousY = this.jelly.y;
    moveJelly(this.jelly);
    this.reef.step();

    const y = this.jelly.y, r = Config.jellyRadius;
    if (y - r <= Config.floorHeight || this.reef.hits(y, r)) {
      this.phase = "over";
      this.previousY = y;
      return "crash";
    }
    if (this.reef.gapsPassed > gapsBefore) {
      const isClose = this.closest <= Config.closeDistance;
      this.closest = Infinity;
      this.score += isClose ? Config.closeGapPoints : Config.gapPoints;
      return isClose ? "closeShave" : "point";
    }
    // Only distances up to closeDistance matter, so rocks still far ahead need no measuring.
    const next = this.reef.nextRock;
    if (next.left - Config.jellyX < 2 * (r + Config.closeDistance)) this.closest = Math.min(this.closest, clearance(next, Config.jellyX, y, r));
    return null;
  }
}
