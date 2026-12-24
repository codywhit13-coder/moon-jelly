import SwiftUI

struct SettingsView: View {
    let model: GameModel
    /// iPads cannot vibrate.
    private let canVibrate = UIDevice.current.userInterfaceIdiom == .phone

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
                        .font(.print(14, relativeTo: .footnote))
                        .padding(.top, 4)
                    Text("Lettering: Potta One by the Potta Project Authors, SIL Open Font License 1.1.")
                        .font(.print(13, relativeTo: .footnote))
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
}
