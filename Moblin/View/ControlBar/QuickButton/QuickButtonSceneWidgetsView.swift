import SwiftUI

private struct WidgetView: View {
    let model: Model
    @ObservedObject var widget: SettingsWidget

    var body: some View {
        NavigationLink {
            WidgetSettingsView(model: model, database: model.database, widget: widget)
        } label: {
            Toggle(isOn: $widget.enabled) {
                IconAndTextView(
                    image: widget.image(),
                    text: widget.name,
                    longDivider: true
                )
            }
            .onChange(of: widget.enabled) { _ in
                model.reloadSpeechToText()
                model.sceneUpdated(attachCamera: model.isCaptureDeviceWidget(widget: widget))
            }
        }
        WidgetQuickButtonControlsView(model: model, widget: widget)
    }
}

struct QuickButtonSceneWidgetsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var sceneSelector: SceneSelector

    var body: some View {
        let widgets = model.sceneWidgetsInSelectedScene()
        Form {
            Section {
                if widgets.isEmpty {
                    Text("No widgets in this scene")
                } else {
                    List {
                        ForEach(widgets) {
                            WidgetView(model: model, widget: $0.widget)
                        }
                    }
                }
            }
        }
        .navigationTitle("Scene widgets")
    }
}
