import SwiftUI

struct WidgetWizardSceneSettingsView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var scene: SettingsWidgetScene
    let createWidgetWizard: CreateWidgetWizard
    @Binding var presentingCreateWizard: Bool
    @State private var presentingCreateSceneWizard = false

    private func sceneCreated(newScene: SettingsScene) {
        newScene.enabled = false
        model.sceneEnabledChanged(scene: newScene)
        scene.sceneId = newScene.id
    }

    var body: some View {
        Form {
            Section {
                Picker("", selection: $scene.sceneId) {
                    Text("-- None --")
                        .tag(nil as UUID?)
                    ForEach(model.selectableScenes(widget: createWidgetWizard.widget)) { selectableScene in
                        SceneNameView(scene: selectableScene)
                            .tag(selectableScene.id as UUID?)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                TextButtonView("Create scene") {
                    model.createSceneWizard.reset()
                    presentingCreateSceneWizard = true
                }
                .sheet(isPresented: $presentingCreateSceneWizard) {
                    SceneWizardSheetView(model: model,
                                         database: database,
                                         presentingCreateWizard: $presentingCreateSceneWizard,
                                         nameOnly: true)
                    { newScene in
                        sceneCreated(newScene: newScene)
                    }
                }
            } header: {
                Text("Scene")
            }
            WidgetWizardSelectScenesNavigationView(model: model,
                                                   database: database,
                                                   createWidgetWizard: createWidgetWizard,
                                                   presentingCreateWizard: $presentingCreateWizard)
        }
        .navigationTitle(basicWidgetSettingsTitle(createWidgetWizard))
        .toolbar {
            CloseToolbar(presenting: $presentingCreateWizard)
        }
    }
}
