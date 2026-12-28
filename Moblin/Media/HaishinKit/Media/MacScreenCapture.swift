#if targetEnvironment(macCatalyst)
import AVFoundation
import ColorSync
@preconcurrency import ScreenCaptureKit

protocol MacScreenCaptureDelegate: AnyObject {
    func macScreenCaptureDidStart(cameraId: UUID, name: String, latency: Double)
    func macScreenCaptureDidStop(cameraId: UUID)
    func macScreenCaptureDidOutputSampleBuffer(cameraId: UUID, _ sampleBuffer: CMSampleBuffer)
    func macScreenCaptureDidOutputAudioSampleBuffer(cameraId: UUID, _ sampleBuffer: CMSampleBuffer)
}

private let macScreenCaptureLatency = 0.15

private func displayUuid(id: CGDirectDisplayID) -> String? {
    guard let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else {
        return nil
    }
    return CFUUIDCreateString(nil, uuid) as String
}

@available(macCatalyst 18.2, *)
private func capturableWindows(content: SCShareableContent) -> [SCWindow] {
    content.windows.filter { window in
        guard window.windowLayer == 0, !(window.title ?? "").isEmpty else {
            return false
        }
        return !(window.owningApplication?.bundleIdentifier ?? "").isEmpty
    }
}

@available(macCatalyst 18.2, *)
private func toWindows(windows: [SCWindow]) -> [MacScreenCaptureWindow] {
    windows.map {
        MacScreenCaptureWindow(id: $0.windowID,
                               bundleIdentifier: $0.owningApplication?.bundleIdentifier ?? "",
                               applicationName: $0.owningApplication?.applicationName ?? "",
                               title: $0.title ?? "")
    }
}

@available(macCatalyst 18.2, *)
class MacScreenCapture: NSObject, MacScreenCapturing, @unchecked Sendable {
    let target: MacScreenCaptureTarget
    private let fps: Float64
    private weak var delegate: (any MacScreenCaptureDelegate)?
    private var task: Task<Void, Never>?
    private var stopped = false
    private var streamStopped: AsyncStream<Bool>.Continuation?
    private var latestSampleBufferWithImageBuffer: CMSampleBuffer?
    private var size = CGSize.zero
    private var updatingConfiguration = false

    init(target: MacScreenCaptureTarget, fps: Float64, delegate: any MacScreenCaptureDelegate) {
        self.target = target
        self.fps = fps
        self.delegate = delegate
    }

    static func listContent() async -> MacScreenCaptureContent {
        guard let content = try? await SCShareableContent.excludingDesktopWindows(
            false,
            onScreenWindowsOnly: true
        ) else {
            return MacScreenCaptureContent()
        }
        let windows = toWindows(windows: capturableWindows(content: content))
        var applications: [MacScreenCaptureApplication] = []
        for window in windows
            where !applications.contains(where: { $0.bundleIdentifier == window.bundleIdentifier })
        {
            applications.append(MacScreenCaptureApplication(bundleIdentifier: window.bundleIdentifier,
                                                            name: window.applicationName))
        }
        return MacScreenCaptureContent(
            displays: content.displays.compactMap { display in
                displayUuid(id: display.displayID).map {
                    MacScreenCaptureDisplay(uuid: $0, width: display.width, height: display.height)
                }
            },
            applications: applications.sorted { $0.name < $1.name },
            windows: windows.sorted { ($0.applicationName, $0.title) < ($1.applicationName, $1.title) }
        )
    }

    func start() {
        task = Task { @MainActor in
            while !Task.isCancelled {
                guard await capture() else {
                    break
                }
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        processorPipelineQueue.async {
            self.stopped = true
        }
    }

    @MainActor
    private func capture() async -> Bool {
        do {
            guard let (filter, displayId) = try await makeContentFilter() else {
                logger.info("mac-screen-capture: \(target.name): Window is closed")
                return false
            }
            let scale = CGFloat(filter.pointPixelScale)
            let size = CGSize(width: Int(filter.contentRect.width * scale),
                              height: Int(filter.contentRect.height * scale))
            processorPipelineQueue.async {
                self.size = size
                self.updatingConfiguration = false
            }
            let stream = SCStream(
                filter: filter,
                configuration: makeConfiguration(size: size),
                delegate: self
            )
            try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: processorPipelineQueue)
            try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: processorPipelineQueue)
            let (streamStopped, continuation) = AsyncStream.makeStream(of: Bool.self)
            self.streamStopped = continuation
            try await stream.startCapture()
            started()
            let applicationFollower = Task { @MainActor in
                await followApplication(stream: stream, displayId: displayId)
            }
            var userStopped = false
            for await value in streamStopped {
                userStopped = value
                break
            }
            applicationFollower.cancel()
            if Task.isCancelled {
                try? await stream.stopCapture()
            }
            ended()
            if userStopped {
                logger.info("mac-screen-capture: \(target.name): Stopped by user")
                return false
            }
            try await sleep(milliSeconds: 1000)
        } catch {
            guard !Task.isCancelled else {
                return false
            }
            logger.info("mac-screen-capture: \(target.name): Failed to start: \(error.localizedDescription)")
            try? await sleep(milliSeconds: 5000)
        }
        return true
    }

    private func followApplication(stream: SCStream, displayId: CGDirectDisplayID) async {
        guard case let .application(bundleIdentifier: bundleIdentifier) = target.kind else {
            return
        }
        var displayId = displayId
        while await (try? sleep(milliSeconds: 2000)) != nil {
            guard let content = try? await SCShareableContent.excludingDesktopWindows(
                false,
                onScreenWindowsOnly: true
            ), let (filter, newDisplayId) = makeApplicationContentFilter(
                content: content,
                bundleIdentifier: bundleIdentifier
            ), newDisplayId != displayId else {
                continue
            }
            do {
                try await stream.updateContentFilter(filter)
                displayId = newDisplayId
            } catch {
                logger.info("""
                mac-screen-capture: \(target.name): Failed to change display: \
                \(error.localizedDescription)
                """)
            }
        }
    }

    private func started() {
        processorPipelineQueue.async {
            guard !self.stopped else {
                return
            }
            self.delegate?.macScreenCaptureDidStart(cameraId: self.target.id,
                                                    name: self.target.name,
                                                    latency: macScreenCaptureLatency)
        }
    }

    private func ended() {
        processorPipelineQueue.async {
            self.latestSampleBufferWithImageBuffer = nil
            guard !self.stopped else {
                return
            }
            self.delegate?.macScreenCaptureDidStop(cameraId: self.target.id)
        }
    }

    private func makeConfiguration(size: CGSize) -> SCStreamConfiguration {
        let config = SCStreamConfiguration()
        config.captureResolution = .best
        config.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(fps.rounded()))
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.colorSpaceName = CGColorSpace.sRGB
        config.width = Int(size.width)
        config.height = Int(size.height)
        config.showsCursor = target.showCursor
        config.capturesAudio = true
        config.excludesCurrentProcessAudio = true
        config.sampleRate = 48000
        config.channelCount = 2
        logger.info("""
        mac-screen-capture: \(target.name): \(Int(fps)) FPS, \(config.width)x\(config.height) pixels
        """)
        return config
    }

    private func makeContentFilter() async throws -> (SCContentFilter, CGDirectDisplayID)? {
        while true {
            let content = try await SCShareableContent.excludingDesktopWindows(
                false,
                onScreenWindowsOnly: true
            )
            if let filter = makeContentFilter(content: content) {
                return filter
            }
            if try await isWindowClosed() {
                return nil
            }
            try await sleep(milliSeconds: 1000)
        }
    }

    private func isWindowClosed() async throws -> Bool {
        guard case let .window(bundleIdentifier: bundleIdentifier, id: id) = target.kind else {
            return false
        }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        return !content.windows.contains {
            $0.windowID == id && $0.owningApplication?.bundleIdentifier == bundleIdentifier
        }
    }

    private func makeContentFilter(content: SCShareableContent) -> (SCContentFilter, CGDirectDisplayID)? {
        switch target.kind {
        case .firstDisplay:
            return makeDisplayContentFilter(display: content.displays.first)
        case let .display(uuid: uuid):
            return makeDisplayContentFilter(display: content.displays.first(where: {
                displayUuid(id: $0.displayID) == uuid
            }))
        case let .application(bundleIdentifier: bundleIdentifier):
            return makeApplicationContentFilter(content: content, bundleIdentifier: bundleIdentifier)
        case let .window(bundleIdentifier: bundleIdentifier, id: id):
            let windows = capturableWindows(content: content)
            guard let index = findMacScreenCaptureWindow(windows: toWindows(windows: windows),
                                                         bundleIdentifier: bundleIdentifier,
                                                         id: id)
            else {
                return nil
            }
            return (SCContentFilter(desktopIndependentWindow: windows[index]), 0)
        }
    }

    private func makeDisplayContentFilter(display: SCDisplay?) -> (SCContentFilter, CGDirectDisplayID)? {
        guard let display else {
            return nil
        }
        return (
            SCContentFilter(display: display, excludingApplications: [], exceptingWindows: []),
            display.displayID
        )
    }

    private func makeApplicationContentFilter(
        content: SCShareableContent,
        bundleIdentifier: String
    ) -> (SCContentFilter, CGDirectDisplayID)? {
        guard let application = content.applications
            .first(where: { $0.bundleIdentifier == bundleIdentifier })
        else {
            return nil
        }
        let window = capturableWindows(content: content)
            .first(where: { $0.owningApplication?.bundleIdentifier == bundleIdentifier })
        guard let display = content.displays.first(where: { display in
            if let window {
                display.frame.contains(CGPoint(x: window.frame.midX, y: window.frame.midY))
            } else {
                false
            }
        }) ?? content.displays.first else {
            return nil
        }
        return (
            SCContentFilter(display: display, including: [application], exceptingWindows: []),
            display.displayID
        )
    }
}

@available(macCatalyst 18.2, *)
extension MacScreenCapture: SCStreamOutput {
    func stream(_ stream: SCStream,
                didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
                of type: SCStreamOutputType)
    {
        guard !stopped else {
            return
        }
        switch type {
        case .screen:
            handleScreen(stream: stream, sampleBuffer: sampleBuffer)
        case .audio:
            handleAudio(sampleBuffer: sampleBuffer)
        default:
            break
        }
    }

    private func handleAudio(sampleBuffer: CMSampleBuffer) {
        guard sampleBuffer.isValid, sampleBuffer.numSamples > 0 else {
            return
        }
        let presentationTimeStamp = sampleBuffer
            .presentationTimeStamp + CMTime(seconds: macScreenCaptureLatency)
        guard let sampleBuffer = sampleBuffer.replacePresentationTimeStamp(presentationTimeStamp) else {
            return
        }
        delegate?.macScreenCaptureDidOutputAudioSampleBuffer(cameraId: target.id, sampleBuffer)
    }

    private func handleScreen(stream: SCStream, sampleBuffer: CMSampleBuffer) {
        updateConfigurationIfContentSizeChanged(stream: stream, sampleBuffer: sampleBuffer)
        let presentationTimeStamp = sampleBuffer
            .presentationTimeStamp + CMTime(seconds: macScreenCaptureLatency)
        var sampleBuffer = sampleBuffer
        if sampleBuffer.imageBuffer != nil {
            latestSampleBufferWithImageBuffer = sampleBuffer
        } else if let latestSampleBufferWithImageBuffer {
            sampleBuffer = latestSampleBufferWithImageBuffer
        } else {
            return
        }
        guard let sampleBuffer = sampleBuffer.replacePresentationTimeStamp(presentationTimeStamp) else {
            return
        }
        delegate?.macScreenCaptureDidOutputSampleBuffer(cameraId: target.id, sampleBuffer)
    }

    private func updateConfigurationIfContentSizeChanged(stream: SCStream, sampleBuffer: CMSampleBuffer) {
        guard !updatingConfiguration,
              let size = contentSize(sampleBuffer: sampleBuffer),
              size != self.size
        else {
            return
        }
        self.size = size
        updatingConfiguration = true
        stream.updateConfiguration(makeConfiguration(size: size)) { error in
            if let error {
                logger.info("""
                mac-screen-capture: \(self.target.name): Failed to update configuration: \
                \(error.localizedDescription)
                """)
            }
            processorPipelineQueue.async {
                self.updatingConfiguration = false
            }
        }
    }

    private func contentSize(sampleBuffer: CMSampleBuffer) -> CGSize? {
        let attachmentsArray = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false)
        guard let attachments = (attachmentsArray as? [[SCStreamFrameInfo: Any]])?.first,
              let contentRect = attachments[.contentRect],
              let contentRect = CGRect(dictionaryRepresentation: contentRect as! CFDictionary),
              let contentScale = attachments[.contentScale] as? CGFloat,
              let scaleFactor = attachments[.scaleFactor] as? CGFloat,
              contentScale > 0
        else {
            return nil
        }
        return CGSize(width: (contentRect.width / contentScale * scaleFactor).rounded(),
                      height: (contentRect.height / contentScale * scaleFactor).rounded())
    }
}

@available(macCatalyst 18.2, *)
extension MacScreenCapture: SCStreamDelegate {
    func stream(_: SCStream, didStopWithError error: any Error) {
        logger.info("mac-screen-capture: \(target.name): Stopped with error: \(error.localizedDescription)")
        streamStopped?.yield((error as? SCStreamError)?.code == .userStopped)
        streamStopped?.finish()
    }
}
#endif
