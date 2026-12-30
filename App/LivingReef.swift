import MoonJellyRules
import SpriteKit

/// Everything that lives behind and in front of the rocks. The scene changes along the way, and nothing here affects
/// the rules. `preview/living.js` does the same in a browser.
final class LivingReef: SKNode {
    /// What is happening in the game.
    struct Moment {
        let score: Int
        let isRunning: Bool
        let jellyY: Double
        let speed: Double
        let isCalm: Bool
    }

    /// How far layers move up or down as the jelly swims from one end to the other.
    static let farTilt = 4.0
    static let nearTilt = 14.0
    /// Height of the water's surface.
    private static let surface = 564.0
    private static let signTime = 2.4

    /// The bottom of the screen, in play-area units.
    var bottom = 0.0 {
        // The weed in front depends on the room below the sea floor.
        didSet { if bottom != oldValue { blur.clear() } }
    }
    /// The top of the screen. The night reaches all the way up.
    var top = 0.0 {
        didSet { night.size.height = max(Art.waterHeight, top - Art.waterBottom) }
    }
    /// How much of each picture in `dusk` shows.
    private var duskAmounts: [Double] {
        guard reef == .sunset else { return [0, 0] }
        return [min(1, darkness / 0.38), min(1, max(0, (darkness - 0.38) / 0.6))]
    }
    /// The plain color above the water picture, which follows the sun too.
    var skyColor: UIColor {
        zip(Self.dusk, duskAmounts).reduce(Palette.plain(reef ?? .sunset).sky) { color, next in
            color.mixed(with: Palette.plain(next.0).sky, by: next.1)
        }
    }
    private var room: Double { Config.floorHeight - bottom - 6 }
    /// From 1 when the jelly is at the bottom to -1 at the top.
    private(set) var tilt = 0.0

    // Farther layers are slower.
    private let marks = Layer(z: 1.4, speed: 0.15, spacing: 150...215, tilt: 9)
    private let farWeed = Layer(z: 1.7, speed: 0.2, spacing: 26...60, tilt: 11)
    private let lanterns = Layer(z: 1.9, speed: 0.24, spacing: 120...210, tilt: LivingReef.nearTilt)
    private let nearWeed = Layer(z: 2.3, speed: 0.4, spacing: 46...100, tilt: 20)
    /// Dark and out of focus, in front of everything.
    private let blur = Layer(z: 6.7, speed: 1.45, spacing: 190...380, tilt: 0)

    /// Pink and then moonlit water, which appear one after the other as the sun goes down over the sunset reef.
    private let duskWater = [SKSpriteNode(), SKSpriteNode()]
    private let duskFar = [Strip(z: 1.12), Strip(z: 1.24)]
    private let beams = (0..<7).map { _ in SKSpriteNode() }
    private let mist = SKSpriteNode()
    private let night = SKSpriteNode()
    private let glowers = (0..<6).map { _ in (light: SKSpriteNode(), jelly: SKSpriteNode()) }
    private let motes = (0..<34).map { _ in SKSpriteNode() }
    private let moteLights = (0..<34).map { _ in SKSpriteNode() }
    private let ripples = (0..<30).map { _ in SKSpriteNode() }
    private let whale = SKSpriteNode()
    private let turtle = SKNode()
    private let turtleShell = SKSpriteNode()
    private let paddles = [SKSpriteNode(), SKSpriteNode()]
    private var schools: [School] = []

    // The graphics chip bends weed and the whale's tail.
    private let current = SKUniform(name: "w_time", float: 0)
    private let sway = SKUniform(name: "w_sway", float: 0)
    private lazy var weedShader: SKShader = {
        let shader = SKShader(source: Self.weedSource, uniforms: [current, sway])
        shader.attributes = [SKAttribute(name: "a_weed", type: .vectorFloat3)]
        return shader
    }()

    private var reef: ReefStyle?
    private var textures: [String: SKTexture] = [:]
    private var loading: Task<Void, Never>?
    private var place = Place.shallows
    /// From 0 by day to 1 at night.
    private var darkness = 0.0
    private var signAge = LivingReef.signTime
    private var flow = 0.0
    private var lookY = Config.playHeight / 2
    /// From 0 to 1 just after a tap. It scatters the fish.
    private var alarm = 0.0
    /// `way` is 1 when it swims to the right, and -1 to the left.
    private var whaleState: (x: Double, y: Double, size: Double, way: Double)?
    private var turtleState: (x: Double, y: Double, way: Double)?

    override init() {
        super.init()
        for layer in layers { addChild(layer.holder) }
        for (index, water) in duskWater.enumerated() {
            water.anchorPoint = .zero
            water.position.y = Art.waterBottom
            water.size = CGSize(width: Config.playWidth, height: Art.waterHeight)
            water.zPosition = 0.05 + CGFloat(index) * 0.01
            water.name = "water-\(Self.dusk[index].rawValue)"
            addChild(water)
            addChild(duskFar[index])
        }
        for (index, beam) in beams.enumerated() {
            beam.name = "beam"
            // Turns around a point at the surface.
            beam.anchorPoint = CGPoint(x: 0.9, y: 1)
            beam.size = CGSize(
                width: 124 * (0.9 + Double(index % 3) * 0.75), height: 474 - Double(index % 2) * 90)
            beam.blendMode = .add
            beam.zPosition = 0.2 + CGFloat(index) * 0.01
        }
        mist.texture = Self.gradient
        mist.anchorPoint = .zero
        mist.position = CGPoint(x: -4, y: 30)
        mist.size = CGSize(width: Config.playWidth + 8, height: 300)
        mist.zPosition = 1.6
        night.anchorPoint = .zero
        night.position = CGPoint(x: -4, y: Art.waterBottom)
        night.size = CGSize(width: Config.playWidth + 8, height: Art.waterHeight)
        night.blendMode = .multiply
        night.zPosition = 2.4
        for (index, glower) in glowers.enumerated() {
            let isTeal = index % 2 == 1
            glower.light.name = "soft"
            glower.light.color = UIColor(hex: isTeal ? 0x6EEBE6 : 0xFF96D2)
            glower.jelly.name = "glower"
            glower.jelly.color = UIColor(hex: isTeal ? 0xA8FFF2 : 0xFFC4E6)
            glower.jelly.anchorPoint = CGPoint(x: 0.5, y: 2.14 / 3.14)
            glower.light.zPosition = 2.42
            glower.jelly.zPosition = 2.43
        }
        for (index, mote) in motes.enumerated() {
            let depth = Self.depth(ofMote: index)
            let size = (0.6 + depth * 1.1) * 2
            mote.texture = Self.disc
            mote.color = UIColor(hex: 0xFFF6E0)
            mote.size = CGSize(width: size, height: size)
            mote.zPosition = depth > 0.95 ? 6.62 : 2.62
            moteLights[index].name = "soft"
            moteLights[index].color = UIColor(hex: 0x78FFEB)
            moteLights[index].size = CGSize(width: size * 6, height: size * 6)
            moteLights[index].zPosition = depth > 0.95 ? 6.61 : 2.61
        }
        for ripple in ripples {
            ripple.texture = Self.disc
            ripple.zPosition = 6.6
        }
        let lights: [SKSpriteNode] =
            beams + glowers.flatMap { [$0.light, $0.jelly] } + moteLights + ripples
        for light in lights { light.blendMode = .add }
        for node in lights + motes + [mist] {
            node.colorBlendFactor = 1
            addChild(node)
        }
        addChild(night)
        buildAnimals()
        restart(isNewRun: false)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("LivingReef is created in code")
    }

    private var layers: [Layer] { [marks, farWeed, lanterns, nearWeed, blur] }

    // MARK: Pictures

    /// Pictures that `preview/more-art.js` draws, with their sizes in play-area units.
    private enum Picture: String, CaseIterable {
        case arch, spires, gate, lantern, pagoda, whale, turtle, paddle
        case farWeed = "weed-far"
        case nearWeed = "weed-near"
        case nearFish = "fish-near"
        case farFish = "fish-far"

        var size: (width: Double, height: Double) {
            switch self {
            case .arch: (230, 206)
            case .spires: (170, 226)
            case .gate: (236, 222)
            case .lantern: (64, 122)
            case .pagoda: (206, 240)
            case .whale: (250, 110)
            case .turtle: (66, 34)
            case .paddle: (22, 30)
            case .farWeed, .nearWeed: (130, 316)
            case .nearFish: (28, 16)
            case .farFish: (20, 12)
            }
        }

        /// Height of the point it stands on, hangs from or turns around.
        var foot: Double {
            switch self {
            case .arch, .spires, .gate, .lantern, .pagoda: 14
            case .farWeed, .nearWeed: 8
            case .whale: 55
            case .turtle: 16
            case .paddle: 27
            case .nearFish: 8
            case .farFish: 6
            }
        }
    }

    /// The styles that a sunset reef passes through as it gets dark. Straight from orange to blue would look gray.
    private static let dusk = [ReefStyle.candy, .moonlight]

    private static func colors(of reef: ReefStyle) -> (mist: UIColor, night: UIColor) {
        switch reef {
        case .sunset: (UIColor(hex: 0xFFBE8C), UIColor(hex: 0x8D80DC))
        case .moonlight: (UIColor(hex: 0xBEDCFA), UIColor(hex: 0x4A50A8))
        case .kelp: (UIColor(hex: 0xD7F0B4), UIColor(hex: 0x2F7488))
        case .candy: (UIColor(hex: 0xFFCDE6), UIColor(hex: 0x7A4CC0))
        }
    }

    /// The pictures are made in the background, and the reef comes to life when they are ready.
    func drawPictures(of newReef: ReefStyle, scale: Double) {
        if reef != newReef { isHidden = true }
        reef = newReef
        var requests: [String: Art.Request] = [
            "beam": .init(name: "beam", width: 124, height: 300),
            "glower": .init(name: "glower", width: 40, height: 44),
            "blur": .init(name: "blur", width: 150, height: 120),
            "soft": .init(name: "soft", width: 64, height: 64),
        ]
        for picture in Picture.allCases {
            requests[picture.rawValue] = .init(
                name: picture.rawValue, reef: newReef, width: picture.size.width, height: picture.size.height)
        }
        if newReef == .sunset {
            for style in Self.dusk {
                requests["water-\(style.rawValue)"] = .init(
                    name: "water", reef: style, width: Config.playWidth, height: Art.waterHeight)
                requests["far-\(style.rawValue)"] = .init(
                    name: "far", reef: style, width: Art.tileWidth, height: Art.farHeight)
            }
        }
        loading?.cancel()
        loading = Task { [weak self, requests] in
            let images = await Art.pictures(requests, scale: scale)
            guard !Task.isCancelled else { return }
            self?.use(images, reef: newReef)
        }
    }

    private func use(_ images: [String: UIImage], reef: ReefStyle) {
        textures = images.mapValues { SKTexture(image: $0) }
        for node in children { dress(node) }
        for (index, strip) in duskFar.enumerated() {
            strip.show(textures["far-\(Self.dusk[index].rawValue)"], height: Art.farHeight)
        }
        let mistColor = Self.colors(of: reef).mist
        for node in beams + ripples + [mist] { node.color = mistColor }
        isHidden = false
    }

    /// Gives a picture and everything on it their new textures.
    private func dress(_ node: SKNode) {
        if let sprite = node as? SKSpriteNode, let name = sprite.name { sprite.texture = textures[name] }
        for child in node.children { dress(child) }
    }

    private func sprite(_ picture: Picture, size: Double = 1) -> SKSpriteNode {
        let node = SKSpriteNode(texture: textures[picture.rawValue])
        style(node, as: picture, size: size)
        return node
    }

    private func style(_ node: SKSpriteNode, as picture: Picture, size: Double = 1) {
        node.name = picture.rawValue
        node.size = CGSize(width: picture.size.width * size, height: picture.size.height * size)
        node.anchorPoint = CGPoint(x: 0.5, y: picture.foot / picture.size.height)
    }

    /// Solid at the bottom and clear at the top.
    private static let gradient = drawn(CGSize(width: 4, height: 128)) { context in
        for row in 0..<128 {
            context.setFillColor(UIColor(white: 1, alpha: Double(row) / 127).cgColor)
            context.fill(CGRect(x: 0, y: row, width: 4, height: 1))
        }
    }

    private static let disc = drawn(CGSize(width: 32, height: 32)) { context in
        context.setFillColor(UIColor.white.cgColor)
        context.fillEllipse(in: CGRect(x: 1, y: 1, width: 30, height: 30))
    }

    private static func drawn(_ size: CGSize, draw: (CGContext) -> Void) -> SKTexture {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        return SKTexture(
            image: UIGraphicsImageRenderer(size: size, format: format).image { draw($0.cgContext) })
    }

    // MARK: Shaders. They bend a picture by looking a little to the side of each point.

    /// `a_weed` is where it is in its swing, its size and its width. The top bends more than the foot.
    private static let weedSource = """
        void main() {
          float t = v_tex_coord.y;
          float bend = (sin(w_time * 0.9 + a_weed.x - t * 3.4) * 15.0 * a_weed.y + w_sway * 10.0 * t) * t;
          gl_FragColor = texture2D(u_texture, vec2(v_tex_coord.x - bend / a_weed.z, t));
        }
        """

    /// The tail beats up and down. The number at the end lets some of the water show through.
    private static let whaleSource = """
        void main() {
          float back = max(0.0, 0.62 - v_tex_coord.x) / 0.62;
          float lift = sin(w_time * 1.1 + back * 0.6) * 13.0 * back * back;
          gl_FragColor = texture2D(u_texture, vec2(v_tex_coord.x, v_tex_coord.y - lift / 110.0)) * 0.85;
        }
        """

    // MARK: Things that stand on the sea floor

    private func makeMark() -> SKSpriteNode? {
        let choices: [Picture] =
            switch place {
            case .shallows: [.arch, .spires, .spires]
            case .kelpForest: [.spires, .arch]
            case .sunkenGates: [.gate, .pagoda, .gate, .lantern]
            case .moonlitDeep: [.gate, .lantern, .arch, .lantern]
            }
        guard let picture = choices.randomElement() else { return nil }
        let size = Double.random(in: 0.8...1.05)
        let node = picture == .lantern ? makeLantern(size: size, z: 1.4) : sprite(picture, size: size)
        node.position.y = 58
        return node
    }

    /// `z` is the layer's, because its light belongs in front of the night.
    private func makeLantern(size: Double, z: CGFloat) -> SKSpriteNode {
        let lantern = sprite(.lantern, size: size)
        let light = SKSpriteNode(texture: textures["soft"])
        light.name = "soft"
        light.color = UIColor(hex: 0xFFC46E)
        light.colorBlendFactor = 1
        light.blendMode = .add
        light.size = CGSize(width: 128 * size, height: 128 * size)
        light.position.y = 62 * size
        light.zPosition = 2.45 - z
        lantern.addChild(light)
        return lantern
    }

    private func makeWeed(_ picture: Picture, height: Double, foot: Double) -> SKSpriteNode {
        let size = height / 300
        let node = sprite(picture)
        node.size = CGSize(
            width: picture.size.width * min(1.25, max(0.7, size)), height: picture.size.height * size)
        node.position.y = foot
        node.shader = weedShader
        node.setValue(
            SKAttributeValue(vectorFloat3: [Float.random(in: 0...6), Float(size), Float(node.size.width)]),
            forAttribute: "a_weed")
        return node
    }

    private func makeFarWeed() -> SKSpriteNode? {
        guard place == .kelpForest || Double.random(in: 0...1) < 0.16 else { return nil }
        return makeWeed(.farWeed, height: .random(in: 230...430), foot: 46)
    }

    private func makeNearWeed() -> SKSpriteNode? {
        if place == .kelpForest { return makeWeed(.nearWeed, height: .random(in: 200...470), foot: 44) }
        guard Double.random(in: 0...1) < 0.3 else { return nil }
        return makeWeed(.nearWeed, height: .random(in: 90...150), foot: 44)
    }

    private func makeSmallLantern() -> SKSpriteNode? {
        guard place == .sunkenGates || place == .moonlitDeep else { return nil }
        let lantern = makeLantern(size: .random(in: 0.62...0.8), z: 1.9)
        lantern.position.y = 62
        return lantern
    }

    /// It grows from below the screen, so short screens have no room for it.
    private func makeBlur() -> SKSpriteNode? {
        guard room > 60 else { return nil }
        let size = Double.random(in: 0.75...1.05) * room / 104
        let node = SKSpriteNode(texture: textures["blur"])
        node.name = "blur"
        node.anchorPoint = CGPoint(x: 0.5, y: 0)
        node.size = CGSize(width: 150 * size, height: 120 * size)
        node.position.y = bottom - 4
        return node
    }

    // MARK: Animals

    private struct Fish {
        let node: SKSpriteNode
        /// Its place in the school.
        let dx: Double
        let dy: Double
        let phase: Double
    }

    private struct School {
        let isNear: Bool
        let depth: Double
        /// 1 when it swims to the right, and -1 to the left.
        let way: Double
        let pace: Double
        let phase: Double
        let fish: [Fish]
        var x: Double
        let y: Double
        /// Time until it sets off.
        var wait: Double
    }

    private func buildAnimals() {
        style(whale, as: .whale)
        whale.shader = SKShader(source: Self.whaleSource, uniforms: [current])
        whale.zPosition = 0.4
        style(turtleShell, as: .turtle)
        style(paddles[0], as: .paddle, size: 0.5)
        style(paddles[1], as: .paddle)
        paddles[0].position = CGPoint(x: -15, y: -3)
        paddles[1].position = CGPoint(x: 12, y: -3)
        for (index, node) in (paddles + [turtleShell]).enumerated() {
            node.zPosition = CGFloat(index) * 0.01
            turtle.addChild(node)
        }
        turtle.zPosition = 2.2
        addChild(whale)
        addChild(turtle)
    }

    private func makeSchool(isNear: Bool, isOnScreen: Bool) -> School {
        let way = Double.random(in: 0...1) < 0.7 ? 1.0 : -1
        let spread = isNear ? (width: 46.0, height: 20.0) : (width: 58.0, height: 24.0)
        let fish = (0..<(isNear ? 11 : 20)).map { index in
            let node = sprite(isNear ? .nearFish : .farFish, size: .random(in: isNear ? 0.7...1 : 0.57...0.86))
            node.alpha = isNear ? 1 : 0.62
            node.zPosition = (isNear ? 2.25 : 1.36) + CGFloat(index) * 0.001
            addChild(node)
            return Fish(
                node: node, dx: .random(in: -spread.width...spread.width),
                dy: .random(in: -spread.height...spread.height), phase: .random(in: 0...6))
        }
        return School(
            isNear: isNear, depth: isNear ? 0.3 : 0.09, way: way,
            pace: isNear ? .random(in: 26...40) : .random(in: 14...22), phase: .random(in: 0...6), fish: fish,
            x: isOnScreen ? .random(in: 40...340) : way > 0 ? -90 : 450, y: .random(in: 190...480),
            wait: isOnScreen ? 0 : .random(in: 0...5))
    }

    private func moveAnimals(by passed: Double, speed: Double) {
        alarm *= exp(-passed * 1.8)
        for index in schools.indices {
            if schools[index].wait > 0 {
                schools[index].wait -= passed
                continue
            }
            let school = schools[index]
            schools[index].x += (school.way * school.pace * (1 + alarm * 2.4) - speed * school.depth) * passed
            if !(-130...490).contains(schools[index].x) {
                for fish in school.fish { fish.node.removeFromParent() }
                schools[index] = makeSchool(isNear: school.isNear, isOnScreen: false)
            }
        }

        // During a run they come toward the jelly. Before it they swim along.
        let isSwimming = speed > 100
        let way: Double = isSwimming ? -1 : 1
        if var state = whaleState {
            state.x += (state.way * 9 - speed * 0.1) * passed
            whaleState = (-170...520).contains(state.x) ? state : nil
        } else if place != .kelpForest, Double.random(in: 0...1) < passed * (place == .moonlitDeep ? 0.5 : 0.06) {
            whaleState = (
                x: isSwimming ? 500 : -160, y: Double.random(in: 290...400), size: Double.random(in: 0.85...1.1),
                way: way
            )
        }
        if var state = turtleState {
            state.x += (state.way * 22 - speed * 0.3) * passed
            turtleState = (-60...420).contains(state.x) ? state : nil
        } else if place == .shallows || place == .kelpForest, Double.random(in: 0...1) < passed * 0.14 {
            turtleState = (x: isSwimming ? 410 : -50, y: Double.random(in: 230...430), way: way)
        }
    }

    private func drawAnimals(time: Double) {
        let open = 1 + alarm * 0.9
        for school in schools {
            let middle = school.y + sin(time * 0.5 + school.phase) * 16 + tilt * (school.isNear ? Self.nearTilt : 6)
            for fish in school.fish {
                let flick = sin(time * (9 + alarm * 10) + fish.phase)
                fish.node.isHidden = school.wait > 0
                let x: Double = school.x + fish.dx * open + sin(time * 0.8 + fish.phase) * 5
                let y: Double = middle + fish.dy * open + sin(time * 1.1 + fish.phase) * 4
                fish.node.position = CGPoint(x: x, y: y)
                fish.node.zRotation = flick * 0.09
                fish.node.xScale = school.way * (1 - 0.08 * flick)
            }
        }

        whale.isHidden = whaleState == nil
        if let whaleState {
            whale.position = CGPoint(x: whaleState.x, y: whaleState.y + sin(time * 0.4) * 6 + tilt * 3)
            whale.setScale(whaleState.size)
            whale.xScale = whaleState.size * whaleState.way
            whale.zRotation = whaleState.way * (0.05 + sin(time * 0.4) * 0.03)
        }
        turtle.isHidden = turtleState == nil
        if let turtleState {
            let row = sin(time * 2.2)
            turtle.position = CGPoint(x: turtleState.x, y: turtleState.y + row * 3 + tilt * Self.nearTilt)
            turtle.xScale = turtleState.way
            turtle.zRotation = turtleState.way * (0.12 + row * 0.04)
            paddles[0].zRotation = -0.7 - row * 0.3
            paddles[1].zRotation = -0.35 + row * 0.75
        }
    }

    // MARK: The scene

    /// The name of a new place, while it is shown.
    var sign: (name: String, alpha: Double)? {
        guard signAge < Self.signTime else { return nil }
        return (place.name, min(1, signAge / 0.35, (Self.signTime - signAge) / 0.6))
    }

    /// Goes back to the first place.
    func restart(isNewRun: Bool) {
        signAge = isNewRun ? 0 : Self.signTime
        place = Self.forcedPlace ?? .shallows
        darkness = Self.darkness(in: place)
        whaleState = nil
        turtleState = nil
        for school in schools {
            for fish in school.fish { fish.node.removeFromParent() }
        }
        schools = [
            makeSchool(isNear: false, isOnScreen: true), makeSchool(isNear: true, isOnScreen: true),
            makeSchool(isNear: false, isOnScreen: false),
        ]
        for layer in layers { layer.clear() }
    }

    func startle() { alarm = min(1, alarm + 0.45) }

    func advance(by passed: Double, moment: Moment) {
        signAge += passed
        let newPlace = Self.forcedPlace ?? (moment.isRunning ? Place.reached(by: moment.score) : place)
        if newPlace != place {
            place = newPlace
            signAge = 0
            // The reef stands still with Reduce Motion, so the new place never scrolls in by itself.
            if moment.isCalm { for layer in layers { layer.clear() } }
        }
        darkness += (Self.darkness(in: place) - darkness) * (1 - exp(-passed * 0.7))
        guard !moment.isCalm else {
            alarm = 0
            return
        }
        lookY += (moment.jellyY - lookY) * (1 - exp(-passed * 3))
        flow += (min(1, moment.speed / Config.endSpeed) - flow) * (1 - exp(-passed))
        moveAnimals(by: passed, speed: moment.speed)
    }

    /// With `isCalm`, call this with the same distance and time every time.
    func update(distance: Double, time: Double, isCalm: Bool) {
        let middle = Config.playHeight / 2
        tilt = isCalm ? 0 : (middle - lookY) / middle
        guard !isHidden else { return }
        current.floatValue = Float(time)
        sway.floatValue = isCalm ? 0 : Float(flow)

        marks.scroll(to: distance, tilt: tilt, make: makeMark)
        farWeed.scroll(to: distance, tilt: tilt, make: makeFarWeed)
        lanterns.scroll(to: distance, tilt: tilt, make: makeSmallLantern)
        nearWeed.scroll(to: distance, tilt: tilt, make: makeNearWeed)
        for lantern in marks.nodes + lanterns.nodes {
            lantern.children.first?.alpha =
                darkness * (0.9 + 0.08 * sin(time * 7 + Double(lantern.zPosition) * 4_000))
        }
        blur.scroll(to: distance, tilt: 0, make: makeBlur)

        drawAnimals(time: time)
        drawLight(distance: distance, time: time)
        drawMotes(distance: distance, time: time)
    }

    private func drawLight(distance: Double, time: Double) {
        // The sun goes down.
        for (index, amount) in duskAmounts.enumerated() {
            let isShown = amount > 0.01
            duskWater[index].isHidden = !isShown
            duskWater[index].alpha = amount
            duskFar[index].isHidden = !isShown
            duskFar[index].alpha = amount
            duskFar[index].position.y = 24 + tilt * Self.farTilt
            duskFar[index].scroll(to: distance * Juice.farSpeed)
        }
        night.isHidden = darkness < 0.02
        night.color = UIColor.white.mixed(with: Self.colors(of: reef ?? .sunset).night, by: darkness * 0.72)
        mist.alpha = 0.5 - darkness * 0.3

        for (index, beam) in beams.enumerated() {
            let number = Double(index)
            let breath = 0.5 + 0.5 * sin(time * 0.45 + number * 2.1)
            beam.position = CGPoint(
                x: Self.wrap(number * 74 + 60 - distance * 0.06, 520) - 20, y: Self.surface)
            beam.zRotation = -sin(time * 0.16 + number) * 0.05 - 0.09
            beam.alpha = (0.14 + 0.2 * breath) * (1 - darkness * 0.45)
        }
        // Far-off jellies light up as it gets dark.
        for (index, glower) in glowers.enumerated() {
            let number = Double(index)
            let step = Double(index % 3)
            let size = 6 + step * 3.4
            let beat = sin(time * 1.6 + number * 1.9)
            let x: Double = Self.wrap(number * 97 + 40 - distance * (0.07 + step * 0.05), 440) - 40
            let y: Double = 170 + Double(index * 131 % 300) + sin(time * 0.35 + number) * 22 + tilt * 11
            let point = CGPoint(x: x, y: y)
            for node in [glower.light, glower.jelly] {
                node.isHidden = darkness < 0.02
                node.position = point
            }
            glower.light.size = CGSize(width: size * 8, height: size * 8)
            glower.light.alpha = darkness * (0.8 + beat * 0.15)
            glower.jelly.size = CGSize(width: size * 2.86 * (1 - beat * 0.12), height: size * 3.14)
            glower.jelly.alpha = darkness * 0.85
        }
        // Light from the waves plays over the sand.
        for (index, ripple) in ripples.enumerated() {
            let number = Double(index)
            let row = Double(index % 5)
            let pulse = sin(time * 1.5 + number * 1.7)
            ripple.isHidden = pulse <= -0.3
            let x: Double = Self.wrap(number * 53 + row * 17 - distance, 440) - 32 + sin(time * 0.8 + number) * 5
            ripple.position = CGPoint(x: x, y: Config.floorHeight - 8 - row * 9)
            ripple.size = CGSize(width: 16 + 16 * pulse, height: 1 + 1.2 * (1 + pulse))
            ripple.zRotation = sin(number) * 0.12
            ripple.alpha = 0.34 * (1 - darkness * 0.6)
        }
    }

    private static func depth(ofMote index: Int) -> Double {
        0.3 + (Double(index) * 0.37).truncatingRemainder(dividingBy: 1)
    }

    /// Small bits that float in the water. Some of them glow at night.
    private func drawMotes(distance: Double, time: Double) {
        for (index, mote) in motes.enumerated() {
            let number = Double(index)
            let rise = time * (3 + Double(index % 4) * 2)
            let x: Double = Self.wrap(number * 67.3 - distance * Self.depth(ofMote: index), 400) - 20
            let y: Double = 80 + Self.wrap(number * 149.7 + rise, 480) + sin(time * 0.7 + number) * 6
            mote.position = CGPoint(x: x, y: y)
            mote.alpha = 0.35 + 0.35 * sin(time * 1.3 + number * 2)
            let light = moteLights[index]
            light.isHidden = darkness <= 0.3 || !index.isMultiple(of: 3)
            light.position = mote.position
            light.alpha = darkness
        }
    }

    /// The part left after taking away as many whole lengths as possible. Never below zero.
    private static func wrap(_ value: Double, _ length: Double) -> Double {
        let rest = value.truncatingRemainder(dividingBy: length)
        return rest < 0 ? rest + length : rest
    }

    private static func darkness(in place: Place) -> Double {
        switch place {
        case .shallows, .kelpForest: 0
        case .sunkenGates: 0.38
        case .moonlitDeep: 1
        }
    }

    /// `-place 3` shows the last place from the start, for screenshots.
    private static let forcedPlace: Place? = {
        #if DEBUG
            if let number = UserDefaults.standard.string(forKey: "place").flatMap({ Int($0) }) {
                return Place(rawValue: number)
            }
        #endif
        return nil
    }()
}

/// Things that stand in a row and never end.
@MainActor
private final class Layer {
    let holder = SKNode()
    private let speed: Double
    private let spacing: ClosedRange<Double>
    private let amount: Double
    private var items: [(node: SKSpriteNode, x: Double)] = []
    /// Where the next one goes.
    private var next: Double?
    private var made = 0

    init(z: CGFloat, speed: Double, spacing: ClosedRange<Double>, tilt: Double) {
        self.speed = speed
        self.spacing = spacing
        amount = tilt
        holder.zPosition = z
    }

    var nodes: [SKSpriteNode] { items.map(\.node) }

    func clear() {
        holder.removeAllChildren()
        items = []
        next = nil
    }

    /// `make` returns nil to leave an empty spot.
    func scroll(to distance: Double, tilt: Double, make: @MainActor () -> SKSpriteNode?) {
        let seen = distance * speed
        holder.position.y = tilt * amount
        // Starts again after a jump, such as when Reduce Motion is turned on.
        if let next, next < seen - 150 || next > seen + 900 { clear() }
        var place = next ?? seen - 150
        while place < seen + 510 {
            if let node = make() {
                // Every one gets its own height, so the order never changes.
                node.zPosition = CGFloat(made % 50) * 0.001
                made += 1
                holder.addChild(node)
                items.append((node, place))
            }
            place += .random(in: spacing)
        }
        next = place
        items.removeAll { item in
            guard item.x <= seen - 160 else { return false }
            item.node.removeFromParent()
            return true
        }
        for item in items { item.node.position.x = item.x - seen }
    }
}
