import MoonJellyRules
import SpriteKit
import SwiftUI

/// A premium jelly that swims in place in front of a small view of the reef.
struct MovingJelly: View {
    let color: JellyColor
    /// The Macs that test the game have no real graphics chip.
    #if targetEnvironment(simulator)
        private static let framesPerSecond = 30
    #else
        private static let framesPerSecond = 60
    #endif
    @State private var scene = JellyScene(size: CGSize(width: 280, height: 140))

    var body: some View {
        SpriteView(scene: scene, preferredFramesPerSecond: Self.framesPerSecond, options: [.allowsTransparency])
            .allowsHitTesting(false)
            .onChange(of: color, initial: true) { scene.wear(color) }
    }
}

private final class JellyScene: SKScene {
    /// Everything measured in play-area units.
    private let holder = SKNode()
    private let jelly = JellyNode()
    private var time = 0.0
    private var lastFrameTime: TimeInterval?

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = .clear
        addChild(holder)
        holder.addChild(jelly)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("JellyScene is created in code")
    }

    func wear(_ color: JellyColor) { jelly.wear(color) }

    override func didMove(to view: SKView) {
        super.didMove(to: view)
        layOut()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        if size != oldSize { layOut() }
    }

    /// The same size and place as the pictures of the other jellies.
    private func layOut() {
        guard let view, size.width > 0 else { return }
        let scale = size.width * 0.22 / Art.jellySize
        holder.setScale(scale)
        holder.position = CGPoint(
            x: size.width * 0.33 - Config.jellyX * scale,
            y: size.height * 0.58 + (Art.jellyCenter - Art.jellySize / 2) * scale)
        jelly.drawPictures(scale: scale * max(1, view.traitCollection.displayScale))
    }

    override func update(_ currentTime: TimeInterval) {
        let passed = min(max(currentTime - (lastFrameTime ?? currentTime), 0), Config.maxFrameTime)
        lastFrameTime = currentTime
        time += passed
        let motion = JellyNode.Motion(time: time, isCalm: UIAccessibility.isReduceMotionEnabled)
        jelly.advance(by: passed, motion: motion, room: 0)
        jelly.show(motion, y: 0)
    }
}
