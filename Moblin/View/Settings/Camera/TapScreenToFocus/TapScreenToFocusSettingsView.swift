import SwiftUI

struct TapScreenToFocusSettingsView: View {
    let model: Model
    @ObservedObject var camera: SettingsCamera

    var body: some View {
        Toggle("Tap screen to focus", isOn: $camera.tapToFocus)
            .onChange(of: camera.tapToFocus) { value in
                if !value {
                    model.setAutoFocus()
                }
            }
    }
}
