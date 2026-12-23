import MoonJellyRules

/// A simulated player that searches every useful tap pattern, using the game's own movement and collision code.
enum PathFinder {
    /// Tap decisions are this many steps apart: 0.1 seconds, slower than a person can tap.
    static let stepsPerDecision = 12

    private struct Node {
        var jelly: Jelly
        let parent: Int
        let tapped: Bool
    }

    /// Returns whether to tap at each decision to clear `gaps` gaps, or nil if no pattern works.
    /// `margin` makes the jelly larger, so a path is not just possible but has room to spare.
    static func taps(seed: UInt64, gaps: Int, margin: Double) -> [Bool]? {
        var reef = Reef(seed: seed)
        var first = Jelly()
        first.pulse()
        var layers = [[Node(jelly: first, parent: 0, tapped: true)]]
        let radius = Config.jellyRadius + margin

        while reef.gapsPassed < gaps {
            var moments: [Reef] = []
            for _ in 0..<stepsPerDecision {
                reef.step()
                moments.append(reef)
            }

            var next: [Node] = []
            var seen = Set<Int>()
            for (index, node) in layers[layers.count - 1].enumerated() {
                var jelly = node.jelly
                let survives = moments.allSatisfy { moment in
                    jelly.step()
                    return jelly.y - radius > Config.floorHeight && !moment.hits(y: jelly.y, radius: radius)
                }
                guard survives else { continue }
                for tapped in [false, true] {
                    var option = jelly
                    if tapped { option.pulse() }
                    // Nearly identical positions lead to the same places, so keep one of each.
                    let key = Int(option.y / 6) * 1000 + Int((option.velocity + 500) / 60)
                    if seen.insert(key).inserted {
                        next.append(Node(jelly: option, parent: index, tapped: tapped))
                    }
                }
            }
            if next.isEmpty { return nil }
            layers.append(next)
        }

        var taps: [Bool] = []
        var index = 0
        for layer in layers.reversed() {
            taps.append(layer[index].tapped)
            index = layer[index].parent
        }
        return taps.reversed()
    }
}
