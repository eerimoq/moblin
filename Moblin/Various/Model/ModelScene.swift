import AVFoundation
import CoreLocation
import SwiftUI

@MainActor
class CreateWidgetWizard: ObservableObject {
    @Published var name: String = ""
    @Published var type: SettingsWidgetType = .text
    var widget: SettingsWidget = .init(name: "")
    var sceneId: UUID?

    func reset(scene: SettingsScene? = nil) {
        name = ""
        sceneId = scene?.id
        type = .text
        widget = .init(name: "")
        widget.text.formatString = ""
        if !bestFrontCameraId.isEmpty {
            widget.vTuber.videoSource.cameraPosition = .front
            widget.pngTuber.videoSource.cameraPosition = .front
        }
        let yes = SettingsWidgetWheelOfLuckOption()
        yes.text = String(localized: "Yes")
        let no = SettingsWidgetWheelOfLuckOption()
        no.text = String(localized: "No")
        let later = SettingsWidgetWheelOfLuckOption()
        later.text = String(localized: "Later")
        let spinAgain = SettingsWidgetWheelOfLuckOption()
        spinAgain.text = String(localized: "Spin again")
        widget.wheelOfLuck.options = [yes, no, later, spinAgain]
        widget.wheelOfLuck.updateText()
        widget.wheelOfLuck.updateTotalWeight()
    }
}

@MainActor
class CreateSceneWizard: ObservableObject {
    @Published var name: String = ""
    @Published var widgetIds: Set<UUID> = []
    var scene: SettingsScene = .init(name: "")

    func reset() {
        name = ""
        widgetIds = []
        scene = .init(name: "")
    }
}

let defaultScoreboardSize = 18.52

extension Model {
    func widgetWizardCreate(type: SettingsWidgetType,
                            name: String,
                            widget: SettingsWidget,
                            scenes: [SettingsScene])
    {
        widget.type = type
        widget.name = if name.isEmpty {
            makeUniqueName(name: SettingsWidget.baseName, existingNames: database.widgets)
        } else {
            name
        }
        database.widgets.append(widget)
        fixAlertMedias()
        resetSelectedScene(changeScene: false, attachCamera: false)
        for scene in scenes {
            appendWidgetToScene(scene: scene, widget: widget)
        }
        if widget.type == .text {
            textWidgetTextChanged(widget: widget)
        }
    }

    func getTextEffects(id: UUID) -> [TextEffect] {
        var effects: [TextEffect] = []
        if let effect = textEffects[id] {
            effects.append(effect)
        }
        for slideshow in slideshowEffects.values {
            for slide in slideshow.slides where slide.widgetId == id {
                if let textEffect = slide.effect as? TextEffect {
                    effects.append(textEffect)
                }
            }
        }
        return effects
    }

    private func getVideoSourceEffect(id: UUID) -> VideoSourceEffect? {
        videoSourceEffects[id]
    }

    private func getVTuberEffect(id: UUID) -> VTuberEffect? {
        vTuberEffects[id]
    }

    private func getPngTuberEffect(id: UUID) -> PngTuberEffect? {
        pngTuberEffects[id]
    }

    private func getSnapshotEffect(id: UUID) -> SnapshotEffect? {
        snapshotEffects[id]
    }

    private func getChatEffect(id: UUID) -> ChatEffect? {
        chatEffects[id]
    }

    private func getChatEmoteComboEffect(id: UUID) -> ChatEmoteComboEffect? {
        chatEmoteComboEffects[id]
    }

    private func getQrCodeEffect(id: UUID) -> QrCodeEffect? {
        qrCodeEffects[id]
    }

    func getWheelOfLuckEffect(id: UUID) -> WheelOfLuckEffect? {
        wheelOfLuckEffects[id]
    }

    private func executeWheelOfLuckOptionFunction(widget: SettingsWidget, optionId: UUID?) {
        guard let option = widget.wheelOfLuck.options.first(where: { $0.id == optionId }) else {
            return
        }
        handleControllerFunction(buttonId: "wol:\(option.id)",
                                 function: option.function,
                                 functionData: option.functionData,
                                 pressed: false)
    }

    func updateWheelOfLuckEffect(widget: SettingsWidget) {
        getWheelOfLuckEffect(id: widget.id)?.setSettings(settings: widget.wheelOfLuck)
        if isMoblinCloudWheelOfLuckWidget(widget: widget) {
            moblinCloudSendWheelOfLuck()
        }
    }

    func getBingoCardEffect(id: UUID) -> BingoCardEffect? {
        bingoCardEffects[id]
    }

    func getScoreboardEffect(id: UUID) -> ScoreboardEffect? {
        scoreboardEffects[id]
    }

    private func getWidgetShapeEffect(_ widget: SettingsWidget,
                                      _ effect: SettingsVideoEffect) -> ShapeEffect?
    {
        getWidgetVideoEffect(widget, effect)
    }

    private func getWidgetAnamorphicLensEffect(_ widget: SettingsWidget,
                                               _ effect: SettingsVideoEffect) -> AnamorphicLensEffect?
    {
        getWidgetVideoEffect(widget, effect)
    }

    private func getWidgetDewarp360Effect(_ widget: SettingsWidget,
                                          _ effect: SettingsVideoEffect) -> Dewarp360Effect?
    {
        getWidgetVideoEffect(widget, effect)
    }

    private func getWidgetLutEffect(_ widget: SettingsWidget, _ effect: SettingsVideoEffect) -> LutEffect? {
        getWidgetVideoEffect(widget, effect)
    }

    private func getWidgetOpacityEffect(_ widget: SettingsWidget,
                                        _ effect: SettingsVideoEffect) -> OpacityEffect?
    {
        getWidgetVideoEffect(widget, effect)
    }

    private func getWidgetMaskEffect(_ widget: SettingsWidget, _ effect: SettingsVideoEffect) -> MaskEffect? {
        getWidgetVideoEffect(widget, effect)
    }

    private func getWidgetRemoveBackgroundEffect(_ widget: SettingsWidget,
                                                 _ effect: SettingsVideoEffect) -> RemoveBackgroundEffect?
    {
        getWidgetVideoEffect(widget, effect)
    }

    func shapeEffectSettingsChanged(widget: SettingsWidget, effect: SettingsVideoEffect) {
        getWidgetShapeEffect(widget, effect)?.setSettings(settings: effect.shape.toSettings())
        updateCameraPreviewWidgets()
    }

    func anamorphicLensEffectSettingsChanged(widget: SettingsWidget, effect: SettingsVideoEffect) {
        getWidgetAnamorphicLensEffect(widget, effect)?.setSettings(settings: effect.anamorphicLens.clone())
    }

    func dewarp360EffectSettingsChanged(widget: SettingsWidget, effect: SettingsVideoEffect) {
        getWidgetDewarp360Effect(widget, effect)?.setSettings(settings: effect.dewarp360.toSettings())
    }

    func lutEffectSettingsChanged(widget: SettingsWidget, effect: SettingsVideoEffect) {
        let lut = getLogLutById(id: effect.lut.lut)
        getWidgetLutEffect(widget, effect)?.setLut(lut: lut, imageStorage: imageStorage) {
            self.makeErrorToast(title: $0, subTitle: $1)
        }
    }

    func opacityEffectSettingsChanged(widget: SettingsWidget, effect: SettingsVideoEffect) {
        getWidgetOpacityEffect(widget, effect)?.setOpacity(opacity: effect.opacity.opacity)
    }

    func maskEffectSettingsChanged(widget: SettingsWidget, effect: SettingsVideoEffect) {
        getWidgetMaskEffect(widget, effect)?.setSettings(settings: effect.mask.toEffectSettings())
    }

    func removeBackgroundEffectSettingsChanged(widget: SettingsWidget, effect: SettingsVideoEffect) {
        getWidgetRemoveBackgroundEffect(widget, effect)?.setColorRange(
            from: effect.removeBackground.from,
            to: effect.removeBackground.to
        )
    }

    private func getEffectWithPossibleEffects(id: UUID) -> VideoEffect? {
        getVideoSourceEffect(id: id)
            ?? getImageEffect(id: id)
            ?? getBrowserEffect(id: id)
            ?? getMapEffect(id: id)
            ?? getSnapshotEffect(id: id)
            ?? getQrCodeEffect(id: id)
    }

    private func getWidgetVideoEffect<T>(_ widget: SettingsWidget, _ effect: SettingsVideoEffect) -> T? {
        guard let effectIndex = widget.effects.filter(\.enabled).firstIndex(where: { $0 === effect }),
              let effect = getEffectWithPossibleEffects(id: widget.id),
              effectIndex < effect.effects.count
        else {
            return nil
        }
        return effect.effects[effectIndex] as? T
    }

    func isFixedHorizonEnabled(scene: SettingsScene) -> Bool {
        database.fixedHorizon && scene.videoSource.cameraPosition.isBuiltin()
    }

    func resetSelectedScene(changeScene: Bool = true, attachCamera: Bool = true) {
        if !enabledScenes.isEmpty, changeScene {
            setSceneId(id: enabledScenes[0].id)
            sceneSelector.sceneIndex = 0
        }
        resetVideoEffects(widgets: getLocalAndRemoteWidgets())
        drawOnStreamEffect.updateOverlay(
            videoSize: media.getCanvasSize(),
            size: drawOnStreamSize,
            lines: drawOnStream.lines,
            mirror: isFrontCameraMirroredOnScreenOnly()
        )
        lutEffects.removeAll()
        for lut in database.color.allLuts() {
            let lutEffect = LutEffect()
            lutEffect.setLut(lut: lut.clone(), imageStorage: imageStorage) {
                self.makeErrorToast(title: $0, subTitle: $1)
            }
            lutEffects[lut.id] = lutEffect
        }
        sceneUpdated(attachCamera: attachCamera)
    }

    func getSelectedScene() -> SettingsScene? {
        findEnabledScene(id: sceneSelector.selectedSceneId)
    }

    func showSceneSettings(scene: SettingsScene) {
        sceneSettingsPanelScene = scene
        sceneSettingsPanelSceneId += 1
        toggleShowingPanel(type: nil, panel: .none)
        toggleShowingPanel(type: nil, panel: .sceneSettings)
    }

    func selectSceneByName(name: String) {
        if let scene = enabledScenes.first(where: { $0.name.lowercased() == name.lowercased() }) {
            selectScene(id: scene.id)
        }
    }

    func selectScene(id: UUID) {
        guard id != sceneSelector.selectedSceneId else {
            return
        }
        if let index = findEnabledSceneIndex(id: id) {
            macrosEventOccurred(MacroEvent(event: .switchScene, sceneId: id))
            sceneSelector.sceneIndex = index
            setSceneId(id: id)
            sceneUpdated(attachCamera: true, updateRemoteScene: false)
            switchMicIfNeededAfterSceneSwitch()
        }
    }

    func setCurrentSceneVideoSource(cameraId: UUID) {
        guard let cameraId = cameraIdToSettingsCameraId(cameraId: cameraId) else {
            return
        }
        getSelectedScene()?.updateCameraId(settingsCameraId: cameraId)
        sceneUpdated(attachCamera: true, updateRemoteScene: false)
    }

    func toggleWidgetOnOff(id: UUID) {
        guard let widget = findWidget(id: id) else {
            return
        }
        widget.enabled.toggle()
        sceneUpdated()
    }

    func sceneUpdatedThrottled() {
        if sceneUpdateThrottled {
            throttledSceneUpdatePending = true
        } else {
            throttledSceneUpdate()
        }
    }

    private func throttledSceneUpdate() {
        sceneUpdateThrottled = true
        throttledSceneUpdatePending = false
        sceneUpdated()
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(33)) {
            if self.throttledSceneUpdatePending {
                self.throttledSceneUpdate()
            } else {
                self.sceneUpdateThrottled = false
            }
        }
    }

    func sceneUpdated(attachCamera: Bool = false, updateRemoteScene: Bool = true) {
        guard let scene = getSelectedScene() else {
            sceneUpdatedOff()
            updateAudioMixer()
            startTextVariableManagers()
            updateWidgetOutlines()
            return
        }
        for browserEffect in browserEffects.values {
            browserEffect.stop()
        }
        let resolver = makeSceneResolver()
        sceneUpdatedOn(scene: scene, resolver: resolver, attachCamera: attachCamera)
        updateAudioMixer(resolver: resolver)
        startTextVariableManagers(resolver: resolver)
        if updateRemoteScene {
            remoteSceneSettingsUpdated()
        }
        updateStatusCameraText()
        updateSpeechToText(drawnWidgets: resolver.resolve(scene, includeRemote: true).localDrawnWidgets()
            .map(\.widget))
        updateWidgetOutlines(resolver: resolver)
    }

    func getSceneName(id: UUID?) -> String? {
        guard let id else {
            return nil
        }
        return database.findScene(id: id)?.name
    }

    func getWidgetName(id: UUID?) -> String? {
        guard let id else {
            return nil
        }
        return database.findWidget(id: id)?.name
    }

    func createScene() -> SettingsScene {
        let scene = createSceneWizard.scene
        scene.name = if createSceneWizard.name.isEmpty {
            makeUniqueName(name: SettingsScene.baseName, existingNames: database.scenes)
        } else {
            createSceneWizard.name
        }
        database.scenes.append(scene)
        for widget in database.widgets where createSceneWizard.widgetIds.contains(widget.id) {
            appendWidgetToScene(scene: scene, widget: widget)
        }
        return scene
    }

    func deleteScene(scene: SettingsScene) {
        let deletedSelectedScene = getSelectedScene() === scene
        database.scenes.removeAll { $0 === scene }
        for widget in database.widgets where widget.scene.sceneId == scene.id {
            widget.scene.sceneId = nil
        }
        if sceneEditor.sceneId == scene.id {
            sceneEditor.sceneId = nil
        }
        if deletedSelectedScene {
            resetSelectedScene()
        }
        updateWidgetOutlines()
    }

    func deleteWidget(widget: SettingsWidget) {
        database.widgets.removeAll(where: { $0 === widget })
        removeDeadWidgetsFromScenes()
        resetSelectedScene(changeScene: false)
    }

    private func removeDeadWidgetsFromScenes() {
        for scene in database.scenes {
            scene.widgets = scene.widgets.filter { findWidget(id: $0.widgetId) != nil }
        }
    }

    func remoteSceneSettingsUpdated() {
        remoteSceneSettingsUpdateRequested = true
        updateRemoteSceneSettings()
    }

    func attachSingleLayout(scene: SettingsScene, resolver: SceneResolver) {
        guard !isChatPhone() else {
            return
        }
        streamOverlay.isFrontCameraSelected = false
        deactivateAllMediaPlayers()
        switch scene.videoSource.cameraPosition {
        case .back:
            attachCamera(scene: scene, position: .back, resolver: resolver)
        case .front:
            attachCamera(scene: scene, position: .front, resolver: resolver)
            streamOverlay.isFrontCameraSelected = true
        case .rtmp:
            attachBufferedCamera(cameraId: scene.videoSource.rtmpCameraId, scene: scene, resolver: resolver)
        case .srtla:
            attachBufferedCamera(cameraId: scene.videoSource.srtlaCameraId, scene: scene, resolver: resolver)
        case .srtClient:
            attachBufferedCamera(
                cameraId: scene.videoSource.srtClientCameraId,
                scene: scene,
                resolver: resolver
            )
        case .rist:
            attachBufferedCamera(cameraId: scene.videoSource.ristCameraId, scene: scene, resolver: resolver)
        case .rtsp:
            attachBufferedCamera(cameraId: scene.videoSource.rtspCameraId, scene: scene, resolver: resolver)
        case .whip:
            attachBufferedCamera(cameraId: scene.videoSource.whipCameraId, scene: scene, resolver: resolver)
        case .whep:
            attachBufferedCamera(cameraId: scene.videoSource.whepCameraId, scene: scene, resolver: resolver)
        case .mobcam:
            attachBufferedCamera(cameraId: scene.videoSource.mobcamCameraId, scene: scene, resolver: resolver)
        case .mediaPlayer:
            mediaPlayers[scene.videoSource.mediaPlayerCameraId]?.activate()
            attachBufferedCamera(
                cameraId: scene.videoSource.mediaPlayerCameraId,
                scene: scene,
                resolver: resolver
            )
        case .external:
            attachExternalCamera(scene: scene, resolver: resolver)
        case .screenCapture:
            attachBufferedCamera(cameraId: scene.videoSource.screenCaptureCameraId,
                                 scene: scene,
                                 resolver: resolver)
        case .backTripleLowEnergy:
            attachBackTripleLowEnergyCamera()
        case .backDualLowEnergy:
            attachBackDualLowEnergyCamera()
        case .backWideDualLowEnergy:
            attachBackWideDualLowEnergyCamera()
        case .none:
            attachBufferedCamera(cameraId: noneCameraId, scene: scene, resolver: resolver)
        }
    }

    func findWidget(id: UUID) -> SettingsWidget? {
        for widget in getLocalAndRemoteWidgets() where widget.id == id {
            return widget
        }
        return nil
    }

    func findWidget(name: String) -> SettingsWidget? {
        for widget in getLocalAndRemoteWidgets() where widget.name == name {
            return widget
        }
        return nil
    }

    func getTextWidget(id: UUID?) -> SettingsWidget? {
        guard let id else {
            return nil
        }
        if let widget = findWidget(id: id), widget.type == .text {
            return widget
        }
        return nil
    }

    func findEnabledScene(id: UUID) -> SettingsScene? {
        enabledScenes.first(where: { $0.id == id })
    }

    private func findEnabledSceneIndex(id: UUID) -> Int? {
        enabledScenes.firstIndex(where: { $0.id == id })
    }

    func getFillFrame(scene: SettingsScene) -> Bool {
        scene.fillFrame
    }

    func drawnWidgetsInSelectedAndRemoteScene(resolver: SceneResolver? = nil) -> [SettingsWidget] {
        let resolver = resolver ?? makeSceneResolver()
        var widgets: [SettingsWidget] = []
        if let scene = getSelectedScene() {
            widgets = resolver.resolve(scene, includeRemote: true).localDrawnWidgets().map(\.widget)
        }
        guard let remoteSceneId = database.remoteSceneId,
              let remoteScene = database.findScene(id: remoteSceneId)
        else {
            return widgets
        }
        var widgetIds = Set(widgets.map(\.id))
        for widget in resolver.resolve(remoteScene).drawnWidgets().map(\.widget)
            where widgetIds.insert(widget.id).inserted
        {
            widgets.append(widget)
        }
        return widgets
    }

    func sceneWidgetsInSelectedScene() -> [ResolvedSceneWidget] {
        guard let scene = getSelectedScene() else {
            return []
        }
        return resolveScene(scene, includeDisabledSceneWidgets: true).widgets.filter(\.front)
    }

    func widgetControlsInSelectedScene() -> [ResolvedSceneWidget] {
        guard let scene = getSelectedScene() else {
            return []
        }
        return resolveScene(scene).drawnWidgets().filter { $0.widget.hasQuickButtonControls() }
    }

    func switchToNextSceneRoundRobin() {
        guard let currentSceneIndex = findEnabledSceneIndex(id: sceneSelector.selectedSceneId) else {
            return
        }
        let nextSceneIndex = (currentSceneIndex + 1) % enabledScenes.count
        guard nextSceneIndex != currentSceneIndex else {
            return
        }
        selectScene(id: enabledScenes[nextSceneIndex].id)
    }

    func appendWidgetToScene(scene: SettingsScene, widget: SettingsWidget) {
        guard addableWidgets(scene: scene).contains(where: { $0 === widget }) else {
            return
        }
        scene.widgets.append(SettingsSceneWidget(widget: widget))
        var attachCamera = false
        if isSceneShownInSelectedScene(scene: scene) {
            attachCamera = isCaptureDeviceWidget(widget: widget)
        }
        sceneUpdated(attachCamera: attachCamera)
    }

    func sceneEnabledChanged(scene: SettingsScene) {
        if getSelectedScene() === scene {
            resetSelectedScene()
        } else {
            sceneSelector.sceneIndex += 0
        }
    }

    func sceneSetCamera(scene: SettingsScene, settingsCameraId: SettingsCameraId) {
        scene.updateCameraId(settingsCameraId: settingsCameraId)
        sceneUpdated(attachCamera: true, updateRemoteScene: false)
    }

    func sceneVideoSourceRotationChanged() {
        sceneUpdated(updateRemoteScene: false)
    }

    func sceneVideoSourceSettingsChanged() {
        sceneUpdated(attachCamera: true, updateRemoteScene: false)
    }

    func sceneQuickSwitchGroupChanged(scene: SettingsScene) {
        if getSelectedScene() === scene {
            resetSelectedScene(changeScene: false, attachCamera: true)
        }
    }

    func sceneMicChanged(scene: SettingsScene) {
        if getSelectedScene() === scene {
            switchMicIfNeededAfterSceneSwitch()
        }
    }

    func sceneBackgroundColorChanged() {
        sceneSelector.objectWillChange.send()
    }

    func widgetEnabledChanged(widget: SettingsWidget) {
        sceneUpdated(attachCamera: isCaptureDeviceWidget(widget: widget))
    }

    func chatWidgetSettingsChanged(widget: SettingsWidget) {
        getChatEffect(id: widget.id)?.setSettings(settings: widget.chat)
        updateWidgetOutlines()
    }

    func bingoCardWidgetSettingsChanged(widget: SettingsWidget) {
        getBingoCardEffect(id: widget.id)?.setSettings(settings: widget.bingoCard)
    }

    func vTuberWidgetSettingsChanged(widget: SettingsWidget) {
        let vTuber = widget.vTuber
        getVTuberEffect(id: widget.id)?.setSettings(
            cameraFieldOfView: vTuber.cameraFieldOfView,
            cameraPositionY: vTuber.cameraPositionY,
            mirror: vTuber.mirror,
            sensitivity: vTuber.sensitivity,
            armsAngle: vTuber.armsAngle
        )
    }

    func pngTuberWidgetSettingsChanged(widget: SettingsWidget) {
        getPngTuberEffect(id: widget.id)?.setSettings(mirror: widget.pngTuber.mirror,
                                                      sensitivity: widget.pngTuber.sensitivity)
    }

    func videoSourceWidgetSetCamera(widget: SettingsWidget, settingsCameraId: SettingsCameraId) {
        widget.videoSource.updateCameraId(settingsCameraId: settingsCameraId)
        sceneUpdated(attachCamera: true, updateRemoteScene: false)
    }

    func vTuberWidgetSetCamera(widget: SettingsWidget, settingsCameraId: SettingsCameraId) {
        widget.vTuber.updateCameraId(settingsCameraId: settingsCameraId)
        sceneUpdated(attachCamera: true, updateRemoteScene: false)
    }

    func pngTuberWidgetSetCamera(widget: SettingsWidget, settingsCameraId: SettingsCameraId) {
        widget.pngTuber.updateCameraId(settingsCameraId: settingsCameraId)
        sceneUpdated(attachCamera: true, updateRemoteScene: false)
    }

    func videoSourceWidgetSettingsChanged(widget: SettingsWidget) {
        getVideoSourceEffect(id: widget.id)?.setSettings(settings: widget.videoSource.toEffectSettings())
        updateCameraPreviewWidgets()
        updateWidgetOutlines()
    }

    func chatEmoteComboWidgetSettingsChanged(widget: SettingsWidget) {
        getChatEmoteComboEffect(id: widget.id)?.setSettings(settings: widget.chatEmoteCombo)
    }

    func snapshotWidgetShowtimeChanged(widget: SettingsWidget) {
        getSnapshotEffect(id: widget.id)?.setSettings(showtime: widget.snapshot.showtime)
    }

    func textWidgetBackgroundColorChanged(widget: SettingsWidget) {
        for effect in getTextEffects(id: widget.id) {
            effect.setBackgroundColor(color: widget.text.backgroundColor)
        }
        remoteSceneSettingsUpdated()
    }

    func textWidgetForegroundColorChanged(widget: SettingsWidget) {
        for effect in getTextEffects(id: widget.id) {
            effect.setForegroundColor(color: widget.text.foregroundColor)
        }
        remoteSceneSettingsUpdated()
    }

    func textWidgetFontSizeChanged(widget: SettingsWidget) {
        for effect in getTextEffects(id: widget.id) {
            effect.setFontSize(size: CGFloat(widget.text.fontSize))
        }
        remoteSceneSettingsUpdated()
    }

    func textWidgetFontChanged(widget: SettingsWidget) {
        for effect in getTextEffects(id: widget.id) {
            effect.setFont(font: widget.text.font)
        }
        remoteSceneSettingsUpdated()
    }

    func textWidgetFontDesignChanged(widget: SettingsWidget) {
        for effect in getTextEffects(id: widget.id) {
            effect.setFontDesign(design: widget.text.fontDesign.toSystem())
        }
        remoteSceneSettingsUpdated()
    }

    func textWidgetFontWeightChanged(widget: SettingsWidget) {
        for effect in getTextEffects(id: widget.id) {
            effect.setFontWeight(weight: widget.text.fontWeight.toSystem())
        }
        remoteSceneSettingsUpdated()
    }

    func textWidgetFontMonospacedDigitsChanged(widget: SettingsWidget) {
        for effect in getTextEffects(id: widget.id) {
            effect.setFontMonospacedDigits(enabled: widget.text.fontMonospacedDigits)
        }
        remoteSceneSettingsUpdated()
    }

    func textWidgetLayoutChanged(widget: SettingsWidget) {
        let text = widget.text
        for effect in getTextEffects(id: widget.id) {
            effect.setLayout(alignment: text.horizontalAlignment.toSystem(),
                             width: text.widthEnabled ? text.width : nil,
                             cornerRadius: Double(text.cornerRadius))
        }
        remoteSceneSettingsUpdated()
    }

    func textWidgetTextChanged(widget: SettingsWidget) {
        let parts = loadTextFormat(format: widget.text.formatString)
        for effect in getTextEffects(id: widget.id) {
            effect.setFormat(format: widget.text.formatString)
            updateTimers(widget.text, effect, parts)
            updateStopwatches(widget.text, effect, parts)
            updateCheckboxes(widget.text, effect, parts)
            updateRatings(widget.text, effect, parts)
            updateLapTimes(widget.text, effect, parts)
            updateSubtitles(widget.text, effect, parts)
        }
        widget.text.needsWeather = parts.isWeatherVariable()
        widget.text.needsGeography = parts.isGeographyVariable()
        widget.text.needsGForce = parts.isGForceVariable()
        sceneUpdated()
    }

    func updateSettingsFromTextWidgets() {
        for widgetId in textEffects.keys {
            guard let widget = findWidget(id: widgetId) else {
                continue
            }
            for stopwatch in widget.text.stopwatches where stopwatch.running {
                stopwatch.totalElapsed += stopwatch.playPressedTime.duration(to: .now).seconds
            }
        }
    }

    func loadTextWidgetStopwatches() {
        for widget in database.widgets where widget.type == .text {
            for stopwatch in widget.text.stopwatches where stopwatch.running {
                stopwatch.playPressedTime = .now
            }
        }
    }

    func forceUpdateTextEffects() {
        for effect in textEffects.values {
            effect.forceOverlayUpdate()
        }
        for effect in slideshowEffects.values {
            for slide in effect.slides {
                if let textEffect = slide.effect as? TextEffect {
                    textEffect.forceOverlayUpdate()
                }
            }
        }
    }

    func updateMapEffects() {
        guard !mapEffects.isEmpty else {
            return
        }
        var location = locationManager.getLatestKnownLocation()
        if let latestKnownLocation = location, isLocationInPrivacyRegion(location: latestKnownLocation) {
            location = CLLocation()
        }
        if let location {
            remoteControlAssistantSetRemoteSceneDataLocation(location: location)
        }
        let remoteLocation = remoteSceneData.location?.toLocation()
        for (widgetId, mapEffect) in mapEffects {
            if let location = isRemoteSceneWidget(id: widgetId) ? remoteLocation : location {
                mapEffect.updateLocation(location: location)
            }
        }
    }

    func isSceneVideoSourceActive(scene: SettingsScene) -> Bool {
        switch scene.videoSource.cameraPosition {
        case .rtmp:
            activeBufferedVideoIds.contains(scene.videoSource.rtmpCameraId)
        case .srtla:
            activeBufferedVideoIds.contains(scene.videoSource.srtlaCameraId)
        case .srtClient:
            activeBufferedVideoIds.contains(scene.videoSource.srtClientCameraId)
        case .rist:
            activeBufferedVideoIds.contains(scene.videoSource.ristCameraId)
        case .rtsp:
            activeBufferedVideoIds.contains(scene.videoSource.rtspCameraId)
        case .whip:
            activeBufferedVideoIds.contains(scene.videoSource.whipCameraId)
        case .whep:
            activeBufferedVideoIds.contains(scene.videoSource.whepCameraId)
        case .mobcam:
            activeBufferedVideoIds.contains(scene.videoSource.mobcamCameraId)
        case .external:
            isExternalCameraConnected(cameraId: scene.videoSource.externalCameraId)
        case .screenCapture:
            isScreenCaptureActive(id: scene.videoSource.screenCaptureCameraId)
        default:
            true
        }
    }

    func isCurrentScenesVideoSourceNetwork(cameraId: UUID) -> Bool {
        guard let scene = getSelectedScene() else {
            return false
        }
        return scene.videoSource.isNetwork(cameraId: cameraId)
    }

    func isSceneVideoSourceActive(sceneId: UUID) -> Bool {
        guard let scene = findEnabledScene(id: sceneId) else {
            return false
        }
        return isSceneVideoSourceActive(scene: scene)
    }

    func getBuiltinCameraDevices(scene: SettingsScene,
                                 sceneDevice: AVCaptureDevice?,
                                 resolver: SceneResolver) -> CaptureDevices
    {
        var devices = CaptureDevices(hasSceneDevice: false, devices: [])
        if let sceneDevice {
            devices.hasSceneDevice = true
            devices.devices.append(makeCaptureDevice(device: sceneDevice))
        }
        if let quickSwitchGroup = scene.quickSwitchGroup {
            for otherScene in enabledScenes where otherScene.quickSwitchGroup == quickSwitchGroup {
                getBuiltinCameraDevices(videoSource: otherScene.videoSource, devices: &devices.devices)
                getBuiltinCameraDevicesInScene(
                    scene: otherScene,
                    devices: &devices.devices,
                    resolver: resolver
                )
            }
        }
        getBuiltinCameraDevicesInScene(scene: scene, devices: &devices.devices, resolver: resolver)
        return devices
    }

    func getCameraPreviewDeviceIds(scene: SettingsScene,
                                   sceneDevice: AVCaptureDevice?,
                                   resolver: SceneResolver) -> [UUID]
    {
        var deviceIds: Set<UUID> = []
        if let sceneDevice {
            deviceIds.insert(makeCaptureDevice(device: sceneDevice).id)
        }
        for otherScene in getQuickSwitchScenes(scene: scene, resolver: resolver) {
            var devices: [CaptureDevice] = []
            getBuiltinCameraDevices(videoSource: otherScene.videoSource, devices: &devices)
            deviceIds.formUnion(devices.map(\.id))
            deviceIds.formUnion(getCameraPreviewWidgets(resolvedScene: resolver.resolve(otherScene))
                .map(\.deviceId))
        }
        return Array(deviceIds)
    }

    private func getQuickSwitchScenes(scene: SettingsScene, resolver: SceneResolver) -> [SettingsScene] {
        let deviceIds = getSceneBuiltinCameraDeviceIds(scene: scene, resolver: resolver)
        return enabledScenes.filter { otherScene in
            if let quickSwitchGroup = scene.quickSwitchGroup,
               otherScene.quickSwitchGroup == quickSwitchGroup
            {
                return true
            }
            return getSceneBuiltinCameraDeviceIds(scene: otherScene, resolver: resolver) == deviceIds
        }
    }

    private func getSceneBuiltinCameraDeviceIds(scene: SettingsScene, resolver: SceneResolver) -> Set<UUID> {
        var devices: [CaptureDevice] = []
        getBuiltinCameraDevices(videoSource: scene.videoSource, devices: &devices)
        getBuiltinCameraDevicesInScene(scene: scene, devices: &devices, resolver: resolver)
        return Set(devices.map(\.id))
    }

    private func getCameraPreviewWidgets(resolvedScene: ResolvedScene) -> [CameraPreviewWidget] {
        var widgets: [CameraPreviewWidget] = []
        for widget in resolvedScene.localDrawnWidgets() where widget.widget.type == .videoSource {
            let videoSource = widget.widget.videoSource
            guard let cameraId = videoSource.videoSource.getCaptureDeviceCameraId(),
                  let device = AVCaptureDevice(uniqueID: cameraId)
            else {
                continue
            }
            var previewWidget = CameraPreviewWidget(
                id: widget.widget.id,
                deviceId: makeCaptureDevice(device: device).id,
                layout: widget.sceneWidget.layout,
                mirror: videoSource.mirror,
                shape: WidgetShape(contentRegion: CGRect(origin: .zero, size: media.getCanvasSize()),
                                   rotation: videoSource.rotation)
            )
            previewWidget.shape.crop(widget.sceneWidget.layout.crop, videoSource.mirror)
            for effect in widget.widget.effects where effect.enabled && effect.type == .shape {
                previewWidget.shape.apply(effect.shape.toSettings())
            }
            widgets.append(previewWidget)
        }
        return widgets
    }

    func updateCameraPreviewWidgets() {
        guard let scene = getSelectedScene() else {
            return
        }
        updateCameraPreviewWidgets(resolvedScene: resolveScene(scene))
    }

    private func updateCameraPreviewWidgets(resolvedScene: ResolvedScene) {
        cameraPreviewView.setWidgets(widgets: getCameraPreviewWidgets(resolvedScene: resolvedScene),
                                     canvasSize: media.getCanvasSize())
    }

    private func createGlobalVideoEffects() {
        faceEffect = FaceEffect()
        updateFaceFilterSettings()
        movieEffect = MovieEffect()
        grayScaleEffect = GrayScaleEffect()
        sepiaEffect = SepiaEffect()
        tripleEffect = TripleEffect()
        twinEffect = TwinEffect()
        pixellateEffect = PixellateEffect(strength: database.pixellateStrength)
        cameraManEffect = CameraManEffect(moveVertically: database.debug.cameraManMoveVertically,
                                          speed: database.debug.cameraManSpeed,
                                          alwaysMove: database.debug.cameraManAlwaysMove)
        pollEffect = nil
        whirlpoolEffect = WhirlpoolEffect(angle: database.whirlpoolAngle)
        pinchEffect = PinchEffect(scale: database.pinchScale)
        fixedHorizonEffect = FixedHorizonEffect()
        beautyEffect = BeautyEffect(fps: Float(stream.fps))
        beautyEffect.setSmoothnessSettings(radius: database.beauty.smoothnessRadius,
                                           strength: database.beauty.smoothnessStrength)
        beautyEffect.setShapeSettings(position: database.beauty.shapePosition,
                                      radius: database.beauty.shapeRadius,
                                      strength: database.beauty.shapeStrength)
    }

    private func hasFaceEffectsVideoSource() -> Bool {
        guard let scene = getSelectedScene() else {
            return false
        }
        if scene.faceEffectsEnabled {
            return true
        }
        let resolvedScene = makeSceneResolver().resolve(scene, includeRemote: true)
        return !makeFaceEffectsVideoSourceIds(drawnWidgets: resolvedScene.drawnWidgets()).isEmpty
    }

    @discardableResult
    func makeToastIfNoFaceEffectsVideoSource() -> Bool {
        guard !hasFaceEffectsVideoSource() else {
            return false
        }
        makeToast(
            title: String(localized: "Face effects are off in this scene"),
            subTitle: String(localized: "Enable them in the scene or one of its video source widgets")
        )
        return true
    }

    private func makeFaceEffectsVideoSourceIds(drawnWidgets: [ResolvedSceneWidget]) -> Set<UUID> {
        var videoSourceIds: Set<UUID> = []
        for drawnWidget in drawnWidgets where drawnWidget.widget.type == .videoSource {
            let videoSource = drawnWidget.widget.videoSource
            if videoSource.faceEffectsEnabled,
               let videoSourceId = getVideoSourceId(cameraId: videoSource.toCameraId())
            {
                videoSourceIds.insert(videoSourceId)
            }
        }
        return videoSourceIds
    }

    private func registerGlobalVideoEffects(scene: SettingsScene,
                                            videoSourceIds: Set<UUID>) -> [VideoEffect]
    {
        reactionEffect.setVideoSources(scene: scene.faceEffectsEnabled, ids: videoSourceIds)
        var effects: [VideoEffect] = [reactionEffect]
        if isFaceEnabled() {
            faceEffect.setVideoSources(scene: scene.faceEffectsEnabled, ids: videoSourceIds)
            effects.append(faceEffect)
        }
        if database.beauty.enabled {
            beautyEffect.setVideoSources(scene: scene.faceEffectsEnabled, ids: videoSourceIds)
            effects.append(beautyEffect)
        }
        let fixedHorizonStatus: String
        if isFixedHorizonEnabled(scene: scene) {
            fixedHorizonEffect.start(portrait: stream.portrait)
            fixedHorizonStatus = "Enabled"
            effects.append(fixedHorizonEffect)
        } else {
            fixedHorizonStatus = "Disabled"
            fixedHorizonEffect.stop()
        }
        if fixedHorizonStatus != statusTopRight.fixedHorizonStatus {
            statusTopRight.fixedHorizonStatus = fixedHorizonStatus
        }
        if isQuickButtonOn(type: .cameraMan) {
            effects.append(cameraManEffect)
        }
        if isQuickButtonOn(type: .whirlpool) {
            effects.append(whirlpoolEffect)
        }
        if isQuickButtonOn(type: .pinch) {
            effects.append(pinchEffect)
        }
        if isQuickButtonOn(type: .movie) {
            effects.append(movieEffect)
        }
        if isQuickButtonOn(type: .fourThree) {
            effects.append(fourThreeEffect)
        }
        if isQuickButtonOn(type: .grayScale) {
            effects.append(grayScaleEffect)
        }
        if isQuickButtonOn(type: .sepia) {
            effects.append(sepiaEffect)
        }
        if isQuickButtonOn(type: .triple) {
            effects.append(tripleEffect)
        }
        if isQuickButtonOn(type: .twin) {
            effects.append(twinEffect)
        }
        if isQuickButtonOn(type: .pixellate) {
            pixellateEffect.setSettings(strength: database.pixellateStrength)
            effects.append(pixellateEffect)
        }
        if isQuickButtonOn(type: .crt) {
            effects.append(crtEffect)
        }
        return effects
    }

    private func registerGlobalVideoEffectsOnTop() -> [VideoEffect] {
        var effects: [VideoEffect] = []
        if isQuickButtonOn(type: .poll), let pollEffect {
            effects.append(pollEffect)
        }
        return effects
    }

    func getImageEffect(id: UUID) -> ImageEffect? {
        imageEffects[id]
    }

    private func getBrowserEffect(id: UUID) -> BrowserEffect? {
        browserEffects[id]
    }

    private func getMapEffect(id: UUID) -> MapEffect? {
        mapEffects[id]
    }

    func setBrowserEffectsProxyServer() {
        for effect in browserEffects.values {
            effect.setProxyServer(endpoint: getHttpProxyServerEndpoint())
        }
    }

    private func resetVideoEffects(widgets: [SettingsWidget]) {
        createGlobalVideoEffects()
        resetImageEffects(widgets: widgets)
        resetTextVideoEffects(widgets: widgets)
        resetBrowserVideoEffects(widgets: widgets)
        resetMapVideoEffects(widgets: widgets)
        resetQrCodeVideoEffects(widgets: widgets)
        resetVideoSourceVideoEffects(widgets: widgets)
        resetScoreboardVideoEffects(widgets: widgets)
        resetAlertsVideoEffects(widgets: widgets)
        resetVTuberVideoEffects(widgets: widgets)
        resetPngTuberVideoEffects(widgets: widgets)
        resetSnapshotVideoEffects(widgets: widgets)
        resetChatVideoEffects(widgets: widgets)
        resetChatEmoteComboVideoEffects(widgets: widgets)
        resetSlideshowVideoEffects(widgets: widgets)
        resetWheelOfLuckEffects(widgets: widgets)
        resetBingoCardEffects(widgets: widgets)
        resetPomodoroTimerEffects(widgets: widgets)
        browsers = browserEffects.map { widgetId, browser in
            let name = getWidgetName(id: widgetId) ?? "Unknown"
            return Browser(name: name, browserEffect: browser)
        }.sorted(by: { a, b in a.name < b.name })
    }

    private func createImageEffect(widget: SettingsWidget) -> ImageEffect {
        ImageEffect(imageStorage: imageStorage, widgetId: widget.id)
    }

    private func resetImageEffects(widgets: [SettingsWidget]) {
        imageEffects.removeAll()
        for widget in widgets where widget.type == .image {
            let effect = createImageEffect(widget: widget)
            effect.effects = widget.getEffects(model: self)
            imageEffects[widget.id] = effect
        }
    }

    private func createTextEffect(widget: SettingsWidget) -> TextEffect {
        TextEffect(
            format: widget.text.formatString,
            backgroundColor: widget.text.backgroundColor,
            foregroundColor: widget.text.foregroundColor,
            fontSize: CGFloat(widget.text.fontSize),
            font: widget.text.font,
            fontDesign: widget.text.fontDesign.toSystem(),
            fontWeight: widget.text.fontWeight.toSystem(),
            fontMonospacedDigits: widget.text.fontMonospacedDigits,
            horizontalAlignment: widget.text.horizontalAlignment.toSystem(),
            width: widget.text.widthEnabled ? widget.text.width : nil,
            cornerRadius: Double(widget.text.cornerRadius),
            delay: widget.text.delay,
            timersEndTime: widget.text.timers.map {
                .now.advanced(by: .seconds(utcTimeDeltaFromNow(to: $0.endTime)))
            },
            stopwatches: widget.text.stopwatches.map { $0.clone() },
            checkboxes: widget.text.checkboxes.map(\.checked),
            ratings: widget.text.ratings.map(\.rating),
            lapTimes: widget.text.lapTimes.map(\.lapTimes)
        )
    }

    private func resetTextVideoEffects(widgets: [SettingsWidget]) {
        textEffects.removeAll()
        for widget in widgets where widget.type == .text {
            textEffects[widget.id] = createTextEffect(widget: widget)
        }
    }

    private func resetBrowserVideoEffects(widgets: [SettingsWidget]) {
        for effect in browserEffects.values {
            effect.stop()
        }
        browserEffects.removeAll()
        for widget in widgets where widget.type == .browser {
            updateBrowserResolution(widget: widget)
            guard let request = widget.browser.getRequest() else {
                continue
            }
            let effect = BrowserEffect(
                request: request,
                styleSheet: widget.browser.styleSheet,
                widget: widget.browser,
                filesDirectory: browserStorage.makePath(id: widget.browser.id),
                moblinAccess: widget.browser.moblinAccess,
                proxyServer: getHttpProxyServerEndpoint()
            )
            effect.effects = widget.getEffects(model: self)
            browserEffects[widget.id] = effect
        }
        moblinCloudMediaShareEffectsReset()
    }

    private func updateBrowserResolution(widget: SettingsWidget) {
        let size: CGSize
        switch widget.browser.resolution {
        case .manual:
            return
        case .stream:
            size = media.getCanvasSize()
        case .widgetFrame:
            guard let sceneWidget = findBrowserSceneWidget(widgetId: widget.id) else {
                return
            }
            size = browserWidgetFrameSize(layout: sceneWidget.layout)
        }
        let browser = widget.browser
        let width = max(Int(size.width.rounded()), 1)
        let height = max(Int(size.height.rounded()), 1)
        if browser.width != width {
            browser.width = width
        }
        if browser.height != height {
            browser.height = height
        }
    }

    private func browserWidgetFrameSize(layout: SettingsWidgetLayout) -> CGSize {
        let canvasSize = media.getCanvasSize()
        return CGSize(width: toPixels(layout.width, canvasSize.width),
                      height: toPixels(layout.height, canvasSize.height))
    }

    // Prefer the frame in the selected scene, as a widget may be in several scenes.
    private func findBrowserSceneWidget(widgetId: UUID) -> SettingsSceneWidget? {
        if let scene = getSelectedScene() {
            let drawnWidgets = makeSceneResolver().resolve(scene, includeRemote: true).localDrawnWidgets()
            if let drawnWidget = drawnWidgets.first(where: { $0.widget.id == widgetId }) {
                return drawnWidget.sceneWidget
            }
        }
        for scene in database.scenes {
            if let sceneWidget = scene.widgets.first(where: { $0.widgetId == widgetId }) {
                return sceneWidget
            }
        }
        return nil
    }

    func browserWidgetFrameChanged(sceneWidget: SettingsSceneWidget) {
        guard let widget = findWidget(id: sceneWidget.widgetId),
              widget.isBrowserWithWidgetFrameResolution()
        else {
            return
        }
        let size = browserWidgetFrameSize(layout: sceneWidget.layout)
        guard Int(size.width.rounded()) != widget.browser.width
            || Int(size.height.rounded()) != widget.browser.height
        else {
            return
        }
        resetSelectedScene(changeScene: false)
    }

    // The webpage is rendered at the frame size, so draw it unscaled to fill the frame.
    private func browserEffectSceneWidget(_ sceneWidget: SettingsSceneWidget,
                                          _ widget: SettingsWidget) -> SettingsSceneWidget
    {
        let sceneWidget = sceneWidget.clone()
        if widget.isBrowserWithWidgetFrameResolution() {
            sceneWidget.layout.size = max(sceneWidget.layout.width, sceneWidget.layout.height)
        }
        return sceneWidget
    }

    private func resetMapVideoEffects(widgets: [SettingsWidget]) {
        mapEffects.removeAll()
        for widget in widgets where widget.type == .map {
            let effect = database.debug.smoothMap
                ? SmoothMapEffect(widget: widget.map)
                : MapEffect(widget: widget.map)
            effect.effects = widget.getEffects(model: self)
            mapEffects[widget.id] = effect
        }
    }

    private func resetQrCodeVideoEffects(widgets: [SettingsWidget]) {
        qrCodeEffects.removeAll()
        for widget in widgets where widget.type == .qrCode {
            let effect = QrCodeEffect(widget: widget.qrCode.clone())
            effect.effects = widget.getEffects(model: self)
            qrCodeEffects[widget.id] = effect
        }
    }

    private func resetVideoSourceVideoEffects(widgets: [SettingsWidget]) {
        videoSourceEffects.removeAll()
        for widget in widgets where widget.type == .videoSource {
            let effect = VideoSourceEffect()
            effect.effects = widget.getEffects(model: self)
            videoSourceEffects[widget.id] = effect
        }
    }

    private func resetScoreboardVideoEffects(widgets: [SettingsWidget]) {
        scoreboardEffects.removeAll()
        for widget in widgets where widget.type == .scoreboard {
            scoreboardEffects[widget.id] = ScoreboardEffect(canvasSize: media.getCanvasSize())
        }
    }

    private func resetAlertsVideoEffects(widgets: [SettingsWidget]) {
        alertsEffects.removeAll()
        for widget in widgets where widget.type == .alerts {
            alertsEffects[widget.id] = AlertsEffect(
                settings: widget.alerts.clone(),
                delegate: self,
                mediaStorage: alertMediaStorage,
                bundledImages: database.alertsMediaGallery.bundledImages,
                bundledSounds: database.alertsMediaGallery.bundledSounds
            )
        }
    }

    private func resetVTuberVideoEffects(widgets: [SettingsWidget]) {
        vTuberEffects.removeAll()
        for widget in widgets where widget.type == .vTuber {
            let path = vTuberStorage.makePath(id: widget.vTuber.id)
            switch widget.vTuber.type {
            case .vrm:
                if #available(iOS 18, *) {
                    vTuberEffects[widget.id] = VTuberVrmEffect(
                        vrm: path,
                        cameraFieldOfView: widget.vTuber.cameraFieldOfView,
                        cameraPositionY: widget.vTuber.cameraPositionY
                    )
                }
            case .live2D:
                vTuberEffects[widget.id] = VTuberLive2DEffect(directory: path) { [weak self] in
                    self?.updateWidgetOutlines()
                }
            }
        }
    }

    private func resetPngTuberVideoEffects(widgets: [SettingsWidget]) {
        pngTuberEffects.removeAll()
        for widget in widgets where widget.type == .pngTuber {
            pngTuberEffects[widget.id] = PngTuberEffect(
                model: pngTuberStorage.makePath(id: widget.pngTuber.id),
                costume: 1
            )
        }
    }

    private func resetSnapshotVideoEffects(widgets: [SettingsWidget]) {
        snapshotEffects.removeAll()
        for widget in widgets where widget.type == .snapshot {
            let effect = SnapshotEffect(showtime: widget.snapshot.showtime)
            effect.effects = widget.getEffects(model: self)
            snapshotEffects[widget.id] = effect
        }
    }

    private func resetChatVideoEffects(widgets: [SettingsWidget]) {
        chatEffects.removeAll()
        for widget in widgets where widget.type == .chat {
            let effect = ChatEffect(chat: chatWidgetChat)
            effect.setSettings(settings: widget.chat)
            chatEffects[widget.id] = effect
        }
    }

    private func resetChatEmoteComboVideoEffects(widgets: [SettingsWidget]) {
        chatEmoteComboEffects.removeAll()
        for widget in widgets where widget.type == .chatEmoteCombo {
            let effect = ChatEmoteComboEffect(canvasSize: media.getCanvasSize())
            effect.setSettings(settings: widget.chatEmoteCombo)
            chatEmoteComboEffects[widget.id] = effect
        }
    }

    private func resetSlideshowVideoEffects(widgets: [SettingsWidget]) {
        slideshowEffects.removeAll()
        for widget in widgets where widget.type == .slideshow {
            var slides: [SlideshowEffectSlide] = []
            for slide in widget.slideshow.slides {
                guard let widgetId = slide.widgetId, let widget = findWidget(id: widgetId) else {
                    continue
                }
                let effect: VideoEffect
                switch widget.type {
                case .text:
                    effect = createTextEffect(widget: widget)
                case .image:
                    effect = createImageEffect(widget: widget)
                default:
                    continue
                }
                slides.append(SlideshowEffectSlide(widgetId: widgetId,
                                                   effect: effect,
                                                   time: Double(slide.time)))
            }
            slideshowEffects[widget.id] = SlideshowEffect(slides: slides)
        }
    }

    private func resetWheelOfLuckEffects(widgets: [SettingsWidget]) {
        wheelOfLuckEffects.removeAll()
        for widget in widgets where widget.type == .wheelOfLuck {
            wheelOfLuckEffects[widget.id] = WheelOfLuckEffect(canvasSize: media
                .getCanvasSize())
            { [weak self, weak widget] in
                guard let widget else {
                    return
                }
                widget.wheelOfLuck.appendResult(result: $0)
                self?.executeWheelOfLuckOptionFunction(widget: widget, optionId: $0.optionId)
            }
        }
    }

    private func resetBingoCardEffects(widgets: [SettingsWidget]) {
        bingoCardEffects.removeAll()
        for widget in widgets where widget.type == .bingoCard {
            bingoCardEffects[widget.id] = BingoCardEffect(canvasSize: media.getCanvasSize())
        }
    }

    private func resetPomodoroTimerEffects(widgets: [SettingsWidget]) {
        pomodoroTimerEffects.removeAll()
        for widget in widgets where widget.type == .pomodoroTimer {
            pomodoroTimerEffects[widget.id] = PomodoroTimerEffect(canvasSize: media.getCanvasSize())
            let pomodoroTimer = widget.pomodoroTimer
            pomodoroTimer.onPhaseChanged = { [weak self, weak pomodoroTimer] in
                guard let pomodoroTimer else {
                    return
                }
                self?.onPomodoroTimerPhaseChanged(pomodoroTimer, newPhase: $0)
            }
        }
    }

    private func onPomodoroTimerPhaseChanged(
        _ settings: SettingsWidgetPomodoroTimer,
        newPhase: PomodoroPhase
    ) {
        switch newPhase {
        case .focus:
            if let soundId = settings.breakToFocusSoundId {
                playPomodoroSound(soundId: soundId)
            }
            if !settings.breakToFocusChatMessage.isEmpty {
                sendChatMessage(message: settings.breakToFocusChatMessage)
            }
        case .shortBreak:
            if let soundId = settings.focusToBreakSoundId {
                playPomodoroSound(soundId: soundId)
            }
            if !settings.focusToBreakChatMessage.isEmpty {
                sendChatMessage(message: settings.focusToBreakChatMessage)
            }
        }
    }

    private func playPomodoroSound(soundId: UUID) {
        guard let url = getAlertSoundUrl(soundId: soundId) else {
            return
        }
        pomodoroAudioPlayer = try? AudioPlayer(contentsOf: url)
        pomodoroAudioPlayer?.play()
    }

    private func isQuickButtonOn(type: SettingsQuickButtonType) -> Bool {
        database.quickButtons.first(where: { $0.type == type })?.isOn ?? false
    }

    private func isFaceEnabled() -> Bool {
        let settings = database.face
        return settings.blurFaces || settings.blurText || settings.blurBackground || settings.showMoblin
    }

    private func setSceneId(id: UUID) {
        sceneSelector.selectedSceneId = id
        remoteControlStateChanged(state: RemoteControlState(scene: id))
        if isWatchLocal() {
            sendSceneToWatch(id: sceneSelector.selectedSceneId)
        }
        let showMediaPlayerControls = findEnabledScene(id: id)?.videoSource.cameraPosition == .mediaPlayer
        if showMediaPlayerControls != streamOverlay.showMediaPlayerControls {
            streamOverlay.showMediaPlayerControls = showMediaPlayerControls
        }
    }

    private func sceneUpdatedOff() {
        media.unregisterAllEffects()
        createGlobalVideoEffects()
        for effect in browserEffects.values {
            effect.stop()
        }
    }

    private func sceneUpdatedOn(scene: SettingsScene, resolver: SceneResolver, attachCamera: Bool) {
        let resolvedScene = resolver.resolve(scene, includeRemote: true)
        var effects: [VideoEffect] = []
        if database.color.lutEnabled, database.color.space.isAppleLog() {
            effects.append(lutEffect)
        }
        for lut in database.color.allLuts() {
            guard lut.enabled, let lutEffect = lutEffects[lut.id] else {
                continue
            }
            effects.append(lutEffect)
        }
        var needsSpeechToText = false
        enabledAlertsEffects.removeAll()
        enabledSnapshotEffects.removeAll()
        enabledChatEffects.removeAll()
        enabledChatEmoteComboEffects.removeAll()
        let faceEffectsVideoSourceIds =
            makeFaceEffectsVideoSourceIds(drawnWidgets: resolvedScene.drawnWidgets())
        effects += registerGlobalVideoEffects(scene: scene, videoSourceIds: faceEffectsVideoSourceIds)
        addSceneEffects(resolvedScene.drawnWidgets(), &effects, &needsSpeechToText)
        for effect in enabledAlertsEffects {
            effect.setVideoSources(scene: scene.faceEffectsEnabled, ids: faceEffectsVideoSourceIds)
        }
        if !drawOnStream.lines.isEmpty {
            effects.append(drawOnStreamEffect)
        }
        effects += registerGlobalVideoEffectsOnTop()
        media.setPendingAfterAttachEffects(effects: effects,
                                           rotation: scene.videoSourceRotation,
                                           mirror: scene.mirror)
        for effect in browserEffects.values where !effects.contains(effect) {
            effect.setSceneWidget(sceneWidget: nil, crops: [])
        }
        for effect in mapEffects.values where !effects.contains(effect) {
            effect.setSceneWidget(sceneWidget: nil)
        }
        for effect in chatEffects.values where !effects.contains(effect) {
            effect.stop()
        }
        for (id, scoreboardEffect) in scoreboardEffects where !effects.contains(scoreboardEffect) {
            if isWatchLocal() {
                sendRemoveScoreboardToWatch(id: id)
            }
        }
        media.setSpeechToText(enabled: needsSpeechToText)
        if attachCamera {
            attachSingleLayout(scene: scene, resolver: resolver)
        } else {
            media.usePendingAfterAttachEffects()
            updateCameraPreviewWidgets(resolvedScene: resolvedScene)
        }
        // To do: Should update on first frame in draw effect instead.
        if !drawOnStream.lines.isEmpty {
            drawOnStreamEffect.updateOverlay(
                videoSize: media.getCanvasSize(),
                size: drawOnStreamSize,
                lines: drawOnStream.lines,
                mirror: isFrontCameraMirroredOnScreenOnly()
            )
        }
    }

    private func addSceneEffects(
        _ drawnWidgets: [ResolvedSceneWidget],
        _ effects: inout [VideoEffect],
        _ needsSpeechToText: inout Bool
    ) {
        for drawnWidget in drawnWidgets {
            let sceneWidget = drawnWidget.sceneWidget
            let widget = drawnWidget.widget
            switch widget.type {
            case .image:
                addSceneImageEffects(sceneWidget, widget, &effects)
            case .text:
                addSceneTextEffects(sceneWidget, widget, &effects, &needsSpeechToText)
            case .browser:
                addSceneBrowserEffects(sceneWidget, widget, drawnWidgets, &effects, &needsSpeechToText)
            case .crop:
                addSceneCropEffects(widget, drawnWidgets, &effects)
            case .map:
                addSceneMapEffects(sceneWidget, widget, &effects)
            case .scene:
                break
            case .slideshow:
                addSceneSlideshowEffects(sceneWidget, widget, &effects)
            case .qrCode:
                addSceneQrCodeEffects(sceneWidget, widget, &effects)
            case .alerts:
                addSceneAlertsEffects(sceneWidget, widget, &effects, &needsSpeechToText)
            case .videoSource:
                addSceneVideoSourceEffects(sceneWidget, widget, &effects)
            case .scoreboard:
                addSceneScoreboardEffects(sceneWidget, widget, &effects)
            case .vTuber:
                addSceneVTuberEffects(sceneWidget, widget, &effects)
            case .pngTuber:
                addScenePngTuberEffects(sceneWidget, widget, &effects)
            case .snapshot:
                addSceneSnapshotEffects(sceneWidget, widget, &effects)
            case .chat:
                addSceneChatEffects(sceneWidget, widget, &effects)
            case .chatEmoteCombo:
                addSceneChatEmoteComboEffects(sceneWidget, widget, &effects)
            case .wheelOfLuck:
                addSceneWheelOfLuckEffects(sceneWidget, widget, &effects)
            case .bingoCard:
                addSceneBingoCardEffects(sceneWidget, widget, &effects)
            case .pomodoroTimer:
                addScenePomodoroTimerEffects(sceneWidget, widget, &effects)
            }
        }
    }

    private func addSceneImageEffects(_ sceneWidget: SettingsSceneWidget,
                                      _ widget: SettingsWidget,
                                      _ effects: inout [VideoEffect])
    {
        guard let effect = imageEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effects.append(effect)
    }

    private func addSceneTextEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect],
        _ needsSpeechToText: inout Bool
    ) {
        guard let effect = textEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effects.append(effect)
        if widget.text.needsSubtitles {
            needsSpeechToText = true
        }
    }

    private func addSceneBrowserEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ drawnWidgets: [ResolvedSceneWidget],
        _ effects: inout [VideoEffect],
        _ needsSpeechToText: inout Bool
    ) {
        guard let effect = browserEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(
            sceneWidget: browserEffectSceneWidget(sceneWidget, widget),
            crops: findWidgetCrops(drawnWidgets, widget.id)
        )
        effects.append(effect)
        if widget.browser.moblinAccess, widget.browser.speechToText {
            needsSpeechToText = true
        }
    }

    private func addSceneCropEffects(
        _ widget: SettingsWidget,
        _ drawnWidgets: [ResolvedSceneWidget],
        _ effects: inout [VideoEffect]
    ) {
        let sourceWidgetId = widget.crop.sourceWidgetId
        guard let effect = browserEffects[sourceWidgetId], !effects.contains(effect) else {
            return
        }
        let sourceWidget = drawnWidgets.first(where: { $0.widget.id == sourceWidgetId })
        effect.setSceneWidget(
            sceneWidget: sourceWidget.map { browserEffectSceneWidget($0.sceneWidget, $0.widget) },
            crops: findWidgetCrops(drawnWidgets, sourceWidgetId)
        )
        effects.append(effect)
    }

    private func addSceneMapEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = mapEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effects.append(effect)
    }

    private func addSceneSlideshowEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = slideshowEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effects.append(effect)
    }

    private func addSceneQrCodeEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = qrCodeEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effects.append(effect)
    }

    private func addSceneAlertsEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect],
        _ needsSpeechToText: inout Bool
    ) {
        guard let effect = alertsEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setLayout(sceneWidget.layout)
        enabledAlertsEffects.append(effect)
        effects.append(effect)
        if widget.alerts.needsSubtitles {
            needsSpeechToText = true
        }
    }

    private func addSceneVideoSourceEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = videoSourceEffects[widget.id], !effects.contains(effect) else {
            return
        }
        if let videoSourceId = getVideoSourceId(cameraId: widget.videoSource.toCameraId()) {
            effect.setVideoSourceId(videoSourceId: videoSourceId)
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effect.setSettings(settings: widget.videoSource.toEffectSettings())
        effects.append(effect)
    }

    private func addSceneScoreboardEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = getScoreboardEffect(id: widget.id), !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effect.update(scoreboard: widget.scoreboard,
                      config: getModularScoreboardConfig(scoreboard: widget.scoreboard),
                      players: database.scoreboardPlayers)
        if isWatchLocal() {
            switch widget.scoreboard.sport {
            case .padel:
                sendUpdatePadelScoreboardToWatch(id: widget.id, padel: widget.scoreboard.padel)
            case .generic:
                sendUpdateGenericScoreboardToWatch(id: widget.id, generic: widget.scoreboard.generic)
            default:
                break
            }
        }
        effects.append(effect)
    }

    private func addSceneVTuberEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = vTuberEffects[widget.id], !effects.contains(effect) else {
            return
        }
        if let videoSourceId = getVideoSourceId(cameraId: widget.vTuber.toCameraId()) {
            effect.setVideoSourceId(videoSourceId: videoSourceId)
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effect.setSettings(
            cameraFieldOfView: widget.vTuber.cameraFieldOfView,
            cameraPositionY: widget.vTuber.cameraPositionY,
            mirror: widget.vTuber.mirror,
            sensitivity: widget.vTuber.sensitivity,
            armsAngle: widget.vTuber.armsAngle
        )
        effects.append(effect)
    }

    private func addScenePngTuberEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = pngTuberEffects[widget.id], !effects.contains(effect) else {
            return
        }
        if let videoSourceId = getVideoSourceId(cameraId: widget.pngTuber.toCameraId()) {
            effect.setVideoSourceId(videoSourceId: videoSourceId)
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effect.setSettings(mirror: widget.pngTuber.mirror, sensitivity: widget.pngTuber.sensitivity)
        effects.append(effect)
    }

    private func addSceneSnapshotEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = snapshotEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        enabledSnapshotEffects.append(effect)
        effects.append(effect)
    }

    private func addSceneChatEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = chatEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone(), canvasSize: media.getCanvasSize())
        effect.start()
        enabledChatEffects.append(effect)
        effects.append(effect)
    }

    private func addSceneChatEmoteComboEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = chatEmoteComboEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effect.setSettings(settings: widget.chatEmoteCombo)
        enabledChatEmoteComboEffects.append(effect)
        effects.append(effect)
    }

    private func addSceneWheelOfLuckEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = wheelOfLuckEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effect.setSettings(settings: widget.wheelOfLuck)
        effects.append(effect)
    }

    private func addSceneBingoCardEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = bingoCardEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effect.setSettings(settings: widget.bingoCard)
        effects.append(effect)
    }

    private func addScenePomodoroTimerEffects(
        _ sceneWidget: SettingsSceneWidget,
        _ widget: SettingsWidget,
        _ effects: inout [VideoEffect]
    ) {
        guard let effect = pomodoroTimerEffects[widget.id], !effects.contains(effect) else {
            return
        }
        effect.setSceneWidget(sceneWidget: sceneWidget.clone())
        effect.setSettings(settings: widget.pomodoroTimer)
        effects.append(effect)
    }

    private func updateRemoteSceneSettings() {
        guard !remoteSceneSettingsUpdating else {
            return
        }
        remoteSceneSettingsUpdating = true
        remoteControlAssistantSetRemoteSceneSettings()
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(1)) {
            self.remoteSceneSettingsUpdating = false
            if self.remoteSceneSettingsUpdateRequested {
                self.remoteSceneSettingsUpdateRequested = false
                self.updateRemoteSceneSettings()
            }
        }
    }

    private func isRemoteSceneWidget(id: UUID) -> Bool {
        remoteSceneWidgets.contains { $0.id == id }
    }

    private func getLocalAndRemoteWidgets() -> [SettingsWidget] {
        database.widgets + remoteSceneWidgets
    }

    private func findWidgetCrops(_ drawnWidgets: [ResolvedSceneWidget],
                                 _ sourceWidgetId: UUID) -> [WidgetCrop]
    {
        drawnWidgets
            .filter { $0.widget.type == .crop && $0.widget.crop.sourceWidgetId == sourceWidgetId }
            .map { WidgetCrop(crop: $0.widget.crop.clone(), sceneWidget: $0.sceneWidget.clone()) }
    }

    func isSceneShownInSelectedScene(scene: SettingsScene) -> Bool {
        guard let selectedScene = getSelectedScene() else {
            return false
        }
        return selectedScene === scene || resolveScene(selectedScene).showsScene(scene)
    }

    func isCaptureDeviceWidget(widget: SettingsWidget) -> Bool {
        switch widget.type {
        case .scene:
            guard let sceneId = widget.scene.sceneId, let scene = database.findScene(id: sceneId) else {
                return false
            }
            return resolveScene(scene, includeDisabledSceneWidgets: true).widgets.contains {
                $0.widget.type != .scene && isCaptureDeviceWidget(widget: $0.widget)
            }
        case .videoSource:
            return isCaptureDeviceVideoSource(videoSource: widget.videoSource.videoSource)
        case .vTuber:
            return isCaptureDeviceVideoSource(videoSource: widget.vTuber.videoSource)
        case .pngTuber:
            return isCaptureDeviceVideoSource(videoSource: widget.pngTuber.videoSource)
        default:
            return false
        }
    }

    private func isCaptureDeviceVideoSource(videoSource: SettingsVideoSource) -> Bool {
        videoSource.isCaptureDevice() || (isMac() && videoSource.cameraPosition == .screenCapture)
    }

    private func updateTextWidgetsLapTimes(now: Date) {
        for widget in database.widgets where widget.type == .text {
            guard !widget.text.lapTimes.isEmpty else {
                continue
            }
            let now = now.timeIntervalSince1970
            for lapTimes in widget.text.lapTimes {
                let lastIndex = lapTimes.lapTimes.endIndex - 1
                guard lastIndex >= 0, let currentLapStartTime = lapTimes.currentLapStartTime else {
                    continue
                }
                lapTimes.lapTimes[lastIndex] = now - currentLapStartTime
            }
            for effect in getTextEffects(id: widget.id) {
                effect.setLapTimes(lapTimes: widget.text.lapTimes.map(\.lapTimes))
            }
        }
    }

    func updateTextEffects(now: Date, timestamp: ContinuousClock.Instant) {
        guard !textEffects.isEmpty else {
            return
        }
        updateTextWidgetsLapTimes(now: now)
        let variables = createVariables(now: now, timestamp: timestamp)
        remoteControlAssistantSetRemoteSceneDataVariables(variables: variables)
        let remoteVariables = remoteSceneData.textStats?.toVariables()
        for (widgetId, effect) in textEffects {
            if let variables = isRemoteSceneWidget(id: widgetId) ? remoteVariables : variables {
                effect.updateVariables(variables: variables)
            }
        }
        for effect in slideshowEffects.values {
            for slide in effect.slides {
                if let textEffect = slide.effect as? TextEffect,
                   let variables = isRemoteSceneWidget(id: slide.widgetId) ? remoteVariables : variables
                {
                    textEffect.updateVariables(variables: variables)
                }
            }
        }
    }

    private func getBuiltinCameraDevicesInScene(scene: SettingsScene,
                                                devices: inout [CaptureDevice],
                                                resolver: SceneResolver)
    {
        for drawnWidget in resolver.resolve(scene).drawnWidgets() {
            let widget = drawnWidget.widget
            switch widget.type {
            case .videoSource:
                getBuiltinCameraDevices(videoSource: widget.videoSource.videoSource, devices: &devices)
            case .vTuber:
                getBuiltinCameraDevices(videoSource: widget.vTuber.videoSource, devices: &devices)
            case .pngTuber:
                getBuiltinCameraDevices(videoSource: widget.pngTuber.videoSource, devices: &devices)
            default:
                break
            }
        }
    }

    private func getBuiltinCameraDevices(videoSource: SettingsVideoSource, devices: inout [CaptureDevice]) {
        if let cameraId = videoSource.getCaptureDeviceCameraId(),
           let device = AVCaptureDevice(uniqueID: cameraId),
           !devices.contains(where: { $0.device == device })
        {
            devices.append(makeCaptureDevice(device: device))
        }
    }

    private func updateTimers(
        _ text: SettingsWidgetText,
        _ textEffect: TextEffect,
        _ parts: [TextFormatPart]
    ) {
        let length = parts.count(where: { $0 == .timer })
        text.timers.truncate(length: length, create: { .init() })
        textEffect.setTimersEndTime(endTimes: text.timers.map {
            .now.advanced(by: .seconds(utcTimeDeltaFromNow(to: $0.endTime)))
        })
    }

    private func updateStopwatches(
        _ text: SettingsWidgetText,
        _ textEffect: TextEffect,
        _ parts: [TextFormatPart]
    ) {
        let length = parts.count(where: { $0 == .stopwatch })
        text.stopwatches.truncate(length: length, create: { .init() })
        textEffect.setStopwatches(stopwatches: text.stopwatches.map { $0.clone() })
    }

    private func updateCheckboxes(
        _ text: SettingsWidgetText,
        _ textEffect: TextEffect,
        _ parts: [TextFormatPart]
    ) {
        let length = parts.count(where: { $0 == .checkbox })
        text.checkboxes.truncate(length: length, create: { .init() })
        textEffect.setCheckboxes(checkboxes: text.checkboxes.map(\.checked))
    }

    private func updateRatings(
        _ text: SettingsWidgetText,
        _ textEffect: TextEffect,
        _ parts: [TextFormatPart]
    ) {
        let length = parts.count(where: { $0 == .rating })
        text.ratings.truncate(length: length, create: { .init() })
        textEffect.setRatings(ratings: text.ratings.map(\.rating))
    }

    private func updateLapTimes(
        _ text: SettingsWidgetText,
        _ textEffect: TextEffect,
        _ parts: [TextFormatPart]
    ) {
        let length = parts.count(where: { $0 == .lapTimes })
        text.lapTimes.truncate(length: length, create: { .init() })
        textEffect.setLapTimes(lapTimes: text.lapTimes.map(\.lapTimes))
    }

    private func updateSubtitles(_ text: SettingsWidgetText, _: TextEffect?, _ parts: [TextFormatPart]) {
        text.subtitles.removeAll()
        for part in parts {
            switch part {
            case let .subtitles(identifier):
                let item = SettingsWidgetTextSubtitles()
                item.identifier = identifier
                text.subtitles.append(item)
            default:
                break
            }
        }
        text.needsSubtitles = !text.subtitles.isEmpty
        reloadSpeechToText()
    }
}
