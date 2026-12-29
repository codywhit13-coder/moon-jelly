import Foundation

/// When the weekly contest begins and when each week ends. Weeks start on Monday at midnight in Chicago.
public struct ContestSchedule: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        /// Scores are for practice until the first contest week begins.
        case practice(until: Date)
        case live(until: Date)

        public var end: Date {
            switch self {
            case .practice(let end), .live(let end): end
            }
        }
    }

    public let launch: Date

    public init(launch: Date) {
        self.launch = launch
    }

    /// `day` is a Monday such as "2027-01-04".
    public init?(day: String) {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let wanted = DateComponents(year: parts[0], month: parts[1], day: parts[2])
        guard let date = Self.calendar.date(from: wanted) else { return nil }
        // Days that do not exist, such as February 30, turn into another day.
        let found = Self.calendar.dateComponents([.month, .day, .weekday], from: date)
        guard found.month == parts[1], found.day == parts[2], found.weekday == 2 else { return nil }
        launch = date
    }

    public func phase(at now: Date) -> Phase {
        now < launch ? .practice(until: launch) : .live(until: Self.weekEnd(after: now))
    }

    /// For example "Jan 4, 2027", as the date is in Chicago.
    public var launchDay: String { Self.day(of: launch) }

    static func day(of date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return "\(months[(parts.month ?? 1) - 1]) \(parts.day ?? 1), \(parts.year ?? 0)"
    }

    static func weekEnd(after date: Date) -> Date {
        let monday = DateComponents(hour: 0, minute: 0, second: 0, weekday: 2)
        return calendar.nextDate(after: date, matching: monday, matchingPolicy: .nextTime) ?? date
    }

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        // Every device and test machine knows this time zone.
        calendar.timeZone = TimeZone(identifier: "America/Chicago") ?? .gmt
        return calendar
    }()

    /// The time left, such as "5 days" and "12:04:33". There are no days on the last one.
    public struct Countdown: Equatable, Sendable {
        public let days: String?
        public let clock: String
    }

    public static func countdown(from now: Date, to end: Date) -> Countdown {
        let seconds = max(0, Int(end.timeIntervalSince(now).rounded(.up)))
        let (days, rest) = seconds.quotientAndRemainder(dividingBy: 86_400)
        let clock = [rest / 3_600, rest / 60 % 60, rest % 60]
            .map { $0 < 10 ? "0\($0)" : "\($0)" }.joined(separator: ":")
        return Countdown(days: days == 0 ? nil : "\(days) \(days == 1 ? "day" : "days")", clock: clock)
    }
}
