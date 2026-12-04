import SwiftUI

struct WizardVideoSourcePickerView: View {
    let model: Model
    var onChange: (String) -> Void
    var items: [InlinePickerItem]
    @State var selectedId: String

    private func onVideoSourceChange(id: String) {
        selectedId = id
        onChange(id)
    }

    var body: some View {
        NavigationLink {
            VideoSourcePickerView(
                model: model,
                onChange: onVideoSourceChange,
                items: items,
                selectedId: selectedId
            )
        } label: {
            HStack {
                Text("Video source")
                Spacer()
                GrayTextView(text: items.first(where: { $0.id == selectedId })?.text ?? "Unknown 😢")
            }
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
                    model: model,
                    onChange: onCameraChange,
                    items: videoSources.all().map {
                        InlinePickerItem(id: $0.id, text: $0.name)
                    },
                    selectedId: model.getCameraId(videoSourceWidget: videoSource)
                )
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
