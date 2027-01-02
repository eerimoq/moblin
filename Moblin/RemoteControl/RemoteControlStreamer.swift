import Foundation
import Network

@MainActor
protocol RemoteControlStreamerDelegate: AnyObject {
    func remoteControlStreamerConnected()
    func remoteControlStreamerDisconnected()
    func remoteControlStreamerWrongPassword()
    func remoteControlStreamerGetStatus()
        -> (RemoteControlStatusGeneral, RemoteControlStatusTopLeft, RemoteControlStatusTopRight)
    func remoteControlStreamerGetSettings() -> RemoteControlSettings
    func remoteControlStreamerSetStream(id: UUID) -> Bool
    func remoteControlStreamerSetScene(id: UUID) -> Bool
    func remoteControlStreamerSetAutoSceneSwitcher(id: UUID?) -> Bool
    func remoteControlStreamerSetMic(id: String) -> Bool
    func remoteControlStreamerSetTalkbackMic(id: String)
    func remoteControlStreamerSetBitratePreset(id: UUID) -> Bool
    func remoteControlStreamerSetRecord(on: Bool)
    func remoteControlStreamerSetLive(on: Bool)
    func remoteControlStreamerShowTally(message: String, background: RgbColor, foreground: RgbColor)
    func remoteControlStreamerHideTally()
    func remoteControlStreamerSetPreviewStream(on: Bool)
    func remoteControlStreamerSetDebugLogging(on: Bool)
    func remoteControlStreamerSetZoom(x: Float)
    func remoteControlStreamerSetZoomPreset(id: UUID) -> Bool
    func remoteControlStreamerSetMute(on: Bool)
    func remoteControlStreamerSetStealthMode(on: Bool)
    func remoteControlStreamerSetTorch(on: Bool, level: Float?)
    func remoteControlStreamerReloadBrowserWidgets()
    func remoteControlStreamerSetSrtConnectionPriority(id: UUID, priority: Int, enabled: Bool) -> Bool
    func remoteControlStreamerSetSrtConnectionPrioritiesEnabled(enabled: Bool)
    func remoteControlStreamerTwitchEventSubNotification(message: String)
    func remoteControlStreamerChatMessages(history: Bool, messages: [RemoteControlChatMessage])
    func remoteControlStreamerStartPreview()
    func remoteControlStreamerStopPreview()
    func remoteControlStreamerSetRemoteSceneSettings(data: RemoteControlRemoteSceneSettings)
    func remoteControlStreamerSetRemoteSceneData(data: RemoteControlRemoteSceneData)
    func remoteControlStreamerInstantReplay() -> Bool
    func remoteControlStreamerSaveReplay() -> Bool
    func remoteControlStreamerStartStatus(interval: Int)
    func remoteControlStreamerStopStatus()
    func remoteControlStreamerGetScoreboardSports() -> [String]
    func remoteControlStreamerSetScoreboardSport(sportId: String)
    func remoteControlStreamerUpdateScoreboard(config: RemoteControlScoreboardMatchConfig)
    func remoteControlStreamerToggleScoreboardClock()
    func remoteControlStreamerSetScoreboardDuration(minutes: Int)
    func remoteControlStreamerSetScoreboardClock(time: String)
    func remoteControlStreamerWhip(url: String,
                                   method: String,
                                   headers: [SettingsHttpHeader],
                                   body: Data,
                                   onCompleted: @escaping (Int, [SettingsHttpHeader], Data) -> Void)
    func remoteControlStreamerSetFilter(filter: RemoteControlFilter, on: Bool)
    func remoteControlStreamerTriggerReaction(reaction: RemoteControlReaction)
    func remoteControlStreamerMoveToGimbalPreset(id: UUID) -> Bool
    func remoteControlStreamerSetGimbalTracking(on: Bool)
    func remoteControlStreamerSetGimbalMovement(x: Float, y: Float)
    func remoteControlStreamerAnimateGimbal(motion: SettingsGimbalMotion)
    func remoteControlStreamerSaveGimbalPreset()
    func remoteControlStreamerImportSettings(settings: Data, onCompleted: @escaping (Bool) -> Void)
    func remoteControlStreamerGetScenes() -> [SettingsScene]
    func remoteControlStreamerGetWidgets(secrets: Bool) -> [SettingsWidget]
    func remoteControlStreamerCreateScene(scene: SettingsScene) -> Bool
    func remoteControlStreamerUpdateScene(scene: SettingsScene) -> Bool
    func remoteControlStreamerPatchScene(id: UUID, patch: RemoteControlJsonValue) throws -> Bool
    func remoteControlStreamerDeleteScene(id: UUID) -> Bool
    func remoteControlStreamerGetStream(id: UUID, secrets: Bool) -> SettingsStream?
    func remoteControlStreamerCreateStream(stream: SettingsStream, secrets: Bool) -> Bool
    func remoteControlStreamerUpdateStream(stream: SettingsStream, secrets: Bool) -> Bool
    func remoteControlStreamerPatchStream(id: UUID, patch: RemoteControlJsonValue, secrets: Bool) throws
        -> Bool
    func remoteControlStreamerDeleteStream(id: UUID) -> Bool
    func remoteControlStreamerGetChat(secrets: Bool) -> SettingsChat?
    func remoteControlStreamerUpdateChat(chat: SettingsChat, secrets: Bool) -> Bool
    func remoteControlStreamerPatchChat(patch: RemoteControlJsonValue, secrets: Bool) throws -> Bool
    func remoteControlStreamerGetMacros() -> [SettingsMacrosMacro]?
    func remoteControlStreamerCreateMacro(macro: SettingsMacrosMacro) -> Bool
    func remoteControlStreamerUpdateMacro(macro: SettingsMacrosMacro) -> Bool
    func remoteControlStreamerDeleteMacro(id: UUID) -> Bool
    func remoteControlStreamerSetMacrosOrder(ids: [UUID]) -> Bool
    func remoteControlStreamerPatchMacro(id: UUID, patch: RemoteControlJsonValue) throws -> Bool
    func remoteControlStreamerGetAudio() -> SettingsAudio?
    func remoteControlStreamerUpdateAudio(audio: SettingsAudio) -> Bool
    func remoteControlStreamerPatchAudio(patch: RemoteControlJsonValue) throws -> Bool
    func remoteControlStreamerGetDisplay() -> SettingsDisplay?
    func remoteControlStreamerUpdateDisplay(display: SettingsDisplay) -> Bool
    func remoteControlStreamerPatchDisplay(patch: RemoteControlJsonValue) throws -> Bool
    func remoteControlStreamerGetCamera() -> SettingsCamera?
    func remoteControlStreamerUpdateCamera(camera: SettingsCamera) -> Bool
    func remoteControlStreamerPatchCamera(patch: RemoteControlJsonValue) throws -> Bool
    func remoteControlStreamerGetLocation(secrets: Bool) -> SettingsLocation?
    func remoteControlStreamerUpdateLocation(location: SettingsLocation, secrets: Bool) -> Bool
    func remoteControlStreamerPatchLocation(patch: RemoteControlJsonValue, secrets: Bool) throws -> Bool
    func remoteControlStreamerResetLocationData(split: Bool)
    func remoteControlStreamerGetIngests(secrets: Bool) -> RemoteControlIngests?
    func remoteControlStreamerUpdateIngests(ingests: RemoteControlIngests, secrets: Bool) -> Bool
    func remoteControlStreamerPatchIngests(patch: RemoteControlJsonValue, secrets: Bool) throws -> Bool
    func remoteControlStreamerCreateWidget(widget: SettingsWidget, sceneIds: [UUID], secrets: Bool) -> Bool
    func remoteControlStreamerUpdateWidget(widget: SettingsWidget, secrets: Bool) -> Bool
    func remoteControlStreamerPatchWidget(id: UUID, patch: RemoteControlJsonValue, secrets: Bool) throws
        -> Bool
    func remoteControlStreamerDeleteWidget(id: UUID) -> Bool
    func remoteControlStreamerGetAlertsMediaGallery() -> SettingsAlertsMediaGallery
    func remoteControlStreamerGetVideoSources() -> [RemoteControlVideoSource]
    func remoteControlStreamerGetEditorOptions() -> RemoteControlEditorOptions
    func remoteControlStreamerSetScoreboardPlayers(players: [SettingsWidgetScoreboardPlayer]) -> Bool
    func remoteControlStreamerGetVideoSourceSnapshot(id: UUID, onCompleted: @escaping (Data?) -> Void)
    func remoteControlStreamerSetMoblinCloudAlertsWidget(id: UUID?) -> Bool
    func remoteControlStreamerSetMoblinCloudWheelOfLuckWidget(id: UUID?) -> Bool
    func remoteControlStreamerSetMoblinCloudMediaShareWidget(id: UUID?) -> Bool
    func remoteControlStreamerSkipMoblinCloudMediaShare() -> Bool
    func remoteControlStreamerStartStats(filter: RemoteControlStartStatsFilter?)
    func remoteControlStreamerStopStats()
    func remoteControlStreamerStartMacro(id: UUID) -> Bool
    func remoteControlStreamerStopMacro(id: UUID) -> Bool
    func remoteControlStreamerSendMessage(name: String?, text: String)
    func remoteControlStreamerMusic(command: RemoteControlMusicCommand,
                                    onCompleted: @escaping (RemoteControlResult, RemoteControlResponse?)
                                        -> Void)
    func remoteControlStreamerPlatformAction(
        platform: RemoteControlPlatform,
        action: RemoteControlPlatformAction,
        onCompleted: @escaping (RemoteControlPlatformActionResult) -> Void
    )
    func remoteControlStreamerTip(
        name: String,
        message: String,
        kind: RemoteControlTipKind,
        requestId: String
    )
}

private struct RemoteControlStreamerRequestResponse {
    let onSuccess: (RemoteControlStreamerResponse?) -> Void
    let onError: (String?) -> Void
}

@MainActor
class RemoteControlStreamer {
    private var clientUrl: URL
    private var password: String
    private weak let delegate: (any RemoteControlStreamerDelegate)?
    private var webSocket: WebSocketClient
    var connectionErrorMessage: String = ""
    private var connected = false
    private var encryption: RemoteControlEncryption
    private let keepAliveTimer = MainTimer()
    private var gotPong = true
    private var wrongPassword = false
    private let streamerId: String
    private var nextId: Int = 0
    private var requests: [Int: RemoteControlStreamerRequestResponse] = [:]
    private var lastSentGeneral: RemoteControlStatusGeneral?
    private var lastSentTopLeft: RemoteControlStatusTopLeft?

    init(clientUrl: URL,
         password: String,
         streamerId: String,
         delegate: any RemoteControlStreamerDelegate)
    {
        self.clientUrl = clientUrl
        self.password = password
        self.streamerId = streamerId
        self.delegate = delegate
        encryption = RemoteControlEncryption(password: password)
        webSocket = .init(url: clientUrl)
    }

    func start() {
        logger.debug("remote-control-streamer: start")
        wrongPassword = false
        startInternal()
    }

    func stop() {
        logger.debug("remote-control-streamer: stop")
        stopInternal()
    }

    private func startInternal() {
        stopInternal()
        gotPong = true
        webSocket = .init(url: clientUrl, loopback: clientUrl.isLoopback())
        webSocket.delegate = self
        webSocket.start()
    }

    private func stopInternal() {
        webSocket.delegate = nil
        webSocket.stop()
        handleDisconnected()
    }

    private func handleDisconnected() {
        stopKeepAlive()
        let wasConnected = connected
        connected = false
        failRequests()
        if !wrongPassword {
            connectionErrorMessage = String(localized: "Disconnected")
        }
        if wasConnected {
            delegate?.remoteControlStreamerDisconnected()
        }
    }

    func isConnected() -> Bool {
        connected
    }

    func stateChanged(state: RemoteControlState) {
        guard connected else {
            return
        }
        send(message: .event(data: .state(data: state)))
    }

    func log(entry: String) {
        guard connected else {
            return
        }
        send(message: .event(data: .log(entry: entry)))
    }

    func sendScoreboardUpdate(config: RemoteControlScoreboardMatchConfig) {
        send(message: .event(data: .scoreboard(config: config)))
    }

    func sendStats(data: RemoteControlStats) {
        guard connected else {
            return
        }
        send(message: .event(data: .stats(data: data)))
    }

    func sendWheelOfLuck(wheel: RemoteControlWheelOfLuck?) {
        guard connected else {
            return
        }
        send(message: .event(data: .wheelOfLuck(wheel: wheel)))
    }

    func sendIcon(id: String) {
        guard connected else {
            return
        }
        send(message: .event(data: .icon(id: id)))
    }

    func sendMediaShare(state: RemoteControlMediaShareState) {
        guard connected else {
            return
        }
        send(message: .event(data: .mediaShare(state: state)))
    }

    func sendLive(on: Bool) {
        guard connected else {
            return
        }
        send(message: .event(data: .live(on: on)))
    }

    func performRequest(
        data: RemoteControlStreamerRequest,
        onSuccess: @escaping (RemoteControlStreamerResponse?) -> Void,
        onError: @escaping (String?) -> Void
    ) {
        guard connected else {
            onError(nil)
            return
        }
        let id = getNextId()
        requests[id] = RemoteControlStreamerRequestResponse(onSuccess: onSuccess, onError: onError)
        send(message: .request(id: id, data: data))
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
            self?.requests.removeValue(forKey: id)?.onError(nil)
        }
    }

    private func getNextId() -> Int {
        nextId += 1
        return nextId
    }

    private func failRequests() {
        let requests = requests
        self.requests.removeAll()
        for request in requests.values {
            request.onError(nil)
        }
    }

    private func handleResponse(id: Int, result: RemoteControlResult, data: RemoteControlStreamerResponse?) {
        guard let request = requests.removeValue(forKey: id) else {
            return
        }
        if case let .error(message: message) = data {
            request.onError(message)
        } else if case .ok = result {
            request.onSuccess(data)
        } else {
            request.onError(nil)
        }
    }

    func sendPreview(preview: Data) {
        send(message: .preview(preview: preview))
    }

    func sendStatus(
        general: RemoteControlStatusGeneral,
        topLeft: RemoteControlStatusTopLeft,
        topRight: RemoteControlStatusTopRight
    ) {
        var changedGeneral: RemoteControlStatusGeneral?
        var changedTopLeft: RemoteControlStatusTopLeft?
        if general != lastSentGeneral {
            lastSentGeneral = general
            changedGeneral = general
        }
        if topLeft != lastSentTopLeft {
            lastSentTopLeft = topLeft
            changedTopLeft = topLeft
        }
        send(message: .event(data: .status(
            general: changedGeneral,
            topLeft: changedTopLeft,
            topRight: topRight
        )))
    }

    func twitchStart(channelName: String?, channelId: String, accessToken: String) {
        guard connected,
              let accessToken = encryption.encrypt(data: accessToken.utf8Data)?.base64EncodedString()
        else {
            return
        }
        send(message: .twitchStart(channelName: channelName, channelId: channelId, accessToken: accessToken))
    }

    private func startKeepAlive() {
        keepAliveTimer.startPeriodic(interval: 30) { [weak self] in
            guard let self else {
                return
            }
            if gotPong {
                gotPong = false
                send(message: .ping)
            } else {
                logger.info("remote-control-streamer: Pong not received")
                startInternal()
            }
        }
    }

    private func stopKeepAlive() {
        keepAliveTimer.stop()
    }

    private func send(message: RemoteControlMessageToAssistant) {
        do {
            let message = try message.toJson()
            webSocket.send(string: message)
        } catch {
            logger.info("remote-control-streamer: Encode failed")
        }
    }

    private func handleMessage(message: String) throws {
        do {
            switch try RemoteControlMessageToStreamer.fromJson(data: message) {
            case let .hello(apiVersion: apiVersion, authentication: authentication):
                handleHello(apiVersion: apiVersion, authentication: authentication)
            case let .identified(result: result):
                if !handleIdentified(result: result) {
                    logger.debug("remote-control-streamer: Failed to identify")
                    return
                }
            case let .request(id: id, data: data):
                handleRequest(id: id, data: data)
            case let .response(id: id, result: result, data: data):
                handleResponse(id: id, result: result, data: data)
            case .pong:
                gotPong = true
            }
        } catch {
            logger.info("remote-control-streamer: Decode failed")
            connectionErrorMessage = error.localizedDescription
            if let id = undecodableRequestId(message: message) {
                send(message: .response(id: id, result: .unknownRequest, data: nil))
            }
        }
    }

    private func undecodableRequestId(message: String) -> Int? {
        guard let data = message.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let request = json["request"] as? [String: Any]
        else {
            return nil
        }
        return request["id"] as? Int
    }

    private func handleHello(apiVersion _: String, authentication: RemoteControlAuthentication) {
        let hash = remoteControlHashPassword(
            challenge: authentication.challenge,
            salt: authentication.salt,
            password: password
        )
        send(message: .identify(streamerId: streamerId, authentication: hash))
    }

    private func handleIdentified(result: RemoteControlResult) -> Bool {
        switch result {
        case .ok:
            connected = true
            wrongPassword = false
            delegate?.remoteControlStreamerConnected()
            return true
        case .wrongPassword:
            connectionErrorMessage = String(localized: "Wrong password")
            if !wrongPassword {
                wrongPassword = true
                delegate?.remoteControlStreamerWrongPassword()
            }
        default:
            connectionErrorMessage = String(localized: "Failed to identify")
        }
        return false
    }

    private func handleRequest(id: Int, data: RemoteControlRequest) {
        guard let delegate else {
            return
        }
        switch data {
        case .getStatus:
            let (general, topLeft, topRight) = delegate.remoteControlStreamerGetStatus()
            send(message: .response(
                id: id,
                result: .ok,
                data: .getStatus(general: general, topLeft: topLeft, topRight: topRight)
            ))
        case .getSettings:
            let data = delegate.remoteControlStreamerGetSettings()
            send(message: .response(id: id, result: .ok, data: .getSettings(data: data)))
        case let .setStream(id: streamId):
            let ok = delegate.remoteControlStreamerSetStream(id: streamId)
            sendResultResponse(id: id, ok: ok)
        case let .setScene(id: sceneId):
            let ok = delegate.remoteControlStreamerSetScene(id: sceneId)
            sendResultResponse(id: id, ok: ok)
        case let .setAutoSceneSwitcher(id: autoSceneSwitcherId):
            let ok = delegate.remoteControlStreamerSetAutoSceneSwitcher(id: autoSceneSwitcherId)
            sendResultResponse(id: id, ok: ok)
        case let .setMic(id: micId):
            let ok = delegate.remoteControlStreamerSetMic(id: micId)
            sendResultResponse(id: id, ok: ok)
        case let .setTalkbackMic(id: micId):
            delegate.remoteControlStreamerSetTalkbackMic(id: micId)
            sendEmptyOkResponse(id: id)
        case let .setBitratePreset(id: bitratePresetId):
            let ok = delegate.remoteControlStreamerSetBitratePreset(id: bitratePresetId)
            sendResultResponse(id: id, ok: ok)
        case let .setRecord(on: on):
            delegate.remoteControlStreamerSetRecord(on: on)
            sendEmptyOkResponse(id: id)
        case let .setLive(on: on):
            delegate.remoteControlStreamerSetLive(on: on)
            sendEmptyOkResponse(id: id)
        case let .showTally(message: message, background: background, foreground: foreground):
            delegate.remoteControlStreamerShowTally(message: message,
                                                    background: background,
                                                    foreground: foreground)
            sendEmptyOkResponse(id: id)
        case .hideTally:
            delegate.remoteControlStreamerHideTally()
            sendEmptyOkResponse(id: id)
        case let .setPreviewStream(on: on):
            delegate.remoteControlStreamerSetPreviewStream(on: on)
            sendEmptyOkResponse(id: id)
        case let .setZoom(x: x):
            delegate.remoteControlStreamerSetZoom(x: x)
            sendEmptyOkResponse(id: id)
        case let .setZoomPreset(id: presetId):
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerSetZoomPreset(id: presetId))
        case let .setMute(on: on):
            delegate.remoteControlStreamerSetMute(on: on)
            sendEmptyOkResponse(id: id)
        case let .setStealthMode(on: on):
            delegate.remoteControlStreamerSetStealthMode(on: on)
            sendEmptyOkResponse(id: id)
        case let .setTorch(on: on, level: level):
            delegate.remoteControlStreamerSetTorch(on: on, level: level)
            sendEmptyOkResponse(id: id)
        case .reloadBrowserWidgets:
            delegate.remoteControlStreamerReloadBrowserWidgets()
            sendEmptyOkResponse(id: id)
        case let .setSrtConnectionPriority(id: priorityId, priority: priority, enabled: enabled):
            let ok = delegate.remoteControlStreamerSetSrtConnectionPriority(
                id: priorityId,
                priority: priority,
                enabled: enabled
            )
            sendResultResponse(id: id, ok: ok)
        case let .setSrtConnectionPrioritiesEnabled(enabled: enabled):
            delegate.remoteControlStreamerSetSrtConnectionPrioritiesEnabled(enabled: enabled)
            sendEmptyOkResponse(id: id)
        case let .setMoblinCloudAlertsWidget(id: widgetId), let .setTipsAlertsWidget(id: widgetId):
            let ok = delegate.remoteControlStreamerSetMoblinCloudAlertsWidget(id: widgetId)
            sendResultResponse(id: id, ok: ok)
        case let .setMoblinCloudWheelOfLuckWidget(id: widgetId), let .setTipsWheelOfLuckWidget(id: widgetId):
            let ok = delegate.remoteControlStreamerSetMoblinCloudWheelOfLuckWidget(id: widgetId)
            sendResultResponse(id: id, ok: ok)
        case let .setTipsMediaShareWidget(id: widgetId):
            let ok = delegate.remoteControlStreamerSetMoblinCloudMediaShareWidget(id: widgetId)
            sendResultResponse(id: id, ok: ok)
        case .skipMediaShare:
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerSkipMoblinCloudMediaShare())
        case let .twitchEventSubNotification(message: message):
            delegate.remoteControlStreamerTwitchEventSubNotification(message: message)
            sendEmptyOkResponse(id: id)
        case let .chatMessages(history: history, messages: messages):
            delegate.remoteControlStreamerChatMessages(history: history, messages: messages)
            sendEmptyOkResponse(id: id)
        case .startPreview:
            delegate.remoteControlStreamerStartPreview()
            sendEmptyOkResponse(id: id)
        case .stopPreview:
            delegate.remoteControlStreamerStopPreview()
            sendEmptyOkResponse(id: id)
        case let .setDebugLogging(on: on):
            delegate.remoteControlStreamerSetDebugLogging(on: on)
            sendEmptyOkResponse(id: id)
        case let .setRemoteSceneSettings(data: data):
            delegate.remoteControlStreamerSetRemoteSceneSettings(data: data)
            sendEmptyOkResponse(id: id)
        case let .setRemoteSceneData(data: data):
            delegate.remoteControlStreamerSetRemoteSceneData(data: data)
            sendEmptyOkResponse(id: id)
        case .instantReplay:
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerInstantReplay())
        case .saveReplay:
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerSaveReplay())
        case let .startStatus(interval: interval, filter: _):
            lastSentGeneral = nil
            lastSentTopLeft = nil
            delegate.remoteControlStreamerStartStatus(interval: interval)
            sendEmptyOkResponse(id: id)
        case .stopStatus:
            delegate.remoteControlStreamerStopStatus()
            sendEmptyOkResponse(id: id)
        case .getScoreboardSports:
            let sports = delegate.remoteControlStreamerGetScoreboardSports()
            send(message: .response(id: id,
                                    result: .ok,
                                    data: .getScoreboardSports(names: sports)))
        case let .setScoreboardSport(sportId):
            delegate.remoteControlStreamerSetScoreboardSport(sportId: sportId)
            sendEmptyOkResponse(id: id)
        case let .updateScoreboard(config):
            delegate.remoteControlStreamerUpdateScoreboard(config: config)
            sendEmptyOkResponse(id: id)
        case .toggleScoreboardClock:
            delegate.remoteControlStreamerToggleScoreboardClock()
            sendEmptyOkResponse(id: id)
        case let .setScoreboardDuration(minutes):
            delegate.remoteControlStreamerSetScoreboardDuration(minutes: minutes)
            sendEmptyOkResponse(id: id)
        case let .setScoreboardClock(time):
            delegate.remoteControlStreamerSetScoreboardClock(time: time)
            sendEmptyOkResponse(id: id)
        case let .whip(url: url, method: method, headers: headers, body: body):
            delegate
                .remoteControlStreamerWhip(url: url, method: method, headers: headers,
                                           body: body)
                { status, headers, body in
                    self.send(message: .response(id: id,
                                                 result: .ok,
                                                 data: .whip(status: status, headers: headers, body: body)))
                }
        case let .setFilter(filter: filter, on: on):
            delegate.remoteControlStreamerSetFilter(filter: filter, on: on)
            sendEmptyOkResponse(id: id)
        case let .triggerReaction(reaction: reaction):
            delegate.remoteControlStreamerTriggerReaction(reaction: reaction)
            sendEmptyOkResponse(id: id)
        case let .moveToGimbalPreset(id: presetId):
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerMoveToGimbalPreset(id: presetId))
        case let .setGimbalTracking(on: on):
            delegate.remoteControlStreamerSetGimbalTracking(on: on)
            sendEmptyOkResponse(id: id)
        case let .setGimbalMovement(x: x, y: y):
            delegate.remoteControlStreamerSetGimbalMovement(x: x, y: y)
            sendEmptyOkResponse(id: id)
        case let .animateGimbal(motion: motion):
            delegate.remoteControlStreamerAnimateGimbal(motion: motion)
            sendEmptyOkResponse(id: id)
        case .saveGimbalPreset:
            delegate.remoteControlStreamerSaveGimbalPreset()
            sendEmptyOkResponse(id: id)
        case .getGolfScoreboard:
            sendEmptyOkResponse(id: id)
        case .updateGolfScoreboard:
            sendEmptyOkResponse(id: id)
        case let .importSettings(data: data):
            delegate.remoteControlStreamerImportSettings(settings: data) { succeeded in
                self.send(message: .response(
                    id: id,
                    result: succeeded ? .ok : .error(message: nil),
                    data: nil
                ))
            }
        case let .startStats(filter: filter):
            delegate.remoteControlStreamerStartStats(filter: filter)
            sendEmptyOkResponse(id: id)
        case .stopStats:
            delegate.remoteControlStreamerStopStats()
            sendEmptyOkResponse(id: id)
        case let .startMacro(id: macroId):
            let ok = delegate.remoteControlStreamerStartMacro(id: macroId)
            sendResultResponse(id: id, ok: ok)
        case let .stopMacro(id: macroId):
            let ok = delegate.remoteControlStreamerStopMacro(id: macroId)
            sendResultResponse(id: id, ok: ok)
        case let .sendMessage(name: name, text: text):
            delegate.remoteControlStreamerSendMessage(name: name, text: text)
            sendEmptyOkResponse(id: id)
        case let .music(command: command):
            delegate.remoteControlStreamerMusic(command: command) { result, response in
                self.send(message: .response(id: id, result: result, data: response))
            }
        case let .tip(name: name, message: message, kind: kind, requestId: requestId):
            delegate.remoteControlStreamerTip(name: name, message: message, kind: kind, requestId: requestId)
            sendEmptyOkResponse(id: id)
        case .getScenes:
            let scenes = delegate.remoteControlStreamerGetScenes()
            send(message: .response(id: id, result: .ok, data: .getScenes(scenes: scenes)))
        case let .getWidgets(secrets: secrets):
            let widgets = delegate.remoteControlStreamerGetWidgets(secrets: secrets)
            send(message: .response(id: id, result: .ok, data: .getWidgets(widgets: widgets)))
        case let .createScene(scene: scene):
            sendResultResponse(id: id, SettingsScene.self, scene) {
                delegate.remoteControlStreamerCreateScene(scene: $0)
            }
        case let .updateScene(scene: scene):
            sendResultResponse(id: id, SettingsScene.self, scene) {
                delegate.remoteControlStreamerUpdateScene(scene: $0)
            }
        case let .patchScene(id: sceneId, patch: patch):
            sendResultResponse(id: id) {
                try delegate.remoteControlStreamerPatchScene(id: sceneId, patch: patch)
            }
        case let .deleteScene(id: sceneId):
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerDeleteScene(id: sceneId))
        case let .createWidget(widget: widget, sceneIds: sceneIds, secrets: secrets):
            sendResultResponse(id: id, SettingsWidget.self, widget) {
                delegate.remoteControlStreamerCreateWidget(widget: $0, sceneIds: sceneIds, secrets: secrets)
            }
        case let .updateWidget(widget: widget, secrets: secrets):
            sendResultResponse(id: id, SettingsWidget.self, widget) {
                delegate.remoteControlStreamerUpdateWidget(widget: $0, secrets: secrets)
            }
        case let .patchWidget(id: widgetId, patch: patch, secrets: secrets):
            sendResultResponse(id: id) {
                try delegate.remoteControlStreamerPatchWidget(id: widgetId, patch: patch, secrets: secrets)
            }
        case let .deleteWidget(id: widgetId):
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerDeleteWidget(id: widgetId))
        case let .getStream(id: streamId, secrets: secrets):
            if let stream = delegate.remoteControlStreamerGetStream(id: streamId, secrets: secrets) {
                send(message: .response(id: id, result: .ok, data: .getStream(stream: stream)))
            } else {
                sendResultResponse(id: id, ok: false)
            }
        case let .createStream(stream: stream, secrets: secrets):
            sendResultResponse(id: id, SettingsStream.self, stream) {
                delegate.remoteControlStreamerCreateStream(stream: $0, secrets: secrets)
            }
        case let .updateStream(stream: stream, secrets: secrets):
            sendResultResponse(id: id, SettingsStream.self, stream) {
                delegate.remoteControlStreamerUpdateStream(stream: $0, secrets: secrets)
            }
        case let .patchStream(id: streamId, patch: patch, secrets: secrets):
            sendResultResponse(id: id) {
                try delegate.remoteControlStreamerPatchStream(id: streamId, patch: patch, secrets: secrets)
            }
        case let .deleteStream(id: streamId):
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerDeleteStream(id: streamId))
        case let .getChat(secrets: secrets):
            if let chat = delegate.remoteControlStreamerGetChat(secrets: secrets) {
                send(message: .response(id: id, result: .ok, data: .getChat(chat: chat)))
            } else {
                sendResultResponse(id: id, ok: false)
            }
        case let .updateChat(chat: chat, secrets: secrets):
            sendResultResponse(id: id, SettingsChat.self, chat) {
                delegate.remoteControlStreamerUpdateChat(chat: $0, secrets: secrets)
            }
        case let .patchChat(patch: patch, secrets: secrets):
            sendResultResponse(id: id) {
                try delegate.remoteControlStreamerPatchChat(patch: patch, secrets: secrets)
            }
        case .getMacros:
            if let macros = delegate.remoteControlStreamerGetMacros() {
                send(message: .response(id: id, result: .ok, data: .getMacros(macros: macros)))
            } else {
                sendResultResponse(id: id, ok: false)
            }
        case let .createMacro(macro: macro):
            sendResultResponse(id: id, SettingsMacrosMacro.self, macro) {
                delegate.remoteControlStreamerCreateMacro(macro: $0)
            }
        case let .updateMacro(macro: macro):
            sendResultResponse(id: id, SettingsMacrosMacro.self, macro) {
                delegate.remoteControlStreamerUpdateMacro(macro: $0)
            }
        case let .deleteMacro(id: macroId):
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerDeleteMacro(id: macroId))
        case let .setMacrosOrder(ids: ids):
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerSetMacrosOrder(ids: ids))
        case let .patchMacro(id: macroId, patch: patch):
            sendResultResponse(id: id) {
                try delegate.remoteControlStreamerPatchMacro(id: macroId, patch: patch)
            }
        case .getAudio:
            if let audio = delegate.remoteControlStreamerGetAudio() {
                send(message: .response(id: id, result: .ok, data: .getAudio(audio: audio)))
            } else {
                sendResultResponse(id: id, ok: false)
            }
        case let .updateAudio(audio: audio):
            sendResultResponse(id: id, SettingsAudio.self, audio) {
                delegate.remoteControlStreamerUpdateAudio(audio: $0)
            }
        case let .patchAudio(patch: patch):
            sendResultResponse(id: id) {
                try delegate.remoteControlStreamerPatchAudio(patch: patch)
            }
        case .getDisplay:
            if let display = delegate.remoteControlStreamerGetDisplay() {
                send(message: .response(id: id, result: .ok, data: .getDisplay(display: display)))
            } else {
                sendResultResponse(id: id, ok: false)
            }
        case let .updateDisplay(display: display):
            sendResultResponse(id: id, SettingsDisplay.self, display) {
                delegate.remoteControlStreamerUpdateDisplay(display: $0)
            }
        case let .patchDisplay(patch: patch):
            sendResultResponse(id: id) {
                try delegate.remoteControlStreamerPatchDisplay(patch: patch)
            }
        case .getCamera:
            if let camera = delegate.remoteControlStreamerGetCamera() {
                send(message: .response(id: id, result: .ok, data: .getCamera(camera: camera)))
            } else {
                sendResultResponse(id: id, ok: false)
            }
        case let .updateCamera(camera: camera):
            sendResultResponse(id: id, SettingsCamera.self, camera) {
                delegate.remoteControlStreamerUpdateCamera(camera: $0)
            }
        case let .patchCamera(patch: patch):
            sendResultResponse(id: id) {
                try delegate.remoteControlStreamerPatchCamera(patch: patch)
            }
        case let .getLocation(secrets: secrets):
            if let location = delegate.remoteControlStreamerGetLocation(secrets: secrets) {
                send(message: .response(id: id, result: .ok, data: .getLocation(location: location)))
            } else {
                sendResultResponse(id: id, ok: false)
            }
        case let .updateLocation(location: location, secrets: secrets):
            sendResultResponse(id: id, SettingsLocation.self, location) {
                delegate.remoteControlStreamerUpdateLocation(location: $0, secrets: secrets)
            }
        case let .patchLocation(patch: patch, secrets: secrets):
            sendResultResponse(id: id) {
                try delegate.remoteControlStreamerPatchLocation(patch: patch, secrets: secrets)
            }
        case let .resetLocationData(split: split):
            delegate.remoteControlStreamerResetLocationData(split: split)
            sendResultResponse(id: id, ok: true)
        case let .getIngests(secrets: secrets):
            if let ingests = delegate.remoteControlStreamerGetIngests(secrets: secrets) {
                send(message: .response(id: id, result: .ok, data: .getIngests(ingests: ingests)))
            } else {
                sendResultResponse(id: id, ok: false)
            }
        case let .updateIngests(ingests: ingests, secrets: secrets):
            sendResultResponse(id: id, RemoteControlIngests.self, ingests) {
                delegate.remoteControlStreamerUpdateIngests(ingests: $0, secrets: secrets)
            }
        case let .patchIngests(patch: patch, secrets: secrets):
            sendResultResponse(id: id) {
                try delegate.remoteControlStreamerPatchIngests(patch: patch, secrets: secrets)
            }
        case let .platformAction(platform: platform, action: action):
            delegate.remoteControlStreamerPlatformAction(platform: platform, action: action) {
                self.send(message: .response(id: id, result: .ok, data: .platformAction(result: $0)))
            }
        case .getAlertsMediaGallery:
            let gallery = delegate.remoteControlStreamerGetAlertsMediaGallery()
            send(message: .response(id: id, result: .ok, data: .getAlertsMediaGallery(gallery: gallery)))
        case .getVideoSources:
            let videoSources = delegate.remoteControlStreamerGetVideoSources()
            send(message: .response(id: id, result: .ok, data: .getVideoSources(videoSources: videoSources)))
        case .getEditorOptions:
            let options = delegate.remoteControlStreamerGetEditorOptions()
            send(message: .response(id: id, result: .ok, data: .getEditorOptions(options: options)))
        case let .setScoreboardPlayers(players: players):
            sendResultResponse(
                id: id,
                ok: delegate.remoteControlStreamerSetScoreboardPlayers(players: players)
            )
        case let .getVideoSourceSnapshot(id: widgetId):
            delegate.remoteControlStreamerGetVideoSourceSnapshot(id: widgetId) { image in
                guard let image else {
                    self.sendResultResponse(id: id, ok: false)
                    return
                }
                self.send(message: .response(
                    id: id,
                    result: .ok,
                    data: .getVideoSourceSnapshot(image: image)
                ))
            }
        }
    }

    private func sendEmptyOkResponse(id: Int) {
        send(message: .response(id: id, result: .ok, data: nil))
    }

    private func sendResultResponse(id: Int, ok: Bool) {
        send(message: .response(id: id, result: ok ? .ok : .error(message: nil), data: nil))
    }

    private func sendResultResponse<T: Decodable>(id: Int,
                                                  _ type: T.Type,
                                                  _ value: RemoteControlJsonValue,
                                                  _ handle: (T) -> Bool)
    {
        sendResultResponse(id: id) {
            try remoteControlDecoded(type, value).map(handle) ?? false
        }
    }

    private func sendResultResponse(id: Int, _ handle: () throws -> Bool) {
        do {
            try sendResultResponse(id: id, ok: handle())
        } catch {
            send(message: .response(id: id, result: .error(message: "\(error)"), data: nil))
        }
    }
}

extension RemoteControlStreamer: WebSocketClientDelegate {
    func webSocketClientConnected(_: WebSocketClient) {
        logger.info("remote-control-streamer: Connected")
        startKeepAlive()
    }

    func webSocketClientDisconnected(_: WebSocketClient) {
        logger.info("remote-control-streamer: Disconnected")
        handleDisconnected()
    }

    func webSocketClientReceiveMessage(_: WebSocketClient, string: String) {
        try? handleMessage(message: string)
    }
}
