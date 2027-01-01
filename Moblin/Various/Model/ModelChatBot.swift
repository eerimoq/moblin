import AVFoundation
import Foundation

private func formatAiAnswer(user: String, question: String, answer: String) -> String {
    var question = question
    if question.last?.isPunctuation != true {
        question += ","
    }
    return String(localized: "\(user) asked: \(question) Answer: \(answer)")
}

extension Model {
    func executeChatBotMessage() {
        guard let message = chatBotMessages.popFirst() else {
            return
        }
        handleChatBotMessage(message: message)
    }

    private func handleChatBotMessage(message: ChatBotMessage) {
        guard let command = ChatBotCommand(message: message, aliases: database.chat.aliases),
              let mainCommand = command.popFirstArgument(ChatBotMainArgument.self)
        else {
            return
        }
        switch mainCommand {
        case .help:
            handleChatBotMessageHelp(platform: message.platform)
        case .tts:
            handleChatBotMessageTts(command: command)
        case .obs:
            handleChatBotMessageObs(command: command)
        case .map:
            handleChatBotMessageMap(command: command)
        case .location:
            handleChatBotMessageLocation(command: command)
        case .snapshot:
            if command.peekFirst() == nil {
                handleChatBotMessageSnapshot(command: command)
            } else {
                handleChatBotMessageSnapshotWithMessage(command: command)
            }
        case .mute:
            handleChatBotMessageMute(command: command)
        case .unmute:
            handleChatBotMessageUnmute(command: command)
        case .alert:
            handleChatBotMessageAlert(command: command)
        case .fax:
            handleChatBotMessageFax(command: command)
        case .filter:
            handleChatBotMessageFilter(command: command)
        case .zoom:
            handleChatBotMessageZoom(command: command)
        case .say:
            handleChatBotMessageTtsSay(command: command)
        case .tesla:
            handleChatBotMessageTesla(command: command)
        case .reaction:
            handleChatBotMessageReaction(command: command)
        case .scene:
            handleChatBotMessageScene(command: command)
        case .stream:
            handleChatBotMessageStream(command: command)
        case .widget:
            handleChatBotMessageWidget(command: command)
        case .ai:
            handleChatBotMessageAi(command: command)
        case .twitch:
            handleChatBotMessageTwitch(command: command)
        case .gimbal:
            handleChatBotMessageGimbal(command: command)
        case .macro:
            handleChatBotMessageMacro(command: command)
        case .send:
            handleChatBotMessageSend(command: command)
        case .music:
            handleChatBotMessageMusic(command: command)
        case .torch:
            handleChatBotMessageTorch(command: command)
        case .vibrate:
            handleChatBotMessageVibrate(command: command)
        case .custom:
            handleChatBotMessageCustom(command: command)
        }
    }

    private func handleChatBotMessageTts(command: ChatBotCommand) {
        switch command.popFirstArgument(ChatBotOnOffArgument.self) {
        case .on:
            handleChatBotMessageTtsOn(command: command)
        case .off:
            handleChatBotMessageTtsOff(command: command)
        case nil:
            break
        }
    }

    private func handleChatBotMessageObs(command: ChatBotCommand) {
        if command.popFirstArgument(ChatBotObsArgument.self) == .fix {
            handleChatBotMessageObsFix(command: command)
        }
    }

    private func handleChatBotMessageMap(command: ChatBotCommand) {
        if command.popFirstArgument(ChatBotMapArgument.self) == .zoom,
           command.popFirstArgument(ChatBotMapZoomArgument.self) == .out
        {
            handleChatBotMessageMapZoomOut(command: command)
        }
    }

    private func handleChatBotMessageLocation(command: ChatBotCommand) {
        switch command.popFirstArgument(ChatBotLocationArgument.self) {
        case .on:
            handleChatBotMessageLocationOn(command: command)
        case .off:
            handleChatBotMessageLocationOff(command: command)
        case .data:
            switch command.popFirstArgument(ChatBotLocationDataArgument.self) {
            case .reset:
                handleChatBotMessageLocationDataReset(command: command)
            case .split:
                handleChatBotMessageLocationDataSplit(command: command)
            case nil:
                break
            }
        case nil:
            break
        }
    }

    private func handleChatBotMessageHelp(platform: Platform) {
        sendChatBotReply(message: "Moblin chat bot help: https://moblin.app/chat-bot/", platform: platform)
    }

    private func handleChatBotMessageTtsOn(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.tts,
            command: command
        ) {
            self.makeToast(
                title: String(localized: "Chat bot"),
                subTitle: String(localized: "Turning on chat text to speech")
            )
            self.database.chat.textToSpeechEnabled = true
        }
    }

    private func handleChatBotMessageTtsOff(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.tts,
            command: command
        ) {
            self.makeToast(
                title: String(localized: "Chat bot"),
                subTitle: String(localized: "Turning off chat text to speech")
            )
            self.database.chat.textToSpeechEnabled = false
            self.chatTextToSpeech.reset(running: true)
        }
    }

    private func handleChatBotMessageTtsSay(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.tts,
            command: command
        ) {
            guard self.isTextToSpeechOutputAllowed() else {
                return
            }
            let user = command.user() ?? "Unknown"
            self.chatTextToSpeech.sayPrioritized(user: user, message: command.rest())
        }
    }

    private func handleChatBotMessageObsFix(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.fix,
            command: command
        ) {
            if self.obsWebSocket != nil {
                self.makeToast(
                    title: String(localized: "Chat bot"),
                    subTitle: String(localized: "Fixing OBS input")
                )
                self.obsFixStream()
            } else {
                self.makeErrorToast(
                    title: String(localized: "Chat bot"),
                    subTitle: String(
                        localized: "Cannot fix OBS input. OBS remote control is not configured."
                    )
                )
            }
        }
    }

    private func handleChatBotMessageMapZoomOut(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.map,
            command: command
        ) {
            self.makeToast(
                title: String(localized: "Chat bot"),
                subTitle: String(localized: "Zooming out map")
            )
            for mapEffect in self.mapEffects.values {
                mapEffect.zoomOutTemporarily()
            }
        }
    }

    private func handleChatBotMessageLocationOn(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.location,
            command: command
        ) {
            self.database.location.enabled = true
            self.reloadLocation()
        }
    }

    private func handleChatBotMessageLocationOff(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.location,
            command: command
        ) {
            self.database.location.enabled = false
            self.reloadLocation()
        }
    }

    private func handleChatBotMessageLocationDataReset(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.location,
            command: command
        ) {
            self.resetLocationData()
        }
    }

    private func handleChatBotMessageLocationDataSplit(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.location,
            command: command
        ) {
            self.resetSplitLocationData()
        }
    }

    private func handleChatBotMessageSnapshot(command: ChatBotCommand) {
        let permissions = database.chat.botCommandPermissions.snapshot
        executeIfUserAllowedToUseChatBot(
            permissions: permissions,
            command: command
        ) {
            var message: String?
            if let user = command.user() {
                if permissions.sendChatMessages {
                    self.sendChatBotReply(message: self.formatSnapshotTakenSuccessfully(user: user),
                                          platform: command.message.platform)
                }
                message = self.formatSnapshotTakenBy(user: user)
            }
            let age = self.stream.estimatedViewerDelay
            switch self.database.chat.botCommandSnapshot.effectiveSource(isLive: self.isLive) {
            case .thisDevice:
                self.takeSnapshot(age: age, isChatBot: true, message: message)
            case .webRemoteControl:
                self.takeSnapshotWebRemoteControl(age: age, isChatBot: true, message: message)
            }
        } onNotAllowed: {
            if permissions.sendChatMessages, let user = command.user() {
                self.sendChatBotReply(message: self.formatSnapshotTakenNotAllowed(user: user),
                                      platform: command.message.platform)
            }
        }
    }

    @MainActor
    private func handleChatBotMessageSnapshotWithMessage(command: ChatBotCommand) {
        let permissions = database.chat.botCommandPermissions.snapshot
        executeIfUserAllowedToUseChatBot(
            permissions: permissions,
            command: command
        ) {
            if permissions.sendChatMessages, let user = command.user() {
                self.sendChatBotReply(message: self.formatSnapshotTakenSuccessfully(user: user),
                                      platform: command.message.platform)
            }
            self.takeSnapshotWithCountdown(message: command.rest(), user: command.user()) { message in
                switch self.database.chat.botCommandSnapshot.effectiveSource(isLive: self.isLive) {
                case .thisDevice:
                    self.takeSnapshot(age: 0.0, isChatBot: true, message: message)
                case .webRemoteControl:
                    self.takeSnapshotWebRemoteControl(age: 0.0, isChatBot: true, message: message)
                }
            }
        } onNotAllowed: {
            if permissions.sendChatMessages, let user = command.user() {
                self.sendChatBotReply(message: self.formatSnapshotTakenNotAllowed(user: user),
                                      platform: command.message.platform)
            }
        }
    }

    private func handleChatBotMessageMute(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.audio,
            command: command
        ) {
            guard !self.audio.muted else {
                return
            }
            self.makeToast(
                title: String(localized: "Chat bot"),
                subTitle: String(localized: "Muting audio")
            )
            self.setMuted(value: true)
            self.setQuickButton(type: .mute, isOn: true)
        }
    }

    private func handleChatBotMessageUnmute(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.audio,
            command: command
        ) {
            guard self.audio.muted else {
                return
            }
            self.makeToast(
                title: String(localized: "Chat bot"),
                subTitle: String(localized: "Unmuting audio")
            )
            self.setMuted(value: false)
            self.setQuickButton(type: .mute, isOn: false)
        }
    }

    private func handleChatBotMessageTorch(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.torch,
            command: command
        ) {
            switch command.popFirstArgument(ChatBotTorchArgument.self) {
            case .on:
                self.handleChatBotMessageTorchOn()
            case .off:
                self.handleChatBotMessageTorchOff()
            case .level:
                self.handleChatBotMessageTorchLevel(command: command)
            case nil:
                break
            }
        }
    }

    private func handleChatBotMessageTorchOn() {
        setTorch(on: true)
        setQuickButton(type: .torch, isOn: true)
    }

    private func handleChatBotMessageTorchOff() {
        setTorch(on: false)
        setQuickButton(type: .torch, isOn: false)
    }

    private func handleChatBotMessageTorchLevel(command: ChatBotCommand) {
        guard let level = command.popFirstInt(in: 1 ... 100) else {
            return
        }
        database.torchLevel = Float(level) / 100
        updateTorch()
    }

    private func handleChatBotMessageVibrate(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.vibrate,
            command: command
        ) {
            switch command.popFirstArgument(ChatBotOnOffArgument.self) {
            case .on:
                let duration = command.popFirstDouble(in: 0.1 ... 3600)
                let intensity = command.popFirstInt(in: 1 ... 100) ?? 100
                let sharpness = command.popFirstInt(in: 1 ... 100) ?? 50
                self.haptics.start(duration: duration,
                                   intensity: Float(intensity) / 100,
                                   sharpness: Float(sharpness) / 100)
            case .off:
                self.haptics.stop()
            case nil:
                break
            }
        }
    }

    private func handleChatBotMessageAi(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.ai,
            command: command
        ) {
            switch command.popFirstArgument(ChatBotAiArgument.self) {
            case .ask:
                self.handleChatBotMessageAiAsk(command: command)
            case nil:
                break
            }
        }
    }

    private func handleChatBotMessageAiAsk(command: ChatBotCommand) {
        let question = command.rest()
        let ai = database.chat.botCommandAi
        guard let baseUrl = URL(string: ai.baseUrl) else {
            return
        }
        let platform = command.message.platform
        let user = command.user() ?? String(localized: "Unknown")
        OpenAi(baseUrl: baseUrl, apiKey: ai.apiKey)
            .ask(question, model: ai.model, role: ai.personality) { result in
                switch result {
                case let .success(answer):
                    self.sendChatBotReply(
                        message: formatAiAnswer(user: user, question: question, answer: answer),
                        platform: platform
                    )
                case let .failure(error):
                    self.sendChatBotReply(message: String(localized: """
                    \(user), sorry, I could not answer your question (\(error.description)). 😢
                    """), platform: platform)
                }
            }
    }

    @MainActor
    private func handleChatBotMessageTwitch(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.twitch,
            command: command
        ) {
            switch command.popFirstArgument(ChatBotTwitchArgument.self) {
            case .raid:
                self.handleChatBotMessageTwitchRaid(command: command)
            case nil:
                break
            }
        }
    }

    private func handleChatBotMessageTwitchRaid(command: ChatBotCommand) {
        let channelName = command.rest()
        searchTwitchChannel(stream: stream, channelName: channelName) { channel in
            guard let channel else {
                self.makeErrorToast(title: String(localized: "Raid failed"),
                                    subTitle: String(localized: "Channel \(channelName) not found"))
                return
            }
            self.startRaidTwitchChannel(channelId: channel.id) {
                switch $0 {
                case .success:
                    break
                default:
                    self.makeErrorToast(title: String(localized: "Failed to raid \(channelName)"))
                }
            }
        }
    }

    private func handleChatBotMessageGimbal(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.gimbal,
            command: command
        ) {
            switch command.popFirstArgument(ChatBotGimbalArgument.self) {
            case .preset:
                self.handleChatBotMessageGimbalPreset(command: command)
            case nil:
                break
            }
        }
    }

    private func handleChatBotMessageGimbalPreset(command: ChatBotCommand) {
        guard let presetName = command.popFirstLowerCased(),
              let preset = database.gimbal.presets.first(where: {
                  $0.name.lowercased() == presetName
              })
        else {
            return
        }
        moveToGimbalPreset(id: preset.id)
    }

    private func handleChatBotMessageMacro(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.macro,
            command: command
        ) {
            guard let subcommand = command.popFirstArgument(ChatBotMacroArgument.self),
                  let macroName = command.popFirstLowerCased(),
                  let macro = self.database.macros.macros.first(where: {
                      $0.name.lowercased() == macroName
                  })
            else {
                return
            }
            switch subcommand {
            case .run:
                self.handleChatBotMessageMacroRun(macro: macro)
            case .cancel:
                self.handleChatBotMessageMacroCancel(macro: macro)
            }
        }
    }

    private func handleChatBotMessageSend(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.send,
            command: command
        ) {
            self.sendChatBotReply(message: command.rest(),
                                  platform: command.message.platform)
        }
    }

    func isChatBotCustomCommandsWeatherNeeded() -> Bool {
        database.chat.botEnabled && database.chat.customCommands.contains(where: \.needsWeather)
    }

    func isChatBotCustomCommandsGeographyNeeded() -> Bool {
        database.chat.botEnabled && database.chat.customCommands.contains(where: \.needsGeography)
    }

    func isChatBotCustomCommandsGForceNeeded() -> Bool {
        database.chat.botEnabled && database.chat.customCommands.contains(where: \.needsGForce)
    }

    func chatBotCustomCommandsTextChanged() {
        for customCommand in database.chat.customCommands {
            let parts = loadTextFormat(format: customCommand.formatString)
            customCommand.needsWeather = parts.isWeatherVariable()
            customCommand.needsGeography = parts.isGeographyVariable()
            customCommand.needsGForce = parts.isGForceVariable()
        }
        startTextVariableManagers()
    }

    private func handleChatBotMessageCustom(command: ChatBotCommand) {
        let name = command.rest().lowercased()
        guard let customCommand = database.chat.customCommands.first(where: {
            $0.name.lowercased() == name
        }) else {
            return
        }
        executeIfUserAllowedToUseChatBot(
            permissions: customCommand.permissions,
            command: command
        ) {
            self.sendChatBotReply(message: self.formatPlainText(formatString: customCommand.formatString),
                                  platform: command.message.platform)
        }
    }

    private func handleChatBotMessageMusic(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.music,
            command: command
        ) {
            switch command.popFirstArgument(ChatBotMusicArgument.self) {
            case .play:
                self.handleChatBotMessageMusicPlay()
            case .pause:
                self.handleChatBotMessageMusicPause()
            case .add:
                self.handleChatBotMessageMusicAdd(command: command)
            case .next:
                self.handleChatBotMessageMusicNext(command: command)
            case .previous:
                self.handleChatBotMessageMusicPrevious(command: command)
            case .status:
                self.handleChatBotMessageMusicStatus(command: command)
            case .clear:
                self.handleChatBotMessageMusicClear()
            case nil:
                break
            }
        }
    }

    private func handleChatBotMessageMusicPlay() {
        playMusic()
    }

    private func handleChatBotMessageMusicPause() {
        pauseMusic()
    }

    private func handleChatBotMessageMusicAdd(command: ChatBotCommand) {
        let title = command.rest()
        guard !title.isEmpty else {
            return
        }
        let platform = command.message.platform
        let user = command.user() ?? String(localized: "Unknown")
        addMusic(title: title, user: user) { result in
            switch result {
            case let .added(song: song):
                self.sendChatBotReply(message: self.makeMusicAddedMessage(song: song, user: user),
                                      platform: platform)
            case .songNotFound:
                self.sendChatBotReply(
                    message: String(localized: "\(title) requested by \(user) not found."),
                    platform: platform
                )
            case .alreadyAdded, .failed:
                break
            }
        }
    }

    private func handleChatBotMessageMusicNext(command: ChatBotCommand) {
        nextMusic(count: command.popFirstInt(in: 1 ... 100) ?? 1)
    }

    private func handleChatBotMessageMusicPrevious(command: ChatBotCommand) {
        previousMusic(count: command.popFirstInt(in: 1 ... 100) ?? 1)
    }

    private func handleChatBotMessageMusicClear() {
        clearMusic()
    }

    private func handleChatBotMessageMusicStatus(command: ChatBotCommand) {
        statusMusic { status in
            var songs: [String] = []
            var numberOfSongsNotShown = 0
            if let currentSongIndex = status.currentSongIndex {
                let lastSongToShowIndex = currentSongIndex + 4
                for (index, song) in status.songs.enumerated() {
                    if index >= currentSongIndex, index <= lastSongToShowIndex {
                        var title = String(song.title.prefix(50)).trim()
                        if title != song.title {
                            title += "…"
                        }
                        if index == currentSongIndex {
                            if status.playing {
                                songs.append("▶️ \(title)")
                            } else {
                                songs.append("⏸️ \(title)")
                            }
                        } else {
                            songs.append(title)
                        }
                    } else if index > lastSongToShowIndex {
                        numberOfSongsNotShown += 1
                    }
                }
                if numberOfSongsNotShown > 0 {
                    songs.append("\(numberOfSongsNotShown) more")
                }
            } else {
                songs.append("Current song not found")
            }
            self.sendChatBotReply(message: songs.joined(separator: " | "),
                                  platform: command.message.platform)
        }
    }

    private func handleChatBotMessageMacroRun(macro: SettingsMacrosMacro) {
        startMacro(macro: macro)
    }

    private func handleChatBotMessageMacroCancel(macro: SettingsMacrosMacro) {
        stopMacro(macro: macro)
    }

    @MainActor
    private func handleChatBotMessageReaction(command: ChatBotCommand) {
        guard let reaction = command.popFirstArgument(ChatBotReactionArgument.self),
              let reaction = SettingsReaction(value: reaction.rawValue)
        else {
            return
        }
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.reaction,
            command: command
        ) {
            self.triggerReaction(reaction: reaction)
        }
    }

    func triggerReaction(reaction: SettingsReaction) {
        if #available(iOS 17, *), let reaction = reaction.toSystem() {
            triggerAppleReaction(reaction: reaction)
        } else {
            guard reaction.isApple() || !makeToastIfNoFaceEffectsVideoSource() else {
                return
            }
            switch reaction {
            case .glasses:
                reactionEffect.play(reaction: .glasses)
            case .sparkle:
                reactionEffect.play(reaction: .sparkle)
            case .pope:
                reactionEffect.play(reaction: .pope)
            case .pizzaChef:
                reactionEffect.play(reaction: .pizzaChef)
            case .clown:
                reactionEffect.play(reaction: .clown)
            case .poop:
                reactionEffect.play(reaction: .poop)
            case .dragon:
                reactionEffect.play(reaction: .dragon)
            case .megaCook:
                reactionEffect.play(reaction: .megaCook)
            case .swarmIt:
                reactionEffect.playSwarmIt(droneNames: chat.recentSenderNames(maximum: 10))
            default:
                break
            }
        }
    }

    @available(iOS 17, *)
    private func triggerAppleReaction(reaction: AVCaptureReactionType) {
        guard let scene = getSelectedScene() else {
            return
        }
        for device in getBuiltinCameraDevices(
            scene: scene,
            sceneDevice: cameraDevice,
            resolver: makeSceneResolver()
        )
        .devices where device.device.availableReactionTypes.contains(reaction) {
            device.device.performEffect(for: reaction)
        }
    }

    @MainActor
    private func handleChatBotMessageScene(command: ChatBotCommand) {
        guard let sceneName = command.popFirst() else {
            return
        }
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.scene,
            command: command
        ) {
            self.selectSceneByName(name: sceneName)
        }
    }

    private func handleChatBotMessageStream(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.stream,
            command: command
        ) {
            switch command.popFirstArgument(ChatBotStreamArgument.self) {
            case .start:
                self.handleChatBotMessageStreamStart()
            case .stop:
                self.handleChatBotMessageStreamStop()
            case .title:
                self.handleChatBotMessageStreamTitle(command: command)
            case .category:
                self.handleChatBotMessageStreamCategory(command: command)
            case nil:
                break
            }
        }
    }

    private func handleChatBotMessageStreamStart() {
        startStream()
    }

    private func handleChatBotMessageStreamStop() {
        _ = stopStream()
    }

    private func handleChatBotMessageStreamTitle(command: ChatBotCommand) {
        setTwitchStreamTitle(stream: stream, title: command.rest())
    }

    private func handleChatBotMessageStreamCategory(command: ChatBotCommand) {
        fetchTwitchGameId(stream: stream, name: command.rest()) { gameId in
            guard let gameId else {
                return
            }
            self.setTwitchStreamCategory(stream: self.stream, categoryId: gameId)
        }
    }

    @MainActor
    private func handleChatBotMessageWidget(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.widget,
            command: command
        ) {
            guard let name = command.popFirst(), let widget = self.findWidget(name: name) else {
                return
            }
            switch command.popFirstArgument(ChatBotWidgetArgument.self) {
            case .enable:
                self.handleChatBotMessageWidgetEnable(widget: widget)
            case .disable:
                self.handleChatBotMessageWidgetDisable(widget: widget)
            case .timer:
                self.handleChatBotMessageWidgetTimer(command: command, widget: widget)
            case .wheelOfLuck:
                self.handleChatBotMessageWidgetWheelOfLuck(command: command, widget: widget)
            case nil:
                break
            }
        }
    }

    private func handleChatBotMessageWidgetEnable(widget: SettingsWidget) {
        widget.enabled = true
        reloadSpeechToText()
        sceneUpdated(attachCamera: isCaptureDeviceWidget(widget: widget))
    }

    private func handleChatBotMessageWidgetDisable(widget: SettingsWidget) {
        widget.enabled = false
        reloadSpeechToText()
        sceneUpdated(attachCamera: isCaptureDeviceWidget(widget: widget))
    }

    private func handleChatBotMessageWidgetTimer(command: ChatBotCommand, widget: SettingsWidget) {
        let effects = getTextEffects(id: widget.id)
        guard !effects.isEmpty, !widget.text.timers.isEmpty,
              let number = command.popFirstInt(in: 1 ... widget.text.timers.count)
        else {
            return
        }
        let index = number - 1
        let timer = widget.text.timers[index]
        switch command.popFirstArgument(ChatBotWidgetTimerArgument.self) {
        case .add:
            guard let delta = command.popFirstDouble(in: -3600 ... 3600) else {
                return
            }
            timer.add(delta: delta)
            for effect in effects {
                effect.setEndTime(index: index, endTime: timer.textEffectEndTime())
            }
        case nil:
            break
        }
    }

    private func handleChatBotMessageWidgetWheelOfLuck(command: ChatBotCommand, widget: SettingsWidget) {
        guard let effect = getWheelOfLuckEffect(id: widget.id) else {
            return
        }
        switch command.popFirstArgument(ChatBotWidgetWheelOfLuckArgument.self) {
        case .spin:
            effect.spin()
        case .options:
            let options = command.popAll()
            widget.wheelOfLuck.optionsFromText(text: options.joined(separator: "\n"))
            updateWheelOfLuckEffect(widget: widget)
        case nil:
            break
        }
    }

    @MainActor
    private func handleChatBotMessageAlert(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.alert,
            command: command
        ) {
            guard let alert = command.popFirst() else {
                return
            }
            self.playAlert(alert: .chatBotCommand(alert, command.user() ?? "Unknown"))
        }
    }

    private func handleChatBotMessageFax(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.fax,
            command: command
        ) {
            if let url = command.peekFirst(), let url = URL(string: url) {
                self.faxReceiver.add(url: url)
            }
        }
    }

    private func handleChatBotMessageFilter(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.filter,
            command: command
        ) {
            guard let filter = command.popFirstArgument(ChatBotFilterArgument.self),
                  let state = command.popFirstArgument(ChatBotOnOffArgument.self)
            else {
                return
            }
            let on = state == .on
            switch filter {
            case .movie:
                self.setFilterQuickButton(type: .movie, on: on)
            case .grayscale:
                self.setFilterQuickButton(type: .grayScale, on: on)
            case .sepia:
                self.setFilterQuickButton(type: .sepia, on: on)
            case .triple:
                self.setFilterQuickButton(type: .triple, on: on)
            case .twin:
                self.setFilterQuickButton(type: .twin, on: on)
            case .pixellate:
                self.setPixellateQuickButton(on: on)
            case .fourThree:
                self.setFilterQuickButton(type: .fourThree, on: on)
            case .whirlpool:
                self.setWhirlpoolQuickButton(on: on)
            case .pinch:
                self.setPinchQuickButton(on: on)
            }
        }
    }

    @MainActor
    private func handleChatBotMessageZoom(command: ChatBotCommand) {
        let permissions = database.chat.botCommandPermissions.zoom
        executeIfUserAllowedToUseChatBot(
            permissions: permissions,
            command: command
        ) {
            guard let x = Float(command.rest()), x.isFinite else {
                guard permissions.sendChatMessages else {
                    return
                }
                self.sendChatBotReply(
                    message: String(localized: "Sorry, zoom x must be a number."),
                    platform: command.message.platform
                )
                return
            }
            self.setZoomX(x: x, rate: self.database.camera.zoom.speed)
        }
    }

    private func handleChatBotMessageTesla(command: ChatBotCommand) {
        executeIfUserAllowedToUseChatBot(
            permissions: database.chat.botCommandPermissions.tesla,
            command: command
        ) {
            switch command.popFirstArgument(ChatBotTeslaArgument.self) {
            case .trunk:
                self.handleChatBotMessageTeslaTrunk(command: command)
            case .media:
                self.handleChatBotMessageTeslaMedia(command: command)
            case nil:
                break
            }
        }
    }

    private func handleChatBotMessageTeslaTrunk(command: ChatBotCommand) {
        switch command.popFirstArgument(ChatBotTeslaTrunkArgument.self) {
        case .open:
            tesla.vehicle?.openTrunk()
        case .close:
            tesla.vehicle?.closeTrunk()
        case nil:
            break
        }
    }

    private func handleChatBotMessageTeslaMedia(command: ChatBotCommand) {
        switch command.popFirstArgument(ChatBotTeslaMediaArgument.self) {
        case .next:
            tesla.vehicle?.mediaNextTrack()
        case .previous:
            tesla.vehicle?.mediaPreviousTrack()
        case .togglePlayback:
            tesla.vehicle?.mediaTogglePlayback()
        case nil:
            break
        }
    }

    private func sendChatBotReply(message: String, platform: Platform) {
        switch platform {
        case .twitch:
            sendTwitchChatMessage(message: message) { _ in }
        case .kick:
            sendKickChatMessage(message: message)
        case .vkVideoLive:
            sendVkVideoLiveChatMessage(message: message)
        default:
            break
        }
    }

    private func executeIfUserAllowedToUseChatBot(
        permissions: SettingsChatBotPermissionsCommand,
        command: ChatBotCommand,
        onCompleted: @escaping () -> Void,
        onNotAllowed: (() -> Void)? = nil
    ) {
        let now = ContinuousClock.now
        if isChannelOwner(command: command) {
            permissions.latestExecutionTime = now
            onCompleted()
            return
        }
        if command.message.isModerator, permissions.moderatorsEnabled {
            permissions.latestExecutionTime = now
            onCompleted()
            return
        }
        let onCompleted = {
            if let cooldown = permissions.cooldown,
               let latestExecutionTime = permissions.latestExecutionTime
            {
                let elapsed = latestExecutionTime.duration(to: now)
                let timeLeftOfCooldown = .seconds(cooldown) - elapsed
                guard timeLeftOfCooldown < .seconds(0) else {
                    if permissions.sendChatMessages, let user = command.user() {
                        self.sendChatBotReply(message: String(localized: """
                        \(user) Sorry, but this chat bot command is on cooldown for \(Int(timeLeftOfCooldown
                                .seconds)) \
                        seconds. 😢
                        """), platform: command.message.platform)
                    }
                    return
                }
            }
            permissions.latestExecutionTime = now
            onCompleted()
        }
        var onNotAllowed = onNotAllowed
        if permissions.sendChatMessages, onNotAllowed == nil {
            onNotAllowed = {
                if permissions.sendChatMessages, let user = command.user() {
                    self.sendChatBotReply(message: String(localized: """
                    \(user) Sorry, you are not allowed to use this chat bot command 😢
                    """), platform: command.message.platform)
                }
            }
        }
        if command.message.isSubscriber, permissions.subscribersEnabled {
            if command.message.platform == .twitch {
                if permissions.minimumSubscriberTier > 1 {
                    if let userId = command.message.userId {
                        createTwitchApi(stream: stream).getBroadcasterSubscriptions(
                            broadcasterId: stream.twitchChannelId,
                            userId: userId
                        ) { data in
                            if let tier = data?.tierAsNumber(),
                               tier >= permissions.minimumSubscriberTier
                            {
                                onCompleted()
                                return
                            }
                            self.executeIfUserAllowedToUseChatBotAfterSubscribeCheck(
                                permissions: permissions,
                                onCompleted: onCompleted,
                                onNotAllowed: onNotAllowed
                            )
                        }
                        return
                    }
                } else {
                    onCompleted()
                    return
                }
            } else {
                onCompleted()
                return
            }
        }
        executeIfUserAllowedToUseChatBotAfterSubscribeCheck(
            permissions: permissions,
            onCompleted: onCompleted,
            onNotAllowed: onNotAllowed
        )
    }

    private func isChannelOwner(command: ChatBotCommand) -> Bool {
        guard let user = command.user() else {
            return false
        }
        switch command.message.platform {
        case .twitch:
            return user.lowercased() == stream.twitchChannelName.lowercased()
        case .kick:
            return user.lowercased() == stream.kickChannelName.lowercased()
        case .vkVideoLive:
            return command.message.isOwner
        case .youTube:
            return command.message.isOwner
        default:
            return false
        }
    }

    private func executeIfUserAllowedToUseChatBotAfterSubscribeCheck(
        permissions: SettingsChatBotPermissionsCommand,
        onCompleted: @escaping () -> Void,
        onNotAllowed: (() -> Void)?
    ) {
        if permissions.othersEnabled {
            onCompleted()
            return
        }
        onNotAllowed?()
    }
}
