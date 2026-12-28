import CoreImage
@testable import Moblin
import Testing

struct LayoutRectCase: CustomTestStringConvertible {
    let alignment: SettingsAlignment
    let x: Double
    let y: Double
    let rect: CGRect

    var testDescription: String {
        "\(alignment.rawValue) x \(x) y \(y)"
    }
}

struct EffectUtilsSuite {
    private let streamSize = CGSize(width: 1920, height: 1080)
    private let size = CGSize(width: 200, height: 100)

    private func layout(_ alignment: SettingsAlignment) -> SettingsWidgetLayout {
        var layout = SettingsWidgetLayout()
        layout.x = 10
        layout.y = 20
        layout.alignment = alignment
        return layout
    }

    private func position(_ alignment: SettingsAlignment) -> CGPoint {
        layoutCenter(layout(alignment), size, streamSize)
    }

    @Test
    func layoutCenterCorners() {
        #expect(position(.topLeft) == CGPoint(x: 292, y: 266))
        #expect(position(.topRight) == CGPoint(x: 1628, y: 266))
        #expect(position(.bottomLeft) == CGPoint(x: 292, y: 814))
        #expect(position(.bottomRight) == CGPoint(x: 1628, y: 814))
    }

    @Test
    func layoutCenterCenters() {
        #expect(position(.topCenter) == CGPoint(x: 1152, y: 266))
        #expect(position(.bottomCenter) == CGPoint(x: 1152, y: 814))
        #expect(position(.leftCenter) == CGPoint(x: 292, y: 756))
        #expect(position(.rightCenter) == CGPoint(x: 1628, y: 756))
        #expect(position(.center) == CGPoint(x: 1152, y: 756))
    }

    @Test
    func layoutCenterZeroCenterOffset() {
        var layout = SettingsWidgetLayout()
        layout.alignment = .center
        #expect(layoutCenter(layout, size, streamSize) == CGPoint(x: 960, y: 540))
    }

    @Test(arguments: [
        (SettingsAlignment.topCenter, 0.0, 20.0),
        (.leftCenter, 10.0, 0.0),
        (.center, 0.0, 0.0),
        (.bottomRight, 10.0, 20.0),
    ])
    func resetCenterOffsets(alignment: SettingsAlignment, x: Double, y: Double) {
        var layout = layout(alignment)
        layout.resetCenterOffsets()
        #expect(layout.x == x)
        #expect(layout.y == y)
    }

    /// Same position as Core Image's move(), just in the upper left corner origin coordinate system.
    @Test
    func layoutCenterMatchesCoreImage() {
        for alignment in SettingsAlignment.allCases {
            let layout = layout(alignment)
            let extent = CIImage.black
                .cropped(to: CGRect(origin: .zero, size: size))
                .move(layout, streamSize)
                .extent
            let expected = CGPoint(x: extent.midX, y: streamSize.height - extent.midY)
            let position = position(alignment)
            #expect(abs(position.x - expected.x) <= 0.5)
            #expect(abs(position.y - expected.y) <= 0.5)
        }
    }

    @Test(arguments: [
        LayoutRectCase(alignment: .topLeft, x: 0, y: 0, rect: CGRect(x: 0, y: 0, width: 538, height: 302)),
        LayoutRectCase(
            alignment: .topLeft,
            x: 72,
            y: 72,
            rect: CGRect(x: 1382, y: 778, width: 538, height: 302)
        ),
        LayoutRectCase(
            alignment: .bottomRight,
            x: 0,
            y: 0,
            rect: CGRect(x: 1382, y: 778, width: 538, height: 302)
        ),
        LayoutRectCase(
            alignment: .bottomRight,
            x: 72,
            y: 72,
            rect: CGRect(x: 0, y: 0, width: 538, height: 302)
        ),
        LayoutRectCase(alignment: .center, x: -36, y: -36, rect: CGRect(x: 0, y: 0, width: 538, height: 302)),
        LayoutRectCase(
            alignment: .center,
            x: 36,
            y: 36,
            rect: CGRect(x: 1382, y: 778, width: 538, height: 302)
        ),
        LayoutRectCase(alignment: .topRight, x: 72, y: 0, rect: CGRect(x: 0, y: 0, width: 538, height: 302)),
        LayoutRectCase(
            alignment: .bottomLeft,
            x: 72,
            y: 0,
            rect: CGRect(x: 1382, y: 778, width: 538, height: 302)
        ),
        LayoutRectCase(
            alignment: .topCenter,
            x: 36,
            y: 72,
            rect: CGRect(x: 1382, y: 778, width: 538, height: 302)
        ),
        LayoutRectCase(
            alignment: .bottomCenter,
            x: -36,
            y: 72,
            rect: CGRect(x: 0, y: 0, width: 538, height: 302)
        ),
        LayoutRectCase(
            alignment: .leftCenter,
            x: 72,
            y: 36,
            rect: CGRect(x: 1382, y: 778, width: 538, height: 302)
        ),
        LayoutRectCase(
            alignment: .rightCenter,
            x: 72,
            y: -36,
            rect: CGRect(x: 0, y: 0, width: 538, height: 302)
        ),
    ])
    func layoutRectSnapsToCanvasEdges(testCase: LayoutRectCase) {
        var layout = SettingsWidgetLayout()
        layout.x = testCase.x
        layout.y = testCase.y
        layout.alignment = testCase.alignment
        #expect(layoutRect(layout, CGSize(width: 537.6, height: 302.4), streamSize) == testCase.rect)
    }

    @Test(arguments: SettingsAlignment.allCases)
    func layoutRectOfWidgetsSnappedTogetherInSceneEditorShareEdges(alignment: SettingsAlignment) {
        let size = CGSize(width: 236.16, height: 132.84)
        var layout = SettingsWidgetLayout()
        layout.alignment = alignment
        let first = CGRect(origin: CGPoint(x: 585.6, y: 291.6), size: size)
        let second = CGRect(origin: CGPoint(x: first.maxX, y: first.maxY), size: size)
        let firstRect = layoutRect(sceneEditorLayout(layout, first, streamSize), size, streamSize)
        let secondRect = layoutRect(sceneEditorLayout(layout, second, streamSize), size, streamSize)
        #expect(secondRect.origin == CGPoint(x: firstRect.maxX, y: firstRect.maxY))
    }

    @Test
    func layoutScaleFitsInsideLayoutSize() {
        var layout = SettingsWidgetLayout()
        layout.size = 50
        #expect(layoutScale(layout, CGSize(width: 1920, height: 1080), streamSize) == 0.5)
        #expect(layoutScale(layout, CGSize(width: 480, height: 1080), streamSize) == 0.5)
        #expect(layoutScale(layout, CGSize(width: 1920, height: 270), streamSize) == 0.5)
    }

    @Test
    func widgetShapePlacement() {
        var layout = layout(.bottomRight)
        layout.size = 50
        let shape = WidgetShape(contentRegion: CGRect(x: 100, y: 50, width: 400, height: 200))
        let placement = shape.placement(layout, streamSize)
        #expect(placement.scale == 2.4)
        #expect(placement.size == CGSize(width: 960, height: 480))
        #expect(placement.borderWidth == 0)
        #expect(placement.borderSize == placement.size)
        #expect(placement.center == CGPoint(x: 1248, y: 624))
    }

    @Test
    func widgetShapePlacementNoResize() {
        let shape = WidgetShape(contentRegion: CGRect(origin: .zero, size: size))
        let placement = shape.placement(layout(.topLeft), streamSize, false)
        #expect(placement.scale == 1)
        #expect(placement.size == size)
        #expect(placement.center == position(.topLeft))
    }

    @Test
    func widgetShapePlacementRotatedWithBorder() {
        var layout = layout(.topLeft)
        layout.size = 50
        var shape = WidgetShape(contentRegion: CGRect(x: 0, y: 0, width: 400, height: 200), rotation: 90)
        shape.borderWidth = 2
        let placement = shape.placement(layout, streamSize)
        #expect(placement.scale == 1.35)
        #expect(placement.size == CGSize(width: 512, height: 242))
        #expect(placement.borderWidth == 14)
        #expect(placement.borderSize == CGSize(width: 540, height: 270))
        #expect(placement.center == CGPoint(x: 327, y: 486))
        #expect(placement.rect == CGRect(x: 192, y: 216, width: 270, height: 540))
        #expect(shape.visibleContentRegion(placement) == CGRect(x: 14 * 400.0 / 540,
                                                                y: 14 * 200.0 / 270,
                                                                width: 400 - 28 * 400.0 / 540,
                                                                height: 200 - 28 * 200.0 / 270))
        #expect(shape.contentCornerRadiusPixels(placement) == 0)
    }

    @Test
    func widgetShapeContentCornerRadiusGivesUniformBorderWidth() {
        var layout = layout(.topLeft)
        layout.size = 50
        var shape = WidgetShape(contentRegion: CGRect(x: 0, y: 0, width: 400, height: 200), cornerRadius: 0.5)
        shape.borderWidth = 2
        let placement = shape.placement(layout, streamSize)
        #expect(placement.borderWidth == 24)
        #expect(shape.cornerRadiusPixels(placement.borderSize) == 120)
        #expect(shape.contentCornerRadiusPixels(placement) == 96)
    }

    @Test
    func widgetShapeApplySettings() {
        var shape = WidgetShape(contentRegion: CGRect(x: 100, y: 50, width: 400, height: 200))
        shape.apply(ShapeEffectSettings(cornerRadius: 0.5, borderWidth: 2))
        #expect(shape.contentRegion == CGRect(x: 100, y: 50, width: 400, height: 200))
        #expect(shape.borderWidth == 2)
        #expect(shape.cornerRadiusPixels(CGSize(width: 200, height: 50)) == 12.5)
    }

    struct CropCase: CustomTestStringConvertible {
        let rotation: Double
        let mirror: Bool
        let expected: CGRect

        var testDescription: String {
            "Rotation \(Int(rotation))\(mirror ? " mirrored" : "")"
        }
    }

    @Test(arguments: [
        CropCase(rotation: 0, mirror: false, expected: CGRect(x: 140, y: 150, width: 200, height: 50)),
        CropCase(rotation: 0, mirror: true, expected: CGRect(x: 260, y: 150, width: 200, height: 50)),
        CropCase(rotation: 90, mirror: false, expected: CGRect(x: 300, y: 130, width: 100, height: 100)),
        CropCase(rotation: 90, mirror: true, expected: CGRect(x: 300, y: 70, width: 100, height: 100)),
        CropCase(rotation: 180, mirror: false, expected: CGRect(x: 260, y: 100, width: 200, height: 50)),
        CropCase(rotation: 270, mirror: false, expected: CGRect(x: 200, y: 70, width: 100, height: 100)),
    ])
    func widgetShapeCropIsAsSeenAfterRotationAndMirror(testCase: CropCase) {
        var shape = WidgetShape(contentRegion: CGRect(x: 100, y: 50, width: 400, height: 200),
                                rotation: testCase.rotation)
        shape.crop(SettingsWidgetLayoutCrop(x: 0.1, y: 0.5, width: 0.5, height: 0.25), testCase.mirror)
        let region = shape.contentRegion
        let expected = testCase.expected
        #expect(areEqual([region.minX, region.minY, region.width, region.height],
                         [expected.minX, expected.minY, expected.width, expected.height],
                         epsilon: 0.001))
    }

    @Test
    func widgetShapePlacementOfCroppedContentFitsLayoutSize() {
        var layout = layout(.topLeft)
        layout.size = 40
        var shape = WidgetShape(contentRegion: CGRect(x: 0, y: 0, width: 960, height: 540))
        shape.crop(SettingsWidgetLayoutCrop(x: 0.25, y: 0, width: 0.5, height: 1), false)
        #expect(shape.placement(layout, streamSize).rect == CGRect(x: 192, y: 216, width: 384, height: 432))
    }

    @Test
    func coreImageCropKeepsCroppedContentAtOrigin() {
        let image = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 400, height: 200))
        let cropped = image.cropped(SettingsWidgetLayoutCrop(x: 0.1, y: 0.5, width: 0.5, height: 0.25), false)
        #expect(cropped.extent == CGRect(x: 0, y: 0, width: 200, height: 50))
    }

    @Test
    func coreImageFullCropKeepsImage() {
        let image = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 400, height: 200))
        #expect(image.cropped(SettingsWidgetLayoutCrop(), false).extent == image.extent)
    }
}
