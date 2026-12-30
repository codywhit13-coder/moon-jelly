import MoonJellyRules
import SpriteKit

/// The jelly: three drawings for each pulse, and tentacles that trail behind.
final class JellyNode: SKNode {
    /// What the jelly is doing. Only for animation.
    struct Motion {
        var velocity = 0.0
        var time = 0.0
        var sincePulse = 10.0
        /// Nil unless the run has ended.
        var sinceCrash: Double?
        var isWaiting = true
        var isCalm = false

        /// Upward speed from -1 to about 1.
        var lift: Double { velocity / Config.maxFallSpeed }
        /// While it waits, the jelly pulses by itself.
        var sinceSqueeze: Double {
            guard !isCalm else { return 10 }
            return isWaiting ? min(sincePulse, time.truncatingRemainder(dividingBy: 1.9)) : sincePulse
        }
    }

    private let body = SKSpriteNode()
    private let tentacleEdges = SKShapeNode()
    private let tentacles = SKShapeNode()
    private let tentacleTips = SKShapeNode()
    /// Takes the place of the drawings above while a premium color is worn.
    private let premium = PremiumJelly()
    private(set) var premiumLook: PremiumLook?
    private var color = JellyColor.turquoise
    private var scale = 1.0
    private var poses: [SKTexture] = []
    private var crashedPicture: SKTexture?
    private var tilt = 0.0
    /// How far the jelly has sunk since the crash.
    private var fall = 0.0

    override init() {
        super.init()
        body.size = CGSize(width: Art.jellySize, height: Art.jellySize)
        body.anchorPoint = CGPoint(x: 0.5, y: Art.jellyCenter / Art.jellySize)
        body.zPosition = 0.3
        tentacles.zPosition = 0.1
        tentacleTips.zPosition = 0.15
        tentacleEdges.strokeColor = Palette.ink
        for (node, width) in [(tentacleEdges, 5.2), (tentacles, 2.4), (tentacleTips, 2.4)] {
            node.lineWidth = width
            node.lineCap = .round
            node.lineJoin = .round
            node.fillColor = .clear
            addChild(node)
        }
        addChild(body)
        premium.isHidden = true
        addChild(premium)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("JellyNode is created in code")
    }

    func drawPictures(scale: Double) {
        self.scale = scale
        drawPoses()
    }

    func wear(_ newColor: JellyColor) {
        guard color != newColor else { return }
        color = newColor
        premiumLook = PremiumLook(newColor)
        drawPoses()
    }

    private func drawPoses() {
        premium.isHidden = premiumLook == nil
        for node in [body, tentacles, tentacleTips, tentacleEdges] { node.isHidden = premiumLook != nil }
        if let premiumLook {
            premium.wear(premiumLook, named: color.rawValue, scale: scale)
            poses = []
            return
        }
        let tip = Palette.tentacleTip(color)
        tentacleTips.strokeColor = tip ?? .clear
        crashedPicture = picture(tip == nil ? "jelly-crashed" : "jelly-\(color.rawValue)-crashed")
        poses = (1...3).map { picture("jelly-\(color.rawValue)-\($0)") }
    }

    private func picture(_ name: String) -> SKTexture {
        Art.texture(name, width: Art.jellySize, height: Art.jellySize, scale: scale)
    }

    // MARK: Animation

    /// `room` is the distance from the jelly's center to where it comes to rest on the sea floor.
    func advance(by passed: Double, motion: Motion, room: Double) {
        let target: Double
        let rate: Double
        if let sinceCrash = motion.sinceCrash {
            target = 1.15
            rate = 7
            if sinceCrash > 0.16 {
                fall = min(fall + 380 * min(1, (sinceCrash - 0.16) * 2.6) * passed, max(0, room))
            }
        } else {
            fall = 0
            let lift = motion.lift
            if motion.isCalm {
                target = 0
            } else if motion.isWaiting {
                target = 0.1
            } else {
                target = lift > 0 ? lift * Juice.riseTilt : -pow(-lift, 1.3) * Juice.diveTilt
            }
            // Nose up at once after a pulse, then a slow lean into the dive.
            rate = target > tilt ? Juice.riseRate : Juice.diveRate
        }
        tilt += (target - tilt) * (1 - exp(-passed * rate))
    }

    /// `y` is where the rules say the jelly is.
    func show(_ motion: Motion, y: Double) {
        let bob = motion.isWaiting && !motion.isCalm ? 5 * sin(motion.time * 3.3) : 0
        var knock = 0.0
        let squash: Double
        if let sinceCrash = motion.sinceCrash {
            knock = motion.isCalm ? 0 : 12 * (1 - exp(-sinceCrash * 14))
            squash = motion.isCalm ? 0 : -0.2 * exp(-sinceCrash * 12)
        } else {
            let since = motion.sinceSqueeze
            squash = exp(-since * 9) * cos(since * 18) * 0.13
        }
        position = CGPoint(x: Config.jellyX - knock, y: y + bob - fall)
        zRotation = tilt
        body.xScale = 1 - squash
        body.yScale = 1 + squash

        let hasCrashed = motion.sinceCrash != nil
        let since = motion.sinceSqueeze
        let pose = since < Juice.squeezeTime ? 1 : since < Juice.glideTime ? 2 : 0
        let time = motion.isCalm ? 0 : motion.time
        guard premiumLook == nil else {
            premium.show(
                lines: Self.tentacles(
                    lift: motion.lift, time: time, narrowing: 1 - squash, steps: PremiumJelly.armSteps),
                // Any moment will do for a picture that stands still.
                pose: hasCrashed ? 0 : pose, squash: squash, time: motion.isCalm ? 3 : motion.time, since: since,
                hasCrashed: hasCrashed)
            return
        }
        if hasCrashed {
            body.texture = crashedPicture
        } else if poses.count == 3 {
            body.texture = poses[pose]
        }
        tentacles.strokeColor = hasCrashed ? Palette.crashedTentacle : Palette.tentacle(color)
        let path = CGMutablePath()
        let tips = CGMutablePath()
        for line in Self.tentacles(lift: motion.lift, time: time, narrowing: 1 - squash, steps: 8) {
            path.addLines(between: line)
            tips.addLines(between: Array(line.suffix(4)))
        }
        tentacleEdges.path = path
        tentacles.path = path
        tentacleTips.isHidden = hasCrashed || Palette.tentacleTip(color) == nil
        if !tentacleTips.isHidden { tentacleTips.path = tips }
    }

    /// The points of each tentacle, from the top down.
    private static func tentacles(lift: Double, time: Double, narrowing: Double, steps: Int) -> [[CGPoint]] {
        var lines: [[CGPoint]] = []
        for (index, root) in [-12, -4.6, 4.6, 12].enumerated() {
            let length = (index.isMultiple(of: 3) ? 26 : 33) + lift * 7
            // The top end is hidden behind the bell.
            var line = [CGPoint(x: root * narrowing, y: -3)]
            for step in 0...steps {
                let along = Double(step) / Double(steps)
                let spread = root * (1 - lift * 0.35 * along) * narrowing
                let trail = along * along * 11
                let sway = sin(time * 5.5 + Double(index) * 0.9 - along * 4) * 3.4 * along
                line.append(CGPoint(x: spread - trail + sway, y: -9 - along * length))
            }
            lines.append(line)
        }
        return lines
    }
}
