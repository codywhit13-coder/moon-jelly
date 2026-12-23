/// Centers the fixed play area in a screen of any size and scales it to fit.
public struct PlayAreaLayout: Equatable, Sendable {
    /// Screen points per play-area unit.
    public let scale: Double
    /// Screen position of the play area's bottom-left corner, in points.
    public let originX: Double
    public let originY: Double

    public init(screenWidth: Double, screenHeight: Double) {
        scale = max(0.01, min(screenWidth / Config.playWidth, screenHeight / Config.playHeight))
        originX = (screenWidth - Config.playWidth * scale) / 2
        originY = (screenHeight - Config.playHeight * scale) / 2
    }

    /// Spare space on each side, above and below, in play-area units. Scenery only.
    public var sideMargin: Double { max(0, originX / scale) }
    public var verticalMargin: Double { max(0, originY / scale) }
}
