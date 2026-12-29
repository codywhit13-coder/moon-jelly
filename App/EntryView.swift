import Accessibility
import SwiftUI

/// Entering the contest under a made-up name, and changing or deleting an entry.
/// It asks for nothing about the player, because many of them are children.
struct EntryView: View {
    let contest: Contest
    @State private var form = ContestFormState()
    @State private var name = ""
    @State private var isAllowed = false
    @State private var agrees = false
    @State private var isLeaving = false

    var body: some View {
        ContestForm(title: contest.me == nil ? "Enter for free" : "My entry", contest: contest, state: form) {
            if contest.me == nil {
                Text("The best score each week wins \(contest.prize). It's free, and you need the internet while you play.")
            }
            namePicker
            if let me = contest.me {
                if name != me.nickname {
                    FormButton(title: "Use this name", state: form) { try await use(name) { try await contest.rename($0) } }
                }
                leaveButton
            } else {
                Toggle("I'm 18 or older, or my parent or guardian says I can enter", isOn: $isAllowed)
                Toggle("I agree to the official rules", isOn: $agrees)
                FormButton(title: "Enter the contest", isReady: isAllowed && agrees, state: form) {
                    try await use(name) { try await contest.enter(nickname: $0) }
                }
            }
        }
        .onAppear { if name.isEmpty { name = contest.me?.nickname ?? ContestNames.random() } }
    }

    private var namePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your player name")
            Text(name)
                .font(.print(22, relativeTo: .title3))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, minHeight: 52)
                .padding(.horizontal, 12)
                .background {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(uiColor: Palette.paleTurquoise))
                        .strokeBorder(Color(uiColor: Palette.ink), lineWidth: 2.5)
                }
                .accessibilityIdentifier("contestName")
            Button {
                name = ContestNames.random()
                AccessibilityNotification.Announcement(name).post()
            } label: {
                Text("Pick another name").frame(maxWidth: .infinity, minHeight: 42)
            }
            .buttonStyle(PlaqueButtonStyle())
        }
    }

    /// Offers a new name when somebody else already has this one.
    private func use(_ wanted: String, _ send: @MainActor (String) async throws -> Void) async throws {
        do {
            try await send(wanted)
            // It can differ if an earlier try had already gone through.
            name = contest.me?.nickname ?? wanted
        } catch ContestProblem.refused("nickname_taken") {
            name = ContestNames.random()
            throw ContestProblem.refused("nickname_taken")
        }
    }

    private var leaveButton: some View {
        Button("Leave the contest") { isLeaving = true }
            .underline()
            .foregroundStyle(Color(uiColor: Palette.rose))
            .frame(minHeight: 44)
            .confirmationDialog("Leave the contest?", isPresented: $isLeaving, titleVisibility: .visible) {
                Button("Delete my entry", role: .destructive) {
                    form.perform {
                        try await contest.leave()
                        name = ContestNames.random()
                    }
                }
            } message: {
                Text(
                    contest.me?.prize.map { $0.state != .claimed } ?? false
                        ? "This deletes your name, your contest scores and the prize you won. It can't be undone."
                        : "This deletes your name and your contest scores. It can't be undone.")
            }
    }
}
