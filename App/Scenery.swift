import MoonJellyRules
import SpriteKit

/// Water, distant reef, sea floor and the walls beside the play area.
final class Scenery: SKNode {
    private let water = SKSpriteNode()
    private let far = Strip(z: 1)
    private let mid = Strip(z: 2)
    private let bubbles = (0..<6).map { _ in SKSpriteNode() }
    private let surface = Strip(z: 3)
    private let sand = Strip(z: 6)
    /// Plain color past the ends of the pictures, for unusually tall windows.
    private let sky = SKSpriteNode()
    private let deepSand = SKSpriteNode()
    /// These cover rocks outside the play area, so a wider screen never shows more of what is coming.
    private let walls = [SKSpriteNode(), SKSpriteNode()]
    /// Plain color past the walls, for unusually wide windows.
    private let deepWalls = [SKSpriteNode(), SKSpriteNode()]
    private let living = LivingReef()

    override init() {
        super.init()
        for (node, z) in [(water, 0), (sky, 0.5), (deepSand, 6.5)] as [(SKSpriteNode, CGFloat)] {
            node.anchorPoint = .zero
            node.zPosition = z
            addChild(node)
        }
        water.position = CGPoint(x: 0, y: Art.waterBottom)
        water.size = CGSize(width: Config.playWidth, height: Art.waterHeight)

        // The left side is a mirror image of the right.
        for (index, isLeft) in [true, false].enumerated() {
            let side = SKNode()
            side.xScale = isLeft ? -1 : 1
            side.position.x = isLeft ? 0 : Config.playWidth
            side.zPosition = 10
            for node in [walls[index], deepWalls[index]] {
                node.anchorPoint = .zero
                side.addChild(node)
            }
            walls[index].position.y = Art.waterBottom
            walls[index].size = CGSize(width: Art.wallWidth, height: Art.waterHeight)
            deepWalls[index].position = CGPoint(x: Art.wallWidth - 1, y: Art.waterBottom)
            deepWalls[index].zPosition = 0.1
            addChild(side)
        }

        for (index, bubble) in bubbles.enumerated() {
            let size = 5 + Double(index % 3) * 3
            bubble.size = CGSize(width: size, height: size)
            bubble.alpha = 0.6
            bubble.zPosition = 2.5
            addChild(bubble)
        }
        for strip in [far, mid, surface, sand] { addChild(strip) }
        addChild(living)
        surface.position.y = Config.playHeight - 12
        sand.position.y = Config.floorHeight + 2.5 - Art.sandDepth
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("Scenery is created in code")
    }

    /// Fits everything to the screen, with some extra for when it shakes.
    func layOut(sideMargin: Double, verticalMargin: Double) {
        living.bottom = -verticalMargin
        let top = Config.playHeight + verticalMargin + 12
        living.top = top
        let skyBottom = Art.waterBottom + Art.waterHeight - 1
        sky.position = CGPoint(x: 0, y: skyBottom)
        sky.size = CGSize(width: Config.playWidth, height: max(0, top - skyBottom))
        let sandBottom = sand.position.y + 1
        let bottom = min(sandBottom, -verticalMargin - 12)
        deepSand.position = CGPoint(x: 0, y: bottom)
        deepSand.size = CGSize(width: Config.playWidth, height: sandBottom - bottom)
        for wall in deepWalls {
            wall.size = CGSize(width: max(0, sideMargin + 12 - Art.wallWidth), height: Art.waterHeight)
        }
    }

    func drawPictures(of reef: ReefStyle, scale: Double) {
        living.drawPictures(of: reef, scale: scale)
        let plain = Palette.plain(reef)
        deepSand.color = plain.deepSand
        for wall in deepWalls { wall.color = plain.deepWall }
        water.texture = Art.texture(
            "water", reef: reef, width: Config.playWidth, height: Art.waterHeight, scale: scale)
        far.show("far", reef: reef, height: Art.farHeight, scale: scale)
        mid.show("mid", reef: reef, height: Art.midHeight, scale: scale)
        surface.show("surface", reef: reef, height: Art.surfaceHeight, scale: scale)
        sand.show("sand", reef: reef, height: Art.sandDepth, scale: scale)
        let bubble = Art.texture("bubble", width: 12, height: 12, scale: scale)
        for node in bubbles { node.texture = bubble }
        let wall = Art.texture(
            "wall", reef: reef, width: Art.wallWidth, height: Art.waterHeight, scale: scale)
        for node in walls { node.texture = wall }
    }

    // MARK: The living background

    /// The name of a new place, while it is shown.
    var sign: (name: String, alpha: Double)? { living.sign }

    func restart(isNewRun: Bool) { living.restart(isNewRun: isNewRun) }
    func startle() { living.startle() }

    func advance(by passed: Double, moment: LivingReef.Moment) {
        living.advance(by: passed, moment: moment)
    }

    /// `distance` is how far the rocks have moved in total. With `isCalm`, only the sea floor moves.
    func update(distance: Double, time: Double, isCalm: Bool) {
        sand.scroll(to: distance)
        living.update(distance: isCalm ? 0 : distance, time: isCalm ? 3 : time, isCalm: isCalm)
        sky.color = living.skyColor
        // Near things move more than far ones as the jelly swims up and down.
        far.position.y = 24 + living.tilt * LivingReef.farTilt
        mid.position.y = 8 + living.tilt * LivingReef.nearTilt
        for bubble in bubbles { bubble.isHidden = isCalm }
        guard !isCalm else { return }
        far.scroll(to: distance * Juice.farSpeed)
        mid.scroll(to: distance * Juice.midSpeed)
        surface.scroll(to: distance * Juice.surfaceSpeed)

        for (index, bubble) in bubbles.enumerated() {
            let number = Double(index)
            let rise = time * (16 + number * 4) + number * 97
            let travelled = distance * Juice.bubbleSpeed - number * 83
            let x = 370 - (travelled + 380 * 1000).truncatingRemainder(dividingBy: 380)
            bubble.position = CGPoint(
                x: x + sin(time + number) * 4, y: rise.truncatingRemainder(dividingBy: 600))
        }
    }
}

/// Scenery that repeats sideways without end.
final class Strip: SKNode {
    private let copies = [SKSpriteNode(), SKSpriteNode()]

    init(z: CGFloat) {
        super.init()
        zPosition = z
        for copy in copies {
            copy.anchorPoint = .zero
            addChild(copy)
        }
        copies[1].zPosition = 0.1
        scroll(to: 0)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("Strip is created in code")
    }

    func show(_ name: String, reef: ReefStyle, height: Double, scale: Double) {
        show(Art.texture(name, reef: reef, width: Art.tileWidth, height: height, scale: scale), height: height)
    }

    func show(_ picture: SKTexture?, height: Double) {
        for copy in copies {
            copy.texture = picture
            copy.size = CGSize(width: Art.tileWidth, height: height)
        }
    }

    func scroll(to distance: Double) {
        let start = -distance.truncatingRemainder(dividingBy: Art.tile)
        copies[0].position.x = start
        copies[1].position.x = start + Art.tile
    }
}
