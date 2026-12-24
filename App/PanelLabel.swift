import SpriteKit

/// Text on a pale rounded panel, so it stays readable in front of rocks.
final class PanelLabel: SKNode {
    private let label = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
    private let panel = SKShapeNode()

    init(fontSize: Double, textColor: SKColor, panelColor: SKColor) {
        super.init()
        label.fontSize = fontSize
        label.fontColor = textColor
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
    func show(_ text: String) {
        isHidden = text.isEmpty
        guard !text.isEmpty, label.text != text else { return }
        label.text = text
        let area = label.frame.insetBy(dx: -14, dy: -9)
        panel.path = CGPath(roundedRect: area, cornerWidth: 12, cornerHeight: 12, transform: nil)
    }
}
