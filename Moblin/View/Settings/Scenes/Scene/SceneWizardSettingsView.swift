import SwiftUI

private struct SceneWizardSettingsView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var createSceneWizard: CreateSceneWizard
    @ObservedObject var videoSources: VideoSources
    @Binding var presentingCreateWizard: Bool
    let nameOnly: Bool
    let onCreated: (SettingsScene) -> Void

    private func isValidName() -> String? {
        if database.scenes.contains(where: { $0.name == createSceneWizard.name }) {
            return String(localized: "The name '\(createSceneWizard.name)' is already in use.")
        }
        return nil
    }

    private func onCameraChange(cameraId: String) {
        createSceneWizard.scene
            .updateCameraId(settingsCameraId: model.cameraIdToSettingsCameraId(cameraId: cameraId))
    }

    var body: some View {
        Form {
            Section {
                TextField(SettingsScene.baseName, text: $createSceneWizard.name)
                    .disableAutocorrection(true)
            } header: {
                Text("Name")
            } footer: {
                if let message = isValidName() {
                    Text(message)
                        .foregroundStyle(.red)
                        .bold()
                }
            }
            if !nameOnly {
                WizardVideoSourcePickerView(
                    model: model,
                    onChange: onCameraChange,
                    items: videoSources.all().map {
                        InlinePickerItem(id: $0.id, text: $0.name)
                    },
                    selectedId: model.getCameraId(scene: createSceneWizard.scene)
                )
            }
            Section {
                TextButtonView("Create") {
                    presentingCreateWizard = false
                    onCreated(model.createScene())
                }
                .disabled(isValidName() != nil)
            }
        }
        .navigationTitle("Create scene wizard")
        .toolbar {
            CloseToolbar(presenting: $presentingCreateWizard)
        }
    }
}

struct SceneWizardSheetView: View {
    let model: Model
    let database: Database
    @Binding var presentingCreateWizard: Bool
    var nameOnly: Bool = false
    var onCreated: (SettingsScene) -> Void = { _ in }

    var body: some View {
        NavigationStack {
            SceneWizardSettingsView(model: model,
                                    database: database,
                                    createSceneWizard: model.createSceneWizard,
                                    videoSources: model.videoSources,
                                    presentingCreateWizard: $presentingCreateWizard,
                                    nameOnly: nameOnly,
                                    onCreated: onCreated)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}
