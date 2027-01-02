import SwiftUI

struct WizardVideoSourcePickerView: View {
    let model: Model
    var onChange: (String) -> Void
    var items: [InlinePickerItem]
    @State var selectedId: String

    var body: some View {
        Section {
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
            .onChange(of: selectedId) { id in
                onChange(id)
            }
        }
        if let screenCapture = model.getScreenCapture(idString: selectedId) {
            ScreenCaptureTargetView(model: model, screenCapture: screenCapture)
        }
        if let stream = model.getMobcamStream(idString: selectedId) {
            MobcamClientStreamDeviceView(model: model,
                                         mobcamClient: model.database.ingests.mobcamClient,
                                         stream: stream)
        }
        ShortcutSectionView {
            IngestsShortcutView(model: model)
            ScreenCapturesShortcutView(model: model)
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
            WizardVideoSourcePickerView(
                model: model,
                onChange: onCameraChange,
                items: videoSources.all().map {
                    InlinePickerItem(id: $0.id, text: $0.name)
                },
                selectedId: model.getCameraId(videoSourceWidget: videoSource)
            )
            WidgetWizardCreateButtonView(model: model,
                                         createWidgetWizard: createWidgetWizard,
                                         presentingCreateWizard: $presentingCreateWizard)
        }
        .navigationTitle(basicWidgetSettingsTitle(createWidgetWizard))
        .toolbar {
            CloseToolbar(presenting: $presentingCreateWizard)
        }
    }
}
