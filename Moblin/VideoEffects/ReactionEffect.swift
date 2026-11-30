import Collections
import CoreImage
import MetalPetal
import Vision

enum ReactionEffectReaction: CaseIterable {
    case glasses
    case sparkle
    case pope
    case pizzaChef
    case poop
}

private struct ReactionEffectLayerDefinition {
    let imageName: String
    let loopCount: Int
    let facePosition: SettingsWidgetAlertFacePosition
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
                                        centerY: -1.05,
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
    case .poop:
        return [
            makeCenteredLayerDefinition(imageName: "Poop",
                                        landmark: alertsEffectBackgroundFaceRectangle,
                                        centerY: -0.95,
                                        height: 1.21),
        ]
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
    return ReactionEffectLayer(
        images: images,
        landmarkSettings: calculateAlertsEffectLandmarkSettings(facePosition: definition.facePosition)
    )
}

final class ReactionEffect: VideoEffect, @unchecked Sendable {
    private var reactionsLayers: [ReactionEffectReaction: [ReactionEffectLayer]] = [:]
    private var queue: Deque<ReactionEffectReaction> = []
    private var current: ReactionEffectReaction?
    private var playingLayers: [ReactionEffectLayer] = []
    private var basePresentationTimeStamp: Double?

    override init() {
        super.init()
        DispatchQueue.global().async {
            var reactionsLayers: [ReactionEffectReaction: [ReactionEffectLayer]] = [:]
            for reaction in ReactionEffectReaction.allCases {
                reactionsLayers[reaction] = makeLayerDefinitions(reaction: reaction).compactMap(loadLayer)
            }
            DispatchQueue.main.async {
                self.reactionsLayers = reactionsLayers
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
    private func tryPlayNext() {
        guard current == nil, let reaction = queue.popFirst() else {
            return
        }
        current = reaction
        let layers = reactionsLayers[reaction] ?? []
        guard !layers.isEmpty else {
            completeCurrent()
            return
        }
        processorPipelineQueue.async {
            self.playingLayers = layers
            self.basePresentationTimeStamp = nil
        }
    }

    @MainActor
    private func completeCurrent() {
        current = nil
        tryPlayNext()
    }

    override func needsFaceDetections(_: Double) -> VideoEffectDetectionsMode {
        if playingLayers.isEmpty {
            .off
        } else {
            .now(nil)
        }
    }

    override func isEnabled() -> Bool {
        !playingLayers.isEmpty
    }

    override func execute(_ image: CIImage, _ info: VideoEffectInfo) -> CIImage {
        let images = getNextImages(info.presentationTimeStamp.seconds)
        guard !images.isEmpty, let faceDetections = info.sceneFaceDetections() else {
            return image
        }
        var outputImage = image
        for detection in faceDetections {
            for reactionImage in images {
                guard let placement = calcAlertsEffectFacePlacement(detection,
                                                                    image.extent.size,
                                                                    reactionImage.landmarkSettings)
                else {
                    continue
                }
                outputImage = compositeAlertsEffectFaceImage(reactionImage.image.getCiImage(),
                                                             placement,
                                                             outputImage)
            }
        }
        return outputImage.cropped(to: image.extent)
    }

    override func executeMetalPetal(_ image: MTIImage, _ info: VideoEffectInfo) -> MTIImage {
        let images = getNextImages(info.presentationTimeStamp.seconds)
        guard !images.isEmpty, let faceDetections = info.sceneFaceDetections() else {
            return image
        }
        let imageSize = image.extent.size
        var layers: [MTILayer] = []
        for detection in faceDetections {
            for reactionImage in images {
                guard let placement = calcAlertsEffectFacePlacement(detection,
                                                                    imageSize,
                                                                    reactionImage.landmarkSettings)
                else {
                    continue
                }
                layers.append(makeAlertsEffectFaceLayer(reactionImage.image.getMetalPetalImage(),
                                                        imageSize,
                                                        placement))
            }
        }
        guard !layers.isEmpty else {
            return image
        }
        let filter = MTIMultilayerCompositingFilter()
        filter.inputBackgroundImage = image
        filter.layers = layers
        return filter.outputImage ?? image
    }

    private func getNextImages(_ presentationTimeStamp: Double) -> [ReactionEffectImage] {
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
            DispatchQueue.main.async {
                self.completeCurrent()
            }
        }
        return images
    }
}
