import Collections
import Combine
import MetalPetal
import SwiftUI

private func makeChatLineStyle(settings: SettingsWidgetChat) -> ChatLineStyle {
    ChatLineStyle(
        fontSize: CGFloat(settings.fontSize),
        borderColor: settings.shadowColorEnabled ? settings.shadowColor.uiColor() : nil,
        borderWidth: 1.5,
        backgroundColor: settings.backgroundColorEnabled ? settings.backgroundColor.uiColor()
            .withAlphaComponent(0.6) : nil,
        messageColor: settings.messageColor.uiColor(),
        boldUsername: settings.boldUsername,
        boldMessage: settings.boldMessage,
        badges: settings.badges,
        sharedChatIcons: settings.sharedChatIcons,
        animatedEmotes: settings.animatedEmotes,
        bigGifScale: 3,
        highlightSymbolColor: .white,
        highlightDefaultColor: settings.messageColorColor,
        nicknames: settings.nicknames,
        displayStyle: settings.displayStyle,
        font: settings.font
    )
}

private struct ChatLineKey: Hashable {
    let postId: Int
    let highlight: Bool
}

@MainActor
private class ChatRenderer {
    private let settings: SettingsWidgetChat
    private let chat: ChatProvider
    private var width: CGFloat
    private let onImage: (EffectImage?) -> Void
    private let containerView = UIView()
    private var lineViews: [ChatLineKey: ChatLineUiView] = [:]
    private var barLayers: [CALayer] = []
    private var cancellables: [AnyCancellable] = []
    private var stateCancellables: [AnyCancellable] = []
    private var renderPending = false
    private var layoutPending = false
    private var pixelBufferPool: CVPixelBufferPool?
    private var pixelBufferPoolSize = CGSize.zero
    private let expiryTimer = MainTimer()

    init(settings: SettingsWidgetChat,
         chat: ChatProvider,
         width: CGFloat,
         onImage: @escaping (EffectImage?) -> Void)
    {
        self.settings = settings
        self.chat = chat
        self.width = width
        self.onImage = onImage
        containerView.backgroundColor = .clear
        chat.$posts
            .sink { [weak self] _ in
                self?.scheduleRender()
            }
            .store(in: &cancellables)
        chat.$moreThanOneStreamingPlatform
            .sink { [weak self] _ in
                self?.scheduleRender()
            }
            .store(in: &cancellables)
        settings.objectWillChange
            .sink { [weak self] _ in
                self?.scheduleRender()
            }
            .store(in: &cancellables)
        scheduleRender()
    }

    func setWidth(_ width: CGFloat) {
        guard width != self.width else {
            return
        }
        self.width = width
        scheduleRender()
    }

    func stop() {
        cancellables = []
        stateCancellables = []
        expiryTimer.stop()
        for lineView in lineViews.values {
            lineView.unregister()
        }
    }

    private func scheduleRender(layout: Bool = true) {
        layoutPending = layoutPending || layout
        guard !renderPending else {
            return
        }
        renderPending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else {
                return
            }
            renderPending = false
            if layoutPending {
                layoutPending = false
                self.layout()
            }
            render()
        }
    }

    private func lineView(key: ChatLineKey) -> ChatLineUiView {
        if let lineView = lineViews[key] {
            return lineView
        }
        let lineView = ChatLineUiView(imageScale: 1)
        lineView.onImageLoaded = { [weak self] in
            self?.scheduleRender()
        }
        lineView.onImageFrame = { [weak self] in
            self?.scheduleRender(layout: false)
        }
        lineView.onImageSizeLoaded = { [weak self] in
            self?.scheduleRender()
        }
        containerView.addSubview(lineView)
        lineViews[key] = lineView
        return lineView
    }

    private func barLayer(index: Int) -> CALayer {
        while barLayers.count <= index {
            let barLayer = CALayer()
            barLayer.actions = ["bounds": NSNull(), "position": NSNull(), "backgroundColor": NSNull()]
            containerView.layer.addSublayer(barLayer)
            barLayers.append(barLayer)
        }
        return barLayers[index]
    }

    private func place(lineView: ChatLineUiView,
                       content: ChatLineContent,
                       x: CGFloat,
                       y: CGFloat) -> CGSize
    {
        lineView.setContent(content)
        let size = lineView.size(availableWidth: width - x)
        lineView.frame = CGRect(x: x, y: y, width: size.width, height: size.height)
        return size
    }

    private func layout() {
        let now = ContinuousClock.now
        let posts = chat.posts.suffix(settings.maximumNumberOfMessages)
            .filter { !$0.state.deleted && !isExpired(post: $0, now: now) }
        scheduleExpiry(posts: posts, now: now)
        stateCancellables = posts.map { post in
            post.state.objectWillChange.sink { [weak self] _ in
                self?.scheduleRender()
            }
        }
        let style = makeChatLineStyle(settings: settings)
        var keys: Set<ChatLineKey> = []
        var barIndex = 0
        var y: CGFloat = 0
        var maxX: CGFloat = 0
        for (index, post) in posts.enumerated() {
            if index > 0 {
                y += 1
            }
            let startY = y
            var x: CGFloat = 3
            var highlightImageLineView: ChatLineUiView?
            var highlightImageSize = CGSize.zero
            if let highlight = post.highlight, highlight.titleSegments != nil {
                var highlightStyle = style
                highlightStyle.backgroundColor = nil
                let key = ChatLineKey(postId: post.id, highlight: true)
                keys.insert(key)
                let lineView = lineView(key: key)
                lineView.setContent(highlightStyle.makeHighlightImageContent(highlight: highlight))
                highlightImageSize = lineView.size(availableWidth: width - x)
                highlightImageLineView = lineView
                x += highlightImageSize.width
            }
            let content = style.makeContent(post: post,
                                            platform: chat.moreThanOneStreamingPlatform,
                                            deleted: false)
            let key = ChatLineKey(postId: post.id, highlight: false)
            keys.insert(key)
            let size = place(lineView: lineView(key: key), content: content, x: x, y: y)
            highlightImageLineView?.frame = CGRect(x: 3,
                                                   y: y + (size.height - highlightImageSize.height) / 2,
                                                   width: highlightImageSize.width,
                                                   height: highlightImageSize.height)
            y += size.height
            maxX = max(maxX, x + size.width)
            if let highlight = post.highlight {
                let barLayer = barLayer(index: barIndex)
                barLayer.backgroundColor = UIColor(highlight.barColor).cgColor
                barLayer.frame = CGRect(x: 0, y: startY, width: 3, height: y - startY)
                barIndex += 1
            }
        }
        for (key, lineView) in lineViews where !keys.contains(key) {
            lineView.unregister()
            lineView.removeFromSuperview()
            lineViews.removeValue(forKey: key)
        }
        while barLayers.count > barIndex {
            barLayers.removeLast().removeFromSuperlayer()
        }
        containerView.frame = CGRect(x: 0, y: 0, width: min(maxX.rounded(.up), width), height: y)
        containerView.layoutIfNeeded()
        for lineView in lineViews.values {
            lineView.layer.displayIfNeeded()
        }
    }

    private func expiryTime(post: ChatPost) -> ContinuousClock.Instant {
        post.timestampTime + .seconds(settings.maximumAge)
    }

    private func isExpired(post: ChatPost, now: ContinuousClock.Instant) -> Bool {
        settings.maximumAgeEnabled && expiryTime(post: post) <= now
    }

    private func scheduleExpiry(posts: some Sequence<ChatPost>, now: ContinuousClock.Instant) {
        guard settings.maximumAgeEnabled,
              let expiry = posts.map({ expiryTime(post: $0) }).min()
        else {
            expiryTimer.stop()
            return
        }
        let timeout = Double(now.duration(to: expiry).milliseconds + 1) / 1000
        expiryTimer.startSingleShot(timeout: timeout) { [weak self] in
            self?.scheduleRender()
        }
    }

    private func makePixelBuffer(size: CGSize) -> CVPixelBuffer? {
        if size != pixelBufferPoolSize {
            pixelBufferPoolSize = size
            pixelBufferPool = nil
            let attributes: [NSString: AnyObject] = [
                kCVPixelBufferPixelFormatTypeKey: NSNumber(value: kCVPixelFormatType_32BGRA),
                kCVPixelBufferIOSurfacePropertiesKey: NSDictionary(),
                kCVPixelBufferMetalCompatibilityKey: kCFBooleanTrue,
                kCVPixelBufferWidthKey: NSNumber(value: Int(size.width)),
                kCVPixelBufferHeightKey: NSNumber(value: Int(size.height)),
            ]
            CVPixelBufferPoolCreate(nil, nil, attributes as NSDictionary, &pixelBufferPool)
        }
        guard let pixelBufferPool else {
            return nil
        }
        var pixelBuffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pixelBufferPool, &pixelBuffer)
        return pixelBuffer
    }

    private func render() {
        let size = containerView.bounds.size
        guard size.width > 0, size.height > 0, let pixelBuffer = makePixelBuffer(size: size) else {
            onImage(nil)
            return
        }
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        let context = CGContext(
            data: CVPixelBufferGetBaseAddress(pixelBuffer),
            width: pixelBuffer.width,
            height: pixelBuffer.height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        )
        if let context {
            context.clear(CGRect(origin: .zero, size: size))
            context.translateBy(x: 0, y: size.height)
            context.scaleBy(x: 1, y: -1)
            containerView.layer.render(in: context)
        }
        CVPixelBufferUnlockBaseAddress(pixelBuffer, [])
        onImage(EffectImagePixelBuffer(pixelBuffer: pixelBuffer))
    }
}

func chatEffectBox(_ layout: SettingsWidgetLayout, _ streamSize: CGSize) -> CGRect {
    layoutRect(layout,
               CGSize(width: toPixels(layout.width, streamSize.width),
                      height: toPixels(layout.height, streamSize.height)),
               streamSize)
}

func chatEffectRect(_ box: CGRect, _ chatSize: CGSize) -> CGRect {
    CGRect(x: box.minX, y: box.maxY - chatSize.height, width: chatSize.width, height: chatSize.height)
}

final class ChatEffect: VideoEffect, @unchecked Sendable {
    private var sceneWidget = SettingsSceneWidget(widgetId: .init())
    private var chatImage: EffectImage?
    private var renderer: ChatRenderer?
    private var settings = SettingsWidgetChat()
    private var width: CGFloat = 0
    private let chat: ChatProvider
    private var started: Bool = false

    init(chat: ChatProvider) {
        self.chat = chat
    }

    func start() {
        guard !started else {
            return
        }
        started = true
        DispatchQueue.main.async {
            self.startInternal()
        }
    }

    func stop() {
        guard started else {
            return
        }
        started = false
        DispatchQueue.main.async {
            self.stopInternal()
        }
    }

    @MainActor
    func setSceneWidget(sceneWidget: SettingsSceneWidget, canvasSize: CGSize) {
        width = toPixels(sceneWidget.layout.width, canvasSize.width).rounded()
        renderer?.setWidth(width)
        processorPipelineQueue.async {
            self.sceneWidget = sceneWidget
        }
    }

    func setSettings(settings: SettingsWidgetChat) {
        self.settings.update(other: settings)
    }

    @MainActor
    private func startInternal() {
        renderer = ChatRenderer(settings: settings,
                                chat: chat,
                                width: width)
        { [weak self] image in
            self?.setChatImage(image: image)
        }
    }

    @MainActor
    private func stopInternal() {
        renderer?.stop()
        renderer = nil
    }

    private func setChatImage(image: EffectImage?) {
        processorPipelineQueue.async {
            self.chatImage = image
        }
    }

    override func execute(_ image: CIImage, _: VideoEffectInfo) -> CIImage {
        guard var chatImage = chatImage?.getCiImage() else {
            return image
        }
        let box = chatEffectBox(sceneWidget.layout, image.extent.size)
        if chatImage.extent.height > box.height {
            chatImage = chatImage.cropped(to: CGRect(
                x: chatImage.extent.minX,
                y: chatImage.extent.minY,
                width: chatImage.extent.width,
                height: box.height
            ))
        }
        return chatImage
            .placed(in: chatEffectRect(box, chatImage.extent.size), image.extent.size)
            .cropped(to: image.extent)
            .composited(over: image)
    }

    override func executeMetalPetal(_ image: MTIImage, _: VideoEffectInfo) -> MTIImage {
        guard let chatImage = chatImage?.getMetalPetalImage() else {
            return image
        }
        var contentRegion = chatImage.extent
        let box = chatEffectBox(sceneWidget.layout, image.extent.size)
        if contentRegion.height > box.height {
            contentRegion = CGRect(x: contentRegion.minX,
                                   y: contentRegion.maxY - box.height,
                                   width: contentRegion.width,
                                   height: box.height)
        }
        let rect = chatEffectRect(box, contentRegion.size)
        let filter = MTIMultilayerCompositingFilter()
        filter.inputBackgroundImage = image
        filter.layers = [
            .init(content: chatImage,
                  contentRegion: contentRegion,
                  position: CGPoint(x: rect.midX, y: rect.midY),
                  size: rect.size),
        ]
        return filter.outputImage ?? image
    }
}
