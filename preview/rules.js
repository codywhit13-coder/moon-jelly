// A copy of Packages/MoonJellyRules for trying the feel in a browser. The Swift version is the real game.
const Config = {
  playWidth: 360, playHeight: 576, floorHeight: 36,
  timestep: 1 / 120, maxFrameTime: 0.1,
  jellyX: 96, jellyRadius: 13, gravity: 1500, pulseSpeed: 430, maxFallSpeed: 470,
  rockWidth: 58, rockSpacing: 208, firstRockX: 420, minRockLength: 30, maxGapShift: 150,
  rampGaps: 60, startSpeed: 128, endSpeed: 190, startGapHeight: 168, endGapHeight: 122,
  driftStartGap: 20, maxDrift: 24, driftPeriod: 4,
  gapPoints: 1, closeGapPoints: 2, closeDistance: 9, restartDelay: 0.35, rankScores: [0, 10, 25, 50, 100, 200],
};
const START_Y = (Config.floorHeight + Config.playHeight) / 2;

const clamp01 = value => Math.min(Math.max(value, 0), 1);
const Difficulty = {
  speed: gaps => Config.startSpeed + (Config.endSpeed - Config.startSpeed) * clamp01(gaps / Config.rampGaps),
  gapHeight: gap => Config.startGapHeight + (Config.endGapHeight - Config.startGapHeight) * clamp01(gap / Config.rampGaps),
  drift: gap => Config.maxDrift * clamp01((gap - Config.driftStartGap) / (Config.rampGaps - Config.driftStartGap)),
};

function clearance(rock, x, y, radius) {
  const dx = x - Math.min(Math.max(x, rock.left), rock.left + Config.rockWidth);
  const dy = Math.min(Math.max(0, y - rock.gapBottom), Math.max(0, rock.gapTop - y));
  return Math.sqrt(dx * dx + dy * dy) - radius;
}

function moveJelly(jelly) {
  const old = jelly.velocity;
  jelly.velocity = Math.max(old - Config.gravity * Config.timestep, -Config.maxFallSpeed);
  jelly.y += (old + jelly.velocity) / 2 * Config.timestep;
  const highest = Config.playHeight - Config.jellyRadius;
  if (jelly.y > highest) { jelly.y = highest; jelly.velocity = Math.min(jelly.velocity, 0); }
}

class Reef {
  constructor(random) { this.random = random; this.rocks = []; this.time = 0; this.addRocks(); }

  get nextRock() {
    return this.rocks.find(rock => rock.left + Config.rockWidth > Config.jellyX - Config.jellyRadius);
  }
  get gapsPassed() { return this.nextRock.number; }
  get speed() { return Difficulty.speed(this.gapsPassed); }

  step() {
    const distance = this.speed * Config.timestep;
    this.time += Config.timestep;
    for (const rock of this.rocks) { rock.left -= distance; this.moveOpening(rock); }
    this.rocks = this.rocks.filter(rock => rock.left + Config.rockWidth > 0);
    this.addRocks();
  }

  hits(y, radius) { return clearance(this.nextRock, Config.jellyX, y, radius) < 0; }

  moveOpening(rock) {
    rock.gapCenter = rock.restingCenter
      + rock.drift * Math.sin(2 * Math.PI * this.time / Config.driftPeriod + rock.driftPhase);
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
        restingCenter: low + this.random() * (high - low),
        driftPhase: this.random() * 2 * Math.PI,
      };
      this.moveOpening(last);
      this.rocks.push(last);
    }
  }
}

class Game {
  constructor(random = Math.random) { this.random = random; this.reset(); }

  reset() {
    this.phase = "ready";
    this.jelly = { y: START_Y, velocity: 0 };
    this.previousY = START_Y;
    this.reef = new Reef(this.random);
    this.score = 0;
    this.closest = Infinity;
    this.stepsSinceCrash = 0;
  }

  get canRestart() {
    return this.phase === "over" && this.stepsSinceCrash * Config.timestep >= Config.restartDelay;
  }

  pulse() {
    if (this.phase === "over") {
      if (!this.canRestart) return;
      this.reset();
    }
    this.phase = "running";
    this.jelly.velocity = Config.pulseSpeed;
  }

  step() {
    if (this.phase === "over") this.stepsSinceCrash++;
    if (this.phase !== "running") return null;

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
    this.closest = Math.min(this.closest, clearance(this.reef.nextRock, Config.jellyX, y, r));
    return null;
  }
}
