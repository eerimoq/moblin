import CoreGraphics
import Foundation
@testable import Moblin
import Testing

private let canvasSize = CGSize(width: 1920, height: 1080)

private func makeLayout(_ alignment: SettingsAlignment) -> SettingsWidgetLayout {
    var layout = SettingsWidgetLayout()
    layout.alignment = alignment
    return layout
}

private func isEqual(_ actual: CGPoint, _ expected: CGPoint) -> Bool {
    areEqual([actual.x, actual.y], [expected.x, expected.y], epsilon: 0.001)
}

private func isEqualLayout(_ actual: SettingsWidgetLayout, _ expected: SettingsWidgetLayout) -> Bool {
    actual.alignment == expected.alignment
        && areEqual(
            [
                actual.x,
                actual.y,
                actual.size,
                actual.crop.x,
                actual.crop.y,
                actual.crop.width,
                actual.crop.height,
            ],
            [
                expected.x,
                expected.y,
                expected.size,
                expected.crop.x,
                expected.crop.y,
                expected.crop.width,
                expected.crop.height,
            ],
            epsilon: 0.001
        )
}

struct VideoSourceSizeCase: CustomTestStringConvertible {
    let testDescription: String
    let size: CGSize
    var rotation: Double = 0
    let expected: CGSize
}

struct SceneEditorGeometrySuite {
    @Test(arguments: [
        VideoSourceSizeCase(testDescription: "Same aspect ratio as canvas",
                            size: CGSize(width: 3840, height: 2160),
                            expected: CGSize(width: 960, height: 540)),
        VideoSourceSizeCase(testDescription: "Narrow window is limited by height",
                            size: CGSize(width: 800, height: 1200),
                            expected: CGSize(width: 360, height: 540)),
        VideoSourceSizeCase(testDescription: "Wide window is limited by width",
                            size: CGSize(width: 2000, height: 500),
                            expected: CGSize(width: 960, height: 240)),
        VideoSourceSizeCase(testDescription: "Quarter turn swaps width and height",
                            size: CGSize(width: 2000, height: 500),
                            rotation: 90,
                            expected: CGSize(width: 135, height: 540)),
        VideoSourceSizeCase(testDescription: "Quarter turn of canvas sized source is portrait",
                            size: CGSize(width: 1920, height: 1080),
                            rotation: 90,
                            expected: CGSize(width: 303.75, height: 540)),
    ])
    func videoSourceSizeFitsLayout(testCase: VideoSourceSizeCase) {
        var layout = SettingsWidgetLayout()
        layout.size = 50
        #expect(sceneEditorVideoSourceSize(testCase.size, testCase.rotation, layout, canvasSize) == testCase
            .expected)
    }

    @Test(arguments: [SettingsAlignment.topLeft, .topRight, .bottomLeft, .bottomRight])
    func layoutPositionMatchesRect(alignment: SettingsAlignment) {
        let rects = [
            CGRect(x: 500, y: 300, width: 400, height: 300),
            CGRect(x: 0, y: 780, width: 400, height: 300),
            CGRect(x: 1520, y: 0, width: 400, height: 300),
        ]
        for rect in rects {
            let layout = sceneEditorLayout(makeLayout(alignment), rect, canvasSize)
            #expect(layout.alignment == alignment)
            #expect(isEqual(layoutPosition(layout, rect.size, canvasSize), rect.origin))
            #expect((0 ... 100).contains(layout.x))
            #expect((0 ... 100).contains(layout.y))
        }
    }

    @Test
    func moveKeepsAlignment() {
        let rect = CGRect(x: 1500, y: 780, width: 400, height: 300)
        let layout = sceneEditorLayout(makeLayout(.topLeft), rect, canvasSize)
        #expect(layout.alignment == .topLeft)
        #expect(isEqual(layoutPosition(layout, rect.size, canvasSize), rect.origin))
    }

    @Test(arguments: SettingsAlignment.allCases)
    func moveMatchesRect(alignment: SettingsAlignment) {
        let rect = CGRect(x: 100, y: 200, width: 400, height: 300)
        let layout = sceneEditorLayout(makeLayout(alignment), rect, canvasSize)
        #expect(layout.alignment == alignment)
        #expect(isEqual(layoutPosition(layout, rect.size, canvasSize), rect.origin))
    }

    @Test
    func moveToCenterGivesZeroCenterOffset() {
        let rect = CGRect(x: 760, y: 390, width: 400, height: 300)
        let layout = sceneEditorLayout(makeLayout(.center), rect, canvasSize)
        #expect(layout.x == 0)
        #expect(layout.y == 0)
    }

    @Test
    func moveRightAndDownGivesPositiveCenterOffset() {
        let rect = CGRect(x: 952, y: 498, width: 400, height: 300)
        let layout = sceneEditorLayout(makeLayout(.center), rect, canvasSize)
        #expect(isEqual(CGPoint(x: layout.x, y: layout.y), CGPoint(x: 10, y: 10)))
    }

    @Test(arguments: SettingsAlignment.allCases)
    func alignCenteredWidgetKeepsPosition(alignment: SettingsAlignment) {
        let rect = CGRect(x: 760, y: 390, width: 400, height: 300)
        let layout = sceneEditorLayout(makeLayout(.topLeft), rect, canvasSize)
        let aligned = sceneEditorAlignedLayout(layout, alignment, rect.size, canvasSize)
        #expect(aligned.alignment == alignment)
        #expect(aligned.size == layout.size)
        #expect(isEqual(layoutPosition(aligned, rect.size, canvasSize), rect.origin))
    }

    @Test(arguments: SettingsAlignment.allCases)
    func alignOffCenterWidgetKeepsPosition(alignment: SettingsAlignment) {
        let rect = CGRect(x: 100, y: 150, width: 400, height: 300)
        let layout = sceneEditorLayout(makeLayout(.bottomRight), rect, canvasSize)
        let aligned = sceneEditorAlignedLayout(layout, alignment, rect.size, canvasSize)
        #expect(aligned.alignment == alignment)
        #expect(isEqual(layoutPosition(aligned, rect.size, canvasSize), rect.origin))
    }

    @Test(arguments: SettingsAlignment.allCases)
    func alignFromCenterKeepsPosition(alignment: SettingsAlignment) {
        let rect = CGRect(x: 100, y: 150, width: 400, height: 300)
        let layout = sceneEditorLayout(makeLayout(.center), rect, canvasSize)
        let aligned = sceneEditorAlignedLayout(layout, alignment, rect.size, canvasSize)
        #expect(isEqual(layoutPosition(aligned, rect.size, canvasSize), rect.origin))
    }

    @Test(arguments: [SettingsAlignment.topLeft, .topRight, .bottomLeft, .bottomRight])
    func alignCornerWidgetKeepsPosition(alignment: SettingsAlignment) {
        for size in [CGSize(width: 400, height: 300), .zero] {
            let rect = CGRect(origin: CGPoint(x: 100, y: 150), size: size)
            let layout = sceneEditorLayout(makeLayout(.bottomRight), rect, canvasSize)
            let aligned = sceneEditorAlignedLayout(layout, alignment, size, canvasSize)
            #expect(isEqual(layoutPosition(aligned, size, canvasSize), rect.origin))
        }
    }

    @Test(arguments: SettingsAlignment.allCases)
    func resizeKeepsAlignedPoint(alignment: SettingsAlignment) {
        let rect = CGRect(x: 500, y: 300, width: 400, height: 300)
        let fixed = sceneEditorFixedPoint(rect, alignment, alignment)
        let resized = sceneEditorResizedRect(rect, fixed, 1.5)
        #expect(isEqual(sceneEditorFixedPoint(resized, alignment, alignment), fixed))
        #expect(resized.size == CGSize(width: 600, height: 450))
    }

    @Test(arguments: [
        (SettingsAlignment.topLeft, SettingsAlignment.bottomRight, CGPoint(x: 900, y: 600)),
        (.topLeft, .topRight, CGPoint(x: 900, y: 300)),
        (.bottomRight, .topLeft, CGPoint(x: 500, y: 300)),
        (.topCenter, .bottomRight, CGPoint(x: 700, y: 600)),
        (.leftCenter, .bottomRight, CGPoint(x: 900, y: 450)),
        (.center, .topLeft, CGPoint(x: 700, y: 450)),
    ])
    func resizeFixedPointIsOppositeHandleUnlessCentered(alignment: SettingsAlignment,
                                                        anchor: SettingsAlignment,
                                                        expected: CGPoint)
    {
        let rect = CGRect(x: 500, y: 300, width: 400, height: 300)
        #expect(sceneEditorFixedPoint(rect, alignment, anchor) == expected)
    }

    @Test(arguments: [SettingsAlignment.topLeft, .topRight, .bottomLeft, .bottomRight])
    func resizeFromAnyCornerKeepsOppositeCorner(anchor: SettingsAlignment) {
        let rect = CGRect(x: 500, y: 300, width: 400, height: 300)
        let fixed = sceneEditorFixedPoint(rect, .topLeft, anchor)
        let resized = sceneEditorResizedRect(rect, fixed, 0.5)
        let layout = sceneEditorLayout(makeLayout(.topLeft), resized, canvasSize)
        let position = layoutPosition(layout, resized.size, canvasSize)
        let moved = CGRect(origin: position, size: resized.size)
        #expect(isEqual(sceneEditorFixedPoint(moved, .topLeft, anchor), fixed))
    }

    @Test(arguments: SettingsAlignment.allCases)
    func resizeWidthAndHeightKeepsAlignedPoint(alignment: SettingsAlignment) {
        let rect = CGRect(x: 500, y: 300, width: 400, height: 300)
        let fixed = sceneEditorFixedPoint(rect, alignment, alignment)
        let resized = sceneEditorResizedRect(rect, fixed, 1.5, 0.5)
        #expect(isEqual(sceneEditorFixedPoint(resized, alignment, alignment), fixed))
        #expect(resized.size == CGSize(width: 600, height: 150))
    }

    @Test(arguments: [
        (1100.0, 1.5),
        (700, 0.5),
        (5000, 2),
        (300, 0.25),
    ])
    func resizeAxisFactorFollowsHandleWithinLimits(current: Double, expected: Double) {
        #expect(sceneEditorResizeAxis(900, current, 500, [500, 900], 0.25 ... 2, 1, []).factor == expected)
    }

    @Test
    func resizeAxisSnapsEdgeToTarget() {
        let resize = sceneEditorResizeAxis(900, 1103, 500, [500, 900], 0.25 ... 2, 10, [1100])
        #expect(resize.factor == 1.5)
        #expect(resize.guide == 1100)
    }

    @Test
    func handleIsOppositeAlignedCorner() {
        let rect = CGRect(x: 500, y: 300, width: 400, height: 300)
        #expect(sceneEditorHandlePoint(rect, .topLeft) == CGPoint(x: 900, y: 600))
        #expect(sceneEditorHandlePoint(rect, .topRight) == CGPoint(x: 500, y: 600))
        #expect(sceneEditorHandlePoint(rect, .bottomLeft) == CGPoint(x: 900, y: 300))
        #expect(sceneEditorHandlePoint(rect, .bottomRight) == CGPoint(x: 500, y: 300))
        #expect(sceneEditorHandlePoint(rect, .center) == CGPoint(x: 900, y: 600))
    }

    @Test(arguments: [
        (-300.0, 400.0, -300.0),
        (-500, 400, -400),
        (1800, 400, 1800),
        (2500, 400, 1920),
        (300, 2000, 300),
    ])
    func snapAxisKeepsWidgetTouchingCanvas(position: Double, length: Double, expected: Double) {
        #expect(sceneEditorSnapAxis(position, length, 1920, 10, []).position == expected)
    }

    @Test(arguments: [SettingsAlignment.topLeft, .topRight, .bottomLeft, .bottomRight])
    func snapAxisBoundsMatchLayoutBounds(alignment: SettingsAlignment) {
        let size = CGSize(width: 400, height: 300)
        for position in [CGPoint(x: -1000, y: -1000), CGPoint(x: 3000, y: 3000)] {
            let x = sceneEditorSnapAxis(position.x, size.width, 1920, 10, [])
            let y = sceneEditorSnapAxis(position.y, size.height, 1080, 10, [])
            let rect = CGRect(origin: CGPoint(x: x.position, y: y.position), size: size)
            let layout = sceneEditorLayout(makeLayout(alignment), rect, canvasSize)
            #expect((-100 ... 100).contains(layout.x))
            #expect((-100 ... 100).contains(layout.y))
        }
    }

    @Test
    func snapAxisSnapsToEdgesAndCenter() {
        #expect(sceneEditorSnapAxis(-5, 400, 1920, 10, []).position == 0)
        #expect(sceneEditorSnapAxis(1525, 400, 1920, 10, []).position == 1520)
        let center = sceneEditorSnapAxis(765, 400, 1920, 10, [])
        #expect(center.position == 760)
        #expect(center.guide == 960)
        let unsized = sceneEditorSnapAxis(955, 0, 1920, 10, [])
        #expect(unsized.position == 960)
        #expect(unsized.guide == 960)
    }

    @Test
    func snapAxisSnapsToOtherWidgets() {
        let snap = sceneEditorSnapAxis(1003, 400, 1920, 10, [1000])
        #expect(snap.position == 1000)
        #expect(snap.guide == 1000)
    }

    @Test
    func tapSelectsTopWidget() {
        let small = UUID()
        let big = UUID()
        #expect(sceneEditorTapSelection([small, big], nil, false) == small)
        #expect(sceneEditorTapSelection([small, big], big, false) == small)
        #expect(sceneEditorTapSelection([], big, false) == nil)
    }

    @Test
    func tapOnSelectedInFrontDeselects() {
        let small = UUID()
        let big = UUID()
        #expect(sceneEditorTapSelection([small, big], small, false) == nil)
        #expect(sceneEditorTapSelection([big], big, false) == nil)
    }

    @Test
    func tapAtSameLocationCycles() {
        let small = UUID()
        let medium = UUID()
        let big = UUID()
        let hits = [small, medium, big]
        #expect(sceneEditorTapSelection(hits, small, true) == medium)
        #expect(sceneEditorTapSelection(hits, medium, true) == big)
        #expect(sceneEditorTapSelection(hits, big, true) == nil)
        #expect(sceneEditorTapSelection(hits, nil, true) == small)
    }

    private static let uncroppedRect = CGRect(x: 480, y: 270, width: 960, height: 540)
    private static let croppedRect = CGRect(x: 720, y: 270, width: 480, height: 540)

    @Test
    func uncroppedRectContainsCroppedRectAtCrop() {
        let crop = SettingsWidgetLayoutCrop(x: 0.25, y: 0.5, width: 0.5, height: 0.25)
        #expect(sceneEditorUncroppedRect(CGRect(x: 200, y: 150, width: 200, height: 50), crop)
            == CGRect(x: 100, y: 50, width: 400, height: 200))
    }

    @Test(arguments: SettingsAlignment.allCases)
    func croppedLayoutKeepsRemainingContentInPlace(alignment: SettingsAlignment) {
        let layout = sceneEditorCroppedLayout(makeLayout(alignment),
                                              Self.croppedRect,
                                              Self.uncroppedRect,
                                              canvasSize)
        #expect(isEqual(layoutPosition(layout, Self.croppedRect.size, canvasSize), Self.croppedRect.origin))
    }

    @Test
    func croppedLayoutKeepsContentScale() {
        let layout = sceneEditorCroppedLayout(makeLayout(.topLeft),
                                              Self.croppedRect,
                                              Self.uncroppedRect,
                                              canvasSize)
        #expect(layoutScale(layout, CGSize(width: 480, height: 540), canvasSize) == 1)
    }

    @Test
    func croppedLayoutCropIsFractionOfUncroppedRect() {
        let layout = sceneEditorCroppedLayout(makeLayout(.topLeft),
                                              Self.croppedRect,
                                              Self.uncroppedRect,
                                              canvasSize)
        #expect(layout.crop == SettingsWidgetLayoutCrop(x: 0.25, y: 0, width: 0.5, height: 1))
    }

    @Test(arguments: SettingsAlignment.allCases)
    func uncroppingRestoresLayout(alignment: SettingsAlignment) {
        var original = makeLayout(alignment)
        original.size = 50
        original = sceneEditorLayout(original, Self.uncroppedRect, canvasSize)
        let cropped = sceneEditorCroppedLayout(original, Self.croppedRect, Self.uncroppedRect, canvasSize)
        #expect(isEqualLayout(
            sceneEditorCroppedLayout(cropped, Self.uncroppedRect, Self.uncroppedRect, canvasSize),
            original
        ))
    }

    @Test
    func croppedLayoutLargerThanCanvasIsScaledDownToFullSize() {
        let rect = CGRect(x: 0, y: 0, width: 3840, height: 1080)
        let layout = sceneEditorCroppedLayout(makeLayout(.topLeft), rect, rect, canvasSize)
        #expect(layout.size == 100)
    }

    @Test(arguments: [
        (SceneEditorEdge.left, 480.0 ... 1152.0),
        (.right, 768 ... 1440),
        (.top, 270 ... 783),
        (.bottom, 297 ... 810),
    ])
    func cropEdgeStaysInsideUncroppedRectWithMinimumSize(
        edge: SceneEditorEdge,
        expected: ClosedRange<Double>
    ) {
        #expect(sceneEditorCropEdgeRange(Self.croppedRect, Self.uncroppedRect, canvasSize, edge) == expected)
    }

    @Test
    func cropEdgeDoesNotMakeWidgetLargerThanCanvas() {
        let rect = CGRect(x: 0, y: 0, width: 1000, height: 540)
        let uncroppedRect = CGRect(x: -1000, y: 0, width: 4000, height: 540)
        #expect(sceneEditorCropEdgeRange(rect, uncroppedRect, canvasSize, .right) == 200 ... 1920)
    }

    @Test(arguments: [
        (SceneEditorEdge.left, CGRect(x: 800, y: 270, width: 400, height: 540)),
        (.right, CGRect(x: 720, y: 270, width: 80, height: 540)),
        (.top, CGRect(x: 720, y: 800, width: 480, height: 10)),
        (.bottom, CGRect(x: 720, y: 270, width: 480, height: 530)),
    ])
    func croppedRectMovesOnlyDraggedEdge(edge: SceneEditorEdge, expected: CGRect) {
        #expect(sceneEditorCroppedRect(Self.croppedRect, edge, 800) == expected)
    }

    @Test
    func cropEdgeSnapsToCloseTarget() {
        let snap = sceneEditorSnapEdge(957, 480 ... 1152, 4, [100, 960])
        #expect(snap.position == 960)
        #expect(snap.guide == 960)
    }

    @Test
    func cropEdgeDoesNotSnapToTargetOutsideRange() {
        let snap = sceneEditorSnapEdge(1151, 480 ... 1152, 4, [1153])
        #expect(snap.position == 1151)
        #expect(snap.guide == nil)
    }

    @Test
    func cropEdgeIsClampedToRange() {
        #expect(sceneEditorSnapEdge(2000, 480 ... 1152, 4, []).position == 1152)
    }

    @Test(arguments: [
        (SettingsWidgetLayoutCrop(), [SceneEditorEdge]()),
        (SettingsWidgetLayoutCrop(x: 0.1, y: 0, width: 0.9, height: 1), [.left]),
        (SettingsWidgetLayoutCrop(x: 0, y: 0, width: 0.9, height: 1), [.right]),
        (SettingsWidgetLayoutCrop(x: 0, y: 0.1, width: 1, height: 0.9), [.top]),
        (SettingsWidgetLayoutCrop(x: 0, y: 0, width: 1, height: 0.9), [.bottom]),
        (SettingsWidgetLayoutCrop(x: 0.1, y: 0.1, width: 0.8, height: 0.8), [.left, .right, .top, .bottom]),
    ])
    func croppedEdgesAreEdgesInsideContent(crop: SettingsWidgetLayoutCrop, expected: [SceneEditorEdge]) {
        #expect(sceneEditorCroppedEdges(crop) == expected)
    }
}
