import CoreImage
import MetalPetal

private func shapeBorderWidthPixels(_ borderWidth: Double, _ size: CGSize) -> Double {
    0.025 * borderWidth * min(size.height, size.width)
}

private func shapeSnappedBorderWidthPixels(_ borderWidth: Double, _ size: CGSize) -> Double {
    if borderWidth > 0 {
        max(min(max(borderWidth.rounded(), 1), ((min(size.height, size.width) - 1) / 2).rounded(.down)), 0)
    } else {
        0
    }
}

private func shapeRoundedRectangle(_ extent: CGRect, _ color: CIColor, _ radius: Float) -> CIImage? {
    let generator = CIFilter.roundedRectangleGenerator()
    generator.color = color
    generator.extent = extent
    generator.radius = radius
    return generator.outputImage
}

private func shapeCornerRadiusPixels(_ cornerRadius: Float, _ size: CGSize) -> Float {
    Float(min(size.height, size.width)) / 2 * cornerRadius
}

struct ShapeEffectSettings {
    var cornerRadius: Float = 0
    var borderWidth: Double = 1.0
    var borderColor: CIColor = .black
}

struct WidgetShapePlacement {
    let scale: Double
    let size: CGSize
    let borderWidth: Double
    let borderSize: CGSize
    let center: CGPoint
    let rect: CGRect
}

struct WidgetShape {
    var contentRegion: CGRect
    var cornerRadius: Float = 0
    var borderWidth: Double = 0
    var borderColor: CIColor = .black
    var rotation: Double = 0

    mutating func crop(_ crop: SettingsWidgetLayoutCrop, _ mirror: Bool) {
        var crop = mirror ? crop.mirrored() : crop
        switch rotation {
        case 90:
            crop = .init(x: crop.y, y: 1 - crop.x - crop.width, width: crop.height, height: crop.width)
        case 180:
            crop = .init(x: 1 - crop.x - crop.width,
                         y: 1 - crop.y - crop.height,
                         width: crop.width,
                         height: crop.height)
        case 270:
            crop = .init(x: 1 - crop.y - crop.height, y: crop.x, width: crop.height, height: crop.width)
        default:
            break
        }
        contentRegion = crop.region(contentRegion)
    }

    mutating func apply(_ settings: ShapeEffectSettings) {
        cornerRadius = settings.cornerRadius
        borderWidth = settings.borderWidth
        borderColor = settings.borderColor
    }

    func unsnappedSize(_ layout: SettingsWidgetLayout, _ streamSize: CGSize,
                       _ resize: Bool = true) -> CGSize
    {
        let contentSize = rotated(contentRegion.size)
        let scale = contentScale(layout, streamSize, resize)
        return CGSize(width: contentSize.width * scale, height: contentSize.height * scale)
    }

    func placement(_ layout: SettingsWidgetLayout,
                   _ streamSize: CGSize,
                   _ resize: Bool = true) -> WidgetShapePlacement
    {
        let size = unsnappedSize(layout, streamSize, resize)
        let rect = snapToPixels(CGRect(origin: layoutPosition(layout, size, streamSize), size: size))
        let borderWidth = shapeSnappedBorderWidthPixels(shapeBorderWidthPixels(borderWidth, size), rect.size)
        return WidgetShapePlacement(scale: contentScale(layout, streamSize, resize),
                                    size: rotated(rect.insetBy(dx: borderWidth, dy: borderWidth).size),
                                    borderWidth: borderWidth,
                                    borderSize: rotated(rect.size),
                                    center: CGPoint(x: rect.midX, y: rect.midY),
                                    rect: rect)
    }

    private func contentScale(_ layout: SettingsWidgetLayout,
                              _ streamSize: CGSize,
                              _ resize: Bool) -> Double
    {
        resize ? layoutScale(layout, rotated(contentRegion.size), streamSize) : 1
    }

    func visibleContentRegion(_ placement: WidgetShapePlacement) -> CGRect {
        contentRegion.insetBy(dx: placement.borderWidth * contentRegion.width / placement.borderSize.width,
                              dy: placement.borderWidth * contentRegion.height / placement.borderSize.height)
    }

    func bordered(_ image: CIImage, _ placement: WidgetShapePlacement) -> CIImage {
        guard cornerRadius != 0 || placement.borderWidth != 0 else {
            return image
        }
        let extent = CGRect(origin: .zero, size: placement.rect.size)
        let contentExtent = extent.insetBy(dx: placement.borderWidth, dy: placement.borderWidth)
        var image = image.translated(x: -image.extent.minX, y: -image.extent.minY)
        var borderImage = CIImage(color: borderColor).cropped(to: extent)
        if cornerRadius != 0 {
            let roundedCornersBlender = CIFilter.blendWithMask()
            roundedCornersBlender.inputImage = image
            roundedCornersBlender.maskImage = shapeRoundedRectangle(contentExtent,
                                                                    .white,
                                                                    contentCornerRadiusPixels(placement))
            image = roundedCornersBlender.outputImage ?? image
            borderImage = shapeRoundedRectangle(extent, borderColor, cornerRadiusPixels(extent.size))
                ?? borderImage
        } else {
            image = image.cropped(to: contentExtent)
        }
        if placement.borderWidth != 0 {
            return image.composited(over: borderImage)
        } else {
            return image
        }
    }

    func cornerRadiusPixels(_ size: CGSize) -> Float {
        shapeCornerRadiusPixels(cornerRadius, size)
    }

    func contentCornerRadiusPixels(_ placement: WidgetShapePlacement) -> Float {
        max(cornerRadiusPixels(placement.borderSize) - Float(placement.borderWidth), 0)
    }

    func rotated(_ size: CGSize) -> CGSize {
        if isQuarterTurn() {
            CGSize(width: size.height, height: size.width)
        } else {
            size
        }
    }

    func rotationRadians() -> Double {
        rotation * .pi / 180
    }

    func mirrorFlipOptions() -> MTILayer.FlipOptions {
        if isQuarterTurn() {
            .flipVertically
        } else {
            .flipHorizontally
        }
    }

    private func isQuarterTurn() -> Bool {
        rotation == 90 || rotation == 270
    }
}

final class ShapeEffect: VideoEffect, @unchecked Sendable {
    private var settings: ShapeEffectSettings = .init()

    func setSettings(settings: ShapeEffectSettings) {
        processorPipelineQueue.async {
            self.settings = settings
        }
    }

    override func modifyWidgetShape(_ shape: inout WidgetShape) {
        shape.apply(settings)
    }
}
