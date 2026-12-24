import MoonJellyRules
import SpriteKit

/// Small pictures that fly away from the jelly: puffs, bubbles, sparks and bits of rock.
final class Particles: SKNode {
    enum Kind: String, CaseIterable {
        case puff, bubble, spark, shard

        /// Sparks and rock fly in front of the jelly.
        var isInFront: Bool { self == .spark || self == .shard }
    }

    struct Launch {
        var offset = CGVector.zero
        var velocity: CGVector
        var size: Double
        var life: Double
        /// Upward acceleration.
        var lift = 0.0
        /// How much bigger it gets by the end.
        var growth = 0.0
        var spin = 0.0
    }

    private struct Particle {
        let node: SKSpriteNode
        let kind: Kind
        var launch: Launch
        var age = 0.0
    }

    private var particles: [Particle] = []
    private var pictures: [Kind: SKTexture] = [:]

    func drawPictures(scale: Double) {
        for kind in Kind.allCases {
            pictures[kind] = Art.texture(kind.rawValue, width: 24, height: 24, scale: scale)
        }
    }

    func emit(_ kind: Kind, from start: CGPoint, _ launch: Launch) {
        let node = SKSpriteNode(texture: pictures[kind])
        node.size = CGSize(width: launch.size, height: launch.size)
        node.position = CGPoint(x: start.x + launch.offset.dx, y: start.y + launch.offset.dy)
        node.zRotation = .random(in: 0...(2 * .pi))
        node.zPosition = kind.isInFront ? 9 : 7
        addChild(node)
        particles.append(Particle(node: node, kind: kind, launch: launch))
    }

    /// Sends pictures out in every direction. `make` gives each one its size and life.
    func burst(
        _ kind: Kind, count: Int, speed: Double, from start: CGPoint, make: () -> Launch
    ) {
        let first = Double.random(in: 0...(2 * .pi))
        for index in 0..<count {
            let angle = first + Double(index) / Double(count) * 2 * .pi + Double.random(in: -0.2...0.2)
            let pace = speed * Double.random(in: 0.6...1.1)
            var launch = make()
            launch.velocity = CGVector(dx: cos(angle) * pace, dy: sin(angle) * pace)
            emit(kind, from: start, launch)
        }
    }

    func advance(by passed: Double) {
        for index in particles.indices {
            particles[index].age += passed
            particles[index].launch.velocity.dy += particles[index].launch.lift * passed
            let particle = particles[index]
            let progress = min(1, particle.age / particle.launch.life)
            particle.node.position.x += particle.launch.velocity.dx * passed
            particle.node.position.y += particle.launch.velocity.dy * passed
            particle.node.zRotation += particle.launch.spin * passed
            particle.node.alpha = min(1, (1 - progress) * 2)
            let twinkle = particle.kind == .spark ? sin(.pi * min(1, progress + 0.25)) : 1
            let size = particle.launch.size * (1 + particle.launch.growth * progress) * twinkle
            particle.node.size = CGSize(width: size, height: size)
        }
        particles.removeAll { particle in
            guard particle.age >= particle.launch.life else { return false }
            particle.node.removeFromParent()
            return true
        }
    }

    func clear() {
        for particle in particles { particle.node.removeFromParent() }
        particles = []
    }
}
