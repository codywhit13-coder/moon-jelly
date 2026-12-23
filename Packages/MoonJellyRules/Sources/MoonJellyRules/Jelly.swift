/// The jelly's movement. It only moves up and down.
public struct Jelly: Equatable, Sendable {
    public private(set) var y: Double
    /// Upward speed. Negative while falling.
    public private(set) var velocity = 0.0

    /// Halfway between the sea floor and the top of the play area.
    public static let startY = (Config.floorHeight + Config.playHeight) / 2

    public init(y: Double = Jelly.startY) {
        self.y = y
    }

    public var touchesFloor: Bool { y - Config.jellyRadius <= Config.floorHeight }

    public mutating func pulse() {
        velocity = Config.pulseSpeed
    }

    /// Moves by one timestep. The top of the play area stops the jelly.
    public mutating func step() {
        let oldVelocity = velocity
        velocity = max(oldVelocity - Config.gravity * Config.timestep, -Config.maxFallSpeed)
        y += (oldVelocity + velocity) / 2 * Config.timestep

        let highest = Config.playHeight - Config.jellyRadius
        if y > highest {
            y = highest
            velocity = min(velocity, 0)
        }
    }
}
