import SwiftUI

struct MirrorFrontCameraView: View {
    let model: Model
    @ObservedObject var camera: SettingsCamera

    var body: some View {
        Picker("Mirror front camera", selection: $camera.mirrorFrontCamera) {
            ForEach(SettingsMirrorFrontCamera.allCases, id: \.self) {
                Text($0.toString())
                    .tag($0)
            }
        }
        .onChange(of: camera.mirrorFrontCamera) { _ in
            model.attachCamera()
        }
    }
}
