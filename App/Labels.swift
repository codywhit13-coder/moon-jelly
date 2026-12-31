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
    private let face: Lettering.Face
    private let edge: UIColor
    /// The thickness of the whole outline. Half of it is hidden behind the letters.
    private let outline: Double
    /// How far a solid shadow falls below the letters, like a print with some weight to it.
    private let drop: Double
    private var text = ""

    init(
        fontSize: Double, face: Lettering.Face = .display, color: UIColor = Palette.paper,
        edge: UIColor = Palette.ink, outline: Double? = nil, drop: Double? = nil
    ) {
        self.fontSize = fontSize
        self.face = face
        ink = color
        self.edge = edge
        self.outline = outline ?? fontSize * 0.24 + 1
        self.drop = drop ?? fontSize * 0.05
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
        let path = Lettering.path(text, size: fontSize, face: face)
        let area = path.boundingBox
        // Centered on the same point as the path, so the text does not move as it changes.
        let half = CGSize(
            width: max(abs(area.minX), abs(area.maxX)) + outline,
            height: max(abs(area.minY), abs(area.maxY)) + outline + drop)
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
                context.setStrokeColor(edge.cgColor)
                context.setFillColor(edge.cgColor)
                for fall in [0, -drop] {
                    var shift = CGAffineTransform(translationX: 0, y: fall)
                    if let shifted = path.copy(using: &shift) {
                        context.addPath(shifted)
                        context.drawPath(using: .fillStroke)
                    }
                }
                context.setFillColor(ink.cgColor)
                context.addPath(path)
                context.fillPath()
            })
    }
}
