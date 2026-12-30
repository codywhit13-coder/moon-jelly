import MoonJellyRules
import SpriteKit

/// The stardust and rings that a premium jelly leaves behind.
final class PremiumTrail: SKNode {
    enum Dust: String, CaseIterable {
        case glint, star, flare, bolt, drop, ember, flame, petal, leaf, scale, snow, bubble

        fileprivate var picture: String { self == .bubble ? rawValue : "dust-\(rawValue)" }
    }

    private struct Speck {
        let node: SKSpriteNode
        var velocity: CGVector
        /// Upward acceleration.
        let lift: Double
        let spin: Double
        let size: Double
        let life: Double
        var age = 0.0
    }

    private struct Ring {
        let node: SKSpriteNode
        let y: Double
        var age = 0.0
    }

    private static let ringLife = 0.5
    /// Specks for each second.
    private static let rate = 22.0
    private var specks: [Speck] = []
    private var rings: [Ring] = []
    private var pictures: [Dust: SKTexture] = [:]
    private var ringPicture: SKTexture?
    private var owed = 0.0

    func drawPictures(scale: Double) {
        for dust in Dust.allCases {
            pictures[dust] = Art.texture(dust.picture, width: 12, height: 12, scale: scale)
        }
        ringPicture = Art.texture("ring", width: 74, height: 27, scale: scale)
    }

    /// Call this for every tap.
    func pulse(from jelly: CGPoint, look: PremiumLook) {
        let node = SKSpriteNode(texture: ringPicture)
        node.color = look.ring
        node.colorBlendFactor = 1
        node.position = CGPoint(x: jelly.x, y: jelly.y - 8)
        addChild(node)
        rings.append(Ring(node: node, y: jelly.y - 8))
        drawRing(rings[rings.count - 1])
        for _ in 0..<7 {
            add(
                look.dust[0], look: look,
                at: CGPoint(x: jelly.x + .random(in: -9...7), y: jelly.y - 12),
                velocity: CGVector(dx: Double.random(in: -60...20), dy: Double.random(in: -110 ... -30)),
                size: .random(in: 5...8), life: .random(in: 0.45...0.8))
        }
    }

    /// `jelly` is nil when nothing new should appear. `speed` is how fast the reef moves.
    func advance(by passed: Double, jelly: CGPoint?, look: PremiumLook, speed: Double) {
        owed = jelly == nil ? 0 : owed + passed * Self.rate
        while owed >= 1, let jelly {
            owed -= 1
            add(
                look.dust[Double.random(in: 0...1) < 0.4 ? 0 : 1], look: look,
                at: CGPoint(x: jelly.x + .random(in: -14...2), y: jelly.y + .random(in: -16...10)),
                velocity: CGVector(dx: Double.random(in: -14...4), dy: Double.random(in: -14...10)),
                size: .random(in: 3...6.5), life: .random(in: 0.6...1.4))
        }
        for index in specks.indices {
            specks[index].age += passed
            specks[index].velocity.dy += specks[index].lift * passed
            let speck = specks[index]
            speck.node.position.x += (speck.velocity.dx - speed) * passed
            speck.node.position.y += speck.velocity.dy * passed
            speck.node.zRotation += speck.spin * passed
            let progress = min(1, speck.age / speck.life)
            let size = speck.size * (1 - progress * 0.4)
            speck.node.size = CGSize(width: size, height: size)
            speck.node.alpha = min(1, (1 - progress) * 1.8)
        }
        for index in rings.indices {
            rings[index].age += passed
            rings[index].node.position.x -= speed * passed
            drawRing(rings[index])
        }
        specks.removeAll { speck in
            guard speck.age >= speck.life else { return false }
            speck.node.removeFromParent()
            return true
        }
        rings.removeAll { ring in
            guard ring.age >= Self.ringLife else { return false }
            ring.node.removeFromParent()
            return true
        }
    }

    func clear() {
        removeAllChildren()
        specks = []
        rings = []
    }

    private func drawRing(_ ring: Ring) {
        let progress = min(1, ring.age / Self.ringLife)
        let out = 1 - pow(1 - progress, 3)
        ring.node.position.y = ring.y - out * 10
        ring.node.size = CGSize(width: 18 + 56 * out, height: 7 + 20 * out)
        ring.node.alpha = (1 - progress) * 0.95
    }

    private func add(
        _ dust: Dust, look: PremiumLook, at start: CGPoint, velocity: CGVector, size: Double, life: Double
    ) {
        let node = SKSpriteNode(texture: pictures[dust])
        node.size = CGSize(width: size, height: size)
        node.position = start
        node.zRotation = .random(in: 0...(2 * .pi))
        node.zPosition = 0.1
        addChild(node)
        specks.append(
            Speck(
                node: node, velocity: velocity, lift: look.isRising ? 60 : -26, spin: .random(in: -2...2),
                size: size, life: life))
    }
}
