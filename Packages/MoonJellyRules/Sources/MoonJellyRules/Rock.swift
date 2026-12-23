/// One rock column with a single gap.
public struct Rock: Equatable, Sendable {
    public var left: Double
    public let gapCenter: Double
    public let gapHeight: Double

    public init(left: Double, gapCenter: Double, gapHeight: Double) {
        self.left = left
        self.gapCenter = gapCenter
        self.gapHeight = gapHeight
    }

    public var right: Double { left + Config.rockWidth }
    public var gapBottom: Double { gapCenter - gapHeight / 2 }
    public var gapTop: Double { gapCenter + gapHeight / 2 }

    /// True when a circle overlaps the rock above or below the gap. Just touching does not count.
    public func hits(x: Double, y: Double, radius: Double) -> Bool {
        let dx = x - min(max(x, left), right)
        let toLowerRock = max(0, y - gapBottom)
        let toUpperRock = max(0, gapTop - y)
        let dy = min(toLowerRock, toUpperRock)
        return dx * dx + dy * dy < radius * radius
    }
}
