import AVFoundation
import Foundation

private let noBackZoomPresetId = UUID()
private let noFrontZoomPresetId = UUID()

enum LowEnergyCameraKind: Hashable {
    case triple
    case dual
    case wideDual
}

enum LowEnergyCameraLens {
    case ultraWide
    case wide
    case telephoto

    var deviceType: AVCaptureDevice.DeviceType {
        switch self {
        case .ultraWide:
            .builtInUltraWideCamera
        case .wide:
            .builtInWideAngleCamera
        case .telephoto:
            .builtInTelephotoCamera
        }
    }
}

#if targetEnvironment(macCatalyst)
@MainActor
class MacZoomRamp {
    private let timer = MainTimer()
    private var device: AVCaptureDevice?
    private var level: Float = 1.0
    private var rate: Float = 1.0
    private var latestUpdateTime = ContinuousClock.now

    func start(media: Media, device: AVCaptureDevice, level: Float, rate: Float) {
        self.level = level
        self.rate = rate
        guard self.device !== device else {
            return
        }
        self.device = device
        latestUpdateTime = .now
        timer.startPeriodic(interval: 1 / 30, initial: 0) { [weak self] in
            self?.update(media: media, device: device)
        }
    }

    func stop() {
        timer.stop()
        device = nil
    }

    private func update(media: Media, device: AVCaptureDevice) {
        let now = ContinuousClock.now
        let step = pow(2, rate * Float(latestUpdateTime.duration(to: now).seconds))
        latestUpdateTime = now
        let current = Float(device.videoZoomFactor)
        let next = current < level ? min(current * step, level) : max(current / step, level)
        _ = media.setCameraZoomLevel(device: device, level: next, rate: nil)
        if next == level {
            stop()
        }
    }
}
#endif

@MainActor
class ZoomLevel: ObservableObject {
    @Published var x: Float = 1.0

    func statusText() -> String {
        String(format: "%.1f", x)
    }
}

@MainActor
class Zoom: ObservableObject {
    let level = ZoomLevel()
    var xPinch: Float = 1.0
    var backX: Float = 0.5
    var frontX: Float = 0.5
    var speedActive = false
    let speedTimer = MainTimer()
    let remoteControlTimer = MainTimer()
    var remoteControlTimerRunning = false
    var remoteControlPending = false
    #if targetEnvironment(macCatalyst)
    let macRamp = MacZoomRamp()
    #endif
    @Published var backPresetId = UUID()
    @Published var frontPresetId = UUID()
    @Published var hasZoom = true
    @Published var backZoomPresets: [SettingsZoomPreset] = []
    @Published var frontZoomPresets: [SettingsZoomPreset] = []
}

extension Model {
    @discardableResult
    func setZoomPreset(id: UUID) -> Bool {
        if let preset = findZoomPreset(id: id) {
            switch cameraPosition {
            case .back:
                setBackZoomPreset(presetId: id)
            case .front:
                setFrontZoomPreset(presetId: id)
            default:
                break
            }
            if setCameraZoomX(x: preset.x, rate: database.camera.zoom.speed) != nil {
                setZoomXWhenInRange(x: preset.x)
                switch getSelectedScene()?.videoSource.cameraPosition {
                case .backTripleLowEnergy:
                    attachBackTripleLowEnergyCamera(force: false, selectLensForZoom: true)
                case .backDualLowEnergy:
                    attachBackDualLowEnergyCamera(force: false, selectLensForZoom: true)
                case .backWideDualLowEnergy:
                    attachBackWideDualLowEnergyCamera(force: false, selectLensForZoom: true)
                default:
                    break
                }
            }
            return true
        } else {
            clearZoomPresetId()
            return false
        }
    }

    func setZoomX(x: Float, rate: Float? = nil, setPinch: Bool = true) {
        if let x = setCameraZoomX(x: x, rate: rate) {
            setZoomXWhenInRange(x: x, setPinch: setPinch)
        }
    }

    func setZoomXWhenInRange(x: Float, setPinch: Bool = true) {
        switch cameraPosition {
        case .back:
            zoom.backX = x
            updateBackZoomPresetId()
        case .front:
            zoom.frontX = x
            updateFrontZoomPresetId()
        default:
            break
        }
        zoom.level.x = x
        remoteControlZoomChanged()
        if isWatchLocal() {
            sendZoomToWatch(x: x)
        }
        if setPinch {
            zoom.xPinch = zoom.level.x
        }
    }

    private func remoteControlZoomChanged() {
        guard !zoom.remoteControlTimerRunning else {
            zoom.remoteControlPending = true
            return
        }
        remoteControlStateChanged(state: RemoteControlState(zoom: zoom.level.x))
        zoom.remoteControlTimerRunning = true
        zoom.remoteControlTimer.startSingleShot(timeout: 0.5) {
            self.zoom.remoteControlTimerRunning = false
            if self.zoom.remoteControlPending {
                self.zoom.remoteControlPending = false
                self.remoteControlZoomChanged()
            }
        }
    }

    func changeZoomX(amount: Float, rate: Float? = nil) {
        guard zoom.hasZoom else {
            return
        }
        setZoomX(x: zoom.xPinch * amount, rate: rate, setPinch: false)
    }

    func commitZoomX(amount: Float, rate: Float? = nil) {
        guard zoom.hasZoom else {
            return
        }
        setZoomX(x: zoom.xPinch * amount, rate: rate)
    }

    func setZoomSpeed(speed: Float) {
        guard zoom.hasZoom else {
            return
        }
        if abs(speed) < 0.05 {
            _ = stopCameraZoom()
            return
        }
        if !zoom.speedActive {
            zoom.speedActive = true
            clearZoomPresetId()
            zoom.speedTimer.startPeriodic(interval: 0.1) { [weak self] in
                self?.updateZoomXFromCamera()
            }
        }
        let x = speed > 0 ? cameraZoomXMaximum : cameraZoomXMinimum
        _ = setCameraZoomX(x: x, rate: 0.05 + 3 * pow(abs(speed), 2))
    }

    func stopZoomSpeed() {
        guard zoom.speedActive else {
            return
        }
        zoom.speedActive = false
        zoom.speedTimer.stop()
        if let x = stopCameraZoom() {
            setZoomXWhenInRange(x: x)
        }
    }

    private func updateZoomXFromCamera() {
        if let device = cameraDevice {
            zoom.level.x = Float(device.videoZoomFactor) * cameraZoomLevelToXScale
        }
    }

    private func clearZoomPresetId() {
        switch cameraPosition {
        case .back:
            setBackZoomPreset(presetId: noBackZoomPresetId)
        case .front:
            setFrontZoomPreset(presetId: noFrontZoomPresetId)
        default:
            break
        }
    }

    private func setBackZoomPreset(presetId: UUID) {
        guard presetId != zoom.backPresetId else {
            return
        }
        zoom.backPresetId = presetId
        if cameraPosition == .back {
            remoteControlStateChanged(state: RemoteControlState(zoomPreset: presetId))
            if isWatchLocal() {
                sendZoomPresetToWatch()
            }
        }
    }

    private func setFrontZoomPreset(presetId: UUID) {
        guard presetId != zoom.frontPresetId else {
            return
        }
        zoom.frontPresetId = presetId
        if cameraPosition == .front {
            remoteControlStateChanged(state: RemoteControlState(zoomPreset: presetId))
            if isWatchLocal() {
                sendZoomPresetToWatch()
            }
        }
    }

    private func findZoomPreset(id: UUID) -> SettingsZoomPreset? {
        switch cameraPosition {
        case .back:
            database.camera.zoom.back.first { $0.id == id }
        case .front:
            database.camera.zoom.front.first { $0.id == id }
        default:
            nil
        }
    }

    func backZoomPresetSettingsUpdated() {
        if !database.camera.zoom.back.contains(where: { $0.id == zoom.backPresetId }) {
            setBackZoomPreset(presetId: noBackZoomPresetId)
        }
        updateBackZoomPresets()
    }

    func frontZoomPresetSettingUpdated() {
        if !database.camera.zoom.front.contains(where: { $0.id == zoom.frontPresetId }) {
            setFrontZoomPreset(presetId: noFrontZoomPresetId)
        }
        updateFrontZoomPresets()
    }

    func updateFrontZoomPresets() {
        zoom.frontZoomPresets = database.camera.zoom.front.filter { showPreset(preset: $0) }
        if cameraPosition == .front {
            activeZoomPresetsMayHaveChanged()
        }
    }

    func updateBackZoomPresets() {
        zoom.backZoomPresets = database.camera.zoom.back.filter { showPreset(preset: $0) }
        if cameraPosition == .back {
            activeZoomPresetsMayHaveChanged()
        }
    }

    func activeZoomPresetsMayHaveChanged() {
        let presets: [SettingsZoomPreset] = switch cameraPosition {
        case .back:
            zoom.backZoomPresets
        case .front:
            zoom.frontZoomPresets
        default:
            []
        }
        remoteControlStateChanged(state: RemoteControlState(
            zoomPreset: getRemoteControlZoomPresetId(),
            zoomCamera: makeRemoteControlZoomCamera()
        ))
        if isWatchLocal() {
            sendZoomPresetsToWatch(presets: presets)
        }
    }

    func makeRemoteControlZoomPresets(presets: [SettingsZoomPreset]) -> [RemoteControlZoomPreset] {
        presets.map { RemoteControlZoomPreset(id: $0.id, name: $0.name, x: $0.x) }
    }

    func makeRemoteControlZoomCamera() -> RemoteControlZoomCamera {
        let position: RemoteControlZoomCameraPosition = switch cameraPosition {
        case .front:
            .front
        case .back:
            .back
        default:
            .other
        }
        return RemoteControlZoomCamera(position: position, minX: cameraZoomXMinimum, maxX: cameraZoomXMaximum)
    }

    func getRemoteControlZoomPresetId() -> UUID? {
        switch cameraPosition {
        case .front:
            zoom.frontPresetId
        case .back:
            zoom.backPresetId
        default:
            nil
        }
    }

    func lowEnergyCameraUpdateBackZoom(force: Bool) {
        if force {
            updateBackZoomSwitchTo()
        }
    }

    private func updateBackZoomPresetId() {
        let preset = database.camera.zoom.back.first(where: { $0.x == zoom.backX })
        setBackZoomPreset(presetId: preset?.id ?? noBackZoomPresetId)
    }

    private func updateFrontZoomPresetId() {
        let preset = database.camera.zoom.front.first(where: { $0.x == zoom.frontX })
        setFrontZoomPreset(presetId: preset?.id ?? noFrontZoomPresetId)
    }

    func updateBackZoomSwitchTo() {
        if database.camera.zoom.switchToBack.enabled {
            zoom.backX = database.camera.zoom.switchToBack.x
            updateBackZoomPresetId()
        }
    }

    func updateFrontZoomSwitchTo() {
        if database.camera.zoom.switchToFront.enabled {
            zoom.frontX = database.camera.zoom.switchToFront.x
            updateFrontZoomPresetId()
        }
    }

    private func factorToX(position: AVCaptureDevice.Position, factor: Float) -> Float {
        if position == .back, hasUltraWideBackCamera {
            return factor / 2
        } else if position == .front, hasUltraWideFrontCamera {
            return factor / 2
        }
        return factor
    }

    func getMinMaxZoomX(position: AVCaptureDevice.Position) -> (Float, Float) {
        var minX: Float
        var maxX: Float
        if let device = preferredCamera(position: position) {
            minX = factorToX(
                position: position,
                factor: Float(device.minAvailableVideoZoomFactor)
            )
            maxX = factorToX(
                position: position,
                factor: Float(device.maxAvailableVideoZoomFactor)
            )
        } else {
            minX = 1.0
            maxX = 1.0
        }
        return (minX, maxX)
    }

    func isShowingStatusZoom() -> Bool {
        database.display.show.zoom && zoom.hasZoom && !isChatPhone()
    }

    private func showPreset(preset: SettingsZoomPreset) -> Bool {
        let x = preset.x
        return x >= cameraZoomXMinimum && x <= cameraZoomXMaximum
    }

    func setCameraZoomX(x: Float, rate: Float? = nil) -> Float? {
        #if targetEnvironment(macCatalyst)
        if let rate, let device = cameraDevice {
            let level = (x / cameraZoomLevelToXScale)
                .clamped(to: 1.0 ... Float(device.activeFormat.videoMaxZoomFactor))
            zoom.macRamp.start(media: media, device: device, level: level, rate: rate)
            return cameraZoomLevelToX(level)
        }
        zoom.macRamp.stop()
        #endif
        return cameraZoomLevelToX(media.setCameraZoomLevel(
            device: cameraDevice,
            level: x / cameraZoomLevelToXScale,
            rate: rate
        ))
    }

    func stopCameraZoom() -> Float? {
        #if targetEnvironment(macCatalyst)
        zoom.macRamp.stop()
        #endif
        return cameraZoomLevelToX(media.stopCameraZoomLevel(device: cameraDevice))
    }

    private func cameraZoomLevelToX(_ level: Float?) -> Float? {
        if let level {
            return level * cameraZoomLevelToXScale
        }
        return nil
    }
}
