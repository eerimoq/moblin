import SwiftUI

struct WidgetWizardSceneSettingsView: View {
    let model: Model
    let database: Database
    @ObservedObject var scene: SettingsWidgetScene
    let createWidgetWizard: CreateWidgetWizard
    @Binding var presentingCreateWizard: Bool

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
