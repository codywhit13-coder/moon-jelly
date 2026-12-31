import DeclaredAgeRange
import UIKit

/// Some places, such as California and Texas, require apps to ask Apple for the player's age group. Apple knows where
/// that is, and in most of them answers without a question to the player.
///
/// The game is the same for everyone, so it neither saves the answer nor uses it. Before ads, the contest or anything
/// else that depends on age is turned on, that has to follow the answer.
@MainActor
enum AgeCheck {
    private static var isDone = false

    /// Asks once each time the game is opened, and never during a run.
    static func run(if isFree: () -> Bool) async {
        guard !isDone, #available(iOS 26.2, *) else { return }
        let service = AgeRangeService.shared
        guard
            (try? await service.isEligibleForAgeFeatures) == true, !isDone, isFree(),
            let presenter = GameCenter.topViewController
        else { return }
        isDone = true
        // Without an answer the game goes on as usual.
        _ = try? await service.requestAgeRange(ageGates: 13, 16, 18, in: presenter)
    }
}
