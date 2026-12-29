import SwiftUI

private struct SceneItemView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var display: SettingsDisplay
    @ObservedObject var scene: SettingsScene
    let width: CGFloat

    private func height() -> Double {
        if display.zoomAndSceneBigButtons {
            segmentHeightBig
        } else {
            segmentHeight
        }
    }

    var body: some View {
        ZStack {
            Text(scene.name)
                .minimumScaleFactor(pickerLabelMinimumScaleFactor)
                .frame(
                    width: min(sceneSegmentWidth, max((width - 20) / CGFloat(model.enabledScenes.count), 1)),
                    height: height()
                )
            if let quickSwitchGroup = scene.quickSwitchGroup {
                HStack {
                    Spacer()
                    VStack {
                        Spacer()
                        Text(String(quickSwitchGroup))
                            .font(.system(size: 8))
                            .padding(.trailing, 4)
                            .padding(.bottom, 3)
                    }
                }
            }
        }
    }
}

struct StreamOverlayRightSceneSelectorView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    @ObservedObject var sceneSelector: SceneSelector
    let width: CGFloat

    private func selectedScene() -> SettingsScene? {
        if sceneSelector.sceneIndex < model.enabledScenes.count {
            model.enabledScenes[sceneSelector.sceneIndex]
        } else {
            nil
        }
    }

    private func selectedSceneColor() -> Color {
        (selectedScene()?.backgroundColor ?? defaultSegmentedPickerSelectedColor).color()
    }

    var body: some View {
        SegmentedHPicker(items: model.enabledScenes, selectedItem: Binding(get: {
            selectedScene()
        }, set: { value in
            if let value, let index = model.enabledScenes.firstIndex(of: value) {
                sceneSelector.sceneIndex = index
            } else {
                sceneSelector.sceneIndex = 0
            }
        }), selectedColor: selectedSceneColor(), onLongPress: { index in
            if index < model.enabledScenes.count {
                model.showSceneSettings(scene: model.enabledScenes[index])
            }
        }, content: {
            SceneItemView(display: database.display, scene: $0, width: width)
        })
        .onChange(of: sceneSelector.sceneIndex) { tag in
            model.selectScene(id: model.enabledScenes[tag].id)
        }
        .foregroundStyle(.white)
        .frame(width: min(sceneSegmentWidth * Double(model.enabledScenes.count), max(width - 20, 1)))
    }
}

struct StreamOverlayRightSceneVSelectorView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    @ObservedObject var sceneSelector: SceneSelector
    let width: CGFloat

    private func selectedScene() -> SettingsScene? {
        if sceneSelector.sceneIndex < model.enabledScenes.count {
            model.enabledScenes[sceneSelector.sceneIndex]
        } else {
            nil
        }
    }

    private func selectedSceneColor() -> Color {
        (selectedScene()?.backgroundColor ?? defaultSegmentedPickerSelectedColor).color()
    }

    var body: some View {
        SegmentedVPicker(items: model.enabledScenes.reversed(), selectedItem: Binding(get: {
            selectedScene()
        }, set: { value in
            if let value, let index = model.enabledScenes.firstIndex(of: value) {
                sceneSelector.sceneIndex = index
            } else {
                sceneSelector.sceneIndex = 0
            }
        }), selectedColor: selectedSceneColor(), onLongPress: { index in
            if index < model.enabledScenes.count {
                model.showSceneSettings(scene: model.enabledScenes[index])
            }
        }, content: {
            SceneItemView(display: database.display, scene: $0, width: width)
        })
        .onChange(of: sceneSelector.sceneIndex) { tag in
            model.selectScene(id: model.enabledScenes[tag].id)
        }
        .foregroundStyle(.white)
        .frame(width: sceneSegmentWidth)
    }
}
