import SwiftUI

struct FixedHorizonView: View {
    let model: Model
    @ObservedObject var camera: SettingsCamera

    var body: some View {
        Toggle("Fixed horizon", isOn: $camera.fixedHorizon)
            .onChange(of: camera.fixedHorizon) { _ in
                model.sceneUpdated()
            }
    }
}
