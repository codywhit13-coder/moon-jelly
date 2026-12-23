/// Turns uneven frame times into whole fixed steps, so the game plays the same at any frame rate.
public struct StepClock: Sendable {
    private var leftover = 0.0

    public init() {}

    /// How far the screen is between the last two steps, from 0 to 1.
    public var blend: Double { leftover / Config.timestep }

    /// Returns how many steps to run for a frame that took `frameTime` seconds.
    public mutating func advance(by frameTime: Double) -> Int {
        leftover += min(max(frameTime, 0), Config.maxFrameTime)
        let steps = Int(leftover / Config.timestep)
        leftover -= Double(steps) * Config.timestep
        return steps
    }

    public mutating func reset() {
        leftover = 0
    }
}
