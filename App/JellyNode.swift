import MoonJellyRules
import SpriteKit

/// The jelly: a bell with a face, and tentacles that trail behind it.
final class JellyNode: SKNode {
    private static let pictureSize = 44.0

    private let bell = SKSpriteNode()
    private let tentacles = SKShapeNode()
    private var color = JellyColor.turquoise
    private var scale = 1.0
    private var happyPicture: SKTexture?
    private var crashedPicture: SKTexture?

    override init() {
        super.init()
        bell.size = CGSize(width: Self.pictureSize, height: Self.pictureSize)
        bell.zPosition = 0.2
        tentacles.lineWidth = 2.6
        tentacles.lineCap = .round
        tentacles.lineJoin = .round
        tentacles.fillColor = .clear
        addChild(tentacles)
        addChild(bell)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("JellyNode is created in code")
    }

    func drawPictures(scale: Double) {
        self.scale = scale
        happyPicture = Self.bellPicture(JellySkin(color), scale: scale)
        crashedPicture = Self.bellPicture(.crashed, hasCrashed: true, scale: scale)
    }

    func wear(_ newColor: JellyColor) {
        guard color != newColor else { return }
        color = newColor
        happyPicture = Self.bellPicture(JellySkin(color), scale: scale)
    }

    /// With `isCalm`, the jelly does not squash or sway.
    func update(velocity: Double, time: Double, sincePulse: Double, hasCrashed: Bool, isCalm: Bool) {
        let lift = velocity / Config.maxFallSpeed
        zRotation = hasCrashed ? -0.35 : lift * 0.16

        // A pulse squeezes the bell, then it springs back.
        let squeeze = isCalm ? 0 : exp(-sincePulse * 9) * cos(sincePulse * 18) * 0.16
        bell.xScale = 1 - squeeze
        bell.yScale = 1 + squeeze
        bell.texture = hasCrashed ? crashedPicture : happyPicture

        tentacles.strokeColor = (hasCrashed ? JellySkin.crashed : JellySkin(color)).tentacle
        tentacles.path = Self.tentaclePath(lift: lift, time: isCalm ? 0 : time, narrowing: 1 - squeeze)
    }

    private static func tentaclePath(lift: Double, time: Double, narrowing: Double) -> CGPath {
        let path = CGMutablePath()
        for (index, root) in [-10, -3.5, 3.5, 10].enumerated() {
            let length = (index.isMultiple(of: 3) ? 20 : 27) + lift * 6
            path.move(to: CGPoint(x: root * narrowing, y: -11))
            for step in 1...8 {
                let along = Double(step) / 8
                let spread = root * (1 - lift * 0.3 * along) * narrowing
                let trail = along * along * 9
                let sway = sin(time * 5 + Double(index) * 0.9 - along * 4) * 3 * along
                path.addLine(to: CGPoint(x: spread - trail + sway, y: -11 - along * length))
            }
        }
        return path
    }

    // MARK: Pictures

    /// The whole jelly in every color, for the ranks screen.
    static let portraits: [JellyColor: UIImage] = Dictionary(
        uniqueKeysWithValues: JellyColor.allCases.map { ($0, portrait(JellySkin($0))) })

    private static func portrait(_ skin: JellySkin) -> UIImage {
        Pen.image(width: pictureSize, height: 64, scale: 5) { pen in
            pen.context.translateBy(x: pictureSize / 2, y: 45)
            pen.stroke(skin.tentacle, width: 2.6) {
                $0.addPath(tentaclePath(lift: 0, time: 0, narrowing: 1))
            }
            drawBell(skin, hasCrashed: false, pen: pen)
        }
    }

    private static func bellPicture(
        _ skin: JellySkin, hasCrashed: Bool = false, scale: Double
    ) -> SKTexture {
        Pen.picture(width: pictureSize, height: pictureSize, scale: scale) { pen in
            pen.context.translateBy(x: pictureSize / 2, y: pictureSize / 2)
            drawBell(skin, hasCrashed: hasCrashed, pen: pen)
        }
    }

    private static func drawBell(_ skin: JellySkin, hasCrashed: Bool, pen: Pen) {
        let outline = bellOutline()
        pen.clipped(to: outline) {
            pen.verticalGradient([(skin.bellTop, 0), (skin.bellBottom, 1)], from: 17, to: -14)
        }
        pen.stroke(skin.line, width: 1.4) { $0.addPath(outline) }

        let tilt = CGAffineTransform(translationX: -6, y: 9.5).rotated(by: 0.6)
        pen.fill(UIColor.white.withAlphaComponent(0.55)) { path in
            path.addEllipse(in: CGRect(x: -4.2, y: -2.2, width: 8.4, height: 4.4), transform: tilt)
        }
        pen.dot(Palette.cheek, x: -4.5, y: -5, radius: 2.2)
        pen.dot(Palette.cheek, x: 11.5, y: -5, radius: 2.2)
        for eye in [-1.0, 8.0] {
            if hasCrashed {
                pen.line(
                    Palette.face, from: CGPoint(x: eye - 2, y: 1.5), to: CGPoint(x: eye + 2, y: -2.5),
                    width: 1.6)
                pen.line(
                    Palette.face, from: CGPoint(x: eye - 2, y: -2.5), to: CGPoint(x: eye + 2, y: 1.5),
                    width: 1.6)
            } else {
                pen.dot(Palette.face, x: eye, y: 0, radius: 2.5)
                pen.dot(.white, x: eye + 0.8, y: 0.9, radius: 0.9)
            }
        }
        pen.stroke(Palette.face, width: 1.5) { path in
            if hasCrashed {
                path.addEllipse(in: CGRect(x: 1.9, y: -8.6, width: 3.2, height: 3.2))
            } else {
                path.addArc(
                    center: CGPoint(x: 3.5, y: -4), radius: 2.6, startAngle: 1.1 * .pi,
                    endAngle: 1.9 * .pi, clockwise: false)
            }
        }
    }

    /// Always covers the collision circle.
    private static func bellOutline() -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -16, y: -8))
        path.addCurve(
            to: CGPoint(x: 0, y: 17), control1: CGPoint(x: -18, y: 6), control2: CGPoint(x: -10, y: 17))
        path.addCurve(
            to: CGPoint(x: 16, y: -8), control1: CGPoint(x: 10, y: 17), control2: CGPoint(x: 18, y: 6))
        let edge: [(end: CGPoint, control: CGPoint)] = [
            (CGPoint(x: 11, y: -13.5), CGPoint(x: 15.5, y: -13)),
            (CGPoint(x: 5, y: -14), CGPoint(x: 8, y: -11.5)),
            (CGPoint(x: -5, y: -14), CGPoint(x: 0, y: -15.5)),
            (CGPoint(x: -11, y: -13.5), CGPoint(x: -8, y: -11.5)),
            (CGPoint(x: -16, y: -8), CGPoint(x: -15.5, y: -13)),
        ]
        for curve in edge { path.addQuadCurve(to: curve.end, control: curve.control) }
        path.closeSubpath()
        return path
    }
}
