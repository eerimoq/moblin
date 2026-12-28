import SwiftUI

struct MirrorFrontCameraView: View {
    let model: Model
    @ObservedObject var database: Database

    var body: some View {
        Picker("Mirror front camera", selection: $database.mirrorFrontCamera) {
            ForEach(SettingsMirrorFrontCamera.allCases, id: \.self) {
                Text($0.toString())
                    .tag($0)
            }
        }
        .onChange(of: database.mirrorFrontCamera) { _ in
            model.attachCamera()
        }
    }
}
