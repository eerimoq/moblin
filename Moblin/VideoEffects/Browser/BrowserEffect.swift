import Collections
import MetalPetal
import SwiftUI
import Vision
import WebKit

private func createStyleSheetSource(styleSheet: String) -> String? {
    guard !styleSheet.isEmpty else {
        return nil
    }
    guard let styleSheetData = styleSheet.data(using: .utf8) else {
        logger.info("Failed to encode browser style sheet to UTF-8.")
        return nil
    }
    return """
    (() => {
        const style = document.createElement('style');
        style.type = 'text/css';
        style.innerHTML = window.atob('\(styleSheetData.base64EncodedString())');
        document.head.appendChild(style);
    })();
    """
}

func browserWebViewSize(_ layout: SettingsWidgetLayout, _ canvasSize: CGSize) -> CGSize {
    CGSize(width: toPixels(layout.width, canvasSize.width).rounded(),
           height: toPixels(layout.height, canvasSize.height).rounded())
}

func browserUnscaledLayout(_ layout: SettingsWidgetLayout,
                           _ size: CGSize,
                           _ canvasSize: CGSize) -> SettingsWidgetLayout
{
    var layout = layout
    layout.size = 100 * max(layout.crop.width * size.width / canvasSize.width,
                            layout.crop.height * size.height / canvasSize.height)
    return layout
}

func browserMatchSceneSizeLayout(_ layout: SettingsWidgetLayout,
                                 _ size: CGSize,
                                 _ canvasSize: CGSize) -> SettingsWidgetLayout
{
    var shape = WidgetShape(contentRegion: CGRect(origin: .zero, size: size))
    shape.crop(layout.crop, false)
    let scale = shape.placement(layout, canvasSize).scale
    var layout = layout
    layout.width = (100 * size.width * scale / canvasSize.width).clamped(to: widgetLayoutWidthAndHeightRange)
    layout.height = (100 * size.height * scale / canvasSize.height)
        .clamped(to: widgetLayoutWidthAndHeightRange)
    return layout
}

private func viewportScript(width: String) -> String {
    """
    (() => {
        const meta = document.createElement('meta');
        meta.name = 'viewport';
        meta.content = 'width=\(width), initial-scale=1';
        (document.head ?? document.documentElement).appendChild(meta);
    })();
    """
}

private func videoScript() -> String {
    loadStringResource(name: "video", ext: "js")
}

@MainActor
private func addScript(_ configuration: WKWebViewConfiguration,
                       _ script: String,
                       _ injectionTime: WKUserScriptInjectionTime)
{
    configuration.userContentController.addUserScript(.init(
        source: script,
        injectionTime: injectionTime,
        forMainFrameOnly: false
    ))
}

class BrowserEffectMinimized: ObservableObject {
    @Published var value = false
}

final class BrowserEffect: VideoEffect, ObservableObject, @unchecked Sendable {
    let webView: WKWebView
    private var snapshot: EffectImageCgImage?
    private var snapshotQueue: Deque<EffectImageCgImage> = []
    private(set) var width: Double
    private(set) var height: Double
    private let matchSceneSize: Bool
    private var request: URLRequest?
    private(set) var isLoaded: Bool
    @Published private(set) var layout: SettingsWidgetLayout?
    private let mode: SettingsWidgetBrowserMode
    private var baseFps: Double
    private var fps: Double
    private let snapshotTimer = MainTimer()
    private var snapshotInProgress = false
    private var nextSnapshotTime = ContinuousClock.now
    private let scale: Double
    private var sceneWidget: SettingsSceneWidget?
    private let server: BrowserEffectServer
    private let speechToText: Bool
    private var stopped = false
    private var suspended: Bool
    private let snapshotConfiguration: WKSnapshotConfiguration
    var onVideoPlaying: (@MainActor (Bool) -> Void)?
    private let userContentController: WKUserContentController
    let localOnly: Bool
    let minimized = BrowserEffectMinimized()

    @MainActor
    init(
        request: URLRequest?,
        styleSheet: String,
        widget: SettingsWidgetBrowser,
        filesDirectory: URL,
        moblinAccess: Bool,
        proxyServer: NWEndpoint?
    ) {
        scale = screenScale()
        self.request = request
        baseFps = Double(widget.baseFps)
        fps = baseFps
        isLoaded = false
        localOnly = widget.localOnly
        if widget.localOnly {
            mode = .audioOnly
        } else {
            mode = widget.mode
        }
        suspended = mode != .periodicAudioAndVideo
        speechToText = widget.speechToText
        width = Double(widget.width)
        height = Double(widget.height)
        matchSceneSize = widget.matchSceneSize
        snapshotConfiguration = WKSnapshotConfiguration()
        snapshotConfiguration.snapshotWidth = NSNumber(value: width / scale)
        snapshotConfiguration.afterScreenUpdates = false
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = false
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.setURLSchemeHandler(BrowserEffectFilesSchemeHandler(directory: filesDirectory,
                                                                          html: widget.getHtml()),
                                          forURLScheme: browserFilesScheme)
        if let source = createStyleSheetSource(styleSheet: styleSheet) {
            addScript(configuration, source, .atDocumentEnd)
        }
        configuration.userContentController.addUserScript(.init(
            source: viewportScript(width: widget.matchSceneSize ? "device-width" : String(widget.width)),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        ))
        addScript(configuration, videoScript(), .atDocumentStart)
        configuration.setHttpProxy(endpoint: proxyServer)
        userContentController = configuration.userContentController
        server = BrowserEffectServer(configuration: configuration, moblinAccess: moblinAccess)
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: width, height: height),
                            configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.showsHorizontalScrollIndicator = false
        if #available(iOS 26, *) {
            webView.scrollView.topEdgeEffect.isHidden = true
            webView.scrollView.bottomEdgeEffect.isHidden = true
            webView.scrollView.leftEdgeEffect.isHidden = true
            webView.scrollView.rightEdgeEffect.isHidden = true
        }
        super.init()
        server.webView = webView
        server.delegate = self
    }

    deinit {
        let userContentController = userContentController
        DispatchQueue.main.async {
            userContentController.removeAllScriptMessageHandlers()
        }
    }

    override func isEnabled() -> Bool {
        mode != .audioOnly && (snapshot != nil || !snapshotQueue.isEmpty)
    }

    @MainActor
    func sendChatMessage(post: ChatPost) {
        server.sendChatMessage(post: post)
    }

    @MainActor
    func sendSpeechToText(position: Int, text: String) {
        guard speechToText else {
            return
        }
        server.sendSpeechToText(position: position, text: text)
    }

    @MainActor
    func sendSpeechToTextClear() {
        guard speechToText else {
            return
        }
        server.sendSpeechToTextClear()
    }

    @MainActor
    func stop() {
        stopTakeSnapshots()
    }

    @MainActor
    func toggleMinimized() {
        minimized.value.toggle()
        webView.isHidden = minimized.value
    }

    @MainActor
    func setRequest(request: URLRequest?) {
        self.request = request
        reload()
    }

    @MainActor
    func reload() {
        guard isLoaded else {
            return
        }
        load()
    }

    @MainActor
    func setSceneWidget(sceneWidget: SettingsSceneWidget?, canvasSize: CGSize = .zero) {
        if matchSceneSize, let sceneWidget {
            let size = browserWebViewSize(sceneWidget.layout, canvasSize)
            sceneWidget.layout = browserUnscaledLayout(sceneWidget.layout, size, canvasSize)
            width = size.width
            height = size.height
            webView.frame.size = size
            snapshotConfiguration.snapshotWidth = NSNumber(value: width / scale)
        }
        layout = sceneWidget?.layout
        stopTakeSnapshots()
        if let sceneWidget {
            setSceneWidgetEnabled(sceneWidget: sceneWidget)
        } else if isLoaded {
            setSceneWidgetDisabled()
        }
    }

    @MainActor
    func setProxyServer(endpoint: NWEndpoint?) {
        webView.configuration.setHttpProxy(endpoint: endpoint)
        reload()
    }

    override func execute(_ image: CIImage, _ info: VideoEffectInfo) -> CIImage {
        guard let snapshot = nextSnapshot()?.getCiImage() else {
            return image
        }
        var image = image
        if let sceneWidget {
            image = applyEffectsResizeMirrorMove(snapshot, sceneWidget, false, image.extent, info)
                .composited(over: image)
        }
        return image
    }

    override func executeMetalPetal(_ image: MTIImage, _ info: VideoEffectInfo) -> MTIImage {
        guard let snapshot = nextSnapshot()?.getMetalPetalImage() else {
            return image
        }
        var image = image
        if let sceneWidget {
            image = applyEffectsResizeMirrorMoveMetalPetal(snapshot,
                                                           sceneWidget,
                                                           false,
                                                           image,
                                                           info)
        }
        return image
    }

    @MainActor
    private func load() {
        if let request {
            webView.load(request)
        } else {
            loadBlankPage()
        }
    }

    @MainActor
    private func loadBlankPage() {
        webView.loadHTMLString("<html></html>", baseURL: nil)
    }

    private func nextSnapshot() -> EffectImageCgImage? {
        if let snapshot = snapshotQueue.popFirst() {
            self.snapshot = snapshot
        }
        return snapshot
    }

    private func clearSnapshots() {
        snapshot = nil
        snapshotQueue.removeAll()
    }

    @MainActor
    private func setSceneWidgetEnabled(sceneWidget: SettingsSceneWidget) {
        processorPipelineQueue.async {
            self.sceneWidget = sceneWidget
        }
        if !isLoaded {
            load()
            server.enable()
            isLoaded = true
        }
        stopped = false
        startTakeSnapshots()
    }

    @MainActor
    private func setSceneWidgetDisabled() {
        processorPipelineQueue.async {
            self.clearSnapshots()
        }
        loadBlankPage()
        server.disable()
        isLoaded = false
    }

    @MainActor
    private func startTakeSnapshots() {
        guard !suspended else {
            return
        }
        resumeTakeSnapshots()
    }

    @MainActor
    private func stopTakeSnapshots() {
        stopped = true
        snapshotTimer.stop()
    }

    @MainActor
    private func suspendTakeSnapshots() {
        suspended = true
        snapshotTimer.stop()
        processorPipelineQueue.async { [weak self] in
            self?.clearSnapshots()
        }
    }

    @MainActor
    private func resumeTakeSnapshots() {
        suspended = false
        guard !stopped else {
            return
        }
        nextSnapshotTime = .now
        scheduleSnapshot()
    }

    @MainActor
    private func scheduleSnapshot() {
        guard !snapshotInProgress else {
            return
        }
        let now = ContinuousClock.now
        let interval = Duration.seconds(1 / fps)
        nextSnapshotTime = max(nextSnapshotTime + interval, now - interval)
        let timeout = max(now.duration(to: nextSnapshotTime).seconds, 0)
        snapshotTimer.startSingleShot(timeout: timeout) { [weak self] in
            self?.takeSnapshot()
        }
    }

    @MainActor
    private func takeSnapshot() {
        snapshotInProgress = true
        webView.takeSnapshot(with: snapshotConfiguration) { [weak self] image, _ in
            guard let self else {
                return
            }
            snapshotInProgress = false
            guard !stopped, !suspended else {
                return
            }
            scheduleSnapshot()
            guard let snapshot = image?.cgImage?.toEffectImage() else {
                return
            }
            processorPipelineQueue.async {
                self.snapshotQueue.append(snapshot)
                if self.snapshotQueue.count > 2 {
                    self.snapshotQueue.removeFirst()
                }
            }
        }
    }
}

extension BrowserEffect: BrowserEffectServerDelegate {
    func browserEffectServerVideoPlaying() {
        fps = 30
        if mode != .audioOnly {
            resumeTakeSnapshots()
        }
        onVideoPlaying?(true)
    }

    func browserEffectServerVideoEnded() {
        fps = baseFps
        if mode == .periodicAudioAndVideo {
            resumeTakeSnapshots()
        } else {
            suspendTakeSnapshots()
        }
        onVideoPlaying?(false)
    }
}
