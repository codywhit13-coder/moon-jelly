import SpriteKit

/// Outlined text inside the game.
final class OutlinedLabel: SKNode {
    /// Pixels per unit. Set when the window size is known.
    var sharpness = 3.0 {
        didSet { if sharpness != oldValue { redraw() } }
    }
    private let sprite = SKSpriteNode()
    private let fontSize: Double
    private let ink: UIColor
    private var text = ""

    init(fontSize: Double, color: UIColor = Palette.paper) {
        self.fontSize = fontSize
        ink = color
        super.init()
        addChild(sprite)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("OutlinedLabel is created in code")
    }

    func show(_ newText: String) {
        guard text != newText else { return }
        text = newText
        redraw()
    }

    private func redraw() {
        guard !text.isEmpty else { return }
        let path = Lettering.path(text, size: fontSize)
        let outline = fontSize * 0.24 + 1
        let area = path.boundingBox
        // Centered on the same point as the path, so the text does not move as it changes.
        let half = CGSize(
            width: max(abs(area.minX), abs(area.maxX)) + outline,
            height: max(abs(area.minY), abs(area.maxY)) + outline)
        let format = UIGraphicsImageRendererFormat()
        format.scale = sharpness
        format.preferredRange = .standard
        let size = CGSize(width: half.width * 2, height: half.height * 2)
        sprite.size = size
        sprite.texture = SKTexture(
            image: UIGraphicsImageRenderer(size: size, format: format).image { renderer in
                let context = renderer.cgContext
                context.translateBy(x: half.width, y: half.height)
                context.scaleBy(x: 1, y: -1)
                context.setLineJoin(.round)
                context.setLineWidth(outline)
                context.setStrokeColor(Palette.ink.cgColor)
                // A little lower the second time, like a print with some weight to it.
                for drop in [0, -fontSize * 0.05] {
                    var shift = CGAffineTransform(translationX: 0, y: drop)
                    if let shifted = path.copy(using: &shift) {
                        context.addPath(shifted)
                        context.strokePath()
                    }
                }
                context.setFillColor(ink.cgColor)
                context.addPath(path)
                context.fillPath()
            })
    }
}
