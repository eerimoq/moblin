import SwiftUI

struct StreamButtonsSettingsView: View {
    @ObservedObject var display: SettingsDisplay

    var body: some View {
        Form {
            Section {
                RgbColorPickerView(title: "Background", color: $display.streamButtonColorColor) {
                    display.streamButtonColor = $0
                }
                TextButtonView("Reset") {
                    display.streamButtonColor = defaultStreamButtonColor
                    display.streamButtonColorColor = display.streamButtonColor.color()
                }
            } header: {
                Text("Color")
            }
        }
        .navigationTitle("Stream button")
    }
}
