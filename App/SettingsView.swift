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
                        .font(.footnote)
                        .padding(.top, 4)
                }
                .font(.body.weight(.medium))
                .tint(Color(uiColor: Palette.switchOn))
                .padding()
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
    }
}
