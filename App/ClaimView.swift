import MoonJellyRules
import SwiftUI

/// Where the winner's parent claims the prize. Nobody else is ever asked for an email address.
struct ClaimView: View {
    let contest: Contest
    @State private var form = ContestFormState()
    @State private var email = ""
    @State private var code = ""
    @State private var isAdult = false
    /// Nil follows what the server says. The adult can also go back to use another address.
    @State private var isWaitingForCode: Bool?
    @State private var hasCode = false
    @FocusState private var isTyping: Bool

    var body: some View {
        ContestForm(title: "Claim \(contest.prize)", contest: contest, state: form) {
            switch contest.me?.prize?.state {
            case .claimed?:
                Text("The prize is claimed!")
                Text("We'll email the adult who claimed it a short form to sign, and then pay them.")
            case .some(let state):
                Text("Ask your parent or guardian to do this part. If you're 18 or older, you can do it yourself.")
                if isWaitingForCode ?? (state == .codeSent) { codeStep } else { emailStep(hasCode: hasCode || state == .codeSent) }
            case nil:
                Text("There's no prize to claim.")
            }
        }
    }

    @ViewBuilder
    private func emailStep(hasCode: Bool) -> some View {
        field(
            "Parent or guardian's email", text: $email,
            hint: "We'll send a code now and a short form to sign later. We only use this address for this prize.")
            .keyboardType(.emailAddress)
            .textContentType(.emailAddress)
        Toggle("I'm 18 or older, and I'm the player or their parent or guardian", isOn: $isAdult)
        FormButton(title: "Send me a code", isReady: isAdult && email.contains("@"), state: form) {
            try await contest.startClaim(email: email)
            code = ""
            isWaitingForCode = true
            self.hasCode = true
        }
        // Only a few codes are sent an hour, and the last one may still work.
        if hasCode { link("I already have a code") { isWaitingForCode = true } }
        if let day = contest.me?.prize?.lastDay { Hint("Claim it by \(day). After that, it goes to the next player.") }
    }

    @ViewBuilder
    private var codeStep: some View {
        field("Code", text: $code, hint: "We sent 6 digits to your email address. They work for 15 minutes.")
            .keyboardType(.numberPad)
            .textContentType(.oneTimeCode)
            // On iPad, the first tap on the button would only close the keyboard, and the form would slide away from it.
            .onChange(of: code) {
                if code.count == 6 { isTyping = false }
            }
        FormButton(title: "Claim the prize", isReady: code.count == 6, state: form) {
            do {
                try await contest.finishClaim(code: code)
            } catch ContestProblem.refused(let reason) {
                // After too many wrong codes, the server wants an address again.
                isWaitingForCode = nil
                throw ContestProblem.refused(reason)
            }
            email = ""
            code = ""
        }
        link("Get a new code") { isWaitingForCode = false }
    }

    private func link(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .underline()
            .frame(maxWidth: .infinity, minHeight: 44)
    }

    private func field(_ title: String, text: Binding<String>, hint: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).accessibilityHidden(true)
            TextField(title, text: text, prompt: Text(verbatim: ""))
                .focused($isTyping)
                // An empty prompt also hides the title from VoiceOver.
                .accessibilityLabel(title)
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
            Hint(hint)
        }
    }
}
