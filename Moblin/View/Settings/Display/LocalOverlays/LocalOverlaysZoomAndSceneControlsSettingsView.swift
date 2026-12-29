import SwiftUI

struct LocalOverlaysZoomAndSceneControlsSettingsView: View {
    @ObservedObject var display: SettingsDisplay
    @ObservedObject var show: SettingsShow

    var body: some View {
        Form {
            Section {
                Picker("Layout", selection: $display.zoomAndSceneButtonsLayout) {
                    ForEach(SettingsZoomAndSceneButtonsLayout.allCases, id: \.self) {
                        Text($0.toString())
                    }
                }
                Toggle("Big buttons", isOn: $display.zoomAndSceneBigButtons)
            } header: {
                Text("General")
            } footer: {
                Text("The layout is only used in landscape.")
            }
            Section {
                Toggle("Buttons", isOn: $show.zoomPresets)
                Toggle("Slider", isOn: $show.zoomSlider)
            } header: {
                Text("Zoom")
            }
            FeatureVideosSectionView(videos: [.zoomAndSceneControls])
        }
        .navigationTitle("Zoom and scene controls")
    }
}
