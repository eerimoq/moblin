import Foundation

struct RemoteControlCameraLimits {
    var backZoomX: ClosedRange<Float> = 1 ... 1
    var frontZoomX: ClosedRange<Float> = 1 ... 1
    var colorSpaces: [SettingsColorSpace] = SettingsColorSpace.allCases
    var videoStabilizationModes: [SettingsVideoStabilizationMode] = SettingsVideoStabilizationMode.allCases
    var isColorSpaceLocked: Bool = false
}

private func isValidChange<T: Equatable>(_ old: T, _ new: T, _ isValid: (T) -> Bool) -> Bool {
    old == new || isValid(new)
}

private func hasUniqueIds(_ ids: [UUID]) -> Bool {
    Set(ids).count == ids.count
}

func isValidRemoteControlCameraUpdate(camera: SettingsCamera,
                                      new: SettingsCamera,
                                      limits: RemoteControlCameraLimits) -> Bool
{
    isValidZoom(camera.zoom, new.zoom, limits)
        && isValidChange(camera.videoStabilizationMode, new.videoStabilizationMode) {
            limits.videoStabilizationModes.contains($0)
        }
        && isValidColor(camera.color, new.color, limits)
}

private func isValidZoom(_ zoom: SettingsZoom, _ new: SettingsZoom,
                         _ limits: RemoteControlCameraLimits) -> Bool
{
    isValidChange(zoom.speed, new.speed) { (1 ... 10).contains($0) }
        && isValidPresets(zoom.back, new.back, limits.backZoomX)
        && isValidPresets(zoom.front, new.front, limits.frontZoomX)
        && isValidChange(zoom.switchToBack.x, new.switchToBack.x) { limits.backZoomX.contains($0) }
        && isValidChange(zoom.switchToFront.x, new.switchToFront.x) { limits.frontZoomX.contains($0) }
}

private func isValidPresets(_ presets: [SettingsZoomPreset],
                            _ new: [SettingsZoomPreset],
                            _ zoomX: ClosedRange<Float>) -> Bool
{
    !new.isEmpty
        && hasUniqueIds(new.map(\.id))
        && new.allSatisfy { newPreset in
            let preset = presets.first(where: { $0.id == newPreset.id })
            return preset?.x == newPreset.x || (minZoomX ... zoomX.upperBound).contains(newPreset.x)
        }
}

private func isValidColor(_ color: SettingsColor, _ new: SettingsColor,
                          _ limits: RemoteControlCameraLimits) -> Bool
{
    isValidChange(color.space, new.space) {
        !limits.isColorSpaceLocked && limits.colorSpaces.contains($0)
    }
        && isValidDiskLuts(color.diskLutsCube, new.diskLutsCube)
        && isValidDiskLuts(color.diskLutsPng, new.diskLutsPng)
        && isValidChange(color.lut, new.lut) { lut in
            (color.bundledLuts + new.diskLutsCube + new.diskLutsPng).contains { $0.id == lut }
        }
}

private func isValidDiskLuts(_ luts: [SettingsColorLut], _ new: [SettingsColorLut]) -> Bool {
    hasUniqueIds(new.map(\.id))
        && new.allSatisfy { newLut in luts.contains { $0.id == newLut.id } }
}
