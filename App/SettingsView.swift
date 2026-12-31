import SwiftUI

struct SettingsView: View {
    let model: GameModel
    /// iPads cannot vibrate.
    private let canVibrate = UIDevice.current.userInterfaceIdiom == .phone
    /// From `Support/Name.xcconfig`.
    private let website = (Bundle.main.object(forInfoDictionaryKey: "Website") as? String).flatMap { URL(string: "https://\($0)") }

    var body: some View {
        MenuSheet(title: "Settings") {
            ScrollView {
                VStack(spacing: 8) {
                    Toggle("Sound", isOn: Binding { model.isSoundOn } set: { model.setSound($0) })
                        .menuRow()
                    if canVibrate {
                        Toggle(
                            "Vibration",
                            isOn: Binding { model.isVibrationOn } set: { model.setVibration($0) }
                        )
                        .menuRow()
                    }
                    Text("Silent mode also turns off the game's sounds.")
                        .font(.words(.footnote))
                        .padding(.top, 4)
                    if let website {
                        VStack(spacing: 10) {
                            link("Privacy policy", to: website.appending(path: "privacy.html"))
                            link("Help and support", to: website.appending(path: "support.html"))
                        }
                        .padding(.top, 20)
                    }
                    Text("Lettering: Potta One by the Potta Project Authors, SIL Open Font License 1.1.")
                        .font(.words(.footnote))
                        .padding(.top, 24)
                }
                .multilineTextAlignment(.center)
                .tint(Color(uiColor: Palette.switchOn))
                .padding()
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
    }

    /// Opens a page in the browser.
    private func link(_ title: String, to address: URL) -> some View {
        Link(destination: address) {
            Text(title)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(PlaqueButtonStyle())
    }
}
