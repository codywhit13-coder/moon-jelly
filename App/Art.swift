import MoonJellyRules
import SpriteKit

/// The pictures in `assets/`, and their sizes in play-area units. `preview/art.js` draws them.
@MainActor
enum Art {
    /// Width after which scrolling scenery repeats.
    nonisolated static let tile = 480.0
    /// Pictures are a little wider than a tile, so copies overlap and no seam shows.
    nonisolated static let tileWidth = tile + 2
    nonisolated static let farHeight = 250.0
    nonisolated static let midHeight = 210.0
    nonisolated static let surfaceHeight = 26.0
    nonisolated static let sandDepth = 150.0
    /// The water picture also shows the sky above the surface on tall screens.
    nonisolated static let waterBottom = -140.0
    nonisolated static let waterHeight = 856.0
    nonisolated static let wallWidth = 240.0
    /// Room around the collision shape for uneven edges.
    nonisolated static let rockPad = 6.0
    nonisolated static let rockHeight = 720.0
    nonisolated static let rockWidth = Config.rockWidth + rockPad * 2
    nonisolated static let rockKinds = 3
    nonisolated static let jellySize = 64.0
    /// Height of the jelly's center in its picture.
    nonisolated static let jellyCenter = 36.0

    /// For menus. The system keeps these in memory.
    static func image(_ name: String) -> UIImage {
        guard let image = UIImage(named: name) else {
            assertionFailure("Missing picture: \(name)")
            return UIImage()
        }
        return image
    }

    /// A small view of the reef in one style.
    static func view(of reef: ReefStyle) -> UIImage {
        if let view = reefViews[reef] { return view }
        let view = file("reef-\(reef.rawValue)", type: "webp")
        reefViews[reef] = view
        return view
    }
    private static var reefViews: [ReefStyle: UIImage] = [:]

    private static func file(_ name: String, type: String) -> UIImage {
        guard let path = Bundle.main.path(forResource: name, ofType: type),
            let image = UIImage(contentsOfFile: path)
        else {
            assertionFailure("Missing picture: \(name)")
            return UIImage()
        }
        return image
    }

    /// Resizes a picture to the exact size it appears on this screen. `scale` is pixels per unit.
    /// Rocks and scenery have one picture for each style.
    static func texture(
        _ name: String, reef: ReefStyle = .sunset, width: Double, height: Double, scale: Double
    ) -> SKTexture {
        // Read without the system's cache, because only the resized copy is needed.
        let image = reef == .sunset ? file(name, type: "png") : file("\(name)-\(reef.rawValue)", type: "webp")
        let pixels = CGSize(width: (width * scale).rounded(.up), height: (height * scale).rounded(.up))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        let resized = UIGraphicsImageRenderer(size: pixels, format: format).image { renderer in
            renderer.cgContext.interpolationQuality = .high
            image.draw(in: CGRect(origin: .zero, size: pixels))
        }
        return SKTexture(image: resized)
    }
}
