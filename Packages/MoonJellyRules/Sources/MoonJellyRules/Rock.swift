import Foundation

/// One rock column with a single gap, which may drift up and down.
public struct Rock: Equatable, Sendable {
    /// Position in the run, counted from 0.
    public let number: Int
    public internal(set) var left: Double
    /// Middle of the opening, before drift.
    public let restingCenter: Double
    public let gapHeight: Double
    /// Furthest the opening moves above or below `restingCenter`.
    public let drift: Double
    let driftPhase: Double
    /// Where the opening is now.
    public private(set) var gapCenter: Double

    public init(
        number: Int = 0, left: Double, center: Double, gapHeight: Double,
        drift: Double = 0, driftPhase: Double = 0
    ) {
        self.number = number
        self.left = left
        self.restingCenter = center
        self.gapHeight = gapHeight
        self.drift = drift
        self.driftPhase = driftPhase
        self.gapCenter = center
    }

    public var right: Double { left + Config.rockWidth }
    public var gapBottom: Double { gapCenter - gapHeight / 2 }
    public var gapTop: Double { gapCenter + gapHeight / 2 }

    mutating func moveOpening(time: Double) {
        guard drift > 0 else { return }
        gapCenter = restingCenter + drift * sin(2 * .pi * time / Config.driftPeriod + driftPhase)
    }

    /// True when a circle overlaps the rock above or below the gap. Just touching does not count.
    public func hits(x: Double, y: Double, radius: Double) -> Bool {
        squaredDistance(x: x, y: y) < radius * radius
    }

    /// Space between the edge of a circle and the nearest rock.
    public func clearance(x: Double, y: Double, radius: Double) -> Double {
        squaredDistance(x: x, y: y).squareRoot() - radius
    }

    private func squaredDistance(x: Double, y: Double) -> Double {
        let dx = x - min(max(x, left), right)
        let toLowerRock = max(0, y - gapBottom)
        let toUpperRock = max(0, gapTop - y)
        let dy = min(toLowerRock, toUpperRock)
        return dx * dx + dy * dy
    }
}
