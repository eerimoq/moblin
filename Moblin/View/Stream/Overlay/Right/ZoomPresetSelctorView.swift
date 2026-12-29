import SwiftUI

private struct PickerItemView: View {
    @ObservedObject var preset: SettingsZoomPreset

    var body: some View {
        Text(preset.name)
            .minimumScaleFactor(pickerLabelMinimumScaleFactor)
    }
}

private struct ZoomPresetView: View {
    let model: Model
    @ObservedObject var display: SettingsDisplay
    @Binding var presets: [SettingsZoomPreset]
    @Binding var selectedPresetId: UUID
    let selectedColor: Color
    let width: CGFloat

    private func segmentWidth() -> Double {
        if display.zoomAndSceneBigButtons {
            zoomSegmentWidthBig
        } else {
            zoomSegmentWidth
        }
    }

    private func height() -> Double {
        if display.zoomAndSceneBigButtons {
            segmentHeightBig
        } else {
            segmentHeight
        }
    }

    var body: some View {
        SegmentedHPicker(items: presets, selectedItem: Binding(get: {
            presets.first { $0.id == selectedPresetId }
        }, set: { value in
            if let value {
                model.setZoomPreset(id: value.id)
            }
        }), selectedColor: selectedColor) {
            PickerItemView(preset: $0)
                .frame(
                    width: min(segmentWidth(), (width - 20) / CGFloat(presets.count)),
                    height: height()
                )
        }
        .foregroundStyle(.white)
        .frame(width: min(segmentWidth() * Double(presets.count), max(width - 20, 1)))
    }
}

private struct ZoomPresetVView: View {
    let model: Model
    @ObservedObject var display: SettingsDisplay
    @Binding var presets: [SettingsZoomPreset]
    @Binding var selectedPresetId: UUID
    let selectedColor: Color
    let width: CGFloat

    private func segmentWidth() -> Double {
        if display.zoomAndSceneBigButtons {
            zoomSegmentWidthBig
        } else {
            zoomSegmentWidth
        }
    }

    private func height() -> Double {
        if display.zoomAndSceneBigButtons {
            segmentHeightBig
        } else {
            segmentHeight
        }
    }

    var body: some View {
        SegmentedVPicker(items: presets.reversed(), selectedItem: Binding(get: {
            presets.first { $0.id == selectedPresetId }
        }, set: { value in
            if let value {
                model.setZoomPreset(id: value.id)
            }
        }), selectedColor: selectedColor) {
            PickerItemView(preset: $0)
                .frame(
                    width: min(segmentWidth(), (width - 20) / CGFloat(presets.count)),
                    height: height()
                )
        }
        .foregroundStyle(.white)
        .frame(width: segmentWidth())
    }
}

struct StreamOverlayRightZoomPresetSelctorView: View {
    let model: Model
    @ObservedObject var zoom: Zoom
    let width: CGFloat

    private func presets() -> Binding<[SettingsZoomPreset]> {
        if model.cameraPosition == .front {
            $zoom.frontZoomPresets
        } else {
            $zoom.backZoomPresets
        }
    }

    private func selectedPresetId() -> Binding<UUID> {
        if model.cameraPosition == .front {
            $zoom.frontPresetId
        } else {
            $zoom.backPresetId
        }
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 1) {
            ZoomPresetView(model: model, display: model.database.display,
                           presets: presets(),
                           selectedPresetId: selectedPresetId(),
                           selectedColor: model.database.camera.zoom.backgroundColor.color(),
                           width: width)
        }
    }
}

struct StreamOverlayRightZoomPresetVSelctorView: View {
    let model: Model
    @ObservedObject var zoom: Zoom
    let width: CGFloat

    private func presets() -> Binding<[SettingsZoomPreset]> {
        if model.cameraPosition == .front {
            $zoom.frontZoomPresets
        } else {
            $zoom.backZoomPresets
        }
    }

    private func selectedPresetId() -> Binding<UUID> {
        if model.cameraPosition == .front {
            $zoom.frontPresetId
        } else {
            $zoom.backPresetId
        }
    }

    var body: some View {
        ZoomPresetVView(model: model, display: model.database.display,
                        presets: presets(),
                        selectedPresetId: selectedPresetId(),
                        selectedColor: model.database.camera.zoom.backgroundColor.color(),
                        width: width)
    }
}
