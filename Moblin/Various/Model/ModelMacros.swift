import AVFoundation
import Foundation

extension Model {
    func startMacro(macro: SettingsMacrosMacro) {
        guard !macro.running else {
            return
        }
        macro.running = true
        macro.nextActionIndex = 0
        macro.repeatCurrentCount = 0
        macro.delayed = false
        macro.waitingForEventAction = nil
        macro.eventQueue.removeAll()
        macro.variables.removeAll()
        macro.stack = [macro]
        remoteControlMacrosStateChanged()
        executeNextAction(macro: macro)
    }

    func startMacro(id: UUID) {
        guard let macro = database.macros.macros.first(where: { $0.id == id }) else {
            return
        }
        startMacro(macro: macro)
    }

    func stopMacro(macro: SettingsMacrosMacro) {
        guard macro.running else {
            return
        }
        macro.running = false
        macro.finished = false
        for macro in macro.stack {
            macro.delayTimer.stop()
            macro.finishedTimer.stop()
            macro.waitingForEventAction = nil
        }
        macro.stack.removeAll()
        macro.eventQueue.removeAll()
        remoteControlMacrosStateChanged()
    }

    func stopAllMacros() {
        for macro in database.macros.macros {
            stopMacro(macro: macro)
        }
    }

    func stopMacro(id: UUID) {
        guard let macro = database.macros.macros.first(where: { $0.id == id }) else {
            return
        }
        stopMacro(macro: macro)
    }

    func toggleMacroStartStop(id: UUID) {
        guard let macro = database.macros.macros.first(where: { $0.id == id }) else {
            return
        }
        if macro.running {
            stopMacro(macro: macro)
        } else if !macro.finished {
            startMacro(macro: macro)
        }
    }

    func autoStartMacros() {
        for macro in database.macros.macros where macro.runAtAppStart {
            startMacro(macro: macro)
        }
    }

    func macrosEventOccurred(_ event: MacroEvent) {
        var anyRunning = false
        for macro in database.macros.macros where macro.running {
            macro.eventQueue.append(event)
            if macro.eventQueue.count > 100 {
                macro.eventQueue.removeFirst()
            }
            anyRunning = true
        }
        guard anyRunning else {
            return
        }
        DispatchQueue.main.async {
            for macro in self.database.macros.macros where macro.running {
                self.continueMacroIfQueuedEventMatches(macro: macro)
            }
        }
    }

    private func continueMacroIfQueuedEventMatches(macro: SettingsMacrosMacro) {
        guard let currentMacro = macro.stack.last,
              let action = currentMacro.waitingForEventAction,
              takeQueuedEvent(macro: macro, action: action)
        else {
            return
        }
        currentMacro.waitingForEventAction = nil
        executeNextAction(macro: macro)
    }

    private func takeQueuedEvent(macro: SettingsMacrosMacro, action: SettingsMacrosAction) -> Bool {
        while !macro.eventQueue.isEmpty {
            let event = macro.eventQueue.removeFirst()
            if action.matches(event: event) {
                macro.variables.set(event.variables)
                return true
            }
        }
        return false
    }

    func getRemoteControlMacros() -> [RemoteControlMacro] {
        database.macros.macros.map { RemoteControlMacro(id: $0.id, name: $0.name, running: $0.running) }
    }

    func remoteControlMacrosStateChanged() {
        remoteControlStateChanged(
            state: RemoteControlState(macros: getRemoteControlMacros())
        )
    }

    func isMacrosWeatherNeeded() -> Bool {
        macrosTextFormatActions().contains(where: \.needsWeather)
    }

    func isMacrosGeographyNeeded() -> Bool {
        macrosTextFormatActions().contains(where: \.needsGeography)
    }

    func isMacrosGForceNeeded() -> Bool {
        macrosTextFormatActions().contains(where: \.needsGForce)
    }

    func macrosTextFormatChanged() {
        for action in macrosTextFormatActions() {
            let parts = loadTextFormat(format: macrosActionTextFormat(action: action))
            action.needsWeather = parts.isWeatherVariable()
            action.needsGeography = parts.isGeographyVariable()
            action.needsGForce = parts.isGForceVariable()
        }
        startTextVariableManagers()
    }

    private func macrosTextFormatActions() -> [SettingsMacrosAction] {
        database.macros.macros.flatMap {
            $0.actions.filter {
                switch $0.function {
                case .sendChatMessage, .notification, .ifCondition:
                    true
                default:
                    false
                }
            }
        }
    }

    private func macrosActionTextFormat(action: SettingsMacrosAction) -> String {
        switch action.function {
        case .ifCondition:
            "\(action.ifValue) \(action.ifOtherValue)"
        case .notification:
            action.notificationMessage
        default:
            action.chatMessage
        }
    }

    func removeDeadMacrosSettings() {
        for macro in database.macros.macros {
            for action in macro.actions {
                action.sceneIds = action.sceneIds.filter { id in
                    database.scenes.map(\.id).contains(id)
                }
                action.djiDevices = action.djiDevices.filter { id in
                    database.djiDevices.devices.map(\.id).contains(id)
                }
            }
        }
    }

    private func processMacroEnded(macro: SettingsMacrosMacro,
                                   currentMacro: SettingsMacrosMacro)
    {
        currentMacro.repeatCurrentCount += 1
        let shouldRepeat: Bool = switch currentMacro.repeatMode {
        case .forever:
            true
        case .count:
            currentMacro.repeatCurrentCount < currentMacro.repeatCount
        case .off:
            false
        }
        if shouldRepeat {
            currentMacro.nextActionIndex = 0
            let timeout = currentMacro.delayed ? 0.0 : 1.0
            currentMacro.delayed = false
            currentMacro.delayTimer.startSingleShot(timeout: timeout) {
                self.executeNextAction(macro: macro)
            }
            return
        }
        currentMacro.running = false
        currentMacro.finished = true
        currentMacro.finishedTimer.startSingleShot(timeout: 2.0) {
            currentMacro.finished = false
        }
        macro.stack.removeLast()
        if macro.stack.isEmpty {
            remoteControlMacrosStateChanged()
        }
        executeNextAction(macro: macro)
    }

    private func executeNextAction(macro: SettingsMacrosMacro) {
        guard let currentMacro = macro.stack.last else {
            return
        }
        guard currentMacro.nextActionIndex < currentMacro.actions.count else {
            processMacroEnded(macro: macro, currentMacro: currentMacro)
            return
        }
        let action = currentMacro.actions[currentMacro.nextActionIndex]
        currentMacro.nextActionIndex += 1
        let executeNext: Bool = switch action.function {
        case .scene:
            executeScene(action: action)
        case .enableDisableScenes:
            executeEnableDisableScenes(action: action)
        case .autoSceneSwitcher:
            executeAutoSceneSwitcher(action: action)
        case .zoom:
            executeZoom(action: action)
        case .gimbalPreset:
            executeGimbalPreset(action: action)
        case .sendChatMessage:
            executeSendChatMessage(action: action, variables: macro.variables)
        case .notification:
            executeNotification(currentMacro: currentMacro, action: action, variables: macro.variables)
        case .playSound:
            executePlaySound(action: action)
        case .sendTwitchShoutout:
            executeSendTwitchShoutout(variables: macro.variables)
        case .delay:
            executeDelay(currentMacro: currentMacro,
                         action: action,
                         macro: macro)
        case .waitForEvent:
            executeWaitForEvent(currentMacro: currentMacro, action: action, macro: macro)
        case .ifCondition:
            executeIfCondition(currentMacro: currentMacro, action: action, variables: macro.variables)
        case .macro:
            executeMacro(action: action, macro: macro)
        case .djiDevices:
            executeDjiDevices(action: action)
        case .record:
            executeRecord(action: action)
        case .mute:
            executeMute(action: action)
        case .torch:
            executeTorch(action: action)
        case .snapshot:
            executeSnapshot()
        case .filters:
            executeFilters(action: action)
        case .reaction:
            executeReaction(action: action)
        case nil:
            true
        }
        if executeNext {
            executeNextAction(macro: macro)
        }
    }

    private func executeScene(action: SettingsMacrosAction) -> Bool {
        if let sceneId = action.sceneId {
            selectScene(id: sceneId)
        }
        return true
    }

    private func executeEnableDisableScenes(action: SettingsMacrosAction) -> Bool {
        guard database.scenes.contains(where: { action.sceneIds.contains($0.id) }) else {
            return true
        }
        for scene in database.scenes {
            scene.enabled = action.sceneIds.contains(scene.id)
        }
        scenesChanged()
        return true
    }

    private func executeAutoSceneSwitcher(action: SettingsMacrosAction) -> Bool {
        setAutoSceneSwitcher(id: action.autoSceneSwitcherId)
        return true
    }

    private func executeZoom(action: SettingsMacrosAction) -> Bool {
        setZoomX(x: action.zoomX, rate: database.camera.zoom.speed)
        return true
    }

    private func executeGimbalPreset(action: SettingsMacrosAction) -> Bool {
        if let gimbalPresetId = action.gimbalPresetId {
            moveToGimbalPreset(id: gimbalPresetId)
        }
        return true
    }

    private func executeSendChatMessage(action: SettingsMacrosAction, variables: MacroVariables) -> Bool {
        sendChatMessage(message: formatPlainText(formatString: variables.substitute(action.chatMessage)))
        return true
    }

    private func executeNotification(currentMacro: SettingsMacrosMacro,
                                     action: SettingsMacrosAction,
                                     variables: MacroVariables) -> Bool
    {
        let text = formatPlainText(formatString: variables.substitute(action.notificationMessage))
        let post = ChatPost(id: chatPostId,
                            messageId: nil,
                            displayName: currentMacro.name,
                            user: currentMacro.name,
                            userId: nil,
                            userColor: database.chat.usernameColor,
                            userBadges: [],
                            segments: makeChatPostTextSegments(text: text),
                            timestamp: statusOther.digitalClock,
                            timestampTime: .now,
                            isAction: false,
                            isSubscriber: false,
                            bits: nil,
                            highlight: ChatHighlight.makeMacroNotification(),
                            live: true,
                            filter: nil,
                            platform: nil,
                            sourceChannelIcon: nil,
                            isFromOtherChannel: false,
                            state: ChatPostState())
        chatPostId += 1
        chatActivityFeed.appendMessage(post: post)
        quickButtonChatAlerts.appendMessage(post: post)
        return true
    }

    private func executePlaySound(action: SettingsMacrosAction) -> Bool {
        if let soundId = action.soundId {
            playSoundBoardSound(soundId: soundId)
        }
        return true
    }

    private func executeSendTwitchShoutout(variables: MacroVariables) -> Bool {
        if let channelId = variables.get(.twitchRaidChannelId) {
            sendTwitchShoutout(channelId: channelId)
        }
        return true
    }

    private func executeDelay(currentMacro: SettingsMacrosMacro,
                              action: SettingsMacrosAction,
                              macro: SettingsMacrosMacro) -> Bool
    {
        for macro in macro.stack {
            macro.delayed = true
        }
        currentMacro.delayTimer.startSingleShot(timeout: action.delay) {
            self.executeNextAction(macro: macro)
        }
        return false
    }

    private func executeMacro(action: SettingsMacrosAction, macro: SettingsMacrosMacro) -> Bool {
        guard let subMacro = database.macros.macros.first(where: { $0.id == action.macroId }),
              !macro.stack.contains(where: { $0.id == subMacro.id })
        else {
            return true
        }
        macro.stack.append(subMacro.copy())
        return true
    }

    private func executeIfCondition(currentMacro: SettingsMacrosMacro,
                                    action: SettingsMacrosAction,
                                    variables: MacroVariables) -> Bool
    {
        let value = formatPlainText(formatString: variables.substitute(action.ifValue))
        let otherValue = formatPlainText(formatString: variables.substitute(action.ifOtherValue))
        if !action.ifComparison.evaluate(value: value, otherValue: otherValue) {
            currentMacro.nextActionIndex += action.ifRunCount
        }
        return true
    }

    private func executeWaitForEvent(currentMacro: SettingsMacrosMacro,
                                     action: SettingsMacrosAction,
                                     macro: SettingsMacrosMacro) -> Bool
    {
        if takeQueuedEvent(macro: macro, action: action) {
            return true
        }
        currentMacro.waitingForEventAction = action
        return false
    }

    private func executeFilters(action: SettingsMacrosAction) -> Bool {
        for filter in SettingsQuickButtonType.filters() {
            let on = action.filters.contains(filter)
            switch filter {
            case .pixellate:
                setPixellateQuickButton(on: on)
            case .movie:
                setFilterQuickButton(type: .movie, on: on)
            case .grayScale:
                setFilterQuickButton(type: .grayScale, on: on)
            case .sepia:
                setFilterQuickButton(type: .sepia, on: on)
            case .triple:
                setFilterQuickButton(type: .triple, on: on)
            case .twin:
                setFilterQuickButton(type: .twin, on: on)
            case .fourThree:
                setFilterQuickButton(type: .fourThree, on: on)
            case .crt:
                setFilterQuickButton(type: .crt, on: on)
            case .pinch:
                setPinchQuickButton(on: on)
            case .whirlpool:
                setWhirlpoolQuickButton(on: on)
            case .poll:
                setPollQuickButton(on: on)
            case .blurFaces:
                setBlurFaces(on: on)
            case .privacy:
                setPrivacy(on: on)
            case .beauty:
                setBeautyQuickButton(on: on)
            case .moblinInMouth:
                setMoblinInMouth(on: on)
            case .cameraMan:
                setCameraManQuickButton(on: on)
            default:
                logger.info("macro: Filter button \(filter) not supported")
            }
        }
        return true
    }

    private func executeDjiDevices(action: SettingsMacrosAction) -> Bool {
        reloadDjiDevices(enabledDeviceIds: action.djiDevices)
        return true
    }

    private func executeRecord(action: SettingsMacrosAction) -> Bool {
        if action.record {
            startRecording()
        } else {
            stopRecording()
        }
        return true
    }

    private func executeMute(action: SettingsMacrosAction) -> Bool {
        setMuted(value: action.mute)
        setQuickButton(type: .mute, isOn: action.mute)
        return true
    }

    private func executeTorch(action: SettingsMacrosAction) -> Bool {
        setTorch(on: action.torch)
        setQuickButton(type: .torch, isOn: action.torch)
        return true
    }

    private func executeSnapshot() -> Bool {
        takeSnapshot(age: 0.0, isChatBot: false, message: nil)
        return true
    }

    private func executeReaction(action: SettingsMacrosAction) -> Bool {
        triggerReaction(reaction: action.reaction)
        return true
    }
}
