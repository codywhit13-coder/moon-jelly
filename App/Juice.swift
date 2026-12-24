/// How the game feels. None of this affects the rules. `preview/game.js` has the same numbers.
enum Juice {
    /// How much of the rocks' speed each distant layer moves at.
    static let farSpeed = 0.08
    static let midSpeed = 0.25
    static let surfaceSpeed = 0.4
    static let bubbleSpeed = 0.35

    /// When the second and third drawing of a pulse end, in seconds.
    static let squeezeTime = 0.1
    static let glideTime = 0.32

    /// Lean in radians at full speed, and how fast the jelly gets there.
    static let riseTilt = 0.32
    static let diveTilt = 0.85
    static let riseRate = 26.0
    static let diveRate = 5.5

    /// The short freeze when the jelly hits something.
    static let hitStop = 0.06
    static let shakeTime = 0.45
    static let shakeSize = 8.0
    static let impactTime = 0.2
    static let popupTime = 0.75
}
