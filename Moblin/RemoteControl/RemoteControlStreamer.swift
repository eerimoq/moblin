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
    func remoteControlStreamerSetStream(id: UUID)
    func remoteControlStreamerSetScene(id: UUID)
    func remoteControlStreamerSetAutoSceneSwitcher(id: UUID?)
    func remoteControlStreamerSetMic(id: String)
    func remoteControlStreamerSetTalkbackMic(id: String)
    func remoteControlStreamerSetBitratePreset(id: UUID)
    func remoteControlStreamerSetRecord(on: Bool)
    func remoteControlStreamerSetLive(on: Bool)
    func remoteControlStreamerShowTally(message: String, background: RgbColor, foreground: RgbColor)
    func remoteControlStreamerHideTally()
    func remoteControlStreamerSetPreviewStream(on: Bool)
    func remoteControlStreamerSetDebugLogging(on: Bool)
    func remoteControlStreamerSetZoom(x: Float)
    func remoteControlStreamerSetZoomPreset(id: UUID)
    func remoteControlStreamerSetMute(on: Bool)
    func remoteControlStreamerSetStealthMode(on: Bool)
    func remoteControlStreamerSetTorch(on: Bool)
    func remoteControlStreamerReloadBrowserWidgets()
    func remoteControlStreamerSetSrtConnectionPriority(id: UUID, priority: Int, enabled: Bool)
    func remoteControlStreamerSetSrtConnectionPrioritiesEnabled(enabled: Bool)
    func remoteControlStreamerTwitchEventSubNotification(message: String)
    func remoteControlStreamerChatMessages(history: Bool, messages: [RemoteControlChatMessage])
    func remoteControlStreamerStartPreview()
    func remoteControlStreamerStopPreview()
    func remoteControlStreamerSetRemoteSceneSettings(data: RemoteControlRemoteSceneSettings)
    func remoteControlStreamerSetRemoteSceneData(data: RemoteControlRemoteSceneData)
    func remoteControlStreamerInstantReplay()
    func remoteControlStreamerSaveReplay()
    func remoteControlStreamerStartStatus(interval: Int, filter: RemoteControlStartStatusFilter)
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
    func remoteControlStreamerMoveToGimbalPreset(id: UUID)
    func remoteControlStreamerSetGimbalTracking(on: Bool)
    func remoteControlStreamerSetGimbalMovement(x: Float, y: Float)
    func remoteControlStreamerAnimateGimbal(motion: SettingsGimbalMotion)
    func remoteControlStreamerSaveGimbalPreset()
    func remoteControlStreamerImportSettings(settings: Data, onCompleted: @escaping (Bool) -> Void)
    func remoteControlStreamerGetScenes() -> [SettingsScene]
    func remoteControlStreamerGetWidgets(secrets: Bool) -> [SettingsWidget]
    func remoteControlStreamerCreateScene(scene: SettingsScene) -> Bool
    func remoteControlStreamerUpdateScene(scene: SettingsScene) -> Bool
    func remoteControlStreamerDeleteScene(id: UUID) -> Bool
    func remoteControlStreamerGetStream(id: UUID, secrets: Bool) -> SettingsStream?
    func remoteControlStreamerCreateStream(stream: SettingsStream, secrets: Bool) -> Bool
    func remoteControlStreamerUpdateStream(stream: SettingsStream, secrets: Bool) -> Bool
    func remoteControlStreamerDeleteStream(id: UUID) -> Bool
    func remoteControlStreamerGetChat(secrets: Bool) -> SettingsChat?
    func remoteControlStreamerUpdateChat(chat: SettingsChat, secrets: Bool) -> Bool
    func remoteControlStreamerGetMacros() -> [SettingsMacrosMacro]?
    func remoteControlStreamerUpdateMacros(macros: [SettingsMacrosMacro]) -> Bool
    func remoteControlStreamerCreateWidget(widget: SettingsWidget, sceneIds: [UUID], secrets: Bool) -> Bool
    func remoteControlStreamerUpdateWidget(widget: SettingsWidget, secrets: Bool) -> Bool
    func remoteControlStreamerDeleteWidget(id: UUID) -> Bool
    func remoteControlStreamerGetAlertsMediaGallery() -> SettingsAlertsMediaGallery
    func remoteControlStreamerGetVideoSources() -> [RemoteControlVideoSource]
    func remoteControlStreamerGetEditorOptions() -> RemoteControlEditorOptions
    func remoteControlStreamerSetScoreboardPlayers(players: [SettingsWidgetScoreboardPlayer]) -> Bool
    func remoteControlStreamerGetVideoSourceSnapshot(id: UUID, onCompleted: @escaping (Data?) -> Void)
    func remoteControlStreamerSetMoblinCloudAlertsWidget(id: UUID?)
    func remoteControlStreamerSetMoblinCloudWheelOfLuckWidget(id: UUID?)
    func remoteControlStreamerSetMoblinCloudMediaShareWidget(id: UUID?)
    func remoteControlStreamerSkipMoblinCloudMediaShare()
    func remoteControlStreamerStartStats(filter: RemoteControlStartStatsFilter?)
    func remoteControlStreamerStopStats()
    func remoteControlStreamerStartMacro(id: UUID)
    func remoteControlStreamerStopMacro(id: UUID)
    func remoteControlStreamerSendMessage(name: String?, text: String)
    func remoteControlStreamerMusic(command: RemoteControlMusicCommand,
                                    onCompleted: @escaping (RemoteControlResult, RemoteControlResponse?)
                                        -> Void)
    func remoteControlStreamerTip(
        name: String,
        message: String,
        kind: RemoteControlTipKind,
        requestId: String
    )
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
    /// Estimated (server clock - phone clock), via a Cristian's-algorithm round trip
    /// on each ping/pong — see the pong case in handleMessage(). Applied to every
    /// outgoing telemetry sample's capturedAt so the assistant/server never has to
    /// do its own clock-offset math; starts at 0 (no correction) until the first
    /// pong arrives.
    private var clockOffsetS: TimeInterval = 0
    private let streamerId: String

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

    func sendTelemetry(data: RemoteControlTelemetry) {
        guard connected else {
            return
        }
        send(message: .event(data: .telemetry(data: data)))
    }

    /// `capturedAt` should be this phone's own local clock reading at the moment the
    /// location/heading sample was captured — this applies the current clock-offset
    /// estimate to produce the server-time-corrected value the wire struct expects.
    func correctedCapturedAt(localCapturedAt: Date = Date()) -> Date {
        localCapturedAt.addingTimeInterval(clockOffsetS)
    }

    func sendPreview(preview: Data) {
        send(message: .preview(preview: preview))
    }

    func sendStatus(
        general: RemoteControlStatusGeneral?,
        topLeft: RemoteControlStatusTopLeft?,
        topRight: RemoteControlStatusTopRight?
    ) {
        send(message: .event(data: .status(general: general, topLeft: topLeft, topRight: topRight)))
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
                send(message: .ping(sentAt: Date()))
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
            case let .pong(echoedSentAt: echoedSentAt, repliedAt: repliedAt):
                gotPong = true
                // Cristian's algorithm: t0 = echoedSentAt (our own send, our clock),
                // t3 = now (our own receipt, our clock), both in the phone's clock
                // domain, so (t0+t3)/2 is this phone's own estimate of "now" at the
                // moment the assistant's repliedAt was its own clock reading.
                // offset = repliedAt - thatEstimate = how far ahead the server
                // clock is. Ignore replies far outside a sane RTT (e.g. after an
                // app suspend/resume) rather than let one stale round trip corrupt
                // the estimate.
                let t3 = Date()
                let rtt = t3.timeIntervalSince(echoedSentAt)
                if rtt >= 0, rtt < 10 {
                    let phoneEstimateAtReply = echoedSentAt.addingTimeInterval(rtt / 2)
                    clockOffsetS = repliedAt.timeIntervalSince(phoneEstimateAtReply)
                }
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
            delegate.remoteControlStreamerSetStream(id: streamId)
            sendEmptyOkResponse(id: id)
        case let .setScene(id: sceneId):
            delegate.remoteControlStreamerSetScene(id: sceneId)
            sendEmptyOkResponse(id: id)
        case let .setAutoSceneSwitcher(id: autoSceneSwitcherId):
            delegate.remoteControlStreamerSetAutoSceneSwitcher(id: autoSceneSwitcherId)
            sendEmptyOkResponse(id: id)
        case let .setMic(id: micId):
            delegate.remoteControlStreamerSetMic(id: micId)
            sendEmptyOkResponse(id: id)
        case let .setTalkbackMic(id: micId):
            delegate.remoteControlStreamerSetTalkbackMic(id: micId)
            sendEmptyOkResponse(id: id)
        case let .setBitratePreset(id: bitratePresetId):
            delegate.remoteControlStreamerSetBitratePreset(id: bitratePresetId)
            sendEmptyOkResponse(id: id)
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
            delegate.remoteControlStreamerSetZoomPreset(id: presetId)
            sendEmptyOkResponse(id: id)
        case let .setMute(on: on):
            delegate.remoteControlStreamerSetMute(on: on)
            sendEmptyOkResponse(id: id)
        case let .setStealthMode(on: on):
            delegate.remoteControlStreamerSetStealthMode(on: on)
            sendEmptyOkResponse(id: id)
        case let .setTorch(on: on):
            delegate.remoteControlStreamerSetTorch(on: on)
            sendEmptyOkResponse(id: id)
        case .reloadBrowserWidgets:
            delegate.remoteControlStreamerReloadBrowserWidgets()
            sendEmptyOkResponse(id: id)
        case let .setSrtConnectionPriority(id: priorityId, priority: priority, enabled: enabled):
            delegate.remoteControlStreamerSetSrtConnectionPriority(
                id: priorityId,
                priority: priority,
                enabled: enabled
            )
            sendEmptyOkResponse(id: id)
        case let .setSrtConnectionPrioritiesEnabled(enabled: enabled):
            delegate.remoteControlStreamerSetSrtConnectionPrioritiesEnabled(enabled: enabled)
            sendEmptyOkResponse(id: id)
        case let .setMoblinCloudAlertsWidget(id: widgetId), let .setTipsAlertsWidget(id: widgetId):
            delegate.remoteControlStreamerSetMoblinCloudAlertsWidget(id: widgetId)
            sendEmptyOkResponse(id: id)
        case let .setMoblinCloudWheelOfLuckWidget(id: widgetId), let .setTipsWheelOfLuckWidget(id: widgetId):
            delegate.remoteControlStreamerSetMoblinCloudWheelOfLuckWidget(id: widgetId)
            sendEmptyOkResponse(id: id)
        case let .setTipsMediaShareWidget(id: widgetId):
            delegate.remoteControlStreamerSetMoblinCloudMediaShareWidget(id: widgetId)
            sendEmptyOkResponse(id: id)
        case .skipMediaShare:
            delegate.remoteControlStreamerSkipMoblinCloudMediaShare()
            sendEmptyOkResponse(id: id)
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
            delegate.remoteControlStreamerInstantReplay()
            sendEmptyOkResponse(id: id)
        case .saveReplay:
            delegate.remoteControlStreamerSaveReplay()
            sendEmptyOkResponse(id: id)
        case let .startStatus(interval: interval, filter: filter):
            delegate.remoteControlStreamerStartStatus(interval: interval, filter: filter)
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
            delegate.remoteControlStreamerMoveToGimbalPreset(id: presetId)
            sendEmptyOkResponse(id: id)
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
                self.send(message: .response(id: id, result: succeeded ? .ok : .error, data: nil))
            }
        case let .startStats(filter: filter):
            delegate.remoteControlStreamerStartStats(filter: filter)
            sendEmptyOkResponse(id: id)
        case .stopStats:
            delegate.remoteControlStreamerStopStats()
            sendEmptyOkResponse(id: id)
        case let .startMacro(id: macroId):
            delegate.remoteControlStreamerStartMacro(id: macroId)
            sendEmptyOkResponse(id: id)
        case let .stopMacro(id: macroId):
            delegate.remoteControlStreamerStopMacro(id: macroId)
            sendEmptyOkResponse(id: id)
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
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerCreateScene(scene: scene))
        case let .updateScene(scene: scene):
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerUpdateScene(scene: scene))
        case let .deleteScene(id: sceneId):
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerDeleteScene(id: sceneId))
        case let .createWidget(widget: widget, sceneIds: sceneIds, secrets: secrets):
            let ok = delegate.remoteControlStreamerCreateWidget(widget: widget,
                                                                sceneIds: sceneIds,
                                                                secrets: secrets)
            sendResultResponse(id: id, ok: ok)
        case let .updateWidget(widget: widget, secrets: secrets):
            let ok = delegate.remoteControlStreamerUpdateWidget(widget: widget, secrets: secrets)
            sendResultResponse(id: id, ok: ok)
        case let .deleteWidget(id: widgetId):
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerDeleteWidget(id: widgetId))
        case let .getStream(id: streamId, secrets: secrets):
            if let stream = delegate.remoteControlStreamerGetStream(id: streamId, secrets: secrets) {
                send(message: .response(id: id, result: .ok, data: .getStream(stream: stream)))
            } else {
                sendResultResponse(id: id, ok: false)
            }
        case let .createStream(stream: stream, secrets: secrets):
            let ok = delegate.remoteControlStreamerCreateStream(stream: stream, secrets: secrets)
            sendResultResponse(id: id, ok: ok)
        case let .updateStream(stream: stream, secrets: secrets):
            let ok = delegate.remoteControlStreamerUpdateStream(stream: stream, secrets: secrets)
            sendResultResponse(id: id, ok: ok)
        case let .deleteStream(id: streamId):
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerDeleteStream(id: streamId))
        case let .getChat(secrets: secrets):
            if let chat = delegate.remoteControlStreamerGetChat(secrets: secrets) {
                send(message: .response(id: id, result: .ok, data: .getChat(chat: chat)))
            } else {
                sendResultResponse(id: id, ok: false)
            }
        case let .updateChat(chat: chat, secrets: secrets):
            let ok = delegate.remoteControlStreamerUpdateChat(chat: chat, secrets: secrets)
            sendResultResponse(id: id, ok: ok)
        case .getMacros:
            if let macros = delegate.remoteControlStreamerGetMacros() {
                send(message: .response(id: id, result: .ok, data: .getMacros(macros: macros)))
            } else {
                sendResultResponse(id: id, ok: false)
            }
        case let .updateMacros(macros: macros):
            sendResultResponse(id: id, ok: delegate.remoteControlStreamerUpdateMacros(macros: macros))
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
        send(message: .response(id: id, result: ok ? .ok : .error, data: nil))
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
