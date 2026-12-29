import MoonJellyRules
import SwiftUI

/// Counts down to the first contest week, and then to the end of each week.
struct ContestBanner: View {
    let contest: Contest
    /// Points per play-area unit.
    var unit = 1.0
    var textSize = 1.0
    /// Shows a prize that is waiting instead of the clock.
    var announcesPrize = false

    /// Starts on a whole second, so the clock never skips one.
    var body: some View {
        TimelineView(.periodic(from: Date(timeIntervalSinceReferenceDate: 0), by: 1)) { moment in
            HStack(spacing: 8 * unit) {
                VStack(alignment: .leading, spacing: 2 * unit) {
                    Text(title(at: moment.date))
                    Text(detail(at: moment.date))
                }
                .font(font(12))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                if !hasPrize, let end = contest.phase(at: moment.date)?.end {
                    clock(ContestSchedule.countdown(from: contest.serverTime(at: moment.date), to: end))
                }
            }
            .padding(.horizontal, 13 * unit)
            .frame(height: 50 * unit)
            .foregroundStyle(Color(uiColor: Palette.paper))
            .background {
                RoundedRectangle(cornerRadius: 13 * unit)
                    .fill(Color(uiColor: Palette.ink))
                RoundedRectangle(cornerRadius: 10.5 * unit)
                    .strokeBorder(Color(uiColor: Palette.coral), lineWidth: 1.3 * unit)
                    .padding(3 * unit)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label(at: moment.date))
        }
    }

    private var hasPrize: Bool {
        guard announcesPrize, let prize = contest.me?.prize else { return false }
        return prize.state != .claimed
    }

    private func isPractice(at date: Date) -> Bool {
        if case .practice? = contest.phase(at: date) { true } else { false }
    }

    private func title(at date: Date) -> String {
        if hasPrize { return "You won \(contest.prize)!" }
        return isPractice(at: date) ? "Weekly \(contest.prize) Cash Leaderboard" : "Weekly \(contest.prize) contest"
    }

    private func detail(at date: Date) -> String {
        if hasPrize { return "Tap here with your parent or guardian." }
        if announcesPrize, contest.isNextRunMissing { return "Can't reach the contest" }
        return switch contest.phase(at: date) {
        case .practice?: "Launches \(contest.schedule?.launchDay ?? "soon")!"
        case .live?: "This week ends in"
        case nil: contest.isConnected ? "Connect to the internet to see it" : "Coming soon"
        }
    }

    /// VoiceOver would never finish reading a clock that changes every second.
    private func label(at date: Date) -> String {
        if hasPrize { return "\(title(at: date)) \(detail(at: date))" }
        if announcesPrize, contest.isNextRunMissing { return "\(title(at: date)). \(detail(at: date))" }
        guard let end = contest.phase(at: date)?.end else { return "\(title(at: date)). \(detail(at: date))" }
        if isPractice(at: date) { return "\(title(at: date)). \(detail(at: date)) Scores are for practice until then." }
        return "\(title(at: date)). This week ends \(end.formatted(date: .complete, time: .shortened))."
    }

    @ViewBuilder
    private func clock(_ left: ContestSchedule.Countdown) -> some View {
        Group {
            switch left {
            case .words(let words):
                VStack(alignment: .trailing, spacing: 1 * unit) {
                    ForEach(words, id: \.self) { Text($0) }
                }
                .font(font(14.5))
            case .clock(let clock):
                // Every digit gets the same width, so the clock does not wobble.
                HStack(spacing: 0) {
                    ForEach(Array(clock.enumerated()), id: \.offset) { _, letter in
                        Text(String(letter)).frame(width: (letter == ":" ? 5.5 : 10.5) * unit * textSize)
                    }
                }
                .font(font(16.5))
            }
        }
        .foregroundStyle(Color(uiColor: Palette.closeCall))
        .lineLimit(1)
        .fixedSize()
    }

    private func font(_ size: Double) -> Font {
        .custom(Lettering.fontName, fixedSize: size * unit * textSize)
    }
}
