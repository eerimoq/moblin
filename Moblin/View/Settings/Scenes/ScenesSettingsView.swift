import SwiftUI

private struct SceneItemView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    @ObservedObject var scene: SettingsScene
    @ObservedObject var sceneSelector: SceneSelector

    private func duplicate() {
        let clone = scene.clone()
        clone.name = makeUniqueName(name: scene.name, existingNames: database.scenes)
        database.scenes.append(clone)
    }

    private func delete() {
        model.deleteScene(scene: scene)
    }

    var body: some View {
        NavigationLink {
            SceneSettingsView(database: model.database, scene: scene)
        } label: {
            Toggle(isOn: $scene.enabled) {
                HStack {
                    DraggableItemPrefixView()
                        .onChange(of: scene.enabled) { _ in
                            model.scenesChanged()
                        }
                    Text(scene.name)
                }
            }
            .disabled(model.isLastEnabledScene(scene: scene))
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if !model.isLastEnabledScene(scene: scene) {
                SwipeLeftToDeleteButtonView {
                    delete()
                }
            }
            SwipeLeftToDuplicateButtonView {
                duplicate()
            }
        }
        .contextMenu {
            if isMac() {
                ContextMenuDuplicateButtonView {
                    duplicate()
                }
                if !model.isLastEnabledScene(scene: scene) {
                    ContextMenuDeleteButtonView {
                        delete()
                    }
                }
            }
        }
    }
}

private struct ScenesListView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    @State private var presentingCreateWizard = false

    var body: some View {
        Section {
            List {
                ForEach(database.scenes) { scene in
                    SceneItemView(database: database, scene: scene, sceneSelector: model.sceneSelector)
                }
                .onMove { froms, to in
                    database.scenes.move(fromOffsets: froms, toOffset: to)
                    model.scenesChanged()
                }
            }
            CreateButtonView {
                model.createSceneWizard.reset()
                presentingCreateWizard = true
            }
            .sheet(isPresented: $presentingCreateWizard) {
                SceneWizardSheetView(model: model,
                                     database: database,
                                     presentingCreateWizard: $presentingCreateWizard)
            }
        } header: {
            Text("Scenes")
        } footer: {
            SwipeLeftToDuplicateOrDeleteHelpView(kind: String(localized: "a scene"))
        }
    }
}

private struct SceneSwitching: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    @ObservedObject var debug: SettingsDebug

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    Picker("Transition", selection: $database.sceneSwitchTransition) {
                        ForEach(SettingsSceneSwitchTransition.allCases, id: \.self) {
                            Text($0.toString())
                        }
                    }
                    .onChange(of: database.sceneSwitchTransition) { _ in
                        model.setSceneSwitchTransition()
                    }
                    Toggle("Force transition", isOn: $database.forceSceneSwitchTransition)
                        .onChange(of: database.forceSceneSwitchTransition) { _ in
                            model.resetSelectedScene(changeScene: false, attachCamera: true)
                        }
                    HStack {
                        Text("Video blackish")
                        Slider(
                            value: $debug.cameraSwitchRemoveBlackish,
                            in: 0.0 ... 1.0,
                            step: 0.1
                        )
                        Text("\(formatOneDecimal(debug.cameraSwitchRemoveBlackish)) s")
                            .frame(width: 40)
                    }
                } footer: {
                    Text("""
                    Ingest, screen capture and media player video sources can instantly be switched \
                    to, but if you want consistency you can force scene switch transitions to these as well.
                    """)
                }
            }
            .navigationTitle("Scene switching")
        } label: {
            Text("Scene switching")
        }
    }
}

private struct RemoteSceneView: View {
    @EnvironmentObject var model: Model
    @State var selectedSceneId: UUID?

    var body: some View {
        Section {
            Picker(selection: $selectedSceneId) {
                Text("-- None --")
                    .tag(nil as UUID?)
                ForEach(model.database.scenes) { scene in
                    SceneNameView(scene: scene)
                        .tag(scene.id as UUID?)
                }
            } label: {
                Text("Remote scene")
            }
            .onChange(of: selectedSceneId) { _ in
                model.database.remoteSceneId = selectedSceneId
                model.remoteSceneSettingsUpdated()
            }
        } footer: {
            Text("""
            Widgets in selected scene will be shown on the Moblin device the remote control \
            assistant is connected to.
            """)
        }
    }
}

private struct GraphicsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    Picker(selection: $database.graphicsImplementation) {
                        ForEach(SettingsGraphicsImplementation.allCases, id: \.self) { implementation in
                            Text(implementation.toString())
                        }
                    } label: {
                        Text("Implementation")
                    }
                    .onChange(of: database.graphicsImplementation) { _ in
                        model.setGraphicsImplementation()
                    }
                    if database.graphicsImplementation == .metalPetal {
                        Text("⚠️ MetalPetal does not work when Moblin is in background.")
                    }
                } footer: {
                    Text("""
                    Core Image is Apple's image processing framework. MetalPetal is experimental. \
                    MetalPetal provides similar image processing, and hopefully uses less system \
                    resources.
                    """)
                }
                if database.graphicsImplementation == .coreImage {
                    Section {
                        Toggle("High quality downsampling", isOn: $database.graphicsHighQualityDownsampling)
                            .onChange(of: database.graphicsHighQualityDownsampling) { _ in
                                model.setHighQualityDownsampling()
                            }
                    } footer: {
                        Text("""
                        High quality downsampling makes downscaled images look better, but uses \
                        more system resources.
                        """)
                    }
                }
            }
            .navigationTitle("Graphics")
        } label: {
            Text("Graphics")
        }
    }
}

struct OpenSceneEditorButtonView: View {
    let model: Model

    var body: some View {
        Section {
            TextButtonView("Scene editor") {
                model.presentingSceneEditor = true
            }
        }
    }
}

struct SceneNameView: View {
    @ObservedObject var scene: SettingsScene

    var body: some View {
        Text(scene.name)
    }
}

struct ScenesSettingsView: View {
    let model: Model
    @ObservedObject var database: Database

    var body: some View {
        Form {
            OpenSceneEditorButtonView(model: model)
            ScenesListView(database: database)
            WidgetsSettingsView(database: database)
            SceneSwitching(database: database, debug: database.debug)
            AutoSwitchersSettingsView(autoSceneSwitchers: database.autoSceneSwitchers, showSelector: true)
            DisconnectProtectionSettingsView(database: database,
                                             disconnectProtection: database.disconnectProtection)
            RemoteSceneView(selectedSceneId: database.remoteSceneId)
            GraphicsView(database: database)
        }
        .navigationTitle("Scenes")
    }
}
