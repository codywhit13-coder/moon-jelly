/// How hard each part of a run is. Gaps are numbered from 0.
public enum Difficulty {
    public static func speed(gapsPassed: Int) -> Double {
        blend(Config.startSpeed, Config.endSpeed, ramp(gapsPassed))
    }

    public static func gapHeight(forGap number: Int) -> Double {
        blend(Config.startGapHeight, Config.endGapHeight, ramp(number))
    }

    /// How far the opening moves above and below its middle position.
    public static func drift(forGap number: Int) -> Double {
        let gaps = Double(number - Config.driftStartGap)
        let rampLength = Double(Config.rampGaps - Config.driftStartGap)
        return Config.maxDrift * min(max(gaps / rampLength, 0), 1)
    }

    private static func ramp(_ gaps: Int) -> Double {
        min(max(Double(gaps) / Double(Config.rampGaps), 0), 1)
    }

    private static func blend(_ start: Double, _ end: Double, _ amount: Double) -> Double {
        start + (end - start) * amount
    }
}
