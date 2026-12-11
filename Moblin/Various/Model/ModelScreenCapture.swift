import AVFoundation
import ReplayKit

extension Model {
    func isScreenCaptureCamera(cameraId: CameraId) -> Bool {
        cameraId == defaultScreenCaptureCameraId.uuidString
    }

    func isNoneCamera(cameraId: CameraId) -> Bool {
        cameraId == noneCameraId.uuidString
    }

    func getScreenCapture(id: UUID) -> SettingsScreenCapture? {
        database.screenCaptures.captures.first { $0.id == id }
    }

    func getScreenCapture(idString: String) -> SettingsScreenCapture? {
        database.screenCaptures.captures.first { $0.id.uuidString == idString }
    }

    func updateScreenCaptureVideoSources() {
        guard isMac() else {
            return
        }
        videoSources.screenCapture = database.screenCaptures.captures.map {
            Camera(id: $0.id.uuidString, name: $0.camera())
        }
        updateScreenCaptureMics()
        updateMacScreenCaptureMics()
    }

    func screenCaptureSettingsUpdated(id: UUID) {
        #if targetEnvironment(macCatalyst)
        updateMacScreenCaptureMics()
        guard let scene = getSelectedScene(),
              sceneScreenCaptureIds(scene: scene, resolver: makeSceneResolver()).contains(id)
        else {
            return
        }
        sceneUpdated(attachCamera: true)
        #endif
    }

    func isScreenCaptureActive(id: UUID) -> Bool {
        id == defaultScreenCaptureCameraId || activeBufferedVideoIds.contains(id)
    }

    func listScreenCaptureContent() async -> MacScreenCaptureContent {
        #if targetEnvironment(macCatalyst)
        if #available(macCatalyst 18.2, *) {
            return await MacScreenCapture.listContent()
        }
        #endif
        return MacScreenCaptureContent()
    }

    #if targetEnvironment(macCatalyst)
    func sceneMacScreenCaptures(scene: SettingsScene, resolver: SceneResolver) -> [MacScreenCaptureTarget] {
        sceneScreenCaptureIds(scene: scene, resolver: resolver).compactMap(makeMacScreenCaptureTarget)
    }

    func updateMacScreenCaptureMics() {
        guard !database.debug.audioMixer else {
            let targets = mic.mixedMics.filter { $0.isScreenCapture() }.compactMap { mic in
                UUID(uuidString: mic.inputUid).flatMap(makeMacScreenCaptureTarget)
            }
            media.setMacScreenCaptureMics(targets: targets)
            return
        }
        var targets: [MacScreenCaptureTarget] = []
        if mic.current.isScreenCapture(),
           let target = UUID(uuidString: mic.current.inputUid).flatMap(makeMacScreenCaptureTarget)
        {
            targets.append(target)
        }
        media.setMacScreenCaptureMics(targets: targets)
    }

    private func makeMacScreenCaptureTarget(id: UUID) -> MacScreenCaptureTarget? {
        if id == defaultScreenCaptureCameraId {
            MacScreenCaptureTarget(id: id,
                                   name: screenCaptureCameraName,
                                   kind: .firstDisplay,
                                   showCursor: true)
        } else {
            getScreenCapture(id: id)?.toTarget()
        }
    }

    private func sceneScreenCaptureIds(scene: SettingsScene, resolver: SceneResolver) -> [UUID] {
        var videoSources = sceneScreenCaptureVideoSources(scene: scene, resolver: resolver)
        if let quickSwitchGroup = scene.quickSwitchGroup {
            for otherScene in enabledScenes where otherScene.quickSwitchGroup == quickSwitchGroup {
                videoSources += sceneScreenCaptureVideoSources(scene: otherScene, resolver: resolver)
            }
        }
        var ids: [UUID] = []
        for videoSource in videoSources where videoSource.cameraPosition == .screenCapture {
            if !ids.contains(videoSource.screenCaptureCameraId) {
                ids.append(videoSource.screenCaptureCameraId)
            }
        }
        return ids
    }

    private func sceneScreenCaptureVideoSources(scene: SettingsScene,
                                                resolver: SceneResolver) -> [SettingsVideoSource]
    {
        var videoSources = [scene.videoSource]
        for drawnWidget in resolver.resolve(scene).drawnWidgets() {
            let widget = drawnWidget.widget
            switch widget.type {
            case .videoSource:
                videoSources.append(widget.videoSource.videoSource)
            case .vTuber:
                videoSources.append(widget.vTuber.videoSource)
            case .pngTuber:
                videoSources.append(widget.pngTuber.videoSource)
            default:
                break
            }
        }
        return videoSources
    }
    #else
    func sceneMacScreenCaptures(scene _: SettingsScene,
                                resolver _: SceneResolver) -> [MacScreenCaptureTarget]
    {
        []
    }

    func updateMacScreenCaptureMics() {}
    #endif

    private func handleScreenCaptureStarted(latency: Double) {
        makeToast(title: String(localized: "Screen capture started"))
        media.addBufferedVideo(
            cameraId: defaultScreenCaptureCameraId,
            name: screenCaptureCameraName,
            latency: latency
        )
        media.addBufferedAudio(
            cameraId: defaultScreenCaptureCameraId,
            name: screenCaptureCameraName,
            latency: latency
        )
    }

    private func handleScreenCaptureStopped() {
        makeToast(title: String(localized: "Screen capture stopped"))
        media.removeBufferedVideo(cameraId: defaultScreenCaptureCameraId)
        media.removeBufferedAudio(cameraId: defaultScreenCaptureCameraId)
    }
}

extension Model: SampleBufferReceiverDelegate {
    nonisolated func senderConnected() {
        DispatchQueue.main.async {
            self.handleScreenCaptureStarted(latency: screenRecordingLatency)
        }
    }

    nonisolated func senderDisconnected() {
        DispatchQueue.main.async {
            self.handleScreenCaptureStopped()
        }
    }

    nonisolated func handleSampleBuffer(type: RPSampleBufferType, sampleBuffer: CMSampleBuffer) {
        switch type {
        case .video:
            media.appendBufferedVideoSampleBuffer(
                cameraId: defaultScreenCaptureCameraId,
                sampleBuffer: sampleBuffer
            )
        case .audioApp:
            media.appendBufferedAudioSampleBuffer(
                cameraId: defaultScreenCaptureCameraId,
                sampleBuffer: sampleBuffer
            )
        default:
            break
        }
    }
}
