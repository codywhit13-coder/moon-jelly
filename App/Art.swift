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

    nonisolated private static func file(_ name: String, type: String) -> UIImage {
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
        SKTexture(image: picture(name, reef: reef, width: width, height: height, scale: scale))
    }

    /// A picture for `pictures` to draw.
    struct Request: Sendable {
        let name: String
        var reef = ReefStyle.sunset
        let width: Double
        let height: Double
    }

    /// Draws many pictures at the same time, away from the game, so nothing stops while they are made.
    nonisolated static func pictures(_ requests: [String: Request], scale: Double) async -> [String: UIImage] {
        await withTaskGroup(of: (String, UIImage).self) { group in
            for (key, request) in requests {
                group.addTask {
                    let image = picture(
                        request.name, reef: request.reef, width: request.width, height: request.height, scale: scale)
                    return (key, image)
                }
            }
            var images: [String: UIImage] = [:]
            for await (key, image) in group { images[key] = image }
            return images
        }
    }

    nonisolated private static func picture(
        _ name: String, reef: ReefStyle, width: Double, height: Double, scale: Double
    ) -> UIImage {
        // Read without the system's cache, because only the resized copy is needed.
        let image = reef == .sunset ? file(name, type: "png") : file("\(name)-\(reef.rawValue)", type: "webp")
        let pixels = CGSize(width: (width * scale).rounded(.up), height: (height * scale).rounded(.up))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: pixels, format: format).image { renderer in
            renderer.cgContext.interpolationQuality = .high
            image.draw(in: CGRect(origin: .zero, size: pixels))
        }
    }
}
