import MoonJellyRules
import SwiftUI

/// This week's contest: the clock, the player's entry, the scores and earlier winners.
struct ContestBoard: View {
    let contest: Contest
    @ScaledMetric private var textSize = 1.0

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ContestBanner(contest: contest, unit: 1.1, textSize: min(textSize, 1.25))
                prize
                entry
                scores
                winners
                RulesLink(contest: contest)
            }
            .padding([.horizontal, .bottom])
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await contest.refresh() }
        .task {
            // Also shows the new week soon after it begins.
            while !Task.isCancelled {
                await contest.refresh()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    @ViewBuilder
    private var prize: some View {
        if let prize = contest.me?.prize {
            NavigationLink {
                ClaimView(contest: contest)
            } label: {
                VStack(spacing: 2) {
                    Text(prize.state == .claimed ? "Your \(contest.prize) prize is claimed" : "You won \(contest.prize)!")
                        .font(.print(20))
                    if prize.state != .claimed { Hint("Get your parent or guardian to claim it.") }
                }
                .frame(maxWidth: .infinity, minHeight: 62)
            }
            .buttonStyle(PlaqueButtonStyle(kind: .main))
            .accessibilityIdentifier("prize")
        }
    }

    @ViewBuilder
    private var entry: some View {
        if let me = contest.me {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Playing as \(me.nickname)")
                    if me.isBanned { detail(ContestProblem.refused("banned").text) }
                }
                Spacer(minLength: 0)
                NavigationLink {
                    EntryView(contest: contest)
                } label: {
                    Text("My entry").padding(.horizontal, 14).frame(minHeight: 42)
                }
                .buttonStyle(PlaqueButtonStyle())
            }
        } else if contest.page != nil {
            NavigationLink {
                EntryView(contest: contest)
            } label: {
                Text("Enter for free").font(.print(20)).frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(PlaqueButtonStyle(kind: .main))
        }
    }

    @ViewBuilder
    private var scores: some View {
        if let problem = contest.problem {
            detail(problem.text)
        }
        if let page = contest.page {
            VStack(spacing: 2) {
                heading(page.isPractice ? "Practice scores" : "This week")
                if page.rows.isEmpty {
                    detail("No scores yet. Finish a run with at least 1 point to be the first.")
                }
                ForEach(page.rows, id: \.rank) { ScoreRow($0) }
                if let mine = page.myRow {
                    Image(systemName: "ellipsis").padding(.vertical, 6).accessibilityHidden(true)
                    ScoreRow(mine)
                }
            }
        } else if contest.problem == nil {
            ProgressView("Loading scores").padding(.vertical, 40)
        }
    }

    @ViewBuilder
    private var winners: some View {
        if let weeks = contest.page?.winners, !weeks.isEmpty {
            VStack(spacing: 2) {
                heading("Weekly winners")
                ForEach(weeks, id: \.week) { week in
                    detail("Week of \(ContestSchedule(day: week.week)?.launchDay ?? week.week)")
                        .padding(.top, 6)
                    ForEach(week.top, id: \.rank) { ScoreRow($0, isWinner: $0.rank == 1) }
                }
            }
        }
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.print(20, relativeTo: .title3))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }

    private func detail(_ text: String) -> some View {
        Text(text)
            .font(.words(.footnote))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One place on a leaderboard.
struct ScoreRow: View {
    private let rank: Int
    private let name: String
    private let score: Int
    private let isMe: Bool
    private let isWinner: Bool

    init(rank: Int, name: String, score: Int, isMe: Bool, isWinner: Bool = false) {
        self.rank = rank
        self.name = name
        self.score = score
        self.isMe = isMe
        self.isWinner = isWinner
    }

    init(_ row: ContestPage.Row, isWinner: Bool = false) {
        self.init(rank: row.rank, name: row.nickname, score: row.score, isMe: row.isMe, isWinner: isWinner)
    }

    var body: some View {
        HStack(spacing: 12) {
            if isWinner {
                Image(uiImage: Art.image("seal-moon"))
                    .resizable()
                    .frame(width: 40, height: 40)
                    .padding(.vertical, -5)
            } else {
                Text("\(rank)").frame(minWidth: 40, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(name)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if isMe { Hint("You") }
            }
            Spacer()
            Text("\(score)").fontWeight(.heavy)
        }
        .monospacedDigit()
        .menuRow(isHighlighted: isMe || isWinner)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(isWinner ? "Weekly winner" : "Rank \(rank)"), \(isMe ? "you" : name), \(score) points")
    }
}

/// Opens the rules on top of the current page.
struct RulesLink: View {
    let contest: Contest

    var body: some View {
        NavigationLink {
            RulesView(contest: contest)
        } label: {
            Text("Official rules and eligibility")
                .underline()
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
