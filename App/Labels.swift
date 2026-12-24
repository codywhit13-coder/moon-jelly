import SpriteKit

/// Text on a pale rounded panel, so it stays readable in front of rocks.
final class PanelLabel: SKNode {
    private let label = SKLabelNode()
    private let panel = SKShapeNode()
    private let fontSize: Double
    private var text = ""

    init(fontSize: Double, panelColor: UIColor) {
        self.fontSize = fontSize
        super.init()
        label.numberOfLines = 0
        label.horizontalAlignmentMode = .center
        label.verticalAlignmentMode = .center
        label.zPosition = 0.5
        panel.fillColor = panelColor
        panel.strokeColor = .clear
        isHidden = true
        addChild(panel)
        addChild(label)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("PanelLabel is created in code")
    }

    /// Empty text hides the panel.
    func show(_ newText: String) {
        isHidden = newText.isEmpty
        guard !newText.isEmpty, text != newText else { return }
        text = newText
        label.attributedText = roundedText(newText, size: fontSize, weight: .bold, color: Palette.text)
        let area = label.frame.insetBy(dx: -16, dy: -10)
        panel.path = CGPath(roundedRect: area, cornerWidth: 14, cornerHeight: 14, transform: nil)
    }
}

/// Outlined text that is readable over water and rock without hiding what is behind it.
final class OutlinedLabel: SKNode {
    private let outline = SKLabelNode()
    private let front = SKLabelNode()
    private let fontSize: Double
    private var text = ""

    init(fontSize: Double) {
        self.fontSize = fontSize
        super.init()
        for label in [outline, front] {
            label.horizontalAlignmentMode = .center
            label.verticalAlignmentMode = .center
            addChild(label)
        }
        front.zPosition = 0.5
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("OutlinedLabel is created in code")
    }

    func show(_ newText: String) {
        guard text != newText else { return }
        text = newText
        outline.attributedText = roundedText(
            text, size: fontSize, weight: .heavy, color: Palette.text, outline: 16)
        front.attributedText = roundedText(text, size: fontSize, weight: .heavy, color: Palette.sun)
    }
}

/// `outline` thickens the letters by a percentage of their size.
@MainActor
private func roundedText(
    _ text: String, size: Double, weight: UIFont.Weight, color: UIColor, outline: Double = 0
) -> NSAttributedString {
    let system = UIFont.systemFont(ofSize: size, weight: weight)
    let descriptor = system.fontDescriptor.withDesign(.rounded) ?? system.fontDescriptor
    let centered = NSMutableParagraphStyle()
    centered.alignment = .center
    return NSAttributedString(
        string: text,
        attributes: [
            .font: UIFont(descriptor: descriptor, size: size),
            .foregroundColor: color,
            .strokeColor: color,
            .strokeWidth: -outline,
            .paragraphStyle: centered,
        ])
}
