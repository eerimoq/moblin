import CoreImage
import MetalPetal
import Vision

nonisolated(unsafe) var highQualityDownsampling = false

func toPixels(_ percentage: Double, _ total: Double) -> Double {
    (percentage * total) / 100
}

protocol EffectImage: Sendable {
    func getCiImage() -> CIImage
    func getMetalPetalImage() -> MTIImage
}

final class EffectImageCgImage: EffectImage, @unchecked Sendable {
    private let source: CGImage
    private var ciImage: CIImage?
    private var metalPetalImage: MTIImage?

    var size: CGSize {
        CGSize(width: source.width, height: source.height)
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
        metalPetalImage = MTIImage(ciImage: getCiImage(), isOpaque: false)
        return metalPetalImage!
    }
}

final class EffectImageCiImage: EffectImage, @unchecked Sendable {
    private let source: CIImage
    private let isOpaque: Bool
    private var metalPetalImage: MTIImage?

    init(image: CIImage, isOpaque: Bool) {
        source = image
        self.isOpaque = isOpaque
    }

    func getCiImage() -> CIImage {
        source
    }

    func getMetalPetalImage() -> MTIImage {
        if let metalPetalImage {
            return metalPetalImage
        }
        metalPetalImage = MTIImage(ciImage: source, isOpaque: isOpaque)
        return metalPetalImage!
    }
}

final class EffectImagePixelBuffer: EffectImage, @unchecked Sendable {
    private let source: CVPixelBuffer
    private var ciImage: CIImage?
    private var metalPetalImage: MTIImage?

    init(pixelBuffer: CVPixelBuffer) {
        source = pixelBuffer
    }

    func getCiImage() -> CIImage {
        if let ciImage {
            return ciImage
        }
        ciImage = CIImage(cvPixelBuffer: source)
        return ciImage!
    }

    func getMetalPetalImage() -> MTIImage {
        if let metalPetalImage {
            return metalPetalImage
        }
        metalPetalImage = MTIImage(cvPixelBuffer: source, alphaType: .premultiplied)
        return metalPetalImage!
    }
}

extension CIImage {
    func toEffectImage(isOpaque: Bool) -> EffectImageCiImage {
        EffectImageCiImage(image: self, isOpaque: isOpaque)
    }
}

extension CGImage {
    func toEffectImage() -> EffectImageCgImage {
        EffectImageCgImage(image: self)
    }
}

func layoutScale(_ layout: SettingsWidgetLayout, _ size: CGSize, _ streamSize: CGSize) -> Double {
    min(toPixels(layout.size, streamSize.width) / size.width,
        toPixels(layout.size, streamSize.height) / size.height)
}

private func layoutOffset(_ offset: Double,
                          _ size: Double,
                          _ streamSize: Double,
                          _ isCenter: Bool,
                          _ isNear: Bool) -> Double
{
    if isCenter {
        (streamSize - size) / 2 + toPixels(offset, streamSize)
    } else if isNear {
        toPixels(offset, streamSize)
    } else {
        streamSize - toPixels(offset, streamSize) - size
    }
}

func layoutPosition(_ layout: SettingsWidgetLayout, _ size: CGSize, _ streamSize: CGSize) -> CGPoint {
    let alignment = layout.alignment
    return CGPoint(x: layoutOffset(layout.x,
                                   size.width,
                                   streamSize.width,
                                   alignment.isHorizontalCenter(),
                                   alignment.isLeft()),
                   y: layoutOffset(layout.y,
                                   size.height,
                                   streamSize.height,
                                   alignment.isVerticalCenter(),
                                   alignment.isTop()))
}

func snapToPixels(_ rect: CGRect) -> CGRect {
    let minX = rect.minX.rounded()
    let minY = rect.minY.rounded()
    return CGRect(x: minX,
                  y: minY,
                  width: max(rect.maxX.rounded() - minX, 1),
                  height: max(rect.maxY.rounded() - minY, 1))
}

func layoutRect(_ layout: SettingsWidgetLayout, _ size: CGSize, _ streamSize: CGSize) -> CGRect {
    snapToPixels(CGRect(origin: layoutPosition(layout, size, streamSize), size: size))
}

func layoutCenter(_ layout: SettingsWidgetLayout, _ size: CGSize, _ streamSize: CGSize) -> CGPoint {
    let position = layoutPosition(layout, size, streamSize)
    return CGPoint(x: position.x + size.width / 2, y: position.y + size.height / 2)
}

extension MTIImage {
    func moveComposited(_ layout: SettingsWidgetLayout, _ backgroundImage: MTIImage) -> MTIImage {
        composited(layout, false, backgroundImage, .init(contentRegion: extent), false)
    }

    func positionComposited(_ position: CGPoint,
                            _ backgroundImage: MTIImage,
                            _ size: CGSize? = nil) -> MTIImage
    {
        let filter = MTIMultilayerCompositingFilter()
        filter.inputBackgroundImage = backgroundImage
        filter.layers = [
            .init(content: self, position: position, size: size),
        ]
        return filter.outputImage ?? backgroundImage
    }

    func resizeMirrorMoveComposited(_ layout: SettingsWidgetLayout,
                                    _ mirror: Bool,
                                    _ backgroundImage: MTIImage,
                                    _ shape: WidgetShape) -> MTIImage
    {
        composited(layout, mirror, backgroundImage, shape, true)
    }

    private func composited(_ layout: SettingsWidgetLayout,
                            _ mirror: Bool,
                            _ backgroundImage: MTIImage,
                            _ shape: WidgetShape,
                            _ resize: Bool) -> MTIImage
    {
        let placement = shape.placement(layout, backgroundImage.extent.size, resize)
        let rotation = Float(shape.rotationRadians())
        var layers: [MTILayer] = []
        if placement.borderWidth > 0 {
            layers.append(.init(content: .white,
                                position: placement.center,
                                size: placement.borderSize,
                                rotation: rotation,
                                cornerRadius: MTICornerRadius(shape.cornerRadiusPixels(placement.borderSize)),
                                tintColor: MTIColor(red: Float(shape.borderColor.red),
                                                    green: Float(shape.borderColor.green),
                                                    blue: Float(shape.borderColor.blue),
                                                    alpha: Float(shape.borderColor.alpha))))
        }
        layers.append(.init(content: self,
                            contentRegion: shape.visibleContentRegion(placement),
                            contentFlipOptions: mirror ? shape.mirrorFlipOptions() : [],
                            position: placement.center,
                            size: placement.size,
                            rotation: rotation,
                            cornerRadius: MTICornerRadius(shape.contentCornerRadiusPixels(placement))))
        let filter = MTIMultilayerCompositingFilter()
        filter.inputBackgroundImage = backgroundImage
        filter.layers = layers
        return filter.outputImage ?? backgroundImage
    }
}

extension CIImage {
    func resized(to size: CGSize, mirror: Bool) -> CIImage {
        let scaleX = size.width / extent.width
        let scaleY = size.height / extent.height
        let image = translated(x: -extent.minX, y: -extent.minY).clampedToExtent()
        let scaledImage = if mirror {
            image.scaled(x: -scaleX, y: scaleY).translated(x: size.width, y: 0)
        } else {
            image.scaled(x: scaleX, y: scaleY)
        }
        return scaledImage.cropped(to: CGRect(origin: .zero, size: size))
    }

    func cropped(_ crop: SettingsWidgetLayoutCrop, _ mirror: Bool) -> CIImage {
        guard !crop.isFull() else {
            return self
        }
        var shape = WidgetShape(contentRegion: CGRect(origin: .zero, size: extent.size))
        shape.crop(crop, mirror)
        let region = shape.contentRegion
        let y = extent.height - region.maxY
        return translated(x: -extent.minX, y: -extent.minY)
            .cropped(to: CGRect(x: region.minX, y: y, width: region.width, height: region.height))
            .translated(x: -region.minX, y: -y)
    }

    func placed(in rect: CGRect, _ streamSize: CGSize) -> CIImage {
        translated(x: (rect.midX - extent.midX).rounded(),
                   y: (streamSize.height - rect.midY - extent.midY).rounded())
    }

    func resizeMirrorMove(_ layout: SettingsWidgetLayout, _ streamSize: CGSize, _ mirror: Bool) -> CIImage {
        let placement = WidgetShape(contentRegion: extent).placement(layout, streamSize)
        return resized(to: placement.rect.size, mirror: mirror).placed(in: placement.rect, streamSize)
    }

    func move(_ layout: SettingsWidgetLayout, _ streamSize: CGSize) -> CIImage {
        placed(in: layoutRect(layout, extent.size, streamSize), streamSize)
    }

    func translated(x: Double, y: Double) -> CIImage {
        transformed(by: CGAffineTransform(translationX: x, y: y))
    }

    func scaled(x: Double, y: Double) -> CIImage {
        transformed(by: CGAffineTransform(scaleX: x, y: y), highQualityDownsample: highQualityDownsampling)
    }

    func scaledTo(size: CGSize) -> CIImage {
        let scaleX = size.width / extent.width
        let scaleY = size.height / extent.height
        let scale = min(scaleX, scaleY)
        return scaled(x: scale, y: scale)
    }

    func scaledToFill(size: CGSize) -> CIImage {
        let scaleX = size.width / extent.width
        let scaleY = size.height / extent.height
        let scale = max(scaleX, scaleY)
        return scaled(x: scale, y: scale)
    }

    func centered(size: CGSize) -> CIImage {
        let targetCenterX = size.width / 2
        let targetCenterY = size.height / 2
        let currentCenterX = extent.width / 2
        let currentCenterY = extent.height / 2
        let x = targetCenterX - currentCenterX
        let y = targetCenterY - currentCenterY
        return translated(x: x, y: y)
    }
}
