import SwiftUI

struct ScreenCapturesSettingsView: View {
    let model: Model
    @ObservedObject var screenCaptures: SettingsScreenCaptures

    private func deleteScreenCapture(at offsets: IndexSet) {
        let ids = offsets.map { screenCaptures.captures[$0].id }
        screenCaptures.captures.remove(atOffsets: offsets)
        model.updateScreenCaptureVideoSources()
        for id in ids {
            model.screenCaptureSettingsUpdated(id: id)
        }
    }

    var body: some View {
        Form {
            Section {
                Text("Use a display, an application or a window as video source in scenes and widgets.")
            }
            Section {
                List {
                    ForEach(screenCaptures.captures) { screenCapture in
                        ScreenCaptureSettingsView(model: model,
                                                  screenCaptures: screenCaptures,
                                                  screenCapture: screenCapture)
                            .contextMenuDeleteButton {
                                if let offsets = makeOffsets(screenCaptures.captures, screenCapture.id) {
                                    deleteScreenCapture(at: offsets)
                                }
                            }
                    }
                    .onDelete(perform: deleteScreenCapture)
                }
                CreateButtonView {
                    let screenCapture = SettingsScreenCapture()
                    screenCapture.name = makeUniqueName(name: SettingsScreenCapture.baseName,
                                                        existingNames: screenCaptures.captures)
                    screenCaptures.captures.append(screenCapture)
                    model.updateScreenCaptureVideoSources()
                }
            } footer: {
                SwipeLeftToDeleteHelpView(kind: String(localized: "a screen capture"))
            }
        }
        .navigationTitle("Screen captures")
    }
}
