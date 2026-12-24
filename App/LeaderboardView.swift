import MoonJellyRules
import SwiftUI

/// Real scores from Game Center, or a clear message when there are none to show.
struct LeaderboardView: View {
    private enum Content {
        case loading
        case failed
        case loaded(LeaderboardPage)
    }

    let gameCenter: GameCenter
    @State private var board = Leaderboard.allTime
    @State private var content = Content.loading

    var body: some View {
        MenuSheet(title: "Leaderboard") {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    ForEach(Leaderboard.allCases, id: \.self) { tab($0) }
                }
                .padding()
                .frame(maxWidth: 640)
                main
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: [board.rawValue, "\(gameCenter.status)"]) { await load() }
    }

    private func tab(_ choice: Leaderboard) -> some View {
        Button {
            board = choice
        } label: {
            Text(choice.title)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 42)
        }
        .buttonStyle(PlaqueButtonStyle(kind: board == choice ? .main : .plain, isHeld: board == choice))
        .accessibilityAddTraits(board == choice ? .isSelected : [])
    }

    private func mainButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .padding(.vertical, 8)
                .frame(minWidth: 180, minHeight: 46)
        }
        .buttonStyle(PlaqueButtonStyle(kind: .main))
    }

    @ViewBuilder
    private var main: some View {
        switch gameCenter.status {
        case .connecting:
            ProgressView("Connecting to Game Center")
        case .signedOut:
            signedOut
        case .signedIn:
            switch content {
            case .loading: ProgressView("Loading scores")
            case .failed: failed
            case .loaded(let page) where page.rows.isEmpty:
                if page.isOpen {
                    note("No scores yet", "Finish a run with at least 1 point to be the first.")
                } else {
                    note("Not open yet", openingText(page.opensOn))
                }
            case .loaded(let page): list(page)
            }
        }
    }

    private func openingText(_ date: Date?) -> String {
        guard let date else { return "Weekly scores start soon." }
        return "This board opens \(date.formatted(date: .complete, time: .omitted))."
    }

    private var signedOut: some View {
        VStack(spacing: 20) {
            if gameCenter.canSignIn {
                note(
                    "You're not signed in",
                    "Sign in to Game Center to compare scores. Your scores are saved on this device until then.")
                mainButton("Sign in") { gameCenter.signIn() }
            } else {
                note(
                    "Game Center isn't connected",
                    "Check your internet connection, or sign in to Game Center in the Settings app. "
                        + "Your scores are saved on this device until then.")
            }
        }
    }

    private var failed: some View {
        VStack(spacing: 20) {
            note("Can't load scores", "Check your internet connection or try again later. Your own scores are saved.")
            mainButton("Try again") { Task { await load() } }
        }
    }

    private func note(_ title: String, _ detail: String) -> some View {
        VStack(spacing: 8) {
            Text(title).font(.print(24, relativeTo: .title2))
            Text(detail)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 32)
        .frame(maxWidth: 480)
    }

    private func list(_ page: LeaderboardPage) -> some View {
        ScrollView {
            LazyVStack(spacing: 2) {
                ForEach(page.rows) { row($0) }
                if let mine = page.myRow {
                    Image(systemName: "ellipsis")
                        .padding(.vertical, 6)
                        .accessibilityHidden(true)
                    row(mine)
                }
            }
            .padding([.horizontal, .bottom])
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
    }

    private func row(_ row: LeaderboardPage.Row) -> some View {
        HStack(spacing: 12) {
            Text("\(row.rank)")
                .frame(minWidth: 40, alignment: .leading)
            Text(row.isMe ? "\(row.name) (you)" : row.name)
                .lineLimit(1)
            Spacer()
            Text("\(row.score)")
        }
        .menuRow(isHighlighted: row.isMe)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "Rank \(row.rank), \(row.isMe ? "you" : row.name), \(row.score) points")
    }

    private func load() async {
        guard gameCenter.status == .signedIn else { return }
        content = .loading
        do {
            let page = try await gameCenter.page(of: board)
            guard !Task.isCancelled else { return }
            content = .loaded(page)
        } catch {
            guard !Task.isCancelled else { return }
            content = .failed
        }
    }
}
