import Foundation

private func updateQuickButtons(_ quickButtons: SettingsQuickButtons, _ new: SettingsQuickButtons) {
    quickButtons.enableScroll = new.enableScroll
    quickButtons.twoColumns = new.twoColumns
    quickButtons.bigButtons = new.bigButtons
    quickButtons.showName = new.showName
}

private func updateShow(_ show: SettingsShow, _ new: SettingsShow) {
    show.stream = new.stream
    show.cameras = new.cameras
    show.microphone = new.microphone
    show.zoom = new.zoom
    show.obsStatus = new.obsStatus
    show.events = new.events
    show.chat = new.chat
    show.viewers = new.viewers
    show.audioLevel = new.audioLevel
    show.systemMonitor = new.systemMonitor
    show.location = new.location
    show.ingests = new.ingests
    show.moblink = new.moblink
    show.remoteControl = new.remoteControl
    show.moblinCloud = new.moblinCloud
    show.djiDevices = new.djiDevices
    show.gameController = new.gameController
    show.speed = new.speed
    show.uptime = new.uptime
    show.bonding = new.bonding
    show.bondingRtts = new.bondingRtts
    show.catPrinter = new.catPrinter
    show.workoutDevice = new.workoutDevice
    show.zoomPresets = new.zoomPresets
    show.zoomSlider = new.zoomSlider
}

extension Model {
    func remoteControlGetDisplay() -> SettingsDisplay {
        database.display
    }

    func remoteControlPatchDisplay(patch: RemoteControlJsonValue) throws -> Bool {
        guard let patched = try remoteControlPatched(database.display, patch) else {
            return false
        }
        return remoteControlUpdateDisplay(display: patched)
    }

    func remoteControlUpdateDisplay(display new: SettingsDisplay) -> Bool {
        let display = database.display
        guard isValidRemoteControlDisplayUpdate(display: display, new: new) else {
            return false
        }
        updateQuickButtons(display.quickButtons, new.quickButtons)
        updateDisplayButtons(display, new)
        if display.streamButtonColor != new.streamButtonColor {
            display.streamButtonColor = new.streamButtonColor
            display.streamButtonColorColor = new.streamButtonColor.color()
        }
        updateShow(display.show, new.show)
        display.bigAudioLevelMeter = new.bigAudioLevelMeter
        display.zoomAndSceneButtonsLayout = new.zoomAndSceneButtonsLayout
        display.zoomAndSceneBigButtons = new.zoomAndSceneBigButtons
        updateDisplayGeneral(display, new)
        return true
    }

    private func updateDisplayButtons(_ display: SettingsDisplay, _ new: SettingsDisplay) {
        var changes = ChangeTracker()
        let buttons = new.buttons.compactMap { newButton -> SettingsQuickButton? in
            guard let button = display.buttons.first(where: { $0.id == newButton.id }) else {
                return nil
            }
            changes.apply(&button.enabled, newButton.enabled)
            changes.apply(&button.page, newButton.page)
            if changes.apply(&button.backgroundColor, newButton.backgroundColor) {
                button.color = newButton.backgroundColor.color()
            }
            return button
        }
        changes.applyItems(&display.buttons, buttons)
        if changes.changed {
            updateQuickButtonPairs()
        }
    }

    private func updateDisplayGeneral(_ display: SettingsDisplay, _ new: SettingsDisplay) {
        var changes = ChangeTracker()
        if changes.apply(&display.externalDisplayContent, new.externalDisplayContent) {
            setExternalDisplayContent()
        }
        var names = ChangeTracker()
        let networkInterfaceNames = new.networkInterfaceNames.compactMap { newName in
            let name = display.networkInterfaceNames.first(where: { $0.id == newName.id })
            if let name {
                names.apply(&name.name, newName.name)
            }
            return name
        }
        names.applyItems(&display.networkInterfaceNames, networkInterfaceNames)
        if names.changed {
            networkInterfaceNamesUpdated()
        }
        display.lowBitrateWarning = new.lowBitrateWarning
        display.startStopRecordingConfirmations = new.startStopRecordingConfirmations
        if changes.apply(&display.vibrate, new.vibrate) {
            setAllowHapticsAndSystemSoundsDuringRecording()
        }
        if changes.apply(&display.autoRotateToPortrait, new.autoRotateToPortrait) {
            updateAutoRotateToPortrait()
        }
        if display.portrait != new.portrait {
            setDisplayPortrait(portrait: new.portrait)
        }
        if changes.apply(&display.portraitVideoOffsetFromTop, new.portraitVideoOffsetFromTop) {
            portraitVideoOffsetFromTop = new.portraitVideoOffsetFromTop
        }
    }
}
