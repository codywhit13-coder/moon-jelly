import MoonJellyRules
import SpriteKit

/// Every scenery picture, drawn in code. `preview/index.html` has a copy for quick looks in a browser.
@MainActor
enum Art {
    /// Width after which scrolling scenery repeats.
    nonisolated static let tile = 480.0
    /// Pictures are a little wider than a tile, so copies overlap and no seam shows.
    nonisolated static let tileWidth = tile + 2
    nonisolated static let reefHeight = 200.0
    nonisolated static let sandDepth = 150.0
    nonisolated static let surfaceHeight = 120.0
    /// Room around the collision shape for uneven edges.
    nonisolated static let rockPad = 6.0
    nonisolated static let rockHeight = 720.0
    nonisolated static let rockWidth = Config.rockWidth + rockPad * 2

    // MARK: Water

    static func background(bottom: Double, top: Double, scale: Double) -> SKTexture {
        Pen.picture(width: Config.playWidth, height: top - bottom, scale: scale) { pen in
            pen.context.translateBy(x: 0, y: -bottom)
            pen.verticalGradient(
                [
                    (Palette.waterDeep, 0), (Palette.waterLow, 0.3),
                    (Palette.waterHigh, 0.68), (Palette.waterTop, 1),
                ], from: bottom, to: top)

            let sun = CGPoint(x: 268, y: 316)
            pen.glow(Palette.sun, at: sun, radius: 190, strength: 0.75)
            // Angles from straight down.
            let rays = [(-0.95, -0.8), (-0.62, -0.42), (-0.2, -0.08), (0.16, 0.34)]
            for (start, end) in rays {
                pen.fill(Palette.sun.withAlphaComponent(0.09)) { path in
                    path.move(to: sun)
                    path.addLine(to: sun.moved(900, angle: .pi - start))
                    path.addLine(to: sun.moved(900, angle: .pi - end))
                }
            }
            pen.dot(Palette.sun, x: sun.x, y: sun.y, radius: 36)
        }
    }

    /// The water surface, which is as high as the jelly can go.
    static func surface(scale: Double) -> SKTexture {
        Pen.picture(width: tileWidth, height: surfaceHeight, scale: scale) { pen in
            let edge = tracedEdge { 3 + 1.6 * wave($0, count: 7) + 0.8 * wave($0, count: 15) }
            pen.fill(Palette.surface) { path in
                path.addLines(between: [CGPoint(x: 0, y: surfaceHeight)] + edge)
                path.addLine(to: CGPoint(x: tileWidth + 6, y: surfaceHeight))
            }
            pen.stroke(Palette.foam, width: 2) { $0.addLines(between: edge) }
        }
    }

    static func bubble(scale: Double) -> SKTexture {
        Pen.picture(width: 12, height: 12, scale: scale) { pen in
            pen.stroke(Palette.foam, width: 1.4) { path in
                path.addEllipse(in: CGRect(x: 1, y: 1, width: 10, height: 10))
            }
        }
    }

    // MARK: Sea floor

    static func sand(scale: Double) -> SKTexture {
        Pen.picture(width: tileWidth, height: sandDepth, scale: scale) { pen in
            func ground(lowered: Double) -> CGPath {
                let edge = tracedEdge {
                    sandDepth - 2 - lowered + 1.4 * wave($0, count: 6) + 0.5 * wave($0, count: 17)
                }
                return closedDown(edge)
            }
            pen.fill(Palette.sandLine, ground(lowered: 0))
            pen.clipped(to: ground(lowered: 3)) {
                pen.verticalGradient(
                    [(Palette.sandTop, 0), (Palette.sandDeep, 0.75)], from: sandDepth, to: 0)
            }
            let random = ArtRandom(seed: 77)
            for index in 0..<46 {
                let x = random(10, tile - 10)
                let depth = random(9, 130)
                let size = random(1.2, 4)
                let isCoral = index.isMultiple(of: 9)
                let isTurquoise = index.isMultiple(of: 7)
                let color = isCoral ? Palette.coral : isTurquoise ? Palette.turquoise : Palette.pebble
                pen.ellipse(color, x: x, y: sandDepth - depth, radiusX: size * 1.5, radiusY: size)
            }
        }
    }

    /// Distant reef layers, from far to near.
    static func reefs(scale: Double) -> [SKTexture] {
        [
            reef(seed: 5, color: Palette.farReef, height: 92, size: 46, count: 7, scale: scale),
            reef(seed: 12, color: Palette.midReef, height: 66, size: 44, count: 7, scale: scale),
            reef(seed: 29, color: Palette.nearReef, height: 42, size: 32, count: 8, scale: scale),
        ]
    }

    private static func reef(
        seed: Int, color: UIColor, height: Double, size: Double, count: Int, scale: Double
    ) -> SKTexture {
        Pen.picture(width: tileWidth, height: reefHeight, scale: scale) { pen in
            let random = ArtRandom(seed: seed)
            let first = random(0, 6)
            let second = random(0, 6)
            func ground(_ x: Double) -> Double {
                height + 12 * wave(x, count: 2, shift: first) + 6 * wave(x, count: 5, shift: second)
            }
            pen.fill(color, closedDown(tracedEdge(ground)))

            for index in 0..<count {
                let x = (Double(index) + random(0.2, 0.8)) * tile / Double(count)
                let plantSize = size * random(0.7, 1.15)
                let kind = Int(random(0, 4))
                let lean = random(-0.15, 0.15)
                let base = ground(x)
                // Copies on both sides make the ends of the tile match.
                for shift in [-tile, 0, tile] {
                    let rootX = x + shift
                    let root = CGPoint(x: rootX, y: base)
                    switch kind {
                    case 0:
                        branch(
                            pen, color, from: CGPoint(x: rootX, y: base - 4), length: plantSize * 0.42,
                            angle: lean, width: plantSize * 0.13, depth: 3)
                    case 1: tubes(pen, color, at: root, size: plantSize)
                    case 2: fan(pen, color, at: root, size: plantSize)
                    default:
                        pen.ellipse(
                            color, x: rootX, y: base - 4, radiusX: plantSize * 0.8, radiusY: plantSize * 0.55)
                    }
                }
            }
        }
    }

    // MARK: Rocks

    /// Three rock columns whose top edge is the edge of the opening.
    static func rocks(scale: Double) -> [SKTexture] {
        [3, 8, 21].map { rock(seed: $0, scale: scale) }
    }

    /// The picture always covers the collision shape, so a crash never looks unfair.
    private static func rock(seed: Int, scale: Double) -> SKTexture {
        Pen.picture(width: rockWidth, height: rockHeight, scale: scale) { pen in
            let random = ArtRandom(seed: seed)
            let left = rockPad
            let right = rockPad + Config.rockWidth
            let top = rockHeight - rockPad

            pen.clipped(to: rockOutline(random, left: left, right: right, top: top)) {
                pen.rect(Palette.rockShade, x: 0, y: 0, width: rockWidth, height: rockHeight)
                stones(pen, random, left: left, right: right, top: top)
            }

            var y = top - 40
            while y > 0 {
                let x = left + random(15, 41)
                let color = random(0, 1) < 0.35 ? Palette.coral : Palette.turquoise
                if random(0, 1) < 0.5 {
                    branch(
                        pen, color, from: CGPoint(x: x, y: y - 12), length: 8,
                        angle: random(-0.25, 0.25), width: 2.6, depth: 2)
                } else {
                    polyps(pen, color, at: CGPoint(x: x, y: y), size: 1)
                }
                y -= random(62, 104)
            }
            lip(pen, random, left: left, right: right, top: top)
        }
    }

    private static func rockOutline(
        _ random: ArtRandom, left: Double, right: Double, top: Double
    ) -> CGPath {
        // Bumps only ever point outward from the collision shape.
        func side(_ edge: Double, _ direction: Double) -> [CGPoint] {
            stride(from: top - 6, to: -20, by: -15).map { y in
                CGPoint(x: edge + direction * random(0.3, 4), y: y)
            }
        }
        func addSmooth(_ points: [CGPoint], to path: CGMutablePath) {
            for (point, next) in zip(points, points.dropFirst()) {
                let middle = CGPoint(x: (point.x + next.x) / 2, y: (point.y + next.y) / 2)
                path.addQuadCurve(to: middle, control: point)
            }
        }
        let leftSide = side(left, -1)
        let rightSide = side(right, 1)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: left - 1, y: top - 4))
        addSmooth(leftSide, to: path)
        path.addLine(to: CGPoint(x: right, y: 0))
        addSmooth(rightSide.reversed(), to: path)
        path.addLine(to: CGPoint(x: right + 1, y: top - 4))
        path.closeSubpath()
        return path
    }

    /// Stacked stones, lit from the right by the sun.
    private static func stones(
        _ pen: Pen, _ random: ArtRandom, left: Double, right: Double, top: Double
    ) {
        var y = top + 4
        while y > -20 {
            let height = random(30, 58)
            let x = left - random(2, 8)
            let width = right + random(2, 8) - x
            pen.roundedRect(
                Palette.rockLight, x: x, y: y - height, width: width, height: height - 2, radius: 13)
            pen.roundedRect(
                Palette.rock, x: x - 4, y: y - height - 3, width: width - random(3, 7),
                height: height - 2, radius: 14)
            for _ in 0..<3 {
                let holeX = left + random(6, 46)
                let holeY = y - random(10, height - 6)
                let radiusX = random(1.5, 4)
                let radiusY = random(1, 2.4)
                pen.ellipse(Palette.rockShade, x: holeX, y: holeY, radiusX: radiusX, radiusY: radiusY)
            }
            y -= height
        }
    }

    /// Marks the edge of the opening. It reaches 3 units past the collision shape on every side.
    private static func lip(
        _ pen: Pen, _ random: ArtRandom, left: Double, right: Double, top: Double
    ) {
        let shape = Pen.roundedRect(
            x: left - 3, y: top - 15, width: Config.rockWidth + 6, height: 18, radius: 8)
        pen.fill(Palette.rock, shape)
        pen.clipped(to: shape) {
            pen.fill(Palette.turquoise) { path in
                path.move(to: CGPoint(x: left - 4, y: top + 4))
                path.addLine(to: CGPoint(x: left - 4, y: top - 4))
                for x in stride(from: left - 4, to: right + 4, by: 11) {
                    path.addQuadCurve(
                        to: CGPoint(x: x + 11, y: top - 3),
                        control: CGPoint(x: x + 5.5, y: top - random(7, 13)))
                }
                path.addLine(to: CGPoint(x: right + 6, y: top + 4))
            }
            pen.rect(
                Palette.paleTurquoise, x: left - 4, y: top + 0.6, width: Config.rockWidth + 8, height: 3)
        }
    }

    // MARK: Wide screens

    /// Reef wall beside the play area. x is the distance from the play area.
    static func wall(width: Double, height: Double, scale: Double) -> SKTexture {
        Pen.picture(width: width, height: height, scale: scale) { pen in
            pen.rect(Palette.walls[0], x: 0, y: 0, width: width, height: height)
            let layers = [(14.0, 4.0), (46.0, 8.0), (104.0, 13.0)]
            for (index, layer) in layers.enumerated() {
                let shift = Double(index)
                pen.fill(Palette.walls[index + 1]) { path in
                    path.move(to: CGPoint(x: width + 20, y: 0))
                    for y in stride(from: 0, through: height + 6, by: 6) {
                        let slow = sin(y / 38 + shift * 2)
                        let fast = 0.4 * sin(y / 13 + shift)
                        path.addLine(to: CGPoint(x: layer.0 + layer.1 * (slow + fast), y: y))
                    }
                    path.addLine(to: CGPoint(x: width + 20, y: height + 6))
                }
            }
            let random = ArtRandom(seed: 31)
            var y = 24.0
            while y < height {
                let x = random(26, max(30, width - 14))
                let color = random(0, 1) < 0.4 ? Palette.coral : Palette.turquoise
                if random(0, 1) < 0.5 {
                    branch(
                        pen, color, from: CGPoint(x: x, y: y), length: 11,
                        angle: random(-0.3, 0.3), width: 3.2, depth: 2)
                } else {
                    polyps(pen, color, at: CGPoint(x: x, y: y), size: 1.2)
                }
                y += random(46, 84)
            }
        }
    }

    // MARK: Plants

    private static func branch(
        _ pen: Pen, _ color: UIColor, from start: CGPoint, length: Double, angle: Double,
        width: Double, depth: Int
    ) {
        let end = start.moved(length, angle: angle)
        pen.line(color, from: start, to: end, width: width)
        guard depth > 0 else { return }
        for turn in [-0.5, 0.42] {
            branch(
                pen, color, from: end, length: length * 0.72, angle: angle + turn,
                width: width * 0.74, depth: depth - 1)
        }
    }

    private static func tubes(_ pen: Pen, _ color: UIColor, at root: CGPoint, size: Double) {
        let x = Double(root.x)
        let y = Double(root.y)
        for (offset, height) in [(-0.5, 0.6), (-0.16, 1.0), (0.2, 0.78), (0.5, 0.46)] {
            pen.line(
                color, from: CGPoint(x: x + offset * size * 0.7, y: y - 8),
                to: CGPoint(x: x + offset * size, y: y + height * size), width: size * 0.24)
        }
    }

    private static func fan(_ pen: Pen, _ color: UIColor, at root: CGPoint, size: Double) {
        for index in -4...4 {
            let angle = Double(index) * 0.2
            let length = size * (1.05 - abs(Double(index)) * 0.05)
            let end = root.moved(length, angle: angle)
            pen.line(color, from: CGPoint(x: root.x, y: root.y - 6), to: end, width: size * 0.055)
            pen.dot(color, x: end.x, y: end.y, radius: size * 0.075)
        }
    }

    private static func polyps(_ pen: Pen, _ color: UIColor, at root: CGPoint, size: Double) {
        let x = Double(root.x)
        let y = Double(root.y)
        for (dx, dy, radius) in [(0.0, 0.0, 3.4), (7.0, 4.0, 2.3), (2.0, 8.0, 1.8), (-6.0, 5.0, 1.6)] {
            pen.dot(color, x: x + dx * size, y: y + dy * size, radius: radius * size)
        }
    }

    // MARK: Repeating edges

    /// A wave that fits a whole number of times into one tile.
    private nonisolated static func wave(_ x: Double, count: Double, shift: Double = 0) -> Double {
        sin(x / tile * count * 2 * .pi + shift)
    }

    private nonisolated static func tracedEdge(_ height: (Double) -> Double) -> [CGPoint] {
        stride(from: 0, through: tileWidth + 6, by: 4).map { CGPoint(x: $0, y: height($0)) }
    }

    private nonisolated static func closedDown(_ edge: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: [CGPoint(x: 0, y: 0)] + edge)
        path.addLine(to: CGPoint(x: tileWidth + 6, y: 0))
        path.closeSubpath()
        return path
    }
}
