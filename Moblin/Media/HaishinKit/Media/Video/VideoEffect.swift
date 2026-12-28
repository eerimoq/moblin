import AVFoundation
import CoreImage.CIFilterBuiltins
import MetalPetal
import Vision

final class VideoEffectVideoSourceImages {
    var ciImages: [UUID: CIImage] = [:]
    var metalPetalImages: [UUID: MTIImage] = [:]
}

struct VideoEffectInfo {
    let sceneVideoSourceId: UUID
    let detectionJobs: [DetectionJob]
    let detections: [UUID: Detections]
    let presentationTimeStamp: CMTime
    let videoUnit: VideoUnit
    let isFirstAfterAttach: Bool
    let effects: [VideoEffect]
    let videoSourceImages = VideoEffectVideoSourceImages()

    func faceDetections(_ videoSourceId: UUID) -> [VNFaceObservation]? {
        detections[videoSourceId]?.face
    }

    func getCiImage(_ videoSourceId: UUID, _ applyVideoSourcesEffects: Bool) -> CIImage? {
        guard applyVideoSourcesEffects else {
            return getRawCiImage(videoSourceId)
        }
        if let image = videoSourceImages.ciImages[videoSourceId] {
            return image
        }
        guard var image = getRawCiImage(videoSourceId) else {
            return nil
        }
        for effect in effects where effect.videoSourceIds.contains(videoSourceId) {
            image = effect.executeVideoSource(image, .init(id: videoSourceId, isScene: false), self)
        }
        videoSourceImages.ciImages[videoSourceId] = image
        return image
    }

    func getMetalPetalImage(_ videoSourceId: UUID, _ applyVideoSourcesEffects: Bool) -> MTIImage? {
        guard applyVideoSourcesEffects else {
            return getRawMetalPetalImage(videoSourceId)
        }
        if let image = videoSourceImages.metalPetalImages[videoSourceId] {
            return image
        }
        guard var image = getRawMetalPetalImage(videoSourceId) else {
            return nil
        }
        for effect in effects where effect.videoSourceIds.contains(videoSourceId) {
            image = effect.executeVideoSourceMetalPetal(
                image,
                .init(id: videoSourceId, isScene: false),
                self
            )
        }
        videoSourceImages.metalPetalImages[videoSourceId] = image
        return image
    }

    private func getRawCiImage(_ videoSourceId: UUID) -> CIImage? {
        guard let imageBuffer = detectionJobs
            .first(where: { $0.videoSourceId == videoSourceId })?
            .imageBuffer
        else {
            return videoUnit.getCiImage(videoSourceId, presentationTimeStamp)
        }
        return videoUnit.makeCiImage(imageBuffer)
    }

    private func getRawMetalPetalImage(_ videoSourceId: UUID) -> MTIImage? {
        guard let imageBuffer = detectionJobs
            .first(where: { $0.videoSourceId == videoSourceId })?
            .imageBuffer
        else {
            return videoUnit.getMetalPetalImage(videoSourceId, presentationTimeStamp)
        }
        return MTIImage(cvPixelBuffer: imageBuffer, alphaType: .alphaIsOne)
    }
}

enum VideoEffectDetectionsMode {
    case off
    case now([UUID?])
    case interval(UUID?, Double)
}

struct VideoEffectVideoSource: Hashable {
    let id: UUID
    let isScene: Bool
}

class VideoEffect: NSObject, @unchecked Sendable {
    var effects: [VideoEffect] = []
    private var sceneVideoSource = true
    private(set) var videoSourceIds: Set<UUID> = []

    func setVideoSources(scene: Bool, ids: Set<UUID>) {
        processorPipelineQueue.async {
            self.sceneVideoSource = scene
            self.videoSourceIds = ids
        }
    }

    func videoSourcesDetectionsMode() -> VideoEffectDetectionsMode {
        var ids: [UUID?] = videoSourceIds.map { $0 }
        if sceneVideoSource {
            ids.append(nil)
        }
        return ids.isEmpty ? .off : .now(ids)
    }

    func needsFaceDetections(_: Double) -> VideoEffectDetectionsMode {
        .off
    }

    func needsTextDetections(_: Double) -> VideoEffectDetectionsMode {
        .off
    }

    func isEnabled() -> Bool {
        true
    }

    func executeEarly(_ image: CIImage, _: VideoEffectInfo) -> CIImage {
        image
    }

    func execute(_ image: CIImage, _ info: VideoEffectInfo) -> CIImage {
        guard sceneVideoSource else {
            return image
        }
        return executeVideoSource(image, .init(id: info.sceneVideoSourceId, isScene: true), info)
    }

    func executeMetalPetal(_ image: MTIImage, _ info: VideoEffectInfo) -> MTIImage {
        guard sceneVideoSource else {
            return image
        }
        return executeVideoSourceMetalPetal(image, .init(id: info.sceneVideoSourceId, isScene: true), info)
    }

    func executeVideoSource(_ image: CIImage, _: VideoEffectVideoSource, _: VideoEffectInfo) -> CIImage {
        image
    }

    func executeVideoSourceMetalPetal(_ image: MTIImage,
                                      _: VideoEffectVideoSource,
                                      _: VideoEffectInfo) -> MTIImage
    {
        image
    }

    func isMetalPetal() -> Bool {
        false
    }

    func prepare(_: CGSize, _: VideoEffectInfo) {}

    func removed() {}

    func shouldRemove() -> Bool {
        false
    }

    func applyEffectsResizeMirrorMove(_ image: CIImage,
                                      _ sceneWidget: SettingsSceneWidget,
                                      _ mirror: Bool,
                                      _ backgroundImageExtent: CGRect,
                                      _ info: VideoEffectInfo) -> CIImage
    {
        let image = applyEarlyEffects(image, info).cropped(sceneWidget.layout.crop, mirror)
        var shape = WidgetShape(contentRegion: image.extent)
        for effect in effects {
            effect.modifyWidgetShape(&shape)
        }
        shape.contentRegion = image.extent
        let placement = shape.placement(sceneWidget.layout, backgroundImageExtent.size)
        return shape.bordered(
            applyEffects(image.resized(to: placement.rect.size, mirror: mirror), info),
            placement
        )
        .placed(in: placement.rect, backgroundImageExtent.size)
        .cropped(to: backgroundImageExtent)
    }

    func applyEffectsResizeMirrorMoveMetalPetal(_ image: MTIImage,
                                                _ sceneWidget: SettingsSceneWidget,
                                                _ mirror: Bool,
                                                _ backgroundImage: MTIImage,
                                                _ info: VideoEffectInfo,
                                                _ widgetShape: WidgetShape? = nil) -> MTIImage
    {
        var shape = widgetShape ?? WidgetShape(contentRegion: image.extent)
        shape.crop(sceneWidget.layout.crop, mirror)
        let image = applyEffectsMetalPetal(image, info)
        for effect in effects {
            effect.modifyWidgetShape(&shape)
        }
        return image.resizeMirrorMoveComposited(sceneWidget.layout, mirror, backgroundImage, shape)
    }

    func modifyWidgetShape(_: inout WidgetShape) {}

    private func applyEarlyEffects(_ image: CIImage, _ info: VideoEffectInfo) -> CIImage {
        var image = image
        for effect in effects {
            image = effect.executeEarly(image, info)
        }
        return image
    }

    private func applyEffects(_ image: CIImage, _ info: VideoEffectInfo) -> CIImage {
        var image = image
        for effect in effects {
            image = effect.execute(image, info)
        }
        return image.cropped(to: image.extent.insetBy(dx: graphicsEpsilon, dy: graphicsEpsilon))
    }

    private func applyEffectsMetalPetal(_ image: MTIImage, _ info: VideoEffectInfo) -> MTIImage {
        var image = image
        for effect in effects {
            image = effect.executeMetalPetal(image, info)
        }
        return image
    }
}
