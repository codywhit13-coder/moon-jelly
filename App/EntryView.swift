import MoonJellyRules
import SwiftUI

/// Entering the contest, and changing or deleting an entry.
struct EntryView: View {
    let contest: Contest
    @State private var nickname = ""
    @State private var isAdult = false
    @State private var agrees = false
    @State private var email = ""
    @State private var code = ""
    @State private var isChangingEmail = false
    @State private var isLeaving = false
    @State private var isBusy = false
    @State private var problem: ContestProblem?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let me = contest.me { profile(me) } else { form }
                if let problem {
                    Text(problem.text)
                        .foregroundStyle(Color(uiColor: Palette.rose))
                }
                RulesLink(contest: contest)
                    .frame(maxWidth: .infinity)
            }
            .tint(Color(uiColor: Palette.switchOn))
            .disabled(isBusy)
            .padding()
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .menuPage(contest.me == nil ? "Enter for free" : "My entry")
    }

    // MARK: Entering

    @ViewBuilder
    private var form: some View {
        Text("The best score each week wins \(contest.prize). Everyone swims the same reefs, and it's free.")
        field("Nickname", text: $nickname, hint: "Everyone can see it. Don't use your real name.")
            .textContentType(.nickname)
        Toggle("I'm 18 or older, and contests like this are allowed where I live", isOn: $isAdult)
        Text("Under 18? The contest isn't open to you, but everything else in the game is.")
            .font(.print(14, relativeTo: .footnote))
        Toggle("I agree to the official rules", isOn: $agrees)
        action("Enter the contest", isReady: isAdult && agrees && !nickname.isEmpty) {
            try await contest.enter(nickname: nickname)
            nickname = ""
        }
    }

    // MARK: Changing an entry

    @ViewBuilder
    private func profile(_ me: ContestPage.Me) -> some View {
        field("Nickname", text: $nickname, prompt: me.nickname, hint: "Everyone can see it. Don't use your real name.")
        if !nickname.isEmpty, nickname != me.nickname {
            action("Change nickname") {
                try await contest.rename(nickname)
                nickname = ""
            }
        }
        if me.email == .verified, !isChangingEmail {
            VStack(alignment: .leading, spacing: 4) {
                Text("Contact email")
                Text("Confirmed. We'll only use it if you win.").font(.print(14, relativeTo: .footnote))
            }
            Button("Use another address") { isChangingEmail = true }
                .underline()
                .frame(minHeight: 44)
        } else {
            field(
                "Contact email (optional)", text: $email,
                hint: "Only used to reach you if you win. Without it, we can't send you the prize.")
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
            action(me.email == .unverified ? "Send a new code" : "Send me a code", isReady: email.contains("@")) {
                try await contest.sendCode(to: email)
                isChangingEmail = false
            }
            if me.email == .unverified {
                field("Code", text: $code, hint: "We sent 6 digits to your address.")
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                action("Confirm email", isReady: code.count == 6) {
                    try await contest.confirm(code: code)
                    email = ""
                    code = ""
                }
            }
        }
        Button("Leave the contest") { isLeaving = true }
            .underline()
            .foregroundStyle(Color(uiColor: Palette.rose))
            .frame(minHeight: 44)
            .confirmationDialog("Leave the contest?", isPresented: $isLeaving, titleVisibility: .visible) {
                Button("Delete my entry", role: .destructive) {
                    perform { try await contest.leave() }
                }
            } message: {
                Text("This deletes your nickname, your contest scores and your email address. It can't be undone.")
            }
    }

    // MARK: Parts

    private func field(_ title: String, text: Binding<String>, prompt: String = "", hint: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
            TextField(title, text: text, prompt: Text(prompt))
                .font(.body)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .padding(.horizontal, 12)
                .frame(minHeight: 46)
                .background {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(.white)
                        .strokeBorder(Color(uiColor: Palette.ink), lineWidth: 2.5)
                }
            Text(hint).font(.print(14, relativeTo: .footnote))
        }
    }

    private func action(
        _ title: String, isReady: Bool = true, work: @escaping @MainActor () async throws -> Void
    ) -> some View {
        Button {
            perform(work)
        } label: {
            Text(title).frame(maxWidth: .infinity, minHeight: 46)
        }
        .buttonStyle(PlaqueButtonStyle(kind: .main))
        .disabled(!isReady)
        .opacity(isReady ? 1 : 0.5)
    }

    private func perform(_ work: @escaping @MainActor () async throws -> Void) {
        isBusy = true
        problem = nil
        Task {
            do { try await work() } catch { problem = error as? ContestProblem ?? .offline }
            isBusy = false
        }
    }
}
