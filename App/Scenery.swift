import MoonJellyRules
import SpriteKit

/// Water, distant reef, sea floor and the walls beside the play area.
final class Scenery: SKNode {
    /// How much of the rocks' speed each distant layer moves at, from far to near.
    private static let reefSpeeds = [0.12, 0.28, 0.5]
    private static let surfaceSpeed = 0.2
    private static let bubbleSpeed = 0.35

    private let background = SKSpriteNode()
    private let reefs = [Strip(z: 1), Strip(z: 1.5), Strip(z: 2)]
    private let bubbles = (0..<7).map { _ in SKSpriteNode() }
    private let surface = Strip(z: 3)
    private let sand = Strip(z: 6)
    /// Plain color past the ends of the pictures, for unusually tall windows.
    private let sky = SKSpriteNode(color: Palette.surface, size: .zero)
    private let deepSand = SKSpriteNode(color: Palette.sandDeep, size: .zero)
    /// These cover rocks outside the play area, so a wider screen never shows more of what is coming.
    private let leftWall = SKSpriteNode(color: Palette.walls[1], size: .zero)
    /// Flips the left wall, so both sides share one picture.
    private let mirror = SKNode()
    private let rightWall = SKSpriteNode(color: Palette.walls[1], size: .zero)

    override init() {
        super.init()
        let layers: [(SKSpriteNode, CGFloat)] = [
            (background, 0), (sky, 3.5), (deepSand, 6.5), (rightWall, 10),
        ]
        for (node, z) in layers {
            node.anchorPoint = .zero
            node.zPosition = z
            addChild(node)
        }
        leftWall.anchorPoint = .zero
        mirror.xScale = -1
        mirror.zPosition = 10
        mirror.addChild(leftWall)
        addChild(mirror)
        for (index, bubble) in bubbles.enumerated() {
            let size = 4 + Double(index % 3) * 2.6
            bubble.size = CGSize(width: size, height: size)
            bubble.alpha = 0.6
            bubble.zPosition = 2.5
            addChild(bubble)
        }
        for strip in reefs + [surface, sand] { addChild(strip) }
        surface.position.y = Config.playHeight - 3
        sand.position.y = Config.floorHeight + 2.5 - Art.sandDepth
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("Scenery is created in code")
    }

    /// Fits everything to the screen. Two extra units hide thin edges caused by rounding.
    func layOut(sideMargin: Double, verticalMargin: Double) {
        let bottom = -verticalMargin - 2
        let height = Config.playHeight + verticalMargin * 2 + 4
        background.position = CGPoint(x: 0, y: bottom)
        background.size = CGSize(width: Config.playWidth, height: height)

        let skyBottom = Config.playHeight - 3 + Art.surfaceHeight - 1
        sky.position = CGPoint(x: 0, y: skyBottom)
        sky.size = CGSize(width: Config.playWidth, height: max(0, bottom + height - skyBottom))
        let sandBottom = sand.position.y + 1
        deepSand.position = CGPoint(x: 0, y: min(bottom, sandBottom))
        deepSand.size = CGSize(width: Config.playWidth, height: max(0, sandBottom - bottom))

        let wallWidth = max(sideMargin, 0) + 2
        rightWall.position = CGPoint(x: Config.playWidth, y: bottom)
        rightWall.size = CGSize(width: wallWidth, height: height)
        leftWall.position = CGPoint(x: 0, y: bottom)
        leftWall.size = rightWall.size
    }

    func drawPictures(scale: Double) {
        let bottom = background.position.y
        background.texture = Art.background(
            bottom: bottom, top: bottom + background.size.height, scale: scale)
        for (strip, picture) in zip(reefs, Art.reefs(scale: scale)) {
            strip.show(picture, height: Art.reefHeight)
        }
        surface.show(Art.surface(scale: scale), height: Art.surfaceHeight)
        sand.show(Art.sand(scale: scale), height: Art.sandDepth)
        let bubble = Art.bubble(scale: scale)
        for node in bubbles { node.texture = bubble }
        let wall = Art.wall(width: rightWall.size.width, height: rightWall.size.height, scale: scale)
        leftWall.texture = wall
        rightWall.texture = wall
    }

    /// `distance` is how far the rocks have moved in total. With `isCalm`, only the sea floor moves.
    func update(distance: Double, time: Double, isCalm: Bool) {
        sand.scroll(to: distance)
        for bubble in bubbles { bubble.isHidden = isCalm }
        guard !isCalm else { return }
        for (strip, speed) in zip(reefs, Self.reefSpeeds) { strip.scroll(to: distance * speed) }
        surface.scroll(to: distance * Self.surfaceSpeed)

        for (index, bubble) in bubbles.enumerated() {
            let number = Double(index)
            let rise = time * (18 + number * 4) + number * 97
            let travelled = distance * Self.bubbleSpeed - number * 83
            let x = 370 - (travelled + 380 * 1000).truncatingRemainder(dividingBy: 380)
            bubble.position = CGPoint(
                x: x + sin(time + number) * 4, y: rise.truncatingRemainder(dividingBy: 600))
        }
    }
}

/// Scenery that repeats sideways without end.
private final class Strip: SKNode {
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

    func show(_ picture: SKTexture, height: Double) {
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
