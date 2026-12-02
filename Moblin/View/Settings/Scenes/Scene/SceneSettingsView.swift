import SwiftUI

private struct VideoStabilizationView: View {
    let model: Model
    @ObservedObject var scene: SettingsScene

    var body: some View {
        Picker("Video stabilization", selection: $scene.videoStabilizationMode) {
            ForEach(videoStabilizationModes, id: \.self) {
                Text($0.toString())
                    .tag($0)
            }
        }
        .onChange(of: scene.videoStabilizationMode) { _ in
            model.sceneVideoSourceSettingsChanged()
        }
    }
}

private struct MicView: View {
    let model: Model
    @ObservedObject var scene: SettingsScene
    @ObservedObject var mic: Mic

    private func onMicChange(micId: String) {
        scene.micId = micId
        model.sceneMicChanged(scene: scene)
    }

    var body: some View {
        NavigationLink {
            InlinePickerView(
                title: "Mic",
                onChange: onMicChange,
                items: model.database.mics.mics.map {
                    InlinePickerItem(id: $0.id, text: $0.name)
                },
                selectedId: scene.micId
            )
        } label: {
            HStack {
                Text("Mic")
                Spacer()
                GrayTextView(text: model.getMicById(id: scene.micId)?.name ?? "Unknown 😢")
            }
        }
        .onAppear {
            if scene.micId.isEmpty {
                scene.micId = mic.current.id
            }
        }
    }
}

private struct SceneWidgetView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    let sceneWidget: SettingsSceneWidget

    var body: some View {
        if let widget = database.findWidget(id: sceneWidget.widgetId) {
            Toggle(isOn: Binding(get: {
                widget.enabled
            }, set: { value in
                widget.enabled = value
                model.widgetEnabledChanged(widget: widget)
            })) {
                HStack {
                    DraggableItemPrefixView()
                    HStack {
                        Text("")
                        Image(systemName: widget.image())
                        Text(widget.name)
                    }
                    Spacer()
                }
            }
        }
    }
}

let startScreenCatptureHelp = String(localized: """
Start a screen capture by long-pressing the record button in iOS Control Center and select Moblin.
""")

private struct VideoSourceView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    @ObservedObject var scene: SettingsScene
    @ObservedObject var videoSources: VideoSources
    @State private var presentingScreenCaptureAlert = false

    private func onCameraChange(cameraId: String) {
        model.sceneSetCamera(scene: scene,
                             settingsCameraId: model.cameraIdToSettingsCameraId(cameraId: cameraId))
        #if !targetEnvironment(macCatalyst)
        if model.isScreenCaptureCamera(cameraId: cameraId) {
            presentingScreenCaptureAlert = true
        }
        #endif
    }

    var body: some View {
        Section {
            NavigationLink {
                InlinePickerView(
                    title: "Name",
                    onChange: onCameraChange,
                    footers: [
                        String(localized: """
                        The ultra wide camera does not perform well in low light conditions. Likewise, the \
                        auto cameras do not perform well when zoom is 0.5-1.0x since the ultra wide camera \
                        will be used.
                        """),
                        "",
                        String(localized: """
                        Auto cameras use more energy as multiple cameras are powered on, even if only \
                        one is used at a time. This allows the phone to quickly change camera when zooming.
                        """),
                    ],
                    items: videoSources.all().map {
                        InlinePickerItem(id: $0.id, text: $0.name)
                    },
                    selectedId: model.getCameraId(scene: scene)
                )
            } label: {
                Label {
                    HStack {
                        Text("Name")
                        Spacer()
                        if !model.isSceneVideoSourceActive(scene: scene) {
                            Image(systemName: "cable.connector.slash")
                        }
                        GrayTextView(text: model.getCameraPositionName(scene: scene))
                    }
                } icon: {
                    Image(systemName: "camera")
                }
            }
            .alert(startScreenCatptureHelp, isPresented: $presentingScreenCaptureAlert) {
                Button("Got it") {
                    presentingScreenCaptureAlert = false
                }
            }
            if database.showAllSettings {
                if scene.videoSource.cameraPosition != .none {
                    VideoSourceRotationView(selectedRotation: $scene.videoSourceRotation)
                        .onChange(of: scene.videoSourceRotation) { _ in
                            model.sceneVideoSourceRotationChanged()
                        }
                }
                Toggle("Mirror", isOn: $scene.mirror)
                    .onChange(of: scene.mirror) { _ in
                        model.sceneVideoSourceSettingsChanged()
                    }
                Toggle("Override video stabilization", isOn: $scene.overrideVideoStabilizationMode)
                    .onChange(of: scene.overrideVideoStabilizationMode) { _ in
                        model.sceneVideoSourceSettingsChanged()
                    }
                if scene.overrideVideoStabilizationMode {
                    VideoStabilizationView(model: model, scene: scene)
                }
                if scene.videoSource.cameraPosition != .none {
                    Toggle("Fill frame", isOn: $scene.fillFrame)
                        .onChange(of: scene.fillFrame) { _ in
                            model.sceneVideoSourceSettingsChanged()
                        }
                }
            }
        } header: {
            Text("Video source")
        } footer: {
            if database.showAllSettings {
                Text("""
                Enable Override video stabilization to override Settings → Camera → Video \
                stabilization in this scene.
                """)
            }
        }
    }
}

private struct QuickSwitchGroupView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    @ObservedObject var scene: SettingsScene

    var body: some View {
        Section {
            Picker("Quick switch group", selection: $scene.quickSwitchGroup) {
                Text("-- None --")
                    .tag(nil as Int?)
                ForEach(1 ..< 5, id: \.self) { group in
                    Text(String(group))
                        .tag(group as Int?)
                }
            }
            .onChange(of: scene.quickSwitchGroup) { _ in
                model.sceneQuickSwitchGroupChanged(scene: scene)
            }
        } footer: {
            VStack(alignment: .leading) {
                Text("Switching between scenes in the same group may be instant.")
                if database.forceSceneSwitchTransition {
                    Text("")
                    Text("⚠️ Disable Settings → Scenes → Scene switching → Force transition to enable groups.")
                }
            }
        }
    }
}

private struct SceneColorView: View {
    let model: Model
    @ObservedObject var scene: SettingsScene

    var body: some View {
        Section {
            RgbColorPickerView(title: "Background", color: $scene.backgroundColorColor, opacity: true) {
                scene.backgroundColor = $0
                model.sceneBackgroundColorChanged()
            }
            TextButtonView("Reset") {
                scene.backgroundColor = defaultSegmentedPickerSelectedColor
                scene.backgroundColorColor = scene.backgroundColor.color()
                model.sceneBackgroundColorChanged()
            }
        } header: {
            Text("Color")
        } footer: {
            Text("Background color of the scene button when selected.")
        }
    }
}

private struct SceneMicView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var scene: SettingsScene

    var body: some View {
        if database.showAllSettings {
            Section {
                Toggle("Override", isOn: $scene.overrideMic)
                    .onChange(of: scene.overrideMic) { _ in
                        model.switchMicIfNeededAfterSceneSwitch()
                    }
                if scene.overrideMic {
                    MicView(model: model, scene: scene, mic: model.mic)
                }
            } header: {
                Text("Mic")
            } footer: {
                Text("""
                Enable Override to automatically switch to selected mic (if available) when \
                switching to this scene.
                """)
            }
        }
    }
}

private struct WidgetsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    @ObservedObject var scene: SettingsScene
    @State private var presentingAddWidget = false
    @State private var presentingCreateWizard = false

    private var widgets: [AddableWidget] {
        let widgets = model.addableWidgetConflicts(scene: scene)
        return widgets.filter { $0.conflictingScene == nil } + widgets.filter { $0.conflictingScene != nil }
    }

    private func deleteSceneWidget(at offsets: IndexSet) {
        var attachCamera = false
        if scene.id == model.getSelectedScene()?.id {
            for offset in offsets {
                if let widget = model.findWidget(id: scene.widgets[offset].widgetId) {
                    attachCamera = model.isCaptureDeviceWidget(widget: widget)
                }
            }
        }
        scene.widgets.remove(atOffsets: offsets)
        model.sceneUpdated(attachCamera: attachCamera)
        model.sceneSettingsPanelSceneId += 1
    }

    var body: some View {
        Section {
            List {
                ForEach(scene.widgets) { sceneWidget in
                    SceneWidgetView(database: database, sceneWidget: sceneWidget)
                        .contextMenuDeleteButton {
                            if let offsets = makeOffsets(scene.widgets, sceneWidget.id) {
                                deleteSceneWidget(at: offsets)
                            }
                        }
                }
                .onMove { froms, to in
                    scene.widgets.move(fromOffsets: froms, toOffset: to)
                    model.sceneUpdated()
                    model.sceneSettingsPanelSceneId += 1
                }
                .onDelete(perform: deleteSceneWidget)
            }
            AddButtonView {
                presentingAddWidget = true
            }
            .disabled(widgets.isEmpty)
            .popover(isPresented: $presentingAddWidget) {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(widgets) { addable in
                            let conflictText = addable.conflictText
                            Button {
                                model.appendWidgetToScene(scene: scene, widget: addable.widget)
                                presentingAddWidget = false
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        IconAndTextView(
                                            image: addable.widget.image(),
                                            text: addable.widget.name
                                        )
                                        if let conflictText {
                                            Text(conflictText)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                }
                            }
                            .foregroundStyle(conflictText == nil ? .primary : .secondary)
                            .disabled(conflictText != nil)
                            .padding(11)
                        }
                    }
                }
                .frame(minWidth: 220)
                .padding(5)
                .presentationCompactAdaptation(.none)
            }
            CreateButtonView {
                model.createWidgetWizard.reset(scene: scene)
                presentingCreateWizard = true
            }
            .sheet(isPresented: $presentingCreateWizard) {
                WidgetWizardSheetView(model: model,
                                      database: database,
                                      presentingCreateWizard: $presentingCreateWizard)
            }
        } header: {
            Text("Widgets")
        } footer: {
            VStack(alignment: .leading) {
                SwipeLeftToRemoveHelpView(kind: String(localized: "a widget"))
            }
        }
    }
}

struct SceneSettingsView: View {
    @EnvironmentObject var model: Model
    let database: Database
    @ObservedObject var scene: SettingsScene

    var body: some View {
        Form {
            NameEditView(name: $scene.name, existingNames: database.scenes)
            WidgetsView(database: database, scene: scene)
            VideoSourceView(database: database, scene: scene, videoSources: model.videoSources)
            QuickSwitchGroupView(database: database, scene: scene)
            SceneMicView(model: model, database: database, scene: scene)
            SceneColorView(model: model, scene: scene)
            FeatureVideosSectionView(videos: [.widgetPositioning])
        }
        .navigationTitle("Scene")
    }
}
