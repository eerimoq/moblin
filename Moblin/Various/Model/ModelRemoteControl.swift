import AVFoundation
import CoreLocation
import Foundation
import SwiftUI

private let previewQueue = DispatchQueue(label: "com.eerimoq.moblin.remote-control-preview")

@MainActor
class RemoteControlPreview: ObservableObject {
    @Published var image: UIImage?
}

@MainActor
class RemoteControl: ObservableObject {
    @Published var general: RemoteControlStatusGeneral?
    @Published var topLeft: RemoteControlStatusTopLeft?
    @Published var topRight: RemoteControlStatusTopRight?
    @Published var settings: RemoteControlSettings?
    @Published var scene = UUID()
    @Published var autoSceneSwitcher: UUID?
    @Published var mic = ""
    @Published var bitrate = UUID()
    @Published var zoom = ""
    @Published var zoomPresets: [RemoteControlZoomPreset] = []
    @Published var gimbalPresets: [RemoteControlSettingsGimbalPreset] = []
    @Published var macros: [RemoteControlMacro] = []
    @Published var zoomPreset = UUID()
    @Published var debugLogging = false
    let preview = RemoteControlPreview()
    @Published var recording: Bool = false
    @Published var streaming: Bool = false
    @Published var muted: Bool = false
    @Published var stealthMode: Bool = false
    @Published var previewStream: Bool = false
    @Published var presentingPreview = true
    @Published var presentingPreviewFullScreen = false
    @Published var presentingStreamers = false
    @Published var pixellate: Bool = false
    @Published var movie: Bool = false
    @Published var grayScale: Bool = false
    @Published var sepia: Bool = false
    @Published var triple: Bool = false
    @Published var twin: Bool = false
    @Published var fourThree: Bool = false
    @Published var crt: Bool = false
    @Published var pinch: Bool = false
    @Published var whirlpool: Bool = false
    @Published var poll: Bool = false
    @Published var blurFaces: Bool = false
    @Published var privacy: Bool = false
    @Published var beauty: Bool = false
    @Published var moblinInMouth: Bool = false
    @Published var cameraMan: Bool = false
    @Published var musicStatus: RemoteControlMusicStatus?
}

private let remoteControlStreamerIdStorage = SimpleStringStorage(key: "remoteControlStreamerId")

enum RemoteControlAssistantPreviewUser {
    case panel
    case watch
}

extension Model {
    func isShowingStatusRemoteControl() -> Bool {
        database.display.show.remoteControl && isAnyRemoteControlConfigured()
    }

    private func isAnyRemoteControlConfigured() -> Bool {
        isRemoteControlStreamerConfigured() || isRemoteControlAssistantConfigured()
    }

    func clearRemoteControlAssistantLog() {
        remoteControlAssistantLog = []
    }

    func reloadRemoteControlStreamer() {
        remoteControlStreamer?.stop()
        remoteControlStreamer = nil
        guard isRemoteControlStreamerConfigured(),
              let url = URL(string: database.remoteControl.streamer.url)
        else {
            reloadTwitchEventSub()
            reloadChats()
            return
        }
        remoteControlStreamer = RemoteControlStreamer(
            clientUrl: url,
            password: database.remoteControl.password,
            streamerId: getRemoteControlStreamerId(),
            delegate: self
        )
        remoteControlStreamer!.start()
    }

    func getRemoteControlStreamerId() -> String {
        if remoteControlStreamerIdStorage.get().isEmpty {
            remoteControlStreamerIdStorage.set(UUID().uuidString)
        }
        return remoteControlStreamerIdStorage.get()
    }

    private func remoteControlStreamerSendTwitchStart() {
        remoteControlStreamer?.twitchStart(
            channelName: stream.twitchChannelName,
            channelId: stream.twitchChannelId,
            accessToken: stream.twitchAccessToken
        )
    }

    func updateRemoteControlStatus() {
        let status: String
        let ok: Bool
        if isRemoteControlAssistantConnected(), isRemoteControlStreamerConnected() {
            status = String(localized: "Assistant and streamer")
            ok = true
        } else if isRemoteControlAssistantConnected() {
            status = String(localized: "Assistant")
            ok = true
        } else if isRemoteControlStreamerConnected() {
            status = String(localized: "Streamer")
            ok = true
        } else {
            let assistantError = remoteControlAssistant?.connectionErrorMessage ?? ""
            let streamerError = remoteControlStreamer?.connectionErrorMessage ?? ""
            if isRemoteControlAssistantConfigured(), isRemoteControlStreamerConfigured() {
                status = "\(assistantError), \(streamerError)"
            } else if isRemoteControlAssistantConfigured() {
                status = assistantError
            } else if isRemoteControlStreamerConfigured() {
                status = streamerError
            } else {
                status = noValue
            }
            ok = false
        }
        if status != statusTopRight.remoteControlStatus {
            statusTopRight.remoteControlStatus = status
        }
        if ok != statusTopRight.remoteControlOk {
            statusTopRight.remoteControlOk = ok
        }
    }

    private func isRemoteControlStreamerConfigured() -> Bool {
        let streamer = database.remoteControl.streamer
        return streamer.enabled && !streamer.url.isEmpty && !database.remoteControl.password.isEmpty
    }

    func isRemoteControlStreamerConnected() -> Bool {
        remoteControlStreamer?.isConnected() ?? false
    }

    func stopRemoteControlAssistant() {
        remoteControlAssistant?.stop()
        remoteControlAssistant = nil
    }

    func reloadRemoteControlAssistant() {
        stopRemoteControlAssistant()
        guard isRemoteControlAssistantConfigured() else {
            return
        }
        remoteControlAssistant = RemoteControlAssistant(
            port: database.remoteControl.assistant.port,
            password: database.remoteControl.password,
            delegate: self
        )
        remoteControlAssistant!.start()
    }

    func isRemoteControlAssistantConnected() -> Bool {
        remoteControlAssistant?.isConnected() ?? false
    }

    func updateRemoteControlAssistantStatus() {
        guard showingRemoteControl || isWatchRemoteControl(), isRemoteControlAssistantConnected() else {
            return
        }
        remoteControlAssistant?.getStatus { general, topLeft, topRight in
            self.remoteControl.general = general
            self.remoteControl.topLeft = topLeft
            self.remoteControl.topRight = topRight
            if self.isWatchRemoteControl() {
                self.sendRemoteControlAssistantStatusToWatch()
            }
        }
        remoteControlAssistant?.getSettings { settings in
            self.remoteControl.settings = settings
            self.updateRemoteControlAssistantZoomPresets()
        }
    }

    private func updateRemoteControlAssistantZoomPresets() {
        guard let camera = remoteControlAssistantStreamerState.zoomCamera,
              let zoomPresets = remoteControl.settings?.zoomPresets
        else {
            remoteControl.zoomPresets = []
            return
        }
        remoteControl.zoomPresets = zoomPresets.active(camera: camera)
    }

    func isRemoteControlAssistantConfigured() -> Bool {
        let assistant = database.remoteControl.assistant
        return assistant.enabled && assistant.port > 0 && !database.remoteControl.password.isEmpty
    }

    func remoteControlAssistantSetRemoteSceneSettings() {
        let data = RemoteControlRemoteSceneSettings(
            scenes: database.scenes,
            widgets: database.widgets,
            selectedSceneId: database.remoteSceneId
        )
        remoteControlAssistant?.setRemoteSceneSettings(data: data) {}
    }

    private func shouldSendRemoteScene() -> Bool {
        database.remoteSceneId != nil && remoteControlAssistant?.isConnected() == true
    }

    func remoteControlAssistantSetRemoteSceneDataVariables(variables: Variables) {
        guard shouldSendRemoteScene() else {
            return
        }
        let data =
            RemoteControlRemoteSceneData(
                textStats: RemoteControlRemoteSceneDataVariables(variables: variables)
            )
        remoteControlAssistant?.setRemoteSceneData(data: data) {}
    }

    func remoteControlAssistantSetRemoteSceneDataLocation(location: CLLocation) {
        guard shouldSendRemoteScene() else {
            return
        }
        let data =
            RemoteControlRemoteSceneData(location: RemoteControlRemoteSceneDataLocation(location: location))
        remoteControlAssistant?.setRemoteSceneData(data: data) {}
    }

    func remoteControlAssistantSetLive(on: Bool) {
        remoteControlAssistant?.setLive(on: on) {
            self.updateRemoteControlAssistantStatus()
        }
    }

    func remoteControlAssistantSetRecord(on: Bool) {
        remoteControlAssistant?.setRecord(on: on) {
            self.updateRemoteControlAssistantStatus()
        }
    }

    func remoteControlAssistantSetMute(on: Bool) {
        remoteControlAssistant?.setMute(on: on) {
            self.updateRemoteControlAssistantStatus()
        }
    }

    func remoteControlAssistantSetStealthMode(on: Bool) {
        remoteControlAssistant?.setStealthMode(on: on) {}
    }

    func remoteControlAssistantSetPreviewStream(on: Bool) {
        remoteControlAssistant?.setPreviewStream(on: on) {
            self.updateRemoteControlAssistantStatus()
        }
    }

    func remoteControlAssistantSetScene(id: UUID) {
        remoteControlAssistant?.setScene(id: id) {
            self.updateRemoteControlAssistantStatus()
        }
    }

    func remoteControlAssistantSetAutoSceneSwitcher(id: UUID?) {
        remoteControlAssistant?.setAutoSceneSwitcher(id: id) {
            self.updateRemoteControlAssistantStatus()
        }
    }

    func remoteControlAssistantSetMic(id: String) {
        remoteControlAssistant?.setMic(id: id) {
            self.updateRemoteControlAssistantStatus()
        }
    }

    func remoteControlAssistantSetZoom(x: Float) {
        remoteControlAssistant?.setZoom(x: x) {}
    }

    func remoteControlAssistantSetZoomPreset(id: UUID) {
        remoteControlAssistant?.setZoomPreset(id: id) {}
    }

    func remoteControlAssistantSetBitratePreset(id: UUID) {
        remoteControlAssistant?.setBitratePreset(id: id) {
            self.updateRemoteControlAssistantStatus()
        }
    }

    func remoteControlAssistantSetDebugLogging(on: Bool) {
        remoteControlAssistant?.setDebugLogging(on: on) {}
    }

    func remoteControlAssistantReloadBrowserWidgets() {
        remoteControlAssistant?.reloadBrowserWidgets {
            self.makeToast(title: String(localized: "Browser widgets reloaded"))
        }
    }

    func remoteControlAssistantSetSrtConnectionPriorityEnabled(enabled: Bool) {
        remoteControlAssistant?.setSrtConnectionPrioritiesEnabled(
            enabled: enabled
        ) {}
    }

    func remoteControlAssistantSetSrtConnectionPriority(priority: RemoteControlSettingsSrtConnectionPriority) {
        remoteControlAssistant?.setSrtConnectionPriority(
            id: priority.id,
            priority: priority.priority,
            enabled: priority.enabled
        ) {}
    }

    func remoteControlAssistantMoveToGimbalPreset(id: UUID) {
        remoteControlAssistant?.moveToGimbalPreset(id: id) {}
    }

    func remoteControlAssistantStartMacro(id: UUID) {
        remoteControlAssistant?.startMacro(id: id) {}
    }

    func remoteControlAssistantStopMacro(id: UUID) {
        remoteControlAssistant?.stopMacro(id: id) {}
    }

    func remoteControlAssistantSetFilter(filter: RemoteControlFilter, on: Bool) {
        remoteControlAssistant?.setFilter(filter: filter, on: on)
    }

    func remoteControlAssistantSendMessage(text: String) {
        remoteControlAssistant?.sendMessage(text: text)
    }

    func remoteControlAssistantMusic(command: RemoteControlMusicCommand) {
        remoteControlAssistant?.music(command: command) { status in
            if status.songNotFound == true {
                self.makeErrorToast(title: String(localized: "Song not found"))
            }
            self.remoteControl.musicStatus = status
        }
    }

    func remoteControlAssistantStartPreview(user: RemoteControlAssistantPreviewUser) {
        remoteControlAssistantPreviewUsers.insert(user)
        remoteControlAssistant?.startPreview()
    }

    func remoteControlAssistantStopPreview(user: RemoteControlAssistantPreviewUser) {
        remoteControlAssistantPreviewUsers.remove(user)
        if remoteControlAssistantPreviewUsers.isEmpty {
            remoteControlAssistant?.stopPreview()
        }
    }

    func remoteControlAssistantStartStatus() {
        remoteControlAssistantStatusRequested = true
        remoteControlAssistant?.startStatus()
    }

    func remoteControlAssistantStopStatus() {
        remoteControlAssistantStatusRequested = false
        remoteControlAssistant?.stopStatus()
    }

    func reloadRemoteControlRelay() {
        remoteControlRelay?.stop()
        remoteControlRelay = nil
        guard isRemoteControlRelayConfigured(),
              let assistantUrl = URL(string: "ws://localhost:\(database.remoteControl.assistant.port)")
        else {
            return
        }
        remoteControlRelay = RemoteControlRelay(
            baseUrl: database.remoteControl.assistant.relay.baseUrl,
            bridgeId: database.remoteControl.assistant.relay.bridgeId,
            assistantUrl: assistantUrl
        )
        remoteControlRelay?.start()
    }

    private func isRemoteControlRelayConfigured() -> Bool {
        let relay = database.remoteControl.assistant.relay
        return relay.enabled && !relay.baseUrl.isEmpty
    }

    func isRemoteControlStreamerGeographyStatsFilterEnabled() -> Bool {
        isRemoteControlAssistantRequestingStats && remoteControlAssistantRequestingStatsFilter
            .geography == true
    }

    func isRemoteControlStreamerWeatherStatsFilterEnabled() -> Bool {
        isRemoteControlAssistantRequestingStats && remoteControlAssistantRequestingStatsFilter.weather == true
    }

    func isRemoteControlStreamerGForceStatsFilterEnabled() -> Bool {
        isRemoteControlAssistantRequestingStats && remoteControlAssistantRequestingStatsFilter.gForce == true
    }

    private func createRemoteControlStatusGeneral() -> RemoteControlStatusGeneral {
        var general = RemoteControlStatusGeneral()
        general.batteryCharging = isBatteryCharging()
        general.batteryLevel = Int(100 * battery.level)
        switch statusOther.thermalState {
        case .nominal:
            general.flame = .white
        case .fair:
            general.flame = .white
        case .serious:
            general.flame = .yellow
        case .critical:
            general.flame = .red
        @unknown default:
            general.flame = .red
        }
        general.wiFiSsid = currentWiFiSsid
        general.isLive = isLive
        general.isRecording = isRecording
        general.isMuted = audio.muted
        return general
    }

    private func createRemoteControlStatusTopLeft() -> RemoteControlStatusTopLeft {
        var topLeft = RemoteControlStatusTopLeft()
        if isStreamConfigured() {
            topLeft.stream = RemoteControlStatusItem(message: statusTopLeft.streamText)
        }
        topLeft.camera = RemoteControlStatusItem(message: statusTopLeft.statusCameraText)
        topLeft.mic = RemoteControlStatusItem(message: mic.statusText(isMixing: database.debug.audioMixer))
        if zoom.hasZoom {
            topLeft.zoom = RemoteControlStatusItem(message: zoom.level.statusText())
        }
        if isObsRemoteControlConfigured() {
            topLeft.obs = RemoteControlStatusItem(message: statusTopLeft.statusObsText)
        }
        if isEventsConfigured() {
            topLeft.events = RemoteControlStatusItem(message: statusTopLeft.statusEventsText)
        }
        if isChatConfigured() {
            topLeft.chat = RemoteControlStatusItem(message: statusTopLeft.statusChatText)
        }
        if isViewersConfigured() {
            topLeft.viewers = RemoteControlStatusItem(message: statusViewersText())
        }
        return topLeft
    }

    private func createRemoteControlStatusTopRight() -> RemoteControlStatusTopRight {
        var topRight = RemoteControlStatusTopRight()
        let level = formatAudioLevel(level: audio.level.level, muted: audio.muted) +
            formatAudioLevelChannels(channels: audio.numberOfChannels)
        topRight.audioLevel = RemoteControlStatusItem(message: level)
        topRight.audioInfo = .init(
            audioLevel: .unknown,
            numberOfAudioChannels: audio.numberOfChannels
        )
        if audio.muted {
            topRight.audioInfo!.audioLevel = .muted
        } else {
            topRight.audioInfo!.audioLevel = .value(audio.level.level)
        }
        if isIngestsConfigured() {
            topRight.rtmpServer = RemoteControlStatusItem(message: ingests.speedAndTotal)
        }
        if isAnyRemoteControlConfigured() {
            topRight.remoteControl = RemoteControlStatusItem(message: statusTopRight.remoteControlStatus)
        }
        if isGameControllerConnected() {
            topRight.gameController = RemoteControlStatusItem(message: statusTopRight.gameControllersTotal)
        }
        if isLive {
            topRight.bitrate = RemoteControlStatusItem(message: bitrate.speedAndTotal)
            if let bitsPerSecond = bitrate.bitsPerSecond {
                topRight.bitrateInfo = .init(bitsPerSecond: bitsPerSecond, totalBytes: media.streamTotal())
            }
        }
        if isLive {
            topRight.uptime = RemoteControlStatusItem(message: streamUptime.uptime)
        }
        if isLocationEnabled() {
            topRight.location = RemoteControlStatusItem(message: statusTopRight.location)
        }
        if isStatusBondingActive() {
            topRight.srtla = RemoteControlStatusItem(message: bonding.statistics)
            topRight.bondingInfo = bonding.connections.map {
                .init(name: $0.name, bytesPerSecond: $0.usage, rtt: $0.rtt)
            }
        }
        if isStatusBondingRttsActive() {
            topRight.srtlaRtts = RemoteControlStatusItem(message: bonding.rtts)
        }
        if isRecording {
            topRight.recording = RemoteControlStatusItem(message: recording.length)
        }
        if stream.replay.enabled {
            topRight.replay = RemoteControlStatusItem(message: String(localized: "Enabled"))
        }
        if isAnyMoblinkConfigured() {
            topRight.moblink = RemoteControlStatusItem(message: moblink.status)
        }
        if !statusTopRight.djiDevicesStatus.isEmpty {
            topRight.djiDevices = RemoteControlStatusItem(message: statusTopRight.djiDevicesStatus)
        }
        if database.display.show.systemMonitor {
            topRight.systemMonitor = RemoteControlStatusItem(message: systemMonitor.format())
        }
        return topRight
    }

    func sendPeriodicRemoteControlStreamerStatus() {
        guard isRemoteControlStreamerConnected(), isRemoteControlAssistantRequestingStatus else {
            return
        }
        let (general, topLeft, topRight) = remoteControlGetStatus()
        remoteControlStreamer?.sendStatus(general: general, topLeft: topLeft, topRight: topRight)
    }

    func sendPeriodicRemoteControlStreamerStats(now: Date) {
        guard isRemoteControlAssistantRequestingStats else {
            return
        }
        let location = locationManager.getLatestKnownLocation()
        let weather = weatherManager.getLatestWeather()?.currentWeather
        let placemark = geographyManager.getLatestPlacemark()
        remoteControlStreamer?.sendStats(data: RemoteControlStats(
            date: now,
            timeZone: TimeZone.current.identifier,
            speed: location?.speed ?? 0,
            averageSpeed: averageSpeed,
            altitude: location?.altitude ?? 0,
            latitude: location?.coordinate.latitude,
            longitude: location?.coordinate.longitude,
            distance: database.location.distance,
            splitDistance: database.location.splitDistance,
            slopePercent: slopePercent,
            altitudeAscent: database.location.altitudeAscent,
            altitudeDescent: database.location.altitudeDescent,
            splitAltitudeAscent: database.location.splitAltitudeAscent,
            splitAltitudeDescent: database.location.splitAltitudeDescent,
            temperature: weather?.temperature.converted(to: .celsius).value,
            feelsLikeTemperature: weather?.apparentTemperature.converted(to: .celsius).value,
            windSpeed: weather?.wind.speed.converted(to: .metersPerSecond).value,
            windGust: weather?.wind.gust?.converted(to: .metersPerSecond).value,
            windDirection: weather?.wind.direction.converted(to: .degrees).value,
            humidity: weather?.humidity,
            condition: weather?.condition.rawValue,
            isDaylight: weather?.isDaylight,
            country: placemark?.country,
            countryFlag: emojiFlag(countryCode: placemark?.isoCountryCode),
            state: placemark?.administrativeArea,
            area: placemark?.subAdministrativeArea,
            city: placemark?.locality,
            neighborhood: placemark?.subLocality,
            heartRates: heartRates,
            activeEnergyBurned: workoutActiveEnergyBurned,
            workoutDistance: workoutDistance,
            power: workoutPower,
            stepCount: workoutStepCount,
            cyclingPower: cyclingPower,
            cyclingCadence: cyclingCadence,
            cyclingSpeed: cyclingSpeed,
            gForce: gForceManager?.getLatest()
        ))
    }

    func isRemoteControlStreamerPreviewActive() -> Bool {
        isRemoteControlStreamerConnected()
            && isRemoteControlAssistantRequestingPreview
            && database.remoteControl.streamer.previewFps > 0
    }

    func isRemoteControlWebPreviewActive() -> Bool {
        isRemoteControlWebRequestingPreview
    }

    func createRemoteControlStateChanged() -> RemoteControlState {
        var state = RemoteControlState()
        if sceneSelector.sceneIndex < enabledScenes.count {
            state.scene = enabledScenes[sceneSelector.sceneIndex].id
        }
        state.autoSceneSwitcher = .init(id: autoSceneSwitcher.currentSwitcherId)
        state.mic = mic.current.id
        if let preset = getBitratePresetByBitrate(bitrate: stream.bitrate) {
            state.bitrate = preset.id
        }
        state.zoomPreset = getRemoteControlZoomPresetId()
        state.zoomCamera = makeRemoteControlZoomCamera()
        state.zoom = zoom.level.x
        state.debugLogging = database.debug.debugLogging
        state.streaming = isLive
        state.recording = isRecording
        state.muted = audio.muted
        state.stealthMode = showStealthMode
        state.previewStream = isPreviewStreaming
        state.torchOn = streamOverlay.isTorchOn
        state.torchLevel = database.torchLevel
        state.batteryCharging = isBatteryCharging()
        state.filters = [:]
        for filter in RemoteControlFilter.allCases {
            state.filters?[filter] = getQuickButton(type: filter.toSettings())?.isOn ?? false
        }
        state.gimbalTracking = database.gimbal.tracking
        state.gimbalPresets = getRemoteControlGimbalPresets()
        state.macros = getRemoteControlMacros()
        return state
    }

    func remoteControlStateChanged(state: RemoteControlState) {
        guard let changes = remoteControlSentState.applyChanges(from: state) else {
            return
        }
        remoteControlStreamer?.stateChanged(state: changes)
        remoteControlWeb?.stateChanged(state: changes)
        moblinCloud?.stateChanged(state: changes)
    }

    func remoteControlLog(entry: String) {
        remoteControlStreamer?.log(entry: entry)
        remoteControlWeb?.log(entry: entry)
    }

    func remoteControlScoreboardUpdate(scoreboard: SettingsWidgetScoreboard) {
        let config = getModularScoreboardConfig(scoreboard: scoreboard)
        remoteControlStreamer?.sendScoreboardUpdate(config: config)
        remoteControlWeb?.sendScoreboardUpdate(config: config)
    }

    func reloadRemoteControlWeb() {
        remoteControlWeb?.stop()
        remoteControlWeb = nil
        guard database.remoteControl.web.enabled else {
            return
        }
        remoteControlWeb = RemoteControlWeb(delegate: self)
        remoteControlWeb?.start(port: database.remoteControl.web.port)
    }

    func remoteControlSetFilter(filter: RemoteControlFilter, on: Bool) {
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
        }
    }

    func handleRemoteControlTriggerReaction(reaction: RemoteControlReaction) {
        guard #available(iOS 17, *) else {
            return
        }
        triggerReaction(reaction: reaction.toSettings())
    }

    func remoteControlGetSettings() -> RemoteControlSettings {
        let scenes = enabledScenes.map {
            RemoteControlSettingsScene(id: $0.id, name: $0.name)
        }
        let streams = database.streams.map {
            RemoteControlSettingsStream(id: $0.id, name: $0.name)
        }
        let autoSceneSwitchers = database.autoSceneSwitchers.switchers.map {
            RemoteControlSettingsAutoSceneSwitcher(id: $0.id, name: $0.name)
        }
        let mics = database.mics.mics.map {
            RemoteControlSettingsMic(id: $0.id, name: $0.name)
        }
        let bitratePresets = database.bitratePresets.map {
            RemoteControlSettingsBitratePreset(id: $0.id, bitrate: $0.bitrate)
        }
        let connectionPriorities = stream.srt.connectionPriorities.priorities
            .map {
                RemoteControlSettingsSrtConnectionPriority(
                    id: $0.id,
                    name: $0.name,
                    priority: $0.priority,
                    enabled: $0.enabled
                )
            }
        let connectionPrioritiesEnabled = stream.srt.connectionPriorities.enabled
        let tips = RemoteControlSettingsTips(
            alertsWidgetId: database.moblinCloud.alertsWidgetId,
            wheelOfLuckWidgetId: database.moblinCloud.wheelOfLuckWidgetId,
            mediaShareWidgetId: database.moblinCloud.mediaWidgetId
        )
        return RemoteControlSettings(
            streams: streams,
            currentStreamId: database.streams.first(where: { $0.enabled })?.id,
            scenes: scenes,
            autoSceneSwitchers: autoSceneSwitchers,
            bitratePresets: bitratePresets,
            mics: mics,
            srt: RemoteControlSettingsSrt(
                connectionPrioritiesEnabled: connectionPrioritiesEnabled,
                connectionPriorities: connectionPriorities
            ),
            moblinCloud: tips,
            tips: tips,
            zoomPresets: RemoteControlSettingsZoomPresets(
                front: makeRemoteControlZoomPresets(presets: database.camera.zoom.front),
                back: makeRemoteControlZoomPresets(presets: database.camera.zoom.back)
            )
        )
    }
}

extension Model {
    func remoteControlGetStatus()
        -> (RemoteControlStatusGeneral, RemoteControlStatusTopLeft, RemoteControlStatusTopRight)
    {
        (
            createRemoteControlStatusGeneral(),
            createRemoteControlStatusTopLeft(),
            createRemoteControlStatusTopRight()
        )
    }

    func remoteControlSetStream(id: UUID) -> Bool {
        guard let stream = findStream(id: id) else {
            return false
        }
        guard !stream.enabled else {
            return true
        }
        guard !isLive, !isRecording else {
            return false
        }
        setCurrentStream(stream: stream)
        reloadStreamIfEnabled(stream: stream)
        return true
    }

    func remoteControlSetScene(id: UUID) -> Bool {
        guard enabledScenes.contains(where: { $0.id == id }) else {
            return false
        }
        selectScene(id: id)
        return true
    }

    func remoteControlSetMic(id: String) -> Bool {
        guard getMicById(id: id) != nil else {
            return false
        }
        manualSelectMicById(id: id)
        return true
    }

    func remoteControlSetBitratePreset(id: UUID) -> Bool {
        guard let preset = database.bitratePresets.first(where: { preset in
            preset.id == id
        }) else {
            return false
        }
        setBitrate(bitrate: preset.bitrate)
        return true
    }

    func remoteControlStartMacro(id: UUID) -> Bool {
        guard database.macros.macros.contains(where: { $0.id == id }) else {
            return false
        }
        startMacro(id: id)
        return true
    }

    func remoteControlStopMacro(id: UUID) -> Bool {
        guard database.macros.macros.contains(where: { $0.id == id }) else {
            return false
        }
        stopMacro(id: id)
        return true
    }

    func remoteControlSetRecord(on: Bool) {
        if on {
            startRecording()
        } else {
            stopRecording()
        }
    }

    func remoteControlSetLive(on: Bool) {
        if on {
            startStream()
        } else {
            _ = stopStream()
        }
    }

    func remoteControlSetPreviewStream(on: Bool) {
        if on {
            startPreviewStream()
        } else {
            stopPreviewStream()
        }
    }

    func remoteControlSetZoom(x: Float) {
        remoteControlSentState.zoom = nil
        setZoomX(x: x, rate: database.camera.zoom.speed)
    }

    func remoteControlSetTorch(on: Bool, level: Float?) {
        if let level {
            database.torchLevel = level.clamped(to: 0.01 ... 1)
        }
        streamOverlay.isTorchOn = on
        updateTorch()
        setQuickButton(type: .torch, isOn: on)
    }

    func remoteControlSetSrtConnectionPrioritiesEnabled(enabled: Bool) {
        stream.srt.connectionPriorities.enabled = enabled
        updateSrtlaPriorities()
    }

    func remoteControlSetSrtConnectionPriority(id: UUID, priority: Int, enabled: Bool) -> Bool {
        guard let entry = stream.srt.connectionPriorities.priorities.first(where: { $0.id == id }) else {
            return false
        }
        entry.priority = clampConnectionPriority(value: priority)
        entry.enabled = enabled
        updateSrtlaPriorities()
        return true
    }

    func remoteControlMoveToGimbalPreset(id: UUID) -> Bool {
        guard database.gimbal.presets.contains(where: { $0.id == id }) else {
            return false
        }
        moveToGimbalPreset(id: id)
        return true
    }

    func remoteControlSetAutoSceneSwitcher(id: UUID?) -> Bool {
        guard id == nil || database.autoSceneSwitchers.switchers.contains(where: { $0.id == id }) else {
            return false
        }
        setAutoSceneSwitcher(id: id)
        return true
    }

    func remoteControlMusic(command: RemoteControlMusicCommand,
                            onCompleted: @escaping (RemoteControlResult, RemoteControlResponse?) -> Void)
    {
        var songNotFound = false
        var failed = false
        switch command {
        case .status:
            break
        case .play:
            playMusic()
        case .pause:
            pauseMusic()
        case let .add(title: title, user: user, requestId: requestId):
            let user = user ?? String(localized: "Remote control assistant")
            addMusic(title: title, user: user, requestId: requestId) { result in
                switch result {
                case let .added(song: song):
                    self.sendChatMessage(message: self.makeMusicAddedMessage(song: song, user: user))
                case .songNotFound:
                    songNotFound = true
                case .failed:
                    failed = true
                case .alreadyAdded:
                    break
                }
            }
        case let .find(title: title):
            findMusic(title: title) { song in
                onCompleted(.ok, .musicFind(song: song.map {
                    RemoteControlMusicFoundSong(id: $0.id.rawValue,
                                                title: $0.title,
                                                artist: $0.artistName,
                                                duration: musicDuration(song: $0))
                }))
            }
            return
        case .clear:
            clearMusic()
        case let .remove(id: id):
            removeMusic(entryId: id)
        case let .select(id: id):
            selectMusic(entryId: id)
        }
        statusMusic { status in
            guard !failed else {
                onCompleted(.error, nil)
                return
            }
            onCompleted(.ok, .music(status: RemoteControlMusicStatus(
                playing: status.playing,
                currentSongIndex: status.currentSongIndex,
                songs: status.songs.map {
                    RemoteControlMusicSong(id: $0.id,
                                           title: $0.title,
                                           artist: $0.artist,
                                           duration: $0.duration,
                                           user: $0.addedBy)
                },
                songNotFound: songNotFound
            )))
        }
    }
}

extension Model: RemoteControlStreamerDelegate {
    func remoteControlStreamerConnected() {
        useRemoteControlForChatAndEvents = database.remoteControl.streamer.reliableChatAndEvents
        let subTitle: String?
        if useRemoteControlForChatAndEvents {
            reloadTwitchEventSub()
            reloadTwitchChat()
            remoteControlStreamerSendTwitchStart()
            subTitle = String(localized: "Reliable alerts and chat messages activated")
        } else {
            subTitle = nil
        }
        makeToast(title: String(localized: "Remote control assistant connected"), subTitle: subTitle)
        isRemoteControlAssistantRequestingPreview = false
        isRemoteControlAssistantRequestingStatus = false
        remoteControlStreamerStopStats()
        setLowFpsImage()
        updateRemoteControlStatus()
        remoteControlStreamer?.stateChanged(state: createRemoteControlStateChanged())
    }

    func remoteControlStreamerDisconnected() {
        makeToast(title: String(localized: "Remote control assistant disconnected"))
        setGimbalMovement(x: 0, y: 0)
        tally.hide()
        isRemoteControlAssistantRequestingPreview = false
        isRemoteControlAssistantRequestingStatus = false
        remoteControlStreamerStopStats()
        setLowFpsImage()
        updateRemoteControlStatus()
    }

    func remoteControlStreamerWrongPassword() {
        makeErrorToast(title: String(localized: "Remote control assistant rejected the password"))
        updateRemoteControlStatus()
    }

    func remoteControlStreamerGetStatus()
        -> (RemoteControlStatusGeneral, RemoteControlStatusTopLeft, RemoteControlStatusTopRight)
    {
        remoteControlGetStatus()
    }

    func remoteControlStreamerGetSettings() -> RemoteControlSettings {
        remoteControlGetSettings()
    }

    func remoteControlStreamerSetStream(id: UUID) -> Bool {
        remoteControlSetStream(id: id)
    }

    func remoteControlStreamerSetScene(id: UUID) -> Bool {
        remoteControlSetScene(id: id)
    }

    func remoteControlStreamerSetAutoSceneSwitcher(id: UUID?) -> Bool {
        remoteControlSetAutoSceneSwitcher(id: id)
    }

    func remoteControlStreamerSetMic(id: String) -> Bool {
        remoteControlSetMic(id: id)
    }

    func remoteControlStreamerSetTalkbackMic(id: String) {
        setTalkbackMic(id: id)
    }

    func remoteControlStreamerSetBitratePreset(id: UUID) -> Bool {
        remoteControlSetBitratePreset(id: id)
    }

    func remoteControlStreamerSetRecord(on: Bool) {
        remoteControlSetRecord(on: on)
    }

    func remoteControlStreamerSetLive(on: Bool) {
        remoteControlSetLive(on: on)
    }

    func remoteControlStreamerShowTally(message: String, background: RgbColor, foreground: RgbColor) {
        tally.show(message: message, background: background, foreground: foreground)
    }

    func remoteControlStreamerHideTally() {
        tally.hide()
    }

    func remoteControlStreamerSetPreviewStream(on: Bool) {
        remoteControlSetPreviewStream(on: on)
    }

    func remoteControlStreamerSetDebugLogging(on: Bool) {
        database.debug.debugLogging = on
        setDebugLogging(on: on)
    }

    func remoteControlStreamerSetZoom(x: Float) {
        remoteControlSetZoom(x: x)
    }

    func remoteControlStreamerSetZoomPreset(id: UUID) -> Bool {
        setZoomPreset(id: id)
    }

    func remoteControlStreamerSetMute(on: Bool) {
        setMuteOn(value: on)
    }

    func remoteControlStreamerSetStealthMode(on: Bool) {
        setStealthMode(on: on)
    }

    func remoteControlStreamerSetTorch(on: Bool, level: Float?) {
        remoteControlSetTorch(on: on, level: level)
    }

    func remoteControlStreamerReloadBrowserWidgets() {
        reloadBrowserWidgets()
    }

    func remoteControlStreamerSetSrtConnectionPrioritiesEnabled(enabled: Bool) {
        remoteControlSetSrtConnectionPrioritiesEnabled(enabled: enabled)
    }

    func remoteControlStreamerSetMoblinCloudAlertsWidget(id: UUID?) -> Bool {
        remoteControlSetMoblinCloudAlertsWidget(id: id)
    }

    func remoteControlStreamerSetMoblinCloudWheelOfLuckWidget(id: UUID?) -> Bool {
        remoteControlSetMoblinCloudWheelOfLuckWidget(id: id)
    }

    func remoteControlStreamerSetMoblinCloudMediaShareWidget(id: UUID?) -> Bool {
        remoteControlSetMoblinCloudMediaShareWidget(id: id)
    }

    func remoteControlStreamerSkipMoblinCloudMediaShare() -> Bool {
        remoteControlSkipMoblinCloudMediaShare()
    }

    func remoteControlStreamerSetSrtConnectionPriority(
        id: UUID,
        priority: Int,
        enabled: Bool
    ) -> Bool {
        remoteControlSetSrtConnectionPriority(id: id, priority: priority, enabled: enabled)
    }

    func sendPreviewToRemoteControlAssistant(preview: Data) {
        guard isRemoteControlStreamerPreviewActive() else {
            return
        }
        remoteControlStreamer?.sendPreview(preview: preview)
    }

    func sendPreviewToRemoteControlWeb(preview: Data) {
        guard isRemoteControlWebPreviewActive() else {
            return
        }
        remoteControlWeb?.sendPreview(preview: preview)
    }

    func remoteControlStreamerTwitchEventSubNotification(message: String) {
        twitchEventSub?.handleMessage(messageText: message)
    }

    func remoteControlStreamerChatMessages(history: Bool, messages: [RemoteControlChatMessage]) {
        let live = !history || remoteControlStreamerLatestReceivedChatMessageId != -1
        for message in messages where message.id > remoteControlStreamerLatestReceivedChatMessageId {
            appendChatMessage(platform: message.platform,
                              messageId: message.messageId,
                              displayName: message.displayName,
                              user: message.user,
                              userId: message.userId,
                              userColor: message.userColor,
                              userBadges: message.userBadges,
                              segments: message.segments,
                              timestamp: message.timestamp,
                              timestampTime: .now,
                              isAction: message.isAction,
                              isSubscriber: message.isSubscriber,
                              isModerator: message.isModerator,
                              isOwner: message.isOwner,
                              bits: message.bits,
                              highlight: message.highlight.map { ChatHighlight(remoteControl: $0) },
                              live: live,
                              isFromOtherChannel: message.isFromOtherChannel ?? false)
            remoteControlStreamerLatestReceivedChatMessageId = message.id
        }
    }

    func remoteControlStreamerMusic(command: RemoteControlMusicCommand,
                                    onCompleted: @escaping (RemoteControlResult, RemoteControlResponse?)
                                        -> Void)
    {
        remoteControlMusic(command: command, onCompleted: onCompleted)
    }

    func remoteControlStreamerSendMessage(name: String?, text: String) {
        remoteControlSendMessage(name: name, text: text)
    }

    func remoteControlSendMessage(name: String?, text: String) {
        let user = name ?? String(localized: "Mom")
        appendChatMessage(platform: nil,
                          messageId: nil,
                          displayName: user,
                          user: user,
                          userId: nil,
                          userColor: RgbColor(red: 0x2F, green: 0xF5, blue: 0x2C),
                          userBadges: [],
                          segments: makeChatPostTextSegments(text: text),
                          timestamp: statusOther.digitalClock,
                          timestampTime: .now,
                          isAction: false,
                          isSubscriber: false,
                          isModerator: false,
                          isOwner: false,
                          bits: nil,
                          highlight: ChatHighlight.makeRemoteControlAssistant(),
                          live: true)
    }

    func remoteControlStreamerStartPreview() {
        isRemoteControlAssistantRequestingPreview = true
        setLowFpsImage()
    }

    func remoteControlStreamerStopPreview() {
        isRemoteControlAssistantRequestingPreview = false
        setLowFpsImage()
    }

    func remoteControlStreamerSetRemoteSceneSettings(data: RemoteControlRemoteSceneSettings) {
        guard data != remoteSceneSettings else {
            return
        }
        remoteSceneSettings = data
        let (scenes, widgets, selectedSceneId) = data.toSettings()
        if let selectedSceneId {
            let widget = SettingsWidget(name: "")
            widget.type = .scene
            widget.scene.sceneId = selectedSceneId
            remoteSceneScenes = scenes
            remoteSceneWidgets = [widget] + widgets
            resetSelectedScene(changeScene: false)
        } else if !remoteSceneScenes.isEmpty {
            clearRemoteSceneSettingsAndData()
            resetSelectedScene(changeScene: false)
        }
    }

    func remoteControlStreamerSetRemoteSceneData(data: RemoteControlRemoteSceneData) {
        if let textStats = data.textStats {
            remoteSceneData.textStats = textStats
        }
        if let location = data.location {
            remoteSceneData.location = location
        }
    }

    func remoteControlStreamerInstantReplay() -> Bool {
        instantReplay()
    }

    func remoteControlStreamerSaveReplay() -> Bool {
        saveReplay()
    }

    func clearRemoteSceneSettingsAndData() {
        remoteSceneSettings = nil
        remoteSceneScenes = []
        remoteSceneWidgets = []
        remoteSceneData.textStats = nil
        remoteSceneData.location = nil
    }

    func remoteControlStreamerStartStatus(interval _: Int) {
        isRemoteControlAssistantRequestingStatus = true
    }

    func remoteControlStreamerStopStatus() {
        isRemoteControlAssistantRequestingStatus = false
    }

    func remoteControlStreamerStartStats(filter: RemoteControlStartStatsFilter?) {
        isRemoteControlAssistantRequestingStats = true
        remoteControlAssistantRequestingStatsFilter = filter ?? remoteControlStartStatsFilterAllEnabled
        startTextVariableManagers()
    }

    func remoteControlStreamerStopStats() {
        isRemoteControlAssistantRequestingStats = false
        remoteControlAssistantRequestingStatsFilter = RemoteControlStartStatsFilter()
        startTextVariableManagers()
    }

    func remoteControlStreamerStartMacro(id: UUID) -> Bool {
        remoteControlStartMacro(id: id)
    }

    func remoteControlStreamerStopMacro(id: UUID) -> Bool {
        remoteControlStopMacro(id: id)
    }

    func isRemoteControlRequestAlreadyHandled(requestId: String?) -> Bool {
        guard let requestId else {
            return false
        }
        if remoteControlHandledRequestIds.contains(requestId) {
            logger.debug("remote-control-streamer: Request \(requestId) already handled")
            return true
        }
        remoteControlHandledRequestIds.append(requestId)
        if remoteControlHandledRequestIds.count > 1000 {
            remoteControlHandledRequestIds.removeFirst()
        }
        return false
    }

    func remoteControlStreamerTip(
        name: String,
        message: String,
        kind: RemoteControlTipKind,
        requestId: String
    ) {
        moblinCloudTip(name: name, message: message, kind: kind, requestId: requestId)
    }

    func remoteControlStreamerGetScoreboardSports() -> [String] {
        getScoreboardSports()
    }

    func remoteControlStreamerSetScoreboardSport(sportId: String) {
        handleSportSwitch(sportId: sportId)
    }

    func remoteControlStreamerUpdateScoreboard(config: RemoteControlScoreboardMatchConfig) {
        handleExternalScoreboardUpdate(config: config)
    }

    func remoteControlStreamerToggleScoreboardClock() {
        handleScoreboardToggleClock()
    }

    func remoteControlStreamerSetScoreboardDuration(minutes: Int) {
        handleScoreboardSetDuration(minutes: minutes)
    }

    func remoteControlStreamerSetScoreboardClock(time: String) {
        handleScoreboardSetClockManual(time: time)
    }

    func remoteControlStreamerWhip(url: String,
                                   method: String,
                                   headers _: [SettingsHttpHeader],
                                   body: Data,
                                   onCompleted: @escaping (Int, [SettingsHttpHeader], Data) -> Void)
    {
        guard let whipServer = ingests.whip else {
            onCompleted(500, [], Data())
            return
        }
        switch method {
        case "POST":
            guard let sdpOffer = String(bytes: body, encoding: .utf8),
                  let streamKey = url.split(separator: "/").last
            else {
                onCompleted(400, [], Data())
                return
            }
            whipServer.startClient(streamKey: String(streamKey), sdpOffer: sdpOffer) { sdpAnswer in
                if let sdpAnswer {
                    onCompleted(200, [], sdpAnswer.utf8Data)
                } else {
                    onCompleted(400, [], Data())
                }
            }
        case "DELETE":
            onCompleted(200, [], Data())
        default:
            onCompleted(400, [], Data())
        }
    }

    func remoteControlStreamerSetFilter(filter: RemoteControlFilter, on: Bool) {
        remoteControlSetFilter(filter: filter, on: on)
    }

    func remoteControlStreamerTriggerReaction(reaction: RemoteControlReaction) {
        handleRemoteControlTriggerReaction(reaction: reaction)
    }

    func remoteControlStreamerMoveToGimbalPreset(id: UUID) -> Bool {
        remoteControlMoveToGimbalPreset(id: id)
    }

    func remoteControlStreamerSetGimbalTracking(on: Bool) {
        setGimbalTracking(on: on)
    }

    func remoteControlStreamerSetGimbalMovement(x: Float, y: Float) {
        setGimbalMovement(x: x, y: y)
    }

    func remoteControlStreamerAnimateGimbal(motion: SettingsGimbalMotion) {
        animateGimbal(motion: motion)
    }

    func remoteControlStreamerSaveGimbalPreset() {
        saveGimbalPreset(id: nil)
    }

    func remoteControlStreamerImportSettings(settings: Data, onCompleted: @escaping (Bool) -> Void) {
        guard !isLive, !isRecording else {
            onCompleted(false)
            return
        }
        importSettingsFromData(settings: settings) {
            onCompleted($0)
        }
    }

    func remoteControlStreamerGetScenes() -> [SettingsScene] {
        remoteControlGetScenes()
    }

    func remoteControlStreamerGetWidgets(secrets: Bool) -> [SettingsWidget] {
        remoteControlGetWidgets(secrets: secrets)
    }

    func remoteControlStreamerCreateScene(scene: SettingsScene) -> Bool {
        remoteControlCreateScene(scene: scene)
    }

    func remoteControlStreamerUpdateScene(scene: SettingsScene) -> Bool {
        remoteControlUpdateScene(scene: scene)
    }

    func remoteControlStreamerPatchScene(id: UUID, patch: RemoteControlJsonValue) -> Bool {
        remoteControlPatchScene(id: id, patch: patch)
    }

    func remoteControlStreamerDeleteScene(id: UUID) -> Bool {
        remoteControlDeleteScene(id: id)
    }

    func remoteControlStreamerGetStream(id: UUID, secrets: Bool) -> SettingsStream? {
        remoteControlGetStream(id: id, secrets: secrets)
    }

    func remoteControlStreamerCreateStream(stream: SettingsStream, secrets: Bool) -> Bool {
        remoteControlCreateStream(stream: stream, secrets: secrets)
    }

    func remoteControlStreamerUpdateStream(stream: SettingsStream, secrets: Bool) -> Bool {
        remoteControlUpdateStream(stream: stream, secrets: secrets)
    }

    func remoteControlStreamerPatchStream(id: UUID, patch: RemoteControlJsonValue, secrets: Bool) -> Bool {
        remoteControlPatchStream(id: id, patch: patch, secrets: secrets)
    }

    func remoteControlStreamerDeleteStream(id: UUID) -> Bool {
        remoteControlDeleteStream(id: id)
    }

    func remoteControlStreamerGetChat(secrets: Bool) -> SettingsChat? {
        remoteControlGetChat(secrets: secrets)
    }

    func remoteControlStreamerUpdateChat(chat: SettingsChat, secrets: Bool) -> Bool {
        remoteControlUpdateChat(chat: chat, secrets: secrets)
    }

    func remoteControlStreamerPatchChat(patch: RemoteControlJsonValue, secrets: Bool) -> Bool {
        remoteControlPatchChat(patch: patch, secrets: secrets)
    }

    func remoteControlStreamerPlatformAction(
        platform: RemoteControlPlatform,
        action: RemoteControlPlatformAction,
        onCompleted: @escaping (RemoteControlPlatformActionResult) -> Void
    ) {
        remoteControlPlatformAction(platform: platform, action: action, onCompleted: onCompleted)
    }

    func remoteControlStreamerGetMacros() -> [SettingsMacrosMacro]? {
        remoteControlGetMacros()
    }

    func remoteControlStreamerCreateMacro(macro: SettingsMacrosMacro) -> Bool {
        remoteControlCreateMacro(macro: macro)
    }

    func remoteControlStreamerUpdateMacro(macro: SettingsMacrosMacro) -> Bool {
        remoteControlUpdateMacro(macro: macro)
    }

    func remoteControlStreamerDeleteMacro(id: UUID) -> Bool {
        remoteControlDeleteMacro(id: id)
    }

    func remoteControlStreamerSetMacrosOrder(ids: [UUID]) -> Bool {
        remoteControlSetMacrosOrder(ids: ids)
    }

    func remoteControlStreamerPatchMacro(id: UUID, patch: RemoteControlJsonValue) -> Bool {
        remoteControlPatchMacro(id: id, patch: patch)
    }

    func remoteControlStreamerGetAudio() -> SettingsAudio? {
        remoteControlGetAudio()
    }

    func remoteControlStreamerUpdateAudio(audio: SettingsAudio) -> Bool {
        remoteControlUpdateAudio(audio: audio)
    }

    func remoteControlStreamerPatchAudio(patch: RemoteControlJsonValue) -> Bool {
        remoteControlPatchAudio(patch: patch)
    }

    func remoteControlStreamerGetDisplay() -> SettingsDisplay? {
        remoteControlGetDisplay()
    }

    func remoteControlStreamerUpdateDisplay(display: SettingsDisplay) -> Bool {
        remoteControlUpdateDisplay(display: display)
    }

    func remoteControlStreamerPatchDisplay(patch: RemoteControlJsonValue) -> Bool {
        remoteControlPatchDisplay(patch: patch)
    }

    func remoteControlStreamerGetCamera() -> SettingsCamera? {
        remoteControlGetCamera()
    }

    func remoteControlStreamerUpdateCamera(camera: SettingsCamera) -> Bool {
        remoteControlUpdateCamera(camera: camera)
    }

    func remoteControlStreamerPatchCamera(patch: RemoteControlJsonValue) -> Bool {
        remoteControlPatchCamera(patch: patch)
    }

    func remoteControlStreamerGetLocation(secrets: Bool) -> SettingsLocation? {
        remoteControlGetLocation(secrets: secrets)
    }

    func remoteControlStreamerUpdateLocation(location: SettingsLocation, secrets: Bool) -> Bool {
        remoteControlUpdateLocation(location: location, secrets: secrets)
    }

    func remoteControlStreamerPatchLocation(patch: RemoteControlJsonValue, secrets: Bool) -> Bool {
        remoteControlPatchLocation(patch: patch, secrets: secrets)
    }

    func remoteControlStreamerResetLocationData(split: Bool) {
        remoteControlResetLocationData(split: split)
    }

    func remoteControlStreamerGetIngests(secrets: Bool) -> RemoteControlIngests? {
        remoteControlGetIngests(secrets: secrets)
    }

    func remoteControlStreamerUpdateIngests(ingests: RemoteControlIngests, secrets: Bool) -> Bool {
        remoteControlUpdateIngests(ingests: ingests, secrets: secrets)
    }

    func remoteControlStreamerPatchIngests(patch: RemoteControlJsonValue, secrets: Bool) -> Bool {
        remoteControlPatchIngests(patch: patch, secrets: secrets)
    }

    func remoteControlStreamerCreateWidget(widget: SettingsWidget, sceneIds: [UUID], secrets: Bool) -> Bool {
        remoteControlCreateWidget(widget: widget, sceneIds: sceneIds, secrets: secrets)
    }

    func remoteControlStreamerUpdateWidget(widget: SettingsWidget, secrets: Bool) -> Bool {
        remoteControlUpdateWidget(widget: widget, secrets: secrets)
    }

    func remoteControlStreamerPatchWidget(id: UUID, patch: RemoteControlJsonValue, secrets: Bool) -> Bool {
        remoteControlPatchWidget(id: id, patch: patch, secrets: secrets)
    }

    func remoteControlStreamerDeleteWidget(id: UUID) -> Bool {
        remoteControlDeleteWidget(id: id)
    }

    func remoteControlStreamerGetAlertsMediaGallery() -> SettingsAlertsMediaGallery {
        remoteControlGetAlertsMediaGallery()
    }

    func remoteControlStreamerGetVideoSources() -> [RemoteControlVideoSource] {
        remoteControlGetVideoSources()
    }

    func remoteControlStreamerGetEditorOptions() -> RemoteControlEditorOptions {
        remoteControlGetEditorOptions()
    }

    func remoteControlStreamerSetScoreboardPlayers(players: [SettingsWidgetScoreboardPlayer]) -> Bool {
        remoteControlSetScoreboardPlayers(players: players)
    }

    func remoteControlStreamerGetVideoSourceSnapshot(id: UUID, onCompleted: @escaping (Data?) -> Void) {
        remoteControlGetVideoSourceSnapshot(id: id, onCompleted: onCompleted)
    }
}

extension Model: RemoteControlAssistantDelegate {
    func remoteControlAssistantConnected() {
        makeToast(title: String(localized: "Remote control streamer connected"))
        remoteControlAssistantStreamerState.filters = [:]
        updateRemoteControlStatus()
        updateRemoteControlAssistantStatus()
        remoteControlAssistantSetRemoteSceneSettings()
        if !remoteControlAssistantPreviewUsers.isEmpty {
            remoteControlAssistant?.startPreview()
        }
        if remoteControlAssistantStatusRequested {
            remoteControlAssistant?.startStatus()
        }
    }

    func remoteControlAssistantDisconnected() {
        makeToast(title: String(localized: "Remote control streamer disconnected"))
        remoteControl.topLeft = nil
        remoteControl.topRight = nil
        updateRemoteControlStatus()
    }

    func remoteControlAssistantStateChanged(state: RemoteControlState) {
        if let scene = state.scene {
            remoteControlAssistantStreamerState.scene = scene
            remoteControl.scene = scene
        }
        if let autoSceneSwitcher = state.autoSceneSwitcher {
            remoteControlAssistantStreamerState.autoSceneSwitcher = autoSceneSwitcher
            remoteControl.autoSceneSwitcher = autoSceneSwitcher.id
        }
        if let mic = state.mic {
            remoteControlAssistantStreamerState.mic = mic
            remoteControl.mic = mic
        }
        if let bitrate = state.bitrate {
            remoteControlAssistantStreamerState.bitrate = bitrate
            remoteControl.bitrate = bitrate
        }
        if let zoomCamera = state.zoomCamera {
            remoteControlAssistantStreamerState.zoomCamera = zoomCamera
            updateRemoteControlAssistantZoomPresets()
        }
        if let gimbalPresets = state.gimbalPresets {
            remoteControlAssistantStreamerState.gimbalPresets = gimbalPresets
            remoteControl.gimbalPresets = gimbalPresets
        }
        if let macros = state.macros {
            remoteControlAssistantStreamerState.macros = macros
            remoteControl.macros = macros
        }
        if let zoomPreset = state.zoomPreset {
            remoteControlAssistantStreamerState.zoomPreset = zoomPreset
            remoteControl.zoomPreset = zoomPreset
        }
        if let zoom = state.zoom {
            remoteControlAssistantStreamerState.zoom = zoom
            remoteControl.zoom = String(zoom)
        }
        if let debugLogging = state.debugLogging {
            remoteControlAssistantStreamerState.debugLogging = debugLogging
            remoteControl.debugLogging = debugLogging
        }
        if let streaming = state.streaming {
            remoteControlAssistantStreamerState.streaming = streaming
            remoteControl.streaming = streaming
        }
        if let recording = state.recording {
            remoteControlAssistantStreamerState.recording = recording
            remoteControl.recording = recording
        }
        if let muted = state.muted {
            remoteControlAssistantStreamerState.muted = muted
            remoteControl.muted = muted
        }
        if let stealthMode = state.stealthMode {
            remoteControlAssistantStreamerState.stealthMode = stealthMode
            remoteControl.stealthMode = stealthMode
        }
        if let previewStream = state.previewStream {
            remoteControlAssistantStreamerState.previewStream = previewStream
            remoteControl.previewStream = previewStream
        }
        if let filters = state.filters {
            for (filter, on) in filters {
                remoteControlAssistantStreamerState.filters?[filter] = on
                switch filter {
                case .pixellate:
                    remoteControl.pixellate = on
                case .movie:
                    remoteControl.movie = on
                case .grayScale:
                    remoteControl.grayScale = on
                case .sepia:
                    remoteControl.sepia = on
                case .triple:
                    remoteControl.triple = on
                case .twin:
                    remoteControl.twin = on
                case .fourThree:
                    remoteControl.fourThree = on
                case .crt:
                    remoteControl.crt = on
                case .pinch:
                    remoteControl.pinch = on
                case .whirlpool:
                    remoteControl.whirlpool = on
                case .poll:
                    remoteControl.poll = on
                case .blurFaces:
                    remoteControl.blurFaces = on
                case .privacy:
                    remoteControl.privacy = on
                case .beauty:
                    remoteControl.beauty = on
                case .moblinInMouth:
                    remoteControl.moblinInMouth = on
                case .cameraMan:
                    remoteControl.cameraMan = on
                }
            }
        }
        if isWatchRemoteControl() {
            sendRemoteControlAssistantStatusToWatch()
        }
    }

    func remoteControlAssistantPreview(preview: Data) {
        previewQueue.async {
            let image = UIImage(data: preview)?.preparingForDisplay()
            DispatchQueue.main.async {
                self.remoteControl.preview.image = image
            }
        }
        if isWatchRemoteControl() {
            sendPreviewToWatch(image: preview)
        }
    }

    func remoteControlAssistantLog(entry: String) {
        if remoteControlAssistantLog.count > 100_000 {
            remoteControlAssistantLog.removeFirst()
        }
        logId += 1
        remoteControlAssistantLog.append(LogEntry(id: logId, message: entry))
    }

    func remoteControlAssistantStatus(general _: RemoteControlStatusGeneral?,
                                      topLeft _: RemoteControlStatusTopLeft?,
                                      topRight: RemoteControlStatusTopRight?)
    {
        if let topRight {
            remoteControl.topRight = topRight
        }
    }

    func remoteControlAssistantStats(data _: RemoteControlStats) {}
}

extension Model: RemoteControlWebDelegate {
    func remoteControlWebDisconnected() {
        setGimbalMovement(x: 0, y: 0)
        tally.hide()
    }

    func remoteControlWebConnected() {
        remoteControlWeb?.stateChanged(state: createRemoteControlStateChanged())
        remoteControlWeb?.sendGolfScoreboardUpdate(data: getGolfScoreboardForRemoteControl())
        let scoreboard = getEnabledScoreboardWidgetsInSelectedScene().first?.scoreboard
        remoteControlWeb?.sendScoreboardUpdate(config: getModularScoreboardConfig(scoreboard: scoreboard))
    }

    func remoteControlWebGetStatus()
        -> (RemoteControlStatusGeneral, RemoteControlStatusTopLeft, RemoteControlStatusTopRight)
    {
        remoteControlGetStatus()
    }

    func remoteControlWebGetSettings() -> RemoteControlSettings {
        remoteControlGetSettings()
    }

    func remoteControlWebSetScene(id: UUID) {
        selectScene(id: id)
    }

    func remoteControlWebSetAutoSceneSwitcher(id: UUID?) {
        remoteControlStreamerSetAutoSceneSwitcher(id: id)
    }

    func remoteControlWebSetMic(id: String) {
        _ = remoteControlSetMic(id: id)
    }

    func remoteControlWebSetBitratePreset(id: UUID) {
        _ = remoteControlSetBitratePreset(id: id)
    }

    func remoteControlWebSetRecord(on: Bool) {
        remoteControlStreamerSetRecord(on: on)
    }

    func remoteControlWebSetLive(on: Bool) {
        remoteControlStreamerSetLive(on: on)
    }

    func remoteControlWebShowTally(message: String, background: RgbColor, foreground: RgbColor) {
        remoteControlStreamerShowTally(message: message, background: background, foreground: foreground)
    }

    func remoteControlWebHideTally() {
        remoteControlStreamerHideTally()
    }

    func remoteControlWebSetPreviewStream(on: Bool) {
        remoteControlStreamerSetPreviewStream(on: on)
    }

    func remoteControlWebSetZoom(x: Float) {
        remoteControlStreamerSetZoom(x: x)
    }

    func remoteControlWebSetZoomPreset(id: UUID) {
        remoteControlStreamerSetZoomPreset(id: id)
    }

    func remoteControlWebSetDebugLogging(on: Bool) {
        remoteControlStreamerSetDebugLogging(on: on)
    }

    func remoteControlWebSetMute(on: Bool) {
        remoteControlStreamerSetMute(on: on)
    }

    func remoteControlWebSetStealthMode(on: Bool) {
        remoteControlStreamerSetStealthMode(on: on)
    }

    func remoteControlWebSetTorch(on: Bool, level: Float?) {
        remoteControlStreamerSetTorch(on: on, level: level)
    }

    func remoteControlWebReloadBrowserWidgets() {
        reloadBrowserWidgets()
    }

    func remoteControlWebSetSrtConnectionPrioritiesEnabled(enabled: Bool) {
        remoteControlStreamerSetSrtConnectionPrioritiesEnabled(enabled: enabled)
    }

    func remoteControlWebSetSrtConnectionPriority(id: UUID, priority: Int, enabled: Bool) {
        remoteControlStreamerSetSrtConnectionPriority(id: id, priority: priority, enabled: enabled)
    }

    func remoteControlWebMoveToGimbalPreset(id: UUID) {
        remoteControlStreamerMoveToGimbalPreset(id: id)
    }

    func remoteControlWebSetGimbalTracking(on: Bool) {
        remoteControlStreamerSetGimbalTracking(on: on)
    }

    func remoteControlWebSetGimbalMovement(x: Float, y: Float) {
        remoteControlStreamerSetGimbalMovement(x: x, y: y)
    }

    func remoteControlWebAnimateGimbal(motion: SettingsGimbalMotion) {
        remoteControlStreamerAnimateGimbal(motion: motion)
    }

    func remoteControlWebSaveGimbalPreset() {
        remoteControlStreamerSaveGimbalPreset()
    }

    func remoteControlWebGetScoreboardSports() -> [String] {
        getScoreboardSports()
    }

    func remoteControlWebSetScoreboardSport(sportId: String) {
        handleSportSwitch(sportId: sportId)
    }

    func remoteControlWebUpdateScoreboard(config: RemoteControlScoreboardMatchConfig) {
        handleExternalScoreboardUpdate(config: config)
    }

    func remoteControlWebToggleScoreboardClock() {
        handleScoreboardToggleClock()
    }

    func remoteControlWebSetScoreboardDuration(minutes: Int) {
        handleScoreboardSetDuration(minutes: minutes)
    }

    func remoteControlWebSetScoreboardClock(time: String) {
        handleScoreboardSetClockManual(time: time)
    }

    func remoteControlWebGetGolfScoreboard() -> RemoteControlGolfScoreboard {
        getGolfScoreboardForRemoteControl()
    }

    func remoteControlWebUpdateGolfScoreboard(data: RemoteControlGolfScoreboard) {
        handleExternalGolfScoreboardUpdate(remoteScorecard: data)
    }

    func remoteControlWebSetFilter(filter: RemoteControlFilter, on: Bool) {
        remoteControlSetFilter(filter: filter, on: on)
    }

    func remoteControlWebTriggerReaction(reaction: RemoteControlReaction) {
        handleRemoteControlTriggerReaction(reaction: reaction)
    }

    func remoteControlWebGetRecordings() -> [[String: String]] {
        let directory = recordingsStorage.defaultStorageDirectory()
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: directory.path())
        else {
            return []
        }
        return files
            .filter { $0.hasSuffix(".mp4") }
            .sorted(by: >)
            .map { filename in
                let url = directory.appending(component: filename)
                let size = url.fileSize
                return ["name": filename, "size": size.formatBytes()]
            }
    }

    func remoteControlWebGetRecordingThumbnail(filename: String) -> Data? {
        if let thumbnail = recordingThumbnailsCache[filename] {
            return thumbnail
        }
        let url = recordingsStorage.defaultStorageDirectory().appending(component: filename)
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 480, height: 480)
        guard let cgImage = try? generator.copyCGImage(at: .zero, actualTime: nil),
              let thumbnail = UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.9)
        else {
            return nil
        }
        recordingThumbnailsCache[filename] = thumbnail
        return thumbnail
    }

    func remoteControlWebGetRecordingUrl(filename: String) -> URL? {
        let url = recordingsStorage.defaultStorageDirectory().appending(component: filename)
        guard url.exists() else {
            return nil
        }
        return url
    }

    func remoteControlWebDeleteRecording(filename: String) {
        let url = recordingsStorage.defaultStorageDirectory().appending(component: filename)
        try? FileManager.default.removeItem(at: url)
        recordingThumbnailsCache.removeValue(forKey: filename)
    }

    func remoteControlWebTakeSnapshot(age: Float, onComplete: @escaping @MainActor (Data?) -> Void) {
        takeSnapshotHeic(age: age, onComplete: onComplete)
    }

    func remoteControlWebStartPreview() {
        isRemoteControlWebRequestingPreview = true
        setLowFpsImage()
    }

    func remoteControlWebStopPreview() {
        isRemoteControlWebRequestingPreview = false
        setLowFpsImage()
    }
}
