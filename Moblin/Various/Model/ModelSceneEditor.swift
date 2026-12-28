import Foundation
import ImageIO

struct WidgetOutline: Identifiable {
    var id: UUID {
        sceneWidget.id
    }

    let scene: SettingsScene
    let sceneWidget: SettingsSceneWidget
    let widget: SettingsWidget
    let parentSceneWidgetId: UUID?
    let rect: CGRect
    let alignment: SettingsAlignment
    let sized: Bool
    let inScene: Bool
    let enabled: Bool
    let front: Bool
}

struct SceneEditorUndo {
    let sceneWidget: SettingsSceneWidget
    let layout: SettingsWidgetLayout
}

@MainActor
class SceneEditor: ObservableObject {
    @Published var sceneId: UUID?
    @Published var undos: [SceneEditorUndo] = []
    var layoutChangeUndo: SceneEditorUndo?
    @Published var enabled = false
    @Published var outlines: [WidgetOutline] = []
    @Published var canvasSize: CGSize = .init(width: 1920, height: 1080)
    var imageSizes: [UUID: CGSize?] = [:]
    var videoSourceSizes: [UUID: CGSize] = [:]
}

extension Model {
    func sceneEditorResetScene() {
        sceneEditor.sceneId = database.sceneEditorSwitchToScene ? nil : getSelectedScene()?.id
    }

    func sceneEditorPresentationChanged() {
        sceneEditorResetScene()
        sceneEditor.undos = []
        media.setShowCameraPreview(updateShowCameraPreview())
        setSceneEditorWidgetOutlinesEnabled(presentingSceneEditor)
        updateWidgetOutlines()
    }

    func sceneEditorScene() -> SettingsScene? {
        if let sceneId = sceneEditor.sceneId, let scene = database.findScene(id: sceneId) {
            return scene
        }
        return getSelectedScene()
    }

    func sceneEditorIsSceneLive(scene: SettingsScene) -> Bool {
        scene === getSelectedScene()
    }

    func sceneEditorSelectScene(id: UUID) {
        guard let scene = database.findScene(id: id) else {
            return
        }
        if scene !== sceneEditorScene() {
            sceneEditor.undos = []
        }
        if scene.enabled, database.sceneEditorSwitchToScene {
            sceneEditor.sceneId = nil
            selectScene(id: id)
        } else {
            sceneEditor.sceneId = id
        }
        updateWidgetOutlines()
    }

    func sceneEditorSwitchToSceneChanged() {
        guard let scene = sceneEditorScene() else {
            return
        }
        sceneEditorSelectScene(id: scene.id)
    }

    func sceneEditorToggleSceneEnabled(scene: SettingsScene) {
        scene.enabled.toggle()
        scenesChanged()
        sceneEditorSelectScene(id: scene.id)
    }

    func sceneEditorLayoutChangeStarted(sceneWidget: SettingsSceneWidget) {
        sceneEditor.layoutChangeUndo = SceneEditorUndo(sceneWidget: sceneWidget, layout: sceneWidget.layout)
    }

    func sceneEditorLayoutChangeEnded() {
        guard let undo = sceneEditor.layoutChangeUndo else {
            return
        }
        sceneEditor.layoutChangeUndo = nil
        guard undo.sceneWidget.layout != undo.layout else {
            return
        }
        sceneEditor.undos.append(undo)
        if sceneEditor.undos.count > 50 {
            sceneEditor.undos.removeFirst()
        }
    }

    func sceneEditorUndo() {
        guard let undo = sceneEditor.undos.popLast() else {
            return
        }
        undo.sceneWidget.layout = undo.layout
        sceneUpdated()
    }

    func sceneEditorMoveWidget(sceneWidget: SettingsSceneWidget, rect: CGRect) {
        sceneWidget.layout = sceneEditorLayout(sceneWidget.layout, rect, sceneEditor.canvasSize)
        sceneUpdatedThrottled()
    }

    func sceneEditorSetWidgetAlignment(sceneWidget: SettingsSceneWidget,
                                       size: CGSize,
                                       alignment: SettingsAlignment)
    {
        sceneEditorLayoutChangeStarted(sceneWidget: sceneWidget)
        sceneWidget.layout = sceneEditorAlignedLayout(sceneWidget.layout,
                                                      alignment,
                                                      size,
                                                      sceneEditor.canvasSize)
        sceneEditorLayoutChangeEnded()
        sceneUpdated()
    }

    func sceneEditorResizeWidget(sceneWidget: SettingsSceneWidget, size: Double, rect: CGRect) {
        var layout = sceneEditorLayout(sceneWidget.layout, rect, sceneEditor.canvasSize)
        layout.size = size.clamped(to: 1 ... 100)
        sceneWidget.layout = layout
        sceneUpdatedThrottled()
    }

    func sceneEditorResizeWidgetWidthAndHeight(sceneWidget: SettingsSceneWidget, rect: CGRect) {
        let canvasSize = sceneEditor.canvasSize
        var layout = sceneEditorLayout(sceneWidget.layout, rect, canvasSize)
        layout.width = (100 * rect.width / layout.crop.width / canvasSize.width)
            .clamped(to: widgetLayoutWidthAndHeightRange)
        layout.height = (100 * rect.height / layout.crop.height / canvasSize.height)
            .clamped(to: widgetLayoutWidthAndHeightRange)
        sceneWidget.layout = layout
        sceneUpdatedThrottled()
    }

    func sceneEditorCropWidget(sceneWidget: SettingsSceneWidget, rect: CGRect, uncroppedRect: CGRect) {
        sceneWidget.layout = sceneEditorCroppedLayout(sceneWidget.layout,
                                                      rect,
                                                      uncroppedRect,
                                                      sceneEditor.canvasSize)
        sceneUpdatedThrottled()
    }

    func sceneEditorToggleWidgetEnabled(widget: SettingsWidget) {
        widget.enabled.toggle()
        reloadSpeechToText()
        sceneUpdated(attachCamera: isCaptureDeviceWidget(widget: widget))
    }

    func sceneEditorRemoveWidget(scene: SettingsScene, sceneWidget: SettingsSceneWidget) {
        var attachCamera = false
        if isSceneShownInSelectedScene(scene: scene), let widget = findWidget(id: sceneWidget.widgetId) {
            attachCamera = isCaptureDeviceWidget(widget: widget)
        }
        scene.widgets.removeAll(where: { $0.id == sceneWidget.id })
        sceneUpdated(attachCamera: attachCamera)
        sceneSettingsPanelSceneId += 1
    }

    private func sceneEditorDrawOrderTargetIndex(scene: SettingsScene,
                                                 sceneWidget: SettingsSceneWidget,
                                                 up: Bool) -> Int?
    {
        guard let index = scene.widgets.firstIndex(where: { $0.id == sceneWidget.id }) else {
            return nil
        }
        let step = up ? 1 : -1
        var newIndex = index + step
        while scene.widgets.indices.contains(newIndex),
              !hasSceneEditorOutline(widgetId: scene.widgets[newIndex].widgetId)
        {
            newIndex += step
        }
        guard scene.widgets.indices.contains(newIndex) else {
            return nil
        }
        return newIndex
    }

    private func hasSceneEditorOutline(widgetId: UUID) -> Bool {
        guard let widget = findWidget(id: widgetId) else {
            return false
        }
        return widget.type == .scene || widget.hasPosition()
    }

    func sceneEditorCanMoveWidgetInDrawOrder(scene: SettingsScene,
                                             sceneWidget: SettingsSceneWidget,
                                             up: Bool) -> Bool
    {
        sceneEditorDrawOrderTargetIndex(scene: scene, sceneWidget: sceneWidget, up: up) != nil
    }

    func sceneEditorMoveWidgetInDrawOrder(scene: SettingsScene, sceneWidget: SettingsSceneWidget, up: Bool) {
        guard let index = scene.widgets.firstIndex(where: { $0.id == sceneWidget.id }),
              let newIndex = sceneEditorDrawOrderTargetIndex(scene: scene, sceneWidget: sceneWidget, up: up)
        else {
            return
        }
        scene.widgets.insert(scene.widgets.remove(at: index), at: newIndex)
        sceneUpdated()
        sceneSettingsPanelSceneId += 1
    }

    private func setSceneEditorWidgetOutlinesEnabled(_ enabled: Bool) {
        guard enabled != sceneEditor.enabled else {
            return
        }
        sceneEditor.enabled = enabled
        sceneEditor.imageSizes = [:]
        if enabled {
            updateWidgetOutlines()
        } else {
            sceneEditor.outlines = []
        }
    }

    func updateWidgetOutlines(resolver: SceneResolver? = nil) {
        guard sceneEditor.enabled else {
            return
        }
        guard let scene = sceneEditorScene() else {
            sceneEditor.outlines = []
            return
        }
        let canvasSize = media.getCanvasSize()
        if canvasSize != sceneEditor.canvasSize {
            sceneEditor.canvasSize = canvasSize
        }
        var outlines: [WidgetOutline] = []
        let resolver = resolver ?? makeSceneResolver()
        let resolved = resolver.resolve(scene, includeRemote: true, includeDisabledSceneWidgets: true)
        let sceneWidgets = resolved.uniqueSceneWidgets()
        for resolvedWidget in sceneWidgets where resolvedWidget.widget.type == .scene {
            outlines.append(WidgetOutline(scene: resolvedWidget.scene,
                                          sceneWidget: resolvedWidget.sceneWidget,
                                          widget: resolvedWidget.widget,
                                          parentSceneWidgetId: resolvedWidget.parentSceneWidget?.id,
                                          rect: CGRect(origin: .zero, size: canvasSize),
                                          alignment: resolvedWidget.sceneWidget.layout.alignment,
                                          sized: true,
                                          inScene: resolvedWidget.scene === scene,
                                          enabled: resolvedWidget.enabled,
                                          front: resolvedWidget.front))
        }
        for resolvedWidget in sceneWidgets {
            let widget = resolvedWidget.widget
            guard widget.hasPosition() else {
                continue
            }
            let layout = resolvedWidget.sceneWidget.layout
            let size = widgetOutlineSize(widget, layout, canvasSize)
            outlines.append(WidgetOutline(scene: resolvedWidget.scene,
                                          sceneWidget: resolvedWidget.sceneWidget,
                                          widget: widget,
                                          parentSceneWidgetId: resolvedWidget.parentSceneWidget?.id,
                                          rect: CGRect(
                                              origin: layoutPosition(layout, size ?? .zero, canvasSize),
                                              size: size ?? .zero
                                          ),
                                          alignment: layout.alignment,
                                          sized: size != nil,
                                          inScene: resolvedWidget.scene === scene,
                                          enabled: resolvedWidget.enabled,
                                          front: resolvedWidget.front))
        }
        if !widgetOutlinesEqual(outlines, sceneEditor.outlines) {
            sceneEditor.outlines = outlines
        }
    }

    func sceneEditorWidgetWidth(widget: SettingsWidget,
                                layout: SettingsWidgetLayout,
                                size: Double,
                                canvasSize: CGSize) -> Double
    {
        var layout = layout
        layout.size = size
        guard let outlineSize = widgetOutlineSize(widget, layout, canvasSize) else {
            return toPixels(size, canvasSize.width)
        }
        return outlineSize.width
    }

    private func widgetOutlineSize(_ widget: SettingsWidget,
                                   _ layout: SettingsWidgetLayout,
                                   _ canvasSize: CGSize) -> CGSize?
    {
        guard widget.hasCrop(), !layout.crop.isFull() else {
            return widgetContentOutlineSize(widget, layout, canvasSize)
        }
        if widget.hasWidthAndHeight() {
            return CGSize(width: layout.crop.width * toPixels(layout.width, canvasSize.width),
                          height: layout.crop.height * toPixels(layout.height, canvasSize.height))
        }
        var fullSizeLayout = layout
        fullSizeLayout.size = 100
        guard let size = widgetContentOutlineSize(widget, fullSizeLayout, canvasSize) else {
            return nil
        }
        var shape = WidgetShape(contentRegion: CGRect(origin: .zero, size: size))
        shape.crop(layout.crop, false)
        return shape.unsnappedSize(layout, canvasSize)
    }

    private func widgetContentOutlineSize(_ widget: SettingsWidget,
                                          _ layout: SettingsWidgetLayout,
                                          _ canvasSize: CGSize) -> CGSize?
    {
        let box = CGSize(width: toPixels(layout.size, canvasSize.width),
                         height: toPixels(layout.size, canvasSize.height))
        let side = toPixels(layout.size, canvasSize.minimum())
        switch widget.type {
        case .map, .qrCode:
            return CGSize(width: side, height: side)
        case .bingoCard:
            return CGSize(width: side + 10, height: side + 10)
        case .browser:
            if widget.browser.matchSceneSize {
                return CGSize(width: toPixels(layout.width, canvasSize.width),
                              height: toPixels(layout.height, canvasSize.height))
            }
            return fitInLayout(
                CGSize(width: Double(widget.browser.width), height: Double(widget.browser.height)),
                layout,
                canvasSize
            ) ?? box
        case .image:
            guard let imageSize = widgetImageSize(widget) else {
                return box
            }
            return fitInLayout(imageSize, layout, canvasSize) ?? box
        case .chatEmoteCombo:
            return CGSize(width: 2 * side, height: side)
        case .wheelOfLuck:
            return CGSize(width: side + 0.3 * side / 12, height: side)
        case .chat, .pomodoroTimer:
            return CGSize(width: toPixels(layout.width, canvasSize.width),
                          height: toPixels(layout.height, canvasSize.height))
        case .vTuber:
            switch widget.vTuber.type {
            case .vrm:
                return CGSize(width: side, height: side)
            case .live2D:
                guard let contentSize = (vTuberEffects[widget.id] as? VTuberLive2DEffect)?.contentSize else {
                    return nil
                }
                return fitInLayout(contentSize, layout, canvasSize) ?? box
            }
        case .pngTuber:
            guard let contentSize = pngTuberEffects[widget.id]?.contentSize else {
                return box
            }
            return fitInLayout(contentSize, layout, canvasSize) ?? box
        case .videoSource:
            return videoSourceWidgetOutlineSize(widget.videoSource, layout, canvasSize) ?? box
        case .snapshot, .slideshow:
            return box
        case .text, .alerts, .scoreboard, .scene:
            return nil
        }
    }

    private func fitInLayout(_ size: CGSize, _ layout: SettingsWidgetLayout,
                             _ canvasSize: CGSize) -> CGSize?
    {
        guard size.width > 0, size.height > 0 else {
            return nil
        }
        let scale = layoutScale(layout, size, canvasSize)
        return CGSize(width: size.width * scale, height: size.height * scale)
    }

    func sceneEditorVideoSourceSizeChanged(videoSourceId: UUID, size: CGSize?) {
        sceneEditor.videoSourceSizes[videoSourceId] = size
        updateWidgetOutlines()
    }

    private func videoSourceWidgetOutlineSize(_ widget: SettingsWidgetVideoSource,
                                              _ layout: SettingsWidgetLayout,
                                              _ canvasSize: CGSize) -> CGSize?
    {
        guard !widget.trackFaceEnabled else {
            let side = toPixels(layout.size, canvasSize.minimum())
            return CGSize(width: side, height: side)
        }
        guard let videoSourceId = getVideoSourceId(cameraId: widget.toCameraId()),
              let size = sceneEditor.videoSourceSizes[videoSourceId]
        else {
            return sceneEditorVideoSourceSize(canvasSize, widget.rotation, layout, canvasSize)
        }
        return sceneEditorVideoSourceSize(size, widget.rotation, layout, canvasSize)
    }

    func imageWidgetUpdated(id: UUID) {
        sceneEditor.imageSizes.removeValue(forKey: id)
        updateWidgetOutlines()
    }

    private func widgetImageSize(_ widget: SettingsWidget) -> CGSize? {
        if let size = sceneEditor.imageSizes[widget.id] {
            return size
        }
        let size = readImageSize(url: imageStorage.makePath(id: widget.id))
        sceneEditor.imageSizes[widget.id] = size
        return size
    }

    private func readImageSize(url: URL) -> CGSize? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Double,
              let height = properties[kCGImagePropertyPixelHeight] as? Double
        else {
            return nil
        }
        let orientation = properties[kCGImagePropertyOrientation] as? UInt32 ?? 1
        if orientation >= 5 {
            return CGSize(width: height, height: width)
        } else {
            return CGSize(width: width, height: height)
        }
    }

    private func widgetOutlinesEqual(_ first: [WidgetOutline], _ second: [WidgetOutline]) -> Bool {
        guard first.count == second.count else {
            return false
        }
        return zip(first, second).allSatisfy {
            $0.scene === $1.scene
                && $0.sceneWidget === $1.sceneWidget
                && $0.widget === $1.widget
                && $0.parentSceneWidgetId == $1.parentSceneWidgetId
                && $0.rect == $1.rect
                && $0.alignment == $1.alignment
                && $0.sized == $1.sized
                && $0.inScene == $1.inScene
                && $0.enabled == $1.enabled
                && $0.front == $1.front
        }
    }
}
