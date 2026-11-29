import AVFoundation
import CoreImage.CIFilterBuiltins
import MetalPetal
import Vision

struct VideoEffectInfo {
    let sceneVideoSourceId: UUID
    let detectionJobs: [DetectionJob]
    let detections: [UUID: Detections]
    let presentationTimeStamp: CMTime
    let videoUnit: VideoUnit
    let isFirstAfterAttach: Bool

    func sceneDetections() -> Detections? {
        detections[sceneVideoSourceId]
    }

    func sceneFaceDetections() -> [VNFaceObservation]? {
        detections[sceneVideoSourceId]?.face
    }

    func faceDetections(_ videoSourceId: UUID) -> [VNFaceObservation]? {
        detections[videoSourceId]?.face
    }

    func getCiImage(_ videoSourceId: UUID) -> CIImage? {
        guard let imageBuffer = detectionJobs
            .first(where: { $0.videoSourceId == videoSourceId })?
            .imageBuffer
        else {
            return videoUnit.getCiImage(videoSourceId, presentationTimeStamp)
        }
        return videoUnit.makeCiImage(imageBuffer)
    }

    func getMetalPetalImage(_ videoSourceId: UUID) -> MTIImage? {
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
    case now(UUID?)
    case interval(UUID?, Double)
}

class VideoEffect: NSObject, @unchecked Sendable {
    var effects: [VideoEffect] = []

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

    func execute(_ image: CIImage, _: VideoEffectInfo) -> CIImage {
        image
    }

    func executeMetalPetal(_ image: MTIImage, _: VideoEffectInfo) -> MTIImage {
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
