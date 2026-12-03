import SwiftUI

struct WizardVideoSourcePickerView: View {
    var onChange: (String) -> Void
    var items: [InlinePickerItem]
    @State var selectedId: String
    @State private var idsBeforeLeaving: [String]?

    private func selectCreatedVideoSource() {
        guard let idsBeforeLeaving else {
            return
        }
        self.idsBeforeLeaving = nil
        if let item = items.first(where: { !idsBeforeLeaving.contains($0.id) }) {
            selectedId = item.id
        }
    }

    var body: some View {
        Picker("Video source", selection: $selectedId) {
            ForEach(items) { item in
                Text(item.text)
                    .tag(item.id)
            }
            if !items.contains(where: { $0.id == selectedId }) {
                Text("Unknown 😢")
                    .tag(selectedId)
            }
        }
        .onChange(of: selectedId) { item in
            onChange(item)
        }
        .onAppear {
            selectCreatedVideoSource()
        }
        .onDisappear {
            idsBeforeLeaving = items.map(\.id)
        }
    }
}

struct WidgetWizardVideoSourceSettingsView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var createWidgetWizard: CreateWidgetWizard
    @ObservedObject var videoSource: SettingsWidgetVideoSource
    @ObservedObject var videoSources: VideoSources
    @Binding var presentingCreateWizard: Bool

    private func onCameraChange(cameraId: String) {
        videoSource.updateCameraId(settingsCameraId: model.cameraIdToSettingsCameraId(cameraId: cameraId))
    }

    var body: some View {
        Form {
            Section {
                WizardVideoSourcePickerView(
                    onChange: onCameraChange,
                    items: videoSources.all().map {
                        InlinePickerItem(id: $0.id, text: $0.name)
                    },
                    selectedId: model.getCameraId(videoSourceWidget: videoSource)
                )
            }
            ShortcutSectionView {
                IngestsShortcutView(model: model)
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
