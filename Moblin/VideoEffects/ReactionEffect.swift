import Collections
import CoreImage
import MetalPetal
import Vision

enum ReactionEffectReaction: CaseIterable {
    case glasses
    case sparkle
    case pope
    case pizzaChef
    case clown
    case poop
    case dragon
    case megaCook
    case swarmIt
}

final class ReactionEffectSpriteImage: @unchecked Sendable {
    private let source: CGImage
    private var ciImage: CIImage?
    private var metalPetalImage: MTIImage?

    var width: Double {
        Double(source.width)
    }

    var height: Double {
        Double(source.height)
    }

    init(image: CGImage) {
        source = image
    }

    func getCiImage() -> CIImage {
        if let ciImage {
            return ciImage
        }
        ciImage = CIImage(cgImage: source)
        return ciImage!
    }

    func getMetalPetalImage() -> MTIImage {
        if let metalPetalImage {
            return metalPetalImage
        }
        metalPetalImage = MTIImage(cgImage: source, options: [.SRGB: false], isOpaque: false)
        return metalPetalImage!
    }
}

struct ReactionEffectSprite {
    let image: ReactionEffectSpriteImage
    let rect: CGRect
}

protocol ReactionEffectAnimation: AnyObject {
    func isDone() -> Bool
    func update(_ presentationTimeStamp: Double,
                _ detections: [VNFaceObservation],
                _ imageSize: CGSize) -> [ReactionEffectSprite]
}

private struct ReactionEffectLayerDefinition {
    let imageName: String
    let loopCount: Int
    let landmarkSettings: AlertsEffectLandmarkSettings

    init(imageName: String, loopCount: Int, landmarkSettings: AlertsEffectLandmarkSettings) {
        self.imageName = imageName
        self.loopCount = loopCount
        self.landmarkSettings = landmarkSettings
    }

    init(imageName: String, loopCount: Int, facePosition: SettingsWidgetAlertFacePosition) {
        self.imageName = imageName
        self.loopCount = loopCount
        landmarkSettings = calculateAlertsEffectLandmarkSettings(facePosition: facePosition)
    }
}

private struct ReactionEffectLayer {
    var images: Deque<AlertsEffectGifImage>
    let landmarkSettings: AlertsEffectLandmarkSettings
}

private struct ReactionEffectImage {
    let image: EffectImageCiImage
    let landmarkSettings: AlertsEffectLandmarkSettings
}

private func makeFacePosition(x: Double, y: Double, width: Double, height: Double)
    -> SettingsWidgetAlertFacePosition
{
    let facePosition = SettingsWidgetAlertFacePosition()
    facePosition.x = x
    facePosition.y = y
    facePosition.width = width
    facePosition.height = height
    return facePosition
}

private func makeCenteredLayerDefinition(imageName: String,
                                         landmark: AlertsEffectBackgroundLandmarkRectangle,
                                         centerY: Double,
                                         height: Double) -> ReactionEffectLayerDefinition
{
    let size = height * alertsEffectBackgroundFaceRectangle.height()
    let facePosition = makeFacePosition(x: (landmark.topLeftX + landmark.bottomRightX) / 2 - size / 2,
                                        y: landmark.topLeftY + centerY * landmark.height() - size / 2,
                                        width: size,
                                        height: size)
    return ReactionEffectLayerDefinition(imageName: imageName, loopCount: 1, facePosition: facePosition)
}

private func makeMegaCookHatLayerDefinition() -> ReactionEffectLayerDefinition {
    makeCenteredLayerDefinition(imageName: "Mega cook hat",
                                landmark: alertsEffectBackgroundFaceRectangle,
                                centerY: -1.1,
                                height: 2.16)
}

private func makeLayerDefinitions(reaction: ReactionEffectReaction) -> [ReactionEffectLayerDefinition] {
    switch reaction {
    case .glasses:
        return [
            ReactionEffectLayerDefinition(
                imageName: "Sunglasses",
                loopCount: 3,
                facePosition: makeFacePosition(x: 0.24, y: 0.30, width: 0.49, height: 0.49)
            ),
        ]
    case .sparkle:
        let eye = alertsEffectBackgroundRightEyeRectangle
        return [
            ReactionEffectLayerDefinition(
                imageName: "White star",
                loopCount: 1,
                facePosition: makeFacePosition(x: (eye.topLeftX + eye.bottomRightX) / 2 + 0.01,
                                               y: eye.topLeftY + 0.03,
                                               width: eye.width() * 0.8,
                                               height: eye.height() * 0.8)
            ),
        ]
    case .pope:
        return [
            makeCenteredLayerDefinition(imageName: "Pope hat",
                                        landmark: alertsEffectBackgroundFaceRectangle,
                                        centerY: -1.0,
                                        height: 1.8),
        ]
    case .pizzaChef:
        return [
            makeCenteredLayerDefinition(imageName: "Chef hat",
                                        landmark: alertsEffectBackgroundFaceRectangle,
                                        centerY: -0.85,
                                        height: 1.45),
            makeCenteredLayerDefinition(imageName: "Moustache",
                                        landmark: alertsEffectBackgroundMouthRectangle,
                                        centerY: 0.05,
                                        height: 0.3),
        ]
    case .clown:
        return [
            makeCenteredLayerDefinition(imageName: "Clown left eye",
                                        landmark: alertsEffectBackgroundLeftEyeRectangle,
                                        centerY: 0.5,
                                        height: 0.6),
            makeCenteredLayerDefinition(imageName: "Clown right eye",
                                        landmark: alertsEffectBackgroundRightEyeRectangle,
                                        centerY: 0.5,
                                        height: 0.6),
            makeCenteredLayerDefinition(imageName: "Clown wig",
                                        landmark: alertsEffectBackgroundFaceRectangle,
                                        centerY: -0.45,
                                        height: 2.27),
            ReactionEffectLayerDefinition(
                imageName: "Clown nose",
                loopCount: 1,
                landmarkSettings: AlertsEffectLandmarkSettings(landmark: .nose,
                                                               height: 0.3,
                                                               centerX: 0.5,
                                                               centerY: 0.58)
            ),
        ]
    case .poop:
        return [
            makeCenteredLayerDefinition(imageName: "Poop",
                                        landmark: alertsEffectBackgroundFaceRectangle,
                                        centerY: -0.75,
                                        height: 1.21),
        ]
    case .dragon:
        return [
            makeCenteredLayerDefinition(imageName: "Dragon horns",
                                        landmark: alertsEffectBackgroundFaceRectangle,
                                        centerY: -0.64,
                                        height: 0.94),
        ]
    case .megaCook:
        return [makeMegaCookHatLayerDefinition()]
    case .swarmIt:
        return []
    }
}

private func calcAnimationDuration(reaction: ReactionEffectReaction) -> Double? {
    switch reaction {
    case .dragon:
        reactionEffectDragonDuration
    case .swarmIt:
        reactionEffectSwarmItDuration
    default:
        nil
    }
}

private func loadLayer(definition: ReactionEffectLayerDefinition) -> ReactionEffectLayer? {
    guard let url = Bundle.main.url(forResource: "Alerts.bundle/\(definition.imageName)",
                                    withExtension: "gif")
    else {
        return nil
    }
    let images = loadAlertsEffectGifImages(url: url, loopCount: definition.loopCount)
    guard !images.isEmpty else {
        return nil
    }
    return ReactionEffectLayer(images: images, landmarkSettings: definition.landmarkSettings)
}

private func loadStillLayer(definition: ReactionEffectLayerDefinition,
                            duration: Double) -> ReactionEffectLayer?
{
    guard let url = Bundle.main.url(forResource: "Alerts.bundle/\(definition.imageName)",
                                    withExtension: "png"),
        let image = CIImage(contentsOf: url)
    else {
        return nil
    }
    return ReactionEffectLayer(
        images: [AlertsEffectGifImage(image: image.toEffectImage(isOpaque: false), timeOffset: duration)],
        landmarkSettings: definition.landmarkSettings
    )
}

private func addSmoothClosedPath(_ context: CGContext, _ points: [CGPoint]) {
    guard points.count > 2 else {
        return
    }
    context.move(to: points[0])
    for index in points.indices {
        let previous = points[(index + points.count - 1) % points.count]
        let from = points[index]
        let to = points[(index + 1) % points.count]
        let next = points[(index + 2) % points.count]
        context.addCurve(to: to,
                         control1: CGPoint(x: from.x + (to.x - previous.x) / 6,
                                           y: from.y + (to.y - previous.y) / 6),
                         control2: CGPoint(x: to.x - (next.x - from.x) / 6,
                                           y: to.y - (next.y - from.y) / 6))
    }
    context.closePath()
}

private func makeMouthOpening(_ outerLips: [CGPoint], _ innerLips: [CGPoint]) -> [CGPoint] {
    guard let left = outerLips.min(by: { $0.x < $1.x }), let right = outerLips.max(by: { $0.x < $1.x }),
          !innerLips.isEmpty
    else {
        return []
    }
    let length = hypot(right.x - left.x, right.y - left.y)
    guard length > 0 else {
        return []
    }
    let center = CGPoint(x: (left.x + right.x) / 2, y: (left.y + right.y) / 2)
    let axis = CGPoint(x: (right.x - left.x) / length, y: (right.y - left.y) / length)
    func height(_ point: CGPoint) -> Double {
        (point.y - center.y) * axis.x - (point.x - center.x) * axis.y
    }
    let top = innerLips.map(height).max()!
    let bottom = innerLips.map(height).min()!
    let halfWidth = length / 2 - 0.65 * max(outerLips.map(height).max()! - top, 0)
    guard halfWidth > 0 else {
        return []
    }
    func makePoint(_ angle: Double, _ height: Double) -> CGPoint {
        let u = halfWidth * cos(angle)
        let v = height * sin(angle)
        return CGPoint(x: center.x + u * axis.x - v * axis.y, y: center.y + u * axis.y + v * axis.x)
    }
    let angles = (0 ... 12).map { Double($0) * .pi / 12 }
    return angles.map { makePoint($0, top) } + angles.reversed().map { makePoint($0, bottom) }
}

private struct ReactionEffectLipstickColor {
    let red: Double
    let green: Double
    let blue: Double
}

private let lipstickColors = [
    ReactionEffectLipstickColor(red: 0.8, green: 0.04, blue: 0.12),
    ReactionEffectLipstickColor(red: 0.18, green: 0.37, blue: 0.75),
    ReactionEffectLipstickColor(red: 0.16, green: 0.49, blue: 0.39),
]

private func makeLipstickImage(_ detection: VNFaceObservation,
                               _ imageSize: CGSize,
                               _ color: ReactionEffectLipstickColor) -> (image: CGImage, rect: CGRect)?
{
    guard let outerLips = detection.landmarks?.outerLips?.pointsInImage(imageSize: imageSize),
          let boundingBox = calcBoundingBox(points: outerLips)
    else {
        return nil
    }
    let rect = boundingBox.offsetBy(dx: 0, dy: -boundingBox.height).insetBy(dx: -2, dy: -2).integral
    guard rect.width > 0, rect.height > 0 else {
        return nil
    }
    let scale = min(128 / rect.width, 1)
    let width = (rect.width * scale).rounded(.up)
    let height = (rect.height * scale).rounded(.up)
    guard let context = CGContext(
        data: nil,
        width: Int(width),
        height: Int(height),
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        return nil
    }
    context.scaleBy(x: width / rect.width, y: height / rect.height)
    context.translateBy(x: -rect.minX, y: -rect.minY)
    addSmoothClosedPath(context, outerLips)
    context.setFillColor(red: color.red, green: color.green, blue: color.blue, alpha: 0.8)
    context.fillPath()
    if let innerLips = detection.landmarks?.innerLips?.pointsInImage(imageSize: imageSize) {
        let opening = makeMouthOpening(outerLips, innerLips)
        if !opening.isEmpty {
            context.addLines(between: opening)
            context.closePath()
            context.setBlendMode(.clear)
            context.fillPath()
        }
    }
    guard let image = context.makeImage() else {
        return nil
    }
    return (image, rect)
}

private func sortFacesLeftToRight(_ detections: [VNFaceObservation]) -> [VNFaceObservation] {
    detections.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
}

final class ReactionEffect: VideoEffect, @unchecked Sendable {
    private var reactionsLayers: [ReactionEffectReaction: [ReactionEffectLayer]] = [:]
    private var queue: Deque<ReactionEffectReaction> = []
    private var current: ReactionEffectReaction?
    private var playingLayers: [ReactionEffectLayer] = []
    private var playingLipstickColorOffset: Int?
    private var droneImages = ReactionEffectSwarmItDroneImages(facingRight: [], facingLeft: [])
    private var swarmItDroneNames: [String] = []
    private var playingAnimation: ReactionEffectReaction?
    private var playingAnimationDuration = 0.0
    private var playingSwarmItDroneImages = ReactionEffectSwarmItDroneImages(facingRight: [], facingLeft: [])
    private var playingSwarmItLabels: [ReactionEffectSpriteImage] = []
    private var animationBasePresentationTimeStamp: Double?
    private var animations: [VideoEffectVideoSource: ReactionEffectAnimation] = [:]
    private var basePresentationTimeStamp: Double?
    private var images: [ReactionEffectImage] = []

    override init() {
        super.init()
        DispatchQueue.global().async {
            var reactionsLayers: [ReactionEffectReaction: [ReactionEffectLayer]] = [:]
            for reaction in ReactionEffectReaction.allCases {
                let definitions = makeLayerDefinitions(reaction: reaction)
                if reaction == .dragon {
                    reactionsLayers[reaction] = definitions.compactMap {
                        loadStillLayer(definition: $0, duration: reactionEffectDragonDuration)
                    }
                } else {
                    reactionsLayers[reaction] = definitions.compactMap(loadLayer)
                }
            }
            let droneImages = makeReactionEffectSwarmItDroneImages()
            DispatchQueue.main.async {
                self.reactionsLayers = reactionsLayers
                self.droneImages = droneImages
            }
        }
    }

    @MainActor
    func play(reaction: ReactionEffectReaction) {
        guard current != reaction, !queue.contains(reaction) else {
            return
        }
        queue.append(reaction)
        tryPlayNext()
    }

    @MainActor
    func playSwarmIt(droneNames: [String]) {
        if current != .swarmIt, !queue.contains(.swarmIt) {
            swarmItDroneNames = droneNames
        }
        play(reaction: .swarmIt)
    }

    @MainActor
    private func tryPlayNext() {
        guard current == nil, let reaction = queue.popFirst() else {
            return
        }
        current = reaction
        let layers = reactionsLayers[reaction] ?? []
        let animationDuration = calcAnimationDuration(reaction: reaction)
        guard !layers.isEmpty || animationDuration != nil else {
            completeCurrent()
            return
        }
        let lipstickColorOffset = reaction == .clown ? lipstickColors.indices.randomElement() : nil
        let droneImages = droneImages
        var swarmItLabels: [ReactionEffectSpriteImage] = []
        if reaction == .swarmIt {
            swarmItLabels = swarmItDroneNames.compactMap(makeReactionEffectSwarmItLabelImage)
            swarmItDroneNames = []
        }
        processorPipelineQueue.async {
            self.playingLayers = layers
            self.playingLipstickColorOffset = lipstickColorOffset
            self.playingAnimation = animationDuration != nil ? reaction : nil
            self.playingAnimationDuration = animationDuration ?? 0
            self.playingSwarmItDroneImages = droneImages
            self.playingSwarmItLabels = swarmItLabels
            self.animationBasePresentationTimeStamp = nil
            self.animations.removeAll()
            self.basePresentationTimeStamp = nil
            self.images = []
        }
    }

    @MainActor
    private func completeCurrent() {
        current = nil
        tryPlayNext()
    }

    override func needsFaceDetections(_: Double) -> VideoEffectDetectionsMode {
        guard isPlaying() else {
            return .off
        }
        let mode = videoSourcesDetectionsMode()
        if playingLayers.isEmpty, playingAnimation == .swarmIt, case let .now(ids) = mode, ids.count == 1 {
            return .interval(ids[0], 0.1)
        }
        return mode
    }

    override func isEnabled() -> Bool {
        isPlaying()
    }

    private func isPlaying() -> Bool {
        !playingLayers.isEmpty || playingAnimation != nil
    }

    override func execute(_ image: CIImage, _ info: VideoEffectInfo) -> CIImage {
        update(info.presentationTimeStamp.seconds)
        return super.execute(image, info)
    }

    override func executeMetalPetal(_ image: MTIImage, _ info: VideoEffectInfo) -> MTIImage {
        update(info.presentationTimeStamp.seconds)
        return super.executeMetalPetal(image, info)
    }

    override func executeVideoSource(_ image: CIImage,
                                     _ videoSource: VideoEffectVideoSource,
                                     _ info: VideoEffectInfo) -> CIImage
    {
        let presentationTimeStamp = info.presentationTimeStamp.seconds
        let detections = sortFacesLeftToRight(info.faceDetections(videoSource.id) ?? [])
        let sprites = getNextAnimationSprites(
            videoSource,
            presentationTimeStamp,
            detections,
            image.extent.size
        )
        var outputImage = image
        for (index, detection) in detections.enumerated() {
            if let playingLipstickColorOffset,
               let lipstick = makeLipstickImage(
                   detection,
                   image.extent.size,
                   lipstickColors[(playingLipstickColorOffset + index) % lipstickColors.count]
               )
            {
                outputImage = CIImage(cgImage: lipstick.image)
                    .scaled(x: lipstick.rect.width / Double(lipstick.image.width),
                            y: lipstick.rect.height / Double(lipstick.image.height))
                    .translated(x: lipstick.rect.minX, y: lipstick.rect.minY)
                    .composited(over: outputImage)
            }
            for reactionImage in images {
                guard let placement = calcAlertsEffectFacePlacement(detection,
                                                                    image.extent.size,
                                                                    reactionImage.landmarkSettings,
                                                                    heightFromWidth: true)
                else {
                    continue
                }
                outputImage = compositeAlertsEffectFaceImage(reactionImage.image.getCiImage(),
                                                             placement,
                                                             outputImage)
            }
        }
        for sprite in sprites {
            outputImage = sprite.image.getCiImage()
                .scaled(
                    x: sprite.rect.width / sprite.image.width,
                    y: sprite.rect.height / sprite.image.height
                )
                .translated(x: sprite.rect.minX, y: sprite.rect.minY)
                .composited(over: outputImage)
        }
        return outputImage.cropped(to: image.extent)
    }

    override func executeVideoSourceMetalPetal(_ image: MTIImage,
                                               _ videoSource: VideoEffectVideoSource,
                                               _ info: VideoEffectInfo) -> MTIImage
    {
        let presentationTimeStamp = info.presentationTimeStamp.seconds
        let imageSize = image.extent.size
        let detections = sortFacesLeftToRight(info.faceDetections(videoSource.id) ?? [])
        let sprites = getNextAnimationSprites(videoSource, presentationTimeStamp, detections, imageSize)
        var layers: [MTILayer] = []
        for (index, detection) in detections.enumerated() {
            if let playingLipstickColorOffset,
               let lipstick = makeLipstickImage(
                   detection,
                   imageSize,
                   lipstickColors[(playingLipstickColorOffset + index) % lipstickColors.count]
               )
            {
                layers.append(MTILayer(
                    content: MTIImage(cgImage: lipstick.image, options: [.SRGB: false], isOpaque: false),
                    position: CGPoint(x: lipstick.rect.midX, y: imageSize.height - lipstick.rect.midY),
                    size: lipstick.rect.size,
                    rotation: 0
                ))
            }
            for reactionImage in images {
                guard let placement = calcAlertsEffectFacePlacement(detection,
                                                                    imageSize,
                                                                    reactionImage.landmarkSettings,
                                                                    heightFromWidth: true)
                else {
                    continue
                }
                layers.append(makeAlertsEffectFaceLayer(reactionImage.image.getMetalPetalImage(),
                                                        imageSize,
                                                        placement))
            }
        }
        for sprite in sprites {
            layers.append(MTILayer(
                content: sprite.image.getMetalPetalImage(),
                position: CGPoint(x: sprite.rect.midX, y: imageSize.height - sprite.rect.midY),
                size: sprite.rect.size,
                rotation: 0
            ))
        }
        guard !layers.isEmpty else {
            return image
        }
        let filter = MTIMultilayerCompositingFilter()
        filter.inputBackgroundImage = image
        filter.layers = layers
        return filter.outputImage ?? image
    }

    private func update(_ presentationTimeStamp: Double) {
        images = getNextImages(presentationTimeStamp)
        updateAnimation(presentationTimeStamp)
    }

    private func updateAnimation(_ presentationTimeStamp: Double) {
        guard playingAnimation != nil else {
            return
        }
        if animationBasePresentationTimeStamp == nil {
            animationBasePresentationTimeStamp = presentationTimeStamp
        }
        guard presentationTimeStamp - animationBasePresentationTimeStamp! >= playingAnimationDuration + 2
        else {
            return
        }
        playingAnimation = nil
        animations.removeAll()
        completeCurrentIfDone()
    }

    private func makeAnimation(_ reaction: ReactionEffectReaction) -> ReactionEffectAnimation? {
        switch reaction {
        case .dragon:
            ReactionEffectDragon()
        case .swarmIt:
            ReactionEffectSwarmIt(droneImages: playingSwarmItDroneImages, labels: playingSwarmItLabels)
        default:
            nil
        }
    }

    private func getNextAnimationSprites(_ videoSource: VideoEffectVideoSource,
                                         _ presentationTimeStamp: Double,
                                         _ detections: [VNFaceObservation],
                                         _ imageSize: CGSize) -> [ReactionEffectSprite]
    {
        guard let playingAnimation,
              let animation = animations[videoSource] ?? makeAnimation(playingAnimation)
        else {
            return []
        }
        animations[videoSource] = animation
        guard !animation.isDone() else {
            return []
        }
        return animation.update(presentationTimeStamp, detections, imageSize)
    }

    private func getNextImages(_ presentationTimeStamp: Double) -> [ReactionEffectImage] {
        guard !playingLayers.isEmpty else {
            return []
        }
        if basePresentationTimeStamp == nil {
            basePresentationTimeStamp = presentationTimeStamp
        }
        let timeOffset = presentationTimeStamp - basePresentationTimeStamp!
        var images: [ReactionEffectImage] = []
        for index in playingLayers.indices {
            while let image = playingLayers[index].images.first, timeOffset >= image.timeOffset {
                playingLayers[index].images.removeFirst()
            }
            if let image = playingLayers[index].images.first {
                images.append(ReactionEffectImage(image: image.image,
                                                  landmarkSettings: playingLayers[index].landmarkSettings))
            }
        }
        if images.isEmpty {
            playingLayers = []
            completeCurrentIfDone()
        }
        return images
    }

    private func completeCurrentIfDone() {
        guard playingLayers.isEmpty, playingAnimation == nil else {
            return
        }
        DispatchQueue.main.async {
            self.completeCurrent()
        }
    }
}
