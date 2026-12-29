import MoonJellyRules
import SwiftUI

/// Stand-ins that show where ads will be. They load nothing, and say what they are.
struct TestAds: AdNetwork {
    func isReady(_ kind: AdKind) -> Bool {
        #if DEBUG
            // For testing what happens without an ad.
            return !UserDefaults.standard.bool(forKey: "noAds")
        #else
            return true
        #endif
    }

    func show(_ kind: AdKind, over presenter: UIViewController) async -> Bool? {
        await withCheckedContinuation { continuation in
            let ad = TestAdController(kind: kind) { continuation.resume(returning: $0) }
            presenter.present(ad, animated: true)
            // Never wait for an ad that the system refused to open.
            if ad.presentingViewController == nil { ad.refuse() }
        }
    }

    func banner() -> AnyView? {
        isReady(.betweenRuns) ? AnyView(TestBanner()) : nil
    }
}

/// Real ads also open as a screen of their own, above everything else.
private final class TestAdController: UIHostingController<TestAdView> {
    private var onClose: ((Bool?) -> Void)?
    private var isComplete = false

    init(kind: AdKind, onClose: @escaping (Bool?) -> Void) {
        self.onClose = onClose
        super.init(rootView: TestAdView(kind: kind, close: { _ in }))
        rootView = TestAdView(
            kind: kind,
            close: { [weak self] isComplete in
                self?.isComplete = isComplete
                self?.dismiss(animated: true)
            })
        modalPresentationStyle = .overFullScreen
        modalPresentationCapturesStatusBarAppearance = true
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("TestAdController is created in code")
    }

    override var prefersStatusBarHidden: Bool { true }

    // However the ad was closed, the game hears about it once.

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Closing the whole window on an iPad may skip the usual goodbye.
        NotificationCenter.default.addObserver(
            self, selector: #selector(finish), name: UIScene.didDisconnectNotification,
            object: view.window?.windowScene)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        finish()
    }

    @objc private func finish() {
        onClose?(isComplete)
        onClose = nil
    }

    func refuse() {
        onClose?(nil)
        onClose = nil
    }
}

private struct TestAdView: View {
    let kind: AdKind
    /// True after the whole ad.
    let close: (Bool) -> Void
    @State private var secondsLeft = 5

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Text("Test ad").font(.print(40, relativeTo: .largeTitle))
            Text("A real full-screen ad will be here.")
            if kind == .reward {
                Text(secondsLeft > 0 ? "Your reward is ready in \(secondsLeft)" : "Your reward is ready")
            }
            Spacer()
            if kind == .betweenRuns {
                button("Close", .main) { close(true) }
            } else if secondsLeft > 0 {
                button("Skip without the reward", .plain) { close(false) }
            } else {
                button("Get my reward", .main) { close(true) }
            }
        }
        .multilineTextAlignment(.center)
        .font(.print(18))
        .foregroundStyle(Color(uiColor: Palette.ink))
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { TestAdFrame(corner: 20).padding(10) }
        .background(Color(uiColor: Palette.apricot), ignoresSafeAreaEdges: .all)
        .accessibilityAddTraits(.isModal)
        .task {
            while kind == .reward, secondsLeft > 0 {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                secondsLeft -= 1
            }
        }
    }

    private func button(
        _ title: String, _ style: PlaqueButtonStyle.Kind, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .frame(minHeight: 48)
                .frame(maxWidth: 320)
        }
        .buttonStyle(PlaqueButtonStyle(kind: style))
    }
}

private struct TestBanner: View {
    var body: some View {
        Text("Test banner ad")
            .font(.custom(Lettering.fontName, fixedSize: 15))
            .foregroundStyle(Color(uiColor: Palette.ink))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { TestAdFrame(corner: 8).padding(3) }
            .background(Color(uiColor: Palette.apricot), in: .rect(cornerRadius: 10))
    }
}

/// Dashes, so nobody mistakes a stand-in for a button or for a real ad.
private struct TestAdFrame: View {
    let corner: Double

    var body: some View {
        RoundedRectangle(cornerRadius: corner)
            .strokeBorder(Color(uiColor: Palette.ink), style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
    }
}
