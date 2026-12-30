import MoonJellyRules
import SpriteKit

/// A premium jelly. The graphics chip draws the moving picture inside its bell with `assets/shaders/premium.txt`.
/// It is the same size as every other jelly. `preview/premium.js` does the same in a browser.
final class PremiumJelly: SKNode {
    /// How many colors each arm is drawn in.
    private static let bands = 12
    /// Points along each arm, after the one hidden behind the bell.
    static let armSteps = bands * 2
    private static let dark = UIColor(hex: 0x0C0322)
    private static let crashedArm = UIColor(hex: 0x5D5180)

    private let halo = SKSpriteNode()
    private let glow = SKSpriteNode()
    private let rays = [SKSpriteNode(), SKSpriteNode()]
    private let armEdges = SKShapeNode()
    private let arms = (0..<PremiumJelly.bands).map { _ in SKShapeNode() }
    /// Two for each arm: one that keeps running, and one sent down by every pulse.
    private let beads = (0..<8).map { _ in (light: SKSpriteNode(), core: SKSpriteNode()) }
    private let bell = SKSpriteNode()
    private let face = SKSpriteNode()
    private let time = SKUniform(name: "p_time", float: 0)
    private let power = SKUniform(name: "p_power", float: 1)
    private let skirt = SKUniform(name: "p_skirt", float: 0)
    private var look: PremiumLook?
    private var masks: [SKTexture] = []
    private var faces: [SKTexture] = []
    private var crashedFace: SKTexture?

    override init() {
        super.init()
        for (node, z) in [(halo, 0), (glow, 0.01), (rays[0], 0.02), (rays[1], 0.03), (bell, 0.3), (face, 0.4)]
            as [(SKSpriteNode, CGFloat)]
        {
            node.zPosition = z
            addChild(node)
        }
        halo.size = CGSize(width: 104, height: 104)
        glow.position.y = 2
        for node in [halo, glow] + rays { node.colorBlendFactor = 1 }
        for node in [glow] + rays { node.blendMode = .add }
        for (index, ray) in rays.enumerated() {
            let size = index == 0 ? 104 : 104 * 0.86
            ray.size = CGSize(width: size, height: size)
            ray.position.y = 3
            ray.color = UIColor(hex: 0xFFC860)
        }
        armEdges.strokeColor = Self.dark
        armEdges.lineWidth = 5.4
        armEdges.zPosition = 0.05
        for (index, arm) in arms.enumerated() {
            arm.lineWidth = 2.7
            arm.zPosition = 0.1 + CGFloat(index) * 0.001
        }
        for node in [armEdges] + arms {
            node.lineCap = .round
            node.lineJoin = .round
            node.fillColor = .clear
            addChild(node)
        }
        for bead in beads {
            bead.light.size = CGSize(width: 15, height: 15)
            bead.light.blendMode = .add
            bead.light.zPosition = 0.2
            bead.core.size = CGSize(width: 7, height: 7)
            bead.core.zPosition = 0.21
            for node in [bead.light, bead.core] {
                node.colorBlendFactor = 1
                addChild(node)
            }
        }
        for node in [bell, face] {
            node.size = CGSize(width: Art.jellySize, height: Art.jellySize)
            node.anchorPoint = CGPoint(x: 0.5, y: Art.jellyCenter / Art.jellySize)
        }
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("PremiumJelly is created in code")
    }

    /// `name` is the name of its part of the shader file. `scale` is pixels per unit.
    func wear(_ newLook: PremiumLook, named name: String, scale: Double) {
        look = newLook
        func picture(_ name: String) -> SKTexture {
            Art.texture(name, width: Art.jellySize, height: Art.jellySize, scale: scale)
        }
        masks = (1...3).map { picture("premium-mask-\($0)") }
        faces = (1...3).map { picture("premium-face-\(newLook.isPale ? "pale" : "dark")-\($0)") }
        crashedFace = picture("premium-face-crashed")
        let soft = picture("soft")
        halo.texture = soft
        halo.color = newLook.halo
        glow.texture = soft
        glow.color = newLook.glow
        for bead in beads {
            bead.light.texture = soft
            bead.light.color = newLook.glow
            bead.core.texture = soft
            bead.core.color = newLook.bead
        }
        if newLook.hasRays {
            let picture = Art.texture("rays", width: 104, height: 104, scale: scale)
            for ray in rays { ray.texture = picture }
        }
        skirt.floatValue = newLook.skirt
        bell.shader = SKShader(source: Self.source(for: name), uniforms: [time, power, skirt])
    }

    private static func source(for name: String) -> String {
        let parts = shaderParts
        guard let tools = parts["tools"], let skin = parts[name], let bell = parts["bell"] else {
            assertionFailure("Missing shader: \(name)")
            return "void main() { gl_FragColor = texture2D(u_texture, v_tex_coord); }"
        }
        return tools + skin + bell
    }

    /// The parts of the shader file by name. Each one starts with a line like "//# tools".
    private static let shaderParts: [String: String] = {
        guard let path = Bundle.main.path(forResource: "premium", ofType: "txt"),
            let text = try? String(contentsOfFile: path, encoding: .utf8)
        else { return [:] }
        var parts: [String: String] = [:]
        for part in text.components(separatedBy: "\n//# ").dropFirst() {
            guard let end = part.firstIndex(of: "\n") else { continue }
            parts[String(part[..<end])] = String(part[end...]) + "\n"
        }
        return parts
    }()

    // MARK: Animation

    /// `lines` are the arms, `pose` is 0 to 2 and `since` is the time since the last pulse.
    func show(
        lines: [[CGPoint]], pose: Int, squash: Double, time now: Double, since: Double, hasCrashed: Bool
    ) {
        guard let look, masks.count == 3 else { return }
        let flash = hasCrashed ? 0 : exp(-since * 5)
        time.floatValue = Float(now)
        power.floatValue = hasCrashed ? 0.12 : Float(1 + flash * 0.9)

        halo.alpha = hasCrashed ? 0.3 : 0.8
        glow.isHidden = hasCrashed
        glow.alpha = 0.6 + flash * 0.35
        glow.size = CGSize(width: 92 + flash * 24, height: 92 + flash * 24)
        for (index, ray) in rays.enumerated() {
            ray.isHidden = hasCrashed || !look.hasRays
            ray.zRotation = index == 0 ? now * 0.12 : 1 - now * 0.09
            ray.alpha = 0.6 + 0.12 * sin(now * 2.1 + (index == 0 ? 9 : 7.7))
        }

        bell.texture = masks[pose]
        face.texture = hasCrashed ? crashedFace : faces[pose]
        for node in [bell, face] {
            node.xScale = 1 - squash
            node.yScale = 1 + squash
        }
        drawArms(lines, look: look, hasCrashed: hasCrashed)
        moveBeads(along: lines, time: now, since: since, isHidden: hasCrashed)
    }

    private func drawArms(_ lines: [[CGPoint]], look: PremiumLook, hasCrashed: Bool) {
        let whole = CGMutablePath()
        for line in lines { whole.addLines(between: line) }
        armEdges.path = whole
        // The color changes in bands along each arm.
        for (band, arm) in arms.enumerated() {
            let path = CGMutablePath()
            let first = band == 0 ? 0 : band * 2 + 1
            for line in lines { path.addLines(between: Array(line[first..<min(line.count, band * 2 + 4)])) }
            arm.path = path
            arm.strokeColor = hasCrashed ? Self.crashedArm : look.arm(at: Double(band) / Double(Self.bands - 1))
        }
    }

    private func moveBeads(along lines: [[CGPoint]], time: Double, since: Double, isHidden: Bool) {
        for (index, bead) in beads.enumerated() {
            let arm = index / 2
            let isSteady = index.isMultiple(of: 2)
            let along = isSteady ? (time * 0.55 + Double(arm) * 0.27).truncatingRemainder(dividingBy: 1) : since * 2.6
            let isGone = isHidden || along >= 1 || arm >= lines.count
            bead.light.isHidden = isGone
            bead.core.isHidden = isGone
            guard !isGone else { continue }
            // Between two points, so it does not move in steps.
            let place = along * Double(Self.armSteps)
            let from = lines[arm][1 + Int(place)]
            let to = lines[arm][min(lines[arm].count - 1, 2 + Int(place))]
            let part = CGFloat(place - place.rounded(.down))
            let point = CGPoint(x: from.x + (to.x - from.x) * part, y: from.y + (to.y - from.y) * part)
            bead.light.position = point
            bead.core.position = point
            bead.light.alpha = isSteady ? 0.8 : 1
        }
    }
}
