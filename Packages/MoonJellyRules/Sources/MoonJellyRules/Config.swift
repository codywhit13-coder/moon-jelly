/// Every gameplay number lives here. Units are play-area units, and y points up.
public enum Config {
    // Play area
    public static let playWidth = 360.0
    public static let playHeight = 576.0
    /// The sea floor fills the bottom of the play area, so it shows on every screen shape.
    public static let floorHeight = 36.0

    // Time
    public static let timestep = 1.0 / 120.0
    /// Longest real-time gap simulated in one frame. A longer stall slows the game instead of jumping.
    public static let maxFrameTime = 0.1

    // Jelly
    public static let jellyX = 96.0
    /// Collision radius. The jelly is drawn a little larger, so near misses feel fair.
    public static let jellyRadius = 13.0
    public static let gravity = 1500.0
    public static let pulseSpeed = 430.0
    public static let maxFallSpeed = 470.0

    // Rock columns
    public static let rockWidth = 58.0
    /// Distance from one column's left edge to the next column's left edge.
    public static let rockSpacing = 208.0
    /// Left edge of the first column when a run starts.
    public static let firstRockX = 420.0
    /// Shortest piece of rock allowed above or below a gap.
    public static let minRockLength = 30.0
    /// Furthest a gap center can be from the one before it.
    public static let maxGapShift = 150.0

    // Difficulty. Speed and gap height change evenly over the first gaps, then stay level.
    public static let rampGaps = 60
    public static let startSpeed = 128.0
    public static let endSpeed = 190.0
    public static let startGapHeight = 168.0
    public static let endGapHeight = 122.0

    // Drift. After this many gaps the openings move up and down, a little more each time.
    public static let driftStartGap = 20
    /// Furthest an opening moves above or below its middle position.
    public static let maxDrift = 24.0
    /// Seconds for one full up-and-down movement.
    public static let driftPeriod = 4.0

    // Scoring
    public static let gapPoints = 1
    /// Total for a gap passed very close to the rock.
    public static let closeGapPoints = 2
    public static let closeDistance = 9.0

    // Ranks, from Drifter to Eclipse
    public static let rankScores = [0, 10, 25, 50, 75, 100, 125, 150, 200]
    /// Where each new place in the background begins. Only for looks.
    public static let placeScores = [0, 10, 25, 50]

    // Restart
    /// Ignores taps for this long after a crash, so a panic tap does not skip the result.
    public static let restartDelay = 0.35

    // Ads. A full-screen ad needs all of these, and none of them affect the game.
    /// Runs a new player finishes before the first ad.
    public static let adFreeRuns = 5
    public static let runsBetweenAds = 5
    public static let secondsBetweenAds = 180.0
    /// Seconds without ads after the game is opened for the first time.
    public static let adFreeTime = 120.0
    /// Seconds that a jelly color can be tried after watching an ad.
    public static let colorTrialTime = 86_400.0
}
