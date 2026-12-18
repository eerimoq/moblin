import SwiftUI
import UniformTypeIdentifiers

private enum ImportState {
    case idle
    case fromFile
    case fromClipboard
}

struct ImportSettingsView: View {
    @ObservedObject var model: Model
    @State private var showPicker = false
    @State private var importState: ImportState = .idle

    var body: some View {
        Section {
            if importState == .fromFile {
                HCenter {
                    ProgressView()
                }
            } else {
                TextButtonView("Import from file") {
                    showPicker = true
                    model.onDocumentPickerUrl = { url in
                        model.importSettingsWithConfirmation {
                            importState = .fromFile
                            model.importSettingsFromFile(url: url) { _ in
                                importState = .idle
                            }
                        }
                    }
                }
                .disabled(model.isLive || model.isRecording || importState != .idle)
                .sheet(isPresented: $showPicker) {
                    DocumentPickerView(model: model, types: [moblinSettingsFileType])
                }
            }
        }
        Section {
            if importState == .fromClipboard {
                HCenter {
                    ProgressView()
                }
            } else {
                TextButtonView("Import from clipboard") {
                    model.importSettingsWithConfirmation {
                        importState = .fromClipboard
                        model.importSettingsFromClipboard {
                            importState = .idle
                        }
                    }
                }
                .disabled(model.isLive || model.isRecording || importState != .idle)
            }
        }
    }
}
