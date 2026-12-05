import CoreGraphics
import Foundation

struct SceneEditorSnap {
    var position: Double
    var guide: Double?
}

func sceneEditorSnapAxis(_ position: Double,
                         _ length: Double,
                         _ total: Double,
                         _ threshold: Double,
                         _ targets: [Double]) -> SceneEditorSnap
{
    let positions = -length ... total
    let position = position.clamped(to: positions)
    var candidates = [
        SceneEditorSnap(position: 0),
        SceneEditorSnap(position: total - length),
        SceneEditorSnap(position: (total - length) / 2, guide: total / 2),
    ]
    for target in targets {
        for anchor in [0, length / 2, length] {
            candidates.append(SceneEditorSnap(position: target - anchor, guide: target))
        }
    }
    let closest = candidates
        .filter { positions.contains($0.position) }
        .min { abs($0.position - position) < abs($1.position - position) }
    if let closest, abs(closest.position - position) < threshold {
        return closest
    }
    return SceneEditorSnap(position: position)
}

struct SceneEditorResizeSnap {
    let factor: Double
    let distance: Double
    let guide: Double
}

func sceneEditorSnapResizeAxis(_ edges: [Double],
                               _ fixed: Double,
                               _ factor: Double,
                               _ factors: ClosedRange<Double>,
                               _ threshold: Double,
                               _ targets: [Double]) -> SceneEditorResizeSnap?
{
    var closest: SceneEditorResizeSnap?
    for edge in edges where abs(edge - fixed) > 1 {
        for target in targets {
            let snapFactor = (target - fixed) / (edge - fixed)
            let distance = abs(snapFactor - factor)
            if distance < threshold,
               factors.contains(snapFactor),
               distance < (closest?.distance ?? .infinity) - 1e-9
            {
                closest = SceneEditorResizeSnap(factor: snapFactor, distance: distance, guide: target)
            }
        }
    }
    return closest
}

struct SceneEditorAxisResize {
    var factor: Double
    var guide: Double?
}

func sceneEditorResizeAxis(_ start: Double,
                           _ current: Double,
                           _ fixed: Double,
                           _ edges: [Double],
                           _ factors: ClosedRange<Double>,
                           _ threshold: Double,
                           _ targets: [Double]) -> SceneEditorAxisResize
{
    let startDistance = abs(start - fixed)
    guard startDistance > 1 else {
        return SceneEditorAxisResize(factor: 1)
    }
    let factor = ((current - fixed) / (start - fixed)).clamped(to: factors)
    guard let snap = sceneEditorSnapResizeAxis(edges,
                                               fixed,
                                               factor,
                                               factors,
                                               threshold / startDistance,
                                               targets)
    else {
        return SceneEditorAxisResize(factor: factor)
    }
    return SceneEditorAxisResize(factor: snap.factor, guide: snap.guide)
}

func sceneEditorHandlePoint(_ rect: CGRect, _ alignment: SettingsAlignment) -> CGPoint {
    CGPoint(x: alignment.mirrorPositionHorizontally() ? rect.minX : rect.maxX,
            y: alignment.mirrorPositionVertically() ? rect.minY : rect.maxY)
}

func sceneEditorFixedPoint(_ rect: CGRect,
                           _ alignment: SettingsAlignment,
                           _ anchor: SettingsAlignment) -> CGPoint
{
    CGPoint(x: alignment.isHorizontalCenter() ? rect.midX : anchor.isLeft() ? rect.minX : rect.maxX,
            y: alignment.isVerticalCenter() ? rect.midY : anchor.isTop() ? rect.minY : rect.maxY)
}

func sceneEditorResizedRect(_ rect: CGRect, _ fixed: CGPoint, _ factor: Double) -> CGRect {
    sceneEditorResizedRect(rect, fixed, factor, factor)
}

func sceneEditorResizedRect(_ rect: CGRect,
                            _ fixed: CGPoint,
                            _ factorX: Double,
                            _ factorY: Double) -> CGRect
{
    CGRect(x: fixed.x + (rect.minX - fixed.x) * factorX,
           y: fixed.y + (rect.minY - fixed.y) * factorY,
           width: rect.width * factorX,
           height: rect.height * factorY)
}

enum SceneEditorEdge: CaseIterable {
    case left
    case right
    case top
    case bottom

    func isHorizontal() -> Bool {
        self == .left || self == .right
    }
}

func sceneEditorEdgePoint(_ rect: CGRect, _ edge: SceneEditorEdge) -> CGPoint {
    switch edge {
    case .left:
        CGPoint(x: rect.minX, y: rect.midY)
    case .right:
        CGPoint(x: rect.maxX, y: rect.midY)
    case .top:
        CGPoint(x: rect.midX, y: rect.minY)
    case .bottom:
        CGPoint(x: rect.midX, y: rect.maxY)
    }
}

func sceneEditorEdgeLine(_ rect: CGRect, _ edge: SceneEditorEdge) -> (CGPoint, CGPoint) {
    switch edge {
    case .left:
        (CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.minX, y: rect.maxY))
    case .right:
        (CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.maxY))
    case .top:
        (CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY))
    case .bottom:
        (CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY))
    }
}

func sceneEditorCroppedEdges(_ crop: SettingsWidgetLayoutCrop) -> [SceneEditorEdge] {
    SceneEditorEdge.allCases.filter { edge in
        switch edge {
        case .left:
            crop.x > 0.0001
        case .right:
            crop.x + crop.width < 0.9999
        case .top:
            crop.y > 0.0001
        case .bottom:
            crop.y + crop.height < 0.9999
        }
    }
}

func sceneEditorUncroppedRect(_ rect: CGRect, _ crop: SettingsWidgetLayoutCrop) -> CGRect {
    let width = rect.width / crop.width
    let height = rect.height / crop.height
    return CGRect(x: rect.minX - crop.x * width, y: rect.minY - crop.y * height, width: width, height: height)
}

func sceneEditorCropEdgeRange(_ rect: CGRect,
                              _ uncroppedRect: CGRect,
                              _ canvasSize: CGSize,
                              _ edge: SceneEditorEdge) -> ClosedRange<Double>
{
    let minimumWidth = min(0.05 * uncroppedRect.width, rect.width)
    let minimumHeight = min(0.05 * uncroppedRect.height, rect.height)
    let limits: (Double, Double) = switch edge {
    case .left:
        (max(uncroppedRect.minX, rect.maxX - canvasSize.width), rect.maxX - minimumWidth)
    case .right:
        (rect.minX + minimumWidth, min(uncroppedRect.maxX, rect.minX + canvasSize.width))
    case .top:
        (max(uncroppedRect.minY, rect.maxY - canvasSize.height), rect.maxY - minimumHeight)
    case .bottom:
        (rect.minY + minimumHeight, min(uncroppedRect.maxY, rect.minY + canvasSize.height))
    }
    return min(limits.0, limits.1) ... max(limits.0, limits.1)
}

func sceneEditorSnapEdge(_ position: Double,
                         _ positions: ClosedRange<Double>,
                         _ threshold: Double,
                         _ targets: [Double]) -> SceneEditorSnap
{
    let position = position.clamped(to: positions)
    let closest = targets
        .filter { positions.contains($0) }
        .min { abs($0 - position) < abs($1 - position) }
    if let closest, abs(closest - position) < threshold {
        return SceneEditorSnap(position: closest, guide: closest)
    }
    return SceneEditorSnap(position: position)
}

func sceneEditorCroppedRect(_ rect: CGRect, _ edge: SceneEditorEdge, _ position: Double) -> CGRect {
    switch edge {
    case .left:
        CGRect(x: position, y: rect.minY, width: rect.maxX - position, height: rect.height)
    case .right:
        CGRect(x: rect.minX, y: rect.minY, width: position - rect.minX, height: rect.height)
    case .top:
        CGRect(x: rect.minX, y: position, width: rect.width, height: rect.maxY - position)
    case .bottom:
        CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: position - rect.minY)
    }
}

private func layoutOffsetFromPosition(_ position: Double,
                                      _ size: Double,
                                      _ streamSize: Double,
                                      _ isCenter: Bool,
                                      _ isNear: Bool) -> Double
{
    if isCenter {
        (position + size / 2 - streamSize / 2) * 100 / streamSize
    } else if isNear {
        position * 100 / streamSize
    } else {
        (streamSize - position - size) * 100 / streamSize
    }
}

func sceneEditorLayout(_ layout: SettingsWidgetLayout,
                       _ rect: CGRect,
                       _ canvasSize: CGSize) -> SettingsWidgetLayout
{
    var layout = layout
    let alignment = layout.alignment
    layout.x = layoutOffsetFromPosition(rect.minX,
                                        rect.width,
                                        canvasSize.width,
                                        alignment.isHorizontalCenter(),
                                        alignment.isLeft())
    layout.y = layoutOffsetFromPosition(rect.minY,
                                        rect.height,
                                        canvasSize.height,
                                        alignment.isVerticalCenter(),
                                        alignment.isTop())
    return layout
}

func sceneEditorCroppedLayout(_ layout: SettingsWidgetLayout,
                              _ rect: CGRect,
                              _ uncroppedRect: CGRect,
                              _ canvasSize: CGSize) -> SettingsWidgetLayout
{
    var layout = layout
    let x = ((rect.minX - uncroppedRect.minX) / uncroppedRect.width).clamped(to: 0 ... 1)
    let y = ((rect.minY - uncroppedRect.minY) / uncroppedRect.height).clamped(to: 0 ... 1)
    layout.crop = SettingsWidgetLayoutCrop(x: x,
                                           y: y,
                                           width: min(rect.width / uncroppedRect.width, 1 - x),
                                           height: min(rect.height / uncroppedRect.height, 1 - y))
    let size = 100 * max(rect.width / canvasSize.width, rect.height / canvasSize.height)
    layout.size = size.clamped(to: 1 ... 100)
    let fixed = sceneEditorFixedPoint(rect, layout.alignment, layout.alignment)
    return sceneEditorLayout(layout, sceneEditorResizedRect(rect, fixed, layout.size / size), canvasSize)
}

func sceneEditorAlignedLayout(_ layout: SettingsWidgetLayout,
                              _ alignment: SettingsAlignment,
                              _ size: CGSize,
                              _ canvasSize: CGSize) -> SettingsWidgetLayout
{
    let rect = CGRect(origin: layoutPosition(layout, size, canvasSize), size: size)
    var layout = layout
    layout.alignment = alignment
    return sceneEditorLayout(layout, rect, canvasSize)
}

func sceneEditorVideoSourceSize(_ size: CGSize,
                                _ rotation: Double,
                                _ layout: SettingsWidgetLayout,
                                _ canvasSize: CGSize) -> CGSize
{
    var shape = WidgetShape(contentRegion: CGRect(origin: .zero, size: size))
    shape.rotation = rotation
    return shape.unsnappedSize(layout, canvasSize)
}

func sceneEditorTapSelection(_ hitIds: [UUID], _ selectedId: UUID?, _ sameLocation: Bool) -> UUID? {
    guard let index = hitIds.firstIndex(where: { $0 == selectedId }) else {
        return hitIds.first
    }
    if sameLocation {
        return index + 1 < hitIds.count ? hitIds[index + 1] : nil
    } else {
        return index == 0 ? nil : hitIds.first
    }
}
