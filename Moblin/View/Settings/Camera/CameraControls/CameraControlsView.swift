import SwiftUI

struct CameraControlsView: View {
    let model: Model
    @ObservedObject var camera: SettingsCamera

    var body: some View {
        Toggle("Camera controls", isOn: $camera.controlsEnabled)
            .onChange(of: camera.controlsEnabled) { _ in
                model.setCameraControlsEnabled()
            }
    }
}
