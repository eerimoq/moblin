import SwiftUI

struct VideoStabilizationSettingsView: View {
    let model: Model
    @ObservedObject var camera: SettingsCamera

    var body: some View {
        Picker("Video stabilization", selection: $camera.videoStabilizationMode) {
            ForEach(videoStabilizationModes, id: \.self) {
                Text($0.toString())
                    .tag($0)
            }
        }
        .onChange(of: camera.videoStabilizationMode) { _ in
            model.attachCamera()
        }
    }
}
