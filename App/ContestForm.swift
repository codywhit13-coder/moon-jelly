import SwiftUI

/// The frame shared by the contest's forms. It shows what went wrong, and pauses while the server answers.
struct ContestForm<Content: View>: View {
    let title: String
    let contest: Contest
    let state: ContestFormState
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                content
                if let problem = state.problem {
                    Text(problem.text)
                        .foregroundStyle(Color(uiColor: Palette.rose))
                }
                RulesLink(contest: contest)
                    .frame(maxWidth: .infinity)
            }
            .tint(Color(uiColor: Palette.switchOn))
            .disabled(state.isBusy)
            .padding()
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .menuPage(title)
    }
}

@MainActor
@Observable
final class ContestFormState {
    private(set) var isBusy = false
    private(set) var problem: ContestProblem?

    func perform(_ work: @escaping @MainActor () async throws -> Void) {
        isBusy = true
        problem = nil
        Task {
            do { try await work() } catch { problem = error as? ContestProblem ?? .offline }
            isBusy = false
        }
    }
}

/// The main button of a form.
struct FormButton: View {
    let title: String
    var isReady = true
    let state: ContestFormState
    let work: @MainActor () async throws -> Void

    var body: some View {
        Button {
            state.perform(work)
        } label: {
            Text(title).frame(maxWidth: .infinity, minHeight: 46)
        }
        .buttonStyle(PlaqueButtonStyle(kind: .main))
        .disabled(!isReady)
        .opacity(isReady ? 1 : 0.5)
    }
}

/// A smaller line that explains something.
struct Hint: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.print(14, relativeTo: .footnote))
    }
}
