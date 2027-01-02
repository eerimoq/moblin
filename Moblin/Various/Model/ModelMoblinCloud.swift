import Collections
import CoreLocation
import CryptoKit
import DeviceCheck
import Foundation

let moblinWebsiteApiUrl = Bundle.main.object(forInfoDictionaryKey: "MoblinWebsiteApiUrl") as! String
let moblinCloudApiUrl = Bundle.main.object(forInfoDictionaryKey: "MoblinCloudApiUrl") as! String
private let liveUrl = URL(string: "\(moblinWebsiteApiUrl)/streamers/live")!
private let challengeUrl = URL(string: "\(moblinWebsiteApiUrl)/streamers/live/challenge")!
private let appAttestStorage = SimpleStringStorage(key: "moblinWebsiteAppAttest")

private struct MoblinCloudChannel: Encodable {
    let platform: String
    let name: String
}

private struct MoblinCloudLive: Encodable {
    let channels: [MoblinCloudChannel]
    let challenge: String
    let keyId: String
    let attestation: String
    let attestationChallenge: String
}

private struct MoblinCloudChallenge: Decodable {
    let challenge: String
}

private struct MoblinCloudAppAttest: Codable {
    let keyId: String
    let challenge: Data
    var attestation: Data?

    func attestationBase64() -> String {
        attestation!.base64EncodedString()
    }

    func challengeBase64() -> String {
        challenge.base64EncodedString()
    }
}

private enum MoblinCloudError: Error {
    case notSupported
    case keyRejected(String)
    case badResponse(String)
}

private func makeMoblinCloudMediaShareRequest(host: String,
                                              path: String,
                                              queryItems: [URLQueryItem]) -> URLRequest
{
    var components = URLComponents()
    components.scheme = "https"
    components.host = host
    components.path = path
    components.queryItems = queryItems
    var request = URLRequest(url: components.url!)
    request.setValue("https://cloud.moblin.app/", forHTTPHeaderField: "Referer")
    return request
}

class MoblinCloudTipEffects {
    var queue: Deque<(String, String, URL)> = []
    var player: AudioPlayer?
    let timer = MainTimer()
}

class MoblinCloudMediaShare {
    var widgetId: UUID?
    var media: MoblinCloudMediaShareMedia?
    var lastEnded: RemoteControlMediaShareEnded?
    var started = false
    let timer = MainTimer()
    let endedTimer = MainTimer()
}

class MoblinCloudPlaces: ObservableObject {
    @Published var places: [RemoteControlPlace] = []
    @Published var more = false
    @Published var current: RemoteControlPlace?
    @Published var loaded = false
    @Published var loading = false
    @Published var connected = false
}

func moblinCloudPlaceDay(date: Date, timeZone: TimeZone) -> String {
    Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day().format(date)
}

func moblinCloudPlaceWithDay(place: RemoteControlPlace, day: String) -> RemoteControlPlace {
    guard let date = place.date else {
        return place
    }
    let firstDay = min(date, day)
    let lastDay = max(place.endDate ?? date, day)
    var place = place
    place.date = firstDay
    place.endDate = lastDay > firstDay ? lastDay : nil
    return place
}

func moblinCloudPlaceHoldsDay(place: RemoteControlPlace, day: String) -> Bool {
    guard let date = place.date else {
        return false
    }
    return date <= day && (place.endDate ?? date) >= day
}

enum MoblinCloudCheckIn: Equatable {
    case create(place: RemoteControlPlace, countryCode: String?)
    case extend(place: RemoteControlPlace)
    case stay(place: RemoteControlPlace)
}

func moblinCloudCheckInAtCurrentPlace(current: RemoteControlPlace?,
                                      location: CLLocation,
                                      day: String) -> MoblinCloudCheckIn?
{
    guard let current, moblinCloudIsSamePlace(place: current, location: location) else {
        return nil
    }
    if moblinCloudPlaceHoldsDay(place: current, day: day) {
        return .stay(place: current)
    } else {
        return .extend(place: moblinCloudPlaceWithDay(place: current, day: day))
    }
}

func moblinCloudPlaceName(placemark: CLPlacemark?) -> String? {
    placemark?.locality ?? placemark?.administrativeArea ?? placemark?.country
}

func moblinCloudIsSamePlace(place: RemoteControlPlace, location: CLLocation) -> Bool {
    CLLocation(latitude: place.latitude, longitude: place.longitude).distance(from: location) < 25000
}

func moblinCloudRoundPlaceLocation(location: CLLocation) -> CLLocation {
    CLLocation(
        latitude: (location.coordinate.latitude * 100).rounded() / 100,
        longitude: (location.coordinate.longitude * 100).rounded() / 100
    )
}

struct MoblinCloudMediaShareMedia {
    let requestId: String
    let source: RemoteControlMediaShareSource
    let duration: Int

    func request() -> URLRequest {
        switch source {
        case let .youTube(videoId: videoId, start: start):
            let start = max(start, 0)
            return makeMoblinCloudMediaShareRequest(
                host: "www.youtube.com",
                path: "/embed/\(videoId)",
                queryItems: [
                    URLQueryItem(name: "start", value: String(start)),
                    URLQueryItem(name: "end", value: String(start + duration)),
                    URLQueryItem(name: "autoplay", value: "1"),
                    URLQueryItem(name: "playsinline", value: "1"),
                    URLQueryItem(name: "controls", value: "0"),
                    URLQueryItem(name: "rel", value: "0"),
                    URLQueryItem(name: "iv_load_policy", value: "3"),
                    URLQueryItem(name: "fs", value: "0"),
                ]
            )
        case let .twitchClip(slug: slug):
            return makeMoblinCloudMediaShareRequest(
                host: "clips.twitch.tv",
                path: "/embed",
                queryItems: [
                    URLQueryItem(name: "clip", value: slug),
                    URLQueryItem(name: "parent", value: "cloud.moblin.app"),
                    URLQueryItem(name: "autoplay", value: "true"),
                    URLQueryItem(name: "muted", value: "false"),
                ]
            )
        }
    }
}

private func describe(_ response: URLResponse, _ data: Data) -> String {
    guard let response = response.http else {
        return "not HTTP"
    }
    return "\(response.statusCode) \(String(bytes: data, encoding: .utf8) ?? "")"
}

private func loadAppAttest() -> MoblinCloudAppAttest? {
    try? JSONDecoder().decode(MoblinCloudAppAttest.self, from: Data(appAttestStorage.get().utf8))
}

private func storeAppAttest(_ appAttest: MoblinCloudAppAttest?) {
    guard let appAttest, let data = try? JSONEncoder().encode(appAttest) else {
        appAttestStorage.set("")
        return
    }
    appAttestStorage.set(String(bytes: data, encoding: .utf8) ?? "")
}

private func attestedKey() async throws -> MoblinCloudAppAttest {
    let service = DCAppAttestService.shared
    var appAttest: MoblinCloudAppAttest
    if let stored = loadAppAttest() {
        if stored.attestation != nil {
            return stored
        }
        appAttest = stored
    } else {
        let keyId = try await service.generateKey()
        let challenge = Data((0 ..< 32).map { _ in UInt8.random(in: .min ... .max) })
        appAttest = MoblinCloudAppAttest(keyId: keyId, challenge: challenge, attestation: nil)
        storeAppAttest(appAttest)
    }
    do {
        let clientDataHash = Data(SHA256.hash(data: appAttest.challenge))
        appAttest.attestation = try await service.attestKey(appAttest.keyId, clientDataHash: clientDataHash)
    } catch let error as DCError where error.code == .serverUnavailable {
        throw error
    } catch {
        storeAppAttest(nil)
        throw error
    }
    storeAppAttest(appAttest)
    return appAttest
}

private func withAttestedKey<T>(_ body: (MoblinCloudAppAttest) async throws -> T) async throws -> T {
    guard DCAppAttestService.shared.isSupported else {
        throw MoblinCloudError.notSupported
    }
    let attestedBefore = loadAppAttest()?.attestation != nil
    do {
        return try await body(attestedKey())
    } catch let MoblinCloudError.keyRejected(reason) where attestedBefore {
        logger.info("moblin-website: Key rejected (\(reason)), attesting a new one")
        storeAppAttest(nil)
        return try await body(attestedKey())
    }
}

private func generateAssertion(appAttest: MoblinCloudAppAttest, clientData: Data) async throws -> Data {
    do {
        return try await DCAppAttestService.shared.generateAssertion(
            appAttest.keyId,
            clientDataHash: Data(SHA256.hash(data: clientData))
        )
    } catch {
        throw MoblinCloudError.keyRejected("assertion: \(error)")
    }
}

private func fetchChallenge() async throws -> String {
    var request = URLRequest(url: challengeUrl, timeoutInterval: 30)
    request.httpMethod = "POST"
    let (data, response) = try await httpUrlSession().data(for: request)
    guard response.http?.isSuccessful == true else {
        throw MoblinCloudError.badResponse("challenge: \(describe(response, data))")
    }
    return try JSONDecoder().decode(MoblinCloudChallenge.self, from: data).challenge
}

private func postLive(channels: [MoblinCloudChannel], appAttest: MoblinCloudAppAttest) async throws {
    let challenge = try await fetchChallenge()
    let live = MoblinCloudLive(
        channels: channels,
        challenge: challenge,
        keyId: appAttest.keyId,
        attestation: appAttest.attestationBase64(),
        attestationChallenge: appAttest.challengeBase64()
    )
    let body = try JSONEncoder().encode(live)
    let assertion = try await generateAssertion(appAttest: appAttest, clientData: body)
    var request = URLRequest(url: liveUrl, timeoutInterval: 30)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(assertion.base64EncodedString(), forHTTPHeaderField: "Moblin-Assertion")
    request.httpBody = body
    let (data, response) = try await httpUrlSession().data(for: request)
    if response.http?.isUnauthorized == true {
        throw MoblinCloudError.keyRejected("live: \(describe(response, data))")
    }
    guard response.http?.isSuccessful == true else {
        throw MoblinCloudError.badResponse("live: \(describe(response, data))")
    }
}

private func sendLive(channels: [MoblinCloudChannel]) async {
    do {
        try await withAttestedKey { try await postLive(channels: channels, appAttest: $0) }
    } catch {
        logger.info("moblin-website: Failed to send live: \(error)")
    }
}

private func makeMoblinCloudUrl(url: String, key: String) -> URL? {
    guard var components = URLComponents(string: url) else {
        return nil
    }
    switch components.scheme {
    case "https":
        components.scheme = "wss"
    case "http":
        components.scheme = "ws"
    default:
        return nil
    }
    guard let key = key.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
        return nil
    }
    components.percentEncodedPath += "/remote-control/streamer/\(key)"
    return components.url
}

extension Model {
    func sendLiveToMoblinWebsite(onCompleted: (@MainActor () -> Void)? = nil) {
        guard !isMac(), stream.goLiveNotificationMoblinWebsite else {
            onCompleted?()
            return
        }
        let stream = stream
        Task {
            defer {
                onCompleted?()
            }
            var channels: [MoblinCloudChannel] = []
            if stream.twitchLoggedIn, let name = await fetchTwitchChannelName(stream: stream), !name.isEmpty {
                channels.append(.init(platform: "twitch", name: name))
            }
            if stream.isYouTubeAuthorized(), let name = await fetchYouTubeHandle(stream: stream),
               !name.isEmpty
            {
                channels.append(.init(platform: "youtube", name: name))
            }
            if stream.kickLoggedIn, let name = await fetchKickChannelName(stream: stream), !name.isEmpty {
                channels.append(.init(platform: "kick", name: name))
            }
            guard !channels.isEmpty else {
                return
            }
            await sendLive(channels: channels)
        }
    }

    func stopMoblinCloud() {
        moblinCloud?.stop()
        moblinCloud = nil
        setLowFpsImage()
    }

    func isMoblinCloudPreviewActive() -> Bool {
        moblinCloud?.isRequestingPreview() ?? false
    }

    func sendPreviewToMoblinCloud(preview: Data) {
        moblinCloud?.sendPreview(preview: preview)
    }

    func reloadMoblinCloud() {
        stopMoblinCloud()
        let settings = database.moblinCloud
        let key = settings.key.trim()
        guard settings.enabled, !key.isEmpty, let url = makeMoblinCloudUrl(
            url: settings.url,
            key: key
        ) else {
            updateMoblinCloudStatus()
            return
        }
        moblinCloud = MoblinCloud(model: self, url: url, streamerId: getRemoteControlStreamerId())
        moblinCloud?.start()
        updateMoblinCloudStatus()
    }

    func moblinCloudLogin(platform: MoblinCloudAuthPlatform) {
        moblinCloudAuth.login(url: database.moblinCloud.url, platform: platform) { result in
            switch result {
            case let .loggedIn(key: key):
                self.database.moblinCloud.key = key
                self.database.moblinCloud.enabled = true
                self.reloadMoblinCloud()
            case .canceled:
                break
            case .banned:
                self.makeErrorToast(
                    title: String(localized: "Login failed"),
                    subTitle: String(localized: "This account is banned from Moblin Cloud.")
                )
            case .refused:
                self.makeErrorToast(
                    title: String(localized: "Login failed"),
                    subTitle: String(localized: "This account is not allowed to log in to Moblin Cloud.")
                )
            case .failed:
                self.makeErrorToast(title: String(localized: "Login failed"))
            }
        }
    }

    func moblinCloudLogout() {
        database.moblinCloud.key = ""
        database.moblinCloud.enabled = false
        reloadMoblinCloud()
    }

    func isShowingStatusMoblinCloud() -> Bool {
        database.display.show.moblinCloud && database.moblinCloud.enabled
    }

    func updateMoblinCloudStatus() {
        let ok = moblinCloud?.isConnected() ?? false
        let status: String = if ok {
            String(localized: "Connected")
        } else if let moblinCloud {
            moblinCloud.connectionErrorMessage()
        } else {
            noValue
        }
        if status != statusTopRight.moblinCloudStatus {
            statusTopRight.moblinCloudStatus = status
        }
        if ok != statusTopRight.moblinCloudOk {
            statusTopRight.moblinCloudOk = ok
        }
        if ok != moblinCloudPlaces.connected {
            moblinCloudPlaces.connected = ok
        }
    }

    private func getMoblinCloudWheelOfLuckWidget() -> SettingsWidget? {
        guard let id = database.moblinCloud.wheelOfLuckWidgetId,
              let widget = database.findWidget(id: id),
              widget.type == .wheelOfLuck
        else {
            return nil
        }
        return widget
    }

    func isMoblinCloudWheelOfLuckWidget(widget: SettingsWidget) -> Bool {
        widget.id == database.moblinCloud.wheelOfLuckWidgetId
    }

    func remoteControlSetMoblinCloudAlertsWidget(id: UUID?) -> Bool {
        guard id == nil || database.widgets.contains(where: { $0.id == id && $0.type == .alerts }) else {
            return false
        }
        database.moblinCloud.alertsWidgetId = id
        return true
    }

    func remoteControlSetMoblinCloudWheelOfLuckWidget(id: UUID?) -> Bool {
        guard id == nil || database.widgets.contains(where: { $0.id == id && $0.type == .wheelOfLuck }) else {
            return false
        }
        database.moblinCloud.wheelOfLuckWidgetId = id
        moblinCloudSendWheelOfLuck()
        return true
    }

    func moblinCloudSendWheelOfLuck() {
        let wheel = getMoblinCloudWheelOfLuckWidget().map {
            RemoteControlWheelOfLuck(options: $0.wheelOfLuck.options.map {
                RemoteControlWheelOfLuckOption(text: $0.text, weight: $0.weight)
            })
        }
        moblinCloud?.sendWheelOfLuck(wheel: wheel)
    }

    func moblinCloudSendIcon() {
        moblinCloud?.sendIcon(id: database.iconImage)
    }

    func moblinCloudSendLive() {
        moblinCloud?.sendLive(on: isLive)
    }

    func moblinCloudPlaceToday() -> String {
        moblinCloudPlaceDay(date: .now, timeZone: .current)
    }

    private func moblinCloudGetPlacesFailed(offset: Int) {
        let places = moblinCloudPlaces
        places.loading = false
        if offset == 0 {
            places.loaded = false
        }
        places.more = false
    }

    private func moblinCloudGetPlaces(loaded: [RemoteControlPlace], count: Int) {
        let places = moblinCloudPlaces
        guard !places.loading else {
            return
        }
        guard let moblinCloud else {
            places.loaded = false
            return
        }
        places.loading = true
        moblinCloud.performRequest(data: .getPlaces(offset: loaded.count)) { [weak self] data in
            guard case let .getPlaces(places: found, more: more, current: current) = data else {
                self?.moblinCloudGetPlacesFailed(offset: loaded.count)
                return
            }
            places.loading = false
            let loaded = loaded + found
            if more, !found.isEmpty, loaded.count < count {
                self?.moblinCloudGetPlaces(loaded: loaded, count: count)
                return
            }
            places.places = loaded
            places.more = more
            places.current = current
            places.loaded = true
        } onError: { [weak self] _ in
            self?.moblinCloudGetPlacesFailed(offset: loaded.count)
        }
    }

    func moblinCloudLoadPlaces() {
        moblinCloudGetPlaces(loaded: [], count: 0)
    }

    func moblinCloudLoadMorePlaces() {
        moblinCloudGetPlaces(loaded: moblinCloudPlaces.places, count: 0)
    }

    private func moblinCloudReloadPlaces() {
        moblinCloudGetPlaces(loaded: [], count: moblinCloudPlaces.places.count)
    }

    func moblinCloudPlacesDisconnected() {
        moblinCloudPlaces.loaded = false
    }

    private func moblinCloudChangePlaces(request: RemoteControlStreamerRequest,
                                         onCompleted: ((Bool) -> Void)? = nil)
    {
        guard let moblinCloud else {
            onCompleted?(false)
            return
        }
        moblinCloud.performRequest(data: request) { [weak self] _ in
            self?.moblinCloudReloadPlaces()
            onCompleted?(true)
        } onError: { [weak self] message in
            self?.makeErrorToast(title: message ?? String(localized: "Moblin Cloud did not answer"))
            onCompleted?(false)
        }
    }

    func moblinCloudUpdatePlace(place: RemoteControlPlace, onCompleted: ((Bool) -> Void)? = nil) {
        moblinCloudChangePlaces(request: .updatePlace(
            id: place.id,
            name: place.name,
            latitude: place.latitude,
            longitude: place.longitude,
            date: place.date,
            endDate: place.endDate,
            public: place.public
        ), onCompleted: onCompleted)
    }

    func moblinCloudDeletePlace(id: String) {
        moblinCloudChangePlaces(request: .deletePlace(id: id))
    }

    func moblinCloudNewPlaceLocation() -> CLLocation? {
        guard isLocationEnabled(), let location = locationManager.getLatestKnownLocation(),
              !isLocationInPrivacyRegion(location: location)
        else {
            return nil
        }
        return location
    }

    func moblinCloudCheckInLocation() -> CLLocation? {
        guard let location = moblinCloudNewPlaceLocation() else {
            return nil
        }
        let rounded = moblinCloudRoundPlaceLocation(location: location)
        guard !isLocationInPrivacyRegion(location: rounded) else {
            return nil
        }
        return rounded
    }

    func moblinCloudPlanCheckIn(location: CLLocation,
                                current: RemoteControlPlace?) async -> MoblinCloudCheckIn
    {
        let today = moblinCloudPlaceToday()
        if let plan = moblinCloudCheckInAtCurrentPlace(current: current, location: location, day: today) {
            return plan
        }
        let placemark = try? await CLGeocoder().reverseGeocodeLocation(location).first
        return .create(
            place: RemoteControlPlace(
                id: "",
                name: moblinCloudPlaceName(placemark: placemark) ?? String(localized: "My place"),
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                date: today,
                endDate: nil,
                public: true
            ),
            countryCode: placemark?.isoCountryCode
        )
    }

    func moblinCloudPerformCheckIn(plan: MoblinCloudCheckIn, onCompleted: ((Bool) -> Void)? = nil) {
        switch plan {
        case let .create(place: place, countryCode: countryCode):
            moblinCloudCreatePlace(place: place, countryCode: countryCode) { [weak self] ok in
                if ok {
                    self?.makeToast(title: String(localized: "Added \(place.name) to your map"))
                }
                onCompleted?(ok)
            }
        case let .extend(place: place):
            moblinCloudUpdatePlace(place: place) { [weak self] ok in
                if ok {
                    self?.makeToast(title: String(localized: "Still in \(place.name)"))
                }
                onCompleted?(ok)
            }
        case let .stay(place: place):
            makeToast(title: String(localized: "Still in \(place.name)"))
            onCompleted?(true)
        }
    }

    func moblinCloudCheckIn() {
        guard let moblinCloud, moblinCloud.isConnected() else {
            makeErrorToast(title: String(localized: "Not connected to Moblin Cloud."))
            return
        }
        guard let location = moblinCloudCheckInLocation() else {
            makeErrorToast(
                title: String(localized: "Can't add a place where you are"),
                subTitle: String(localized: "Create it in the Place quick button instead.")
            )
            return
        }
        moblinCloud.performRequest(data: .getPlaces(offset: 0)) { [weak self] data in
            guard case let .getPlaces(places: _, more: _, current: current) = data else {
                return
            }
            Task { @MainActor in
                guard let self else {
                    return
                }
                let plan = await self.moblinCloudPlanCheckIn(location: location, current: current)
                self.moblinCloudPerformCheckIn(plan: plan)
            }
        } onError: { [weak self] message in
            self?.makeErrorToast(title: message ?? String(localized: "Moblin Cloud did not answer"))
        }
    }

    func moblinCloudCreatePlace(place: RemoteControlPlace,
                                countryCode: String?,
                                onCompleted: ((Bool) -> Void)? = nil)
    {
        let location = CLLocation(latitude: place.latitude, longitude: place.longitude)
        guard !isLocationInPrivacyRegion(location: location) else {
            onCompleted?(false)
            return
        }
        moblinCloudChangePlaces(request: .createPlace(
            name: place.name,
            latitude: place.latitude,
            longitude: place.longitude,
            date: place.date,
            endDate: place.endDate,
            public: place.public,
            countryCode: countryCode
        ), onCompleted: onCompleted)
    }

    private func getMoblinCloudMediaShareEffect() -> BrowserEffect? {
        guard let id = database.moblinCloud.mediaWidgetId else {
            return nil
        }
        return browserEffects[id]
    }

    func remoteControlSetMoblinCloudMediaShareWidget(id: UUID?) -> Bool {
        guard id == nil || database.widgets.contains(where: { $0.id == id && $0.type == .browser }) else {
            return false
        }
        database.moblinCloud.mediaWidgetId = id
        moblinCloudMediaShareWidgetUpdated()
        return true
    }

    func moblinCloudMediaShareEffectsReset() {
        moblinCloudMediaShare.widgetId = nil
        moblinCloudMediaShareWidgetUpdated()
    }

    func moblinCloudMediaShareWidgetUpdated() {
        let widgetId = database.moblinCloud.mediaWidgetId
        if widgetId != moblinCloudMediaShare.widgetId {
            if let oldWidgetId = moblinCloudMediaShare.widgetId, let oldEffect = browserEffects[oldWidgetId] {
                oldEffect.onVideoPlaying = nil
                oldEffect.setRequest(request: database.findWidget(id: oldWidgetId)?.browser.getRequest())
            }
            moblinCloudMediaShare.widgetId = widgetId
            if let widgetId, let effect = browserEffects[widgetId] {
                effect.onVideoPlaying = { [weak self] playing in
                    self?.moblinCloudMediaShareVideoPlaying(playing: playing)
                }
                if let media = moblinCloudMediaShare.media {
                    moblinCloudStartMediaShare(effect: effect, media: media)
                } else {
                    effect.setRequest(request: nil)
                }
            }
        }
        moblinCloudSendMediaShare()
    }

    func moblinCloudSendMediaShare() {
        if getMoblinCloudMediaShareEffect() == nil {
            moblinCloud?.sendMediaShare(state: .unavailable)
        } else if let media = moblinCloudMediaShare.media {
            moblinCloud?.sendMediaShare(state: .playing(requestId: media.requestId))
        } else {
            moblinCloud?.sendMediaShare(state: .idle(lastEnded: moblinCloudMediaShare.lastEnded))
        }
    }

    private func moblinCloudStartMediaShare(effect: BrowserEffect, media: MoblinCloudMediaShareMedia) {
        moblinCloudMediaShare.media = media
        moblinCloudMediaShare.started = false
        moblinCloudMediaShare.endedTimer.stop()
        moblinCloudMediaShare.timer.startSingleShot(timeout: 20) {
            self.moblinCloudMediaShareEnded(reason: .failedToStart)
        }
        effect.setRequest(request: media.request())
    }

    private func moblinCloudMediaShareVideoPlaying(playing: Bool) {
        guard let media = moblinCloudMediaShare.media else {
            return
        }
        if playing {
            moblinCloudMediaShare.endedTimer.stop()
            if !moblinCloudMediaShare.started {
                moblinCloudMediaShare.started = true
                moblinCloudMediaShare.timer.startSingleShot(timeout: Double(media.duration) + 15) {
                    self.moblinCloudMediaShareEnded(reason: .timedOut)
                }
            }
        } else if moblinCloudMediaShare.started {
            moblinCloudMediaShare.endedTimer.startSingleShot(timeout: 3) {
                self.moblinCloudMediaShareEnded(reason: .finished)
            }
        }
    }

    func remoteControlSkipMoblinCloudMediaShare() -> Bool {
        guard moblinCloudMediaShare.media != nil else {
            return false
        }
        moblinCloudMediaShareEnded(reason: .skipped)
        return true
    }

    func moblinCloudMediaShareEnded(reason: RemoteControlMediaShareEndedReason) {
        guard let media = moblinCloudMediaShare.media else {
            return
        }
        moblinCloudMediaShare.lastEnded = RemoteControlMediaShareEnded(
            requestId: media.requestId,
            reason: reason
        )
        moblinCloudMediaShare.media = nil
        moblinCloudMediaShare.timer.stop()
        moblinCloudMediaShare.endedTimer.stop()
        getMoblinCloudMediaShareEffect()?.setRequest(request: nil)
        moblinCloudSendMediaShare()
    }

    private func moblinCloudPlayTipAlert(name: String, message: String, amount: String, currency: String) {
        guard let id = database.moblinCloud.alertsWidgetId,
              let effect = getAlertsEffect(id: id),
              enabledAlertsEffects.contains(where: { $0 === effect })
        else {
            return
        }
        effect.play(alert: .moblinCloudTip(name: name, message: message, amount: amount, currency: currency))
    }

    func moblinCloudTip(name: String, message: String, kind: RemoteControlTipKind, requestId: String) {
        guard !isRemoteControlRequestAlreadyHandled(requestId: requestId) else {
            return
        }
        switch kind {
        case let .message(amount: amount, currency: currency):
            moblinCloudShowTipMessage(name: name, message: message, amount: amount, currency: currency)
        case let .effect(sound: sound):
            moblinCloudTipEffect(name: name, message: message, sound: sound)
        case let .wheelOfLuck(count: count):
            moblinCloudTipWheelOfLuck(name: name, message: message, count: count)
        case let .mediaShare(source: source, duration: duration):
            moblinCloudPlayMediaShare(name, message, requestId, source, duration)
        }
    }

    private func moblinCloudPlayMediaShare(
        _ name: String,
        _ message: String,
        _ requestId: String,
        _ source: RemoteControlMediaShareSource,
        _ duration: Int
    ) {
        let media = MoblinCloudMediaShareMedia(
            requestId: requestId,
            source: source,
            duration: duration.clamped(to: 1 ... 600)
        )
        guard let effect = getMoblinCloudMediaShareEffect() else {
            return
        }
        var text = String(localized: "Requested a video")
        if !message.isEmpty {
            text += ": \(message)"
        }
        moblinCloudAppendChatMessage(name: name, text: text)
        moblinCloudStartMediaShare(effect: effect, media: media)
        moblinCloudSendMediaShare()
    }

    private func moblinCloudShowTipMessage(name: String, message: String, amount: String, currency: String) {
        var text = String(localized: "Tipped \(amount) \(currency)")
        if !message.isEmpty {
            text += ": \(message)"
        }
        moblinCloudAppendChatMessage(name: name, text: text)
        moblinCloudPlayTipAlert(name: name, message: message, amount: amount, currency: currency)
    }

    private func moblinCloudTipEffect(name: String, message: String, sound: String) {
        guard database.alertsMediaGallery.bundledSounds.contains(where: { $0.name == sound }),
              let url = Bundle.main.url(forResource: "Alerts.bundle/\(sound)", withExtension: "mp3")
        else {
            return
        }
        var text = String(localized: "Played \(sound)")
        if !message.isEmpty {
            text += ": \(message)"
        }
        moblinCloudTipEffects.queue.append((name, text, url))
        moblinCloudTryNextEffect()
    }

    private func moblinCloudTryNextEffect() {
        guard moblinCloudTipEffects.player == nil,
              let (name, text, url) = moblinCloudTipEffects.queue.popFirst()
        else {
            return
        }
        moblinCloudAppendChatMessage(name: name, text: text)
        moblinCloudTipEffects.player = try? AudioPlayer(contentsOf: url)
        moblinCloudTipEffects.player?.play()
        let timeUntilNextEffect = (moblinCloudTipEffects.player?.duration() ?? 0) + 3
        moblinCloudTipEffects.timer.startSingleShot(timeout: timeUntilNextEffect) {
            self.moblinCloudTipEffects.player = nil
            self.moblinCloudTryNextEffect()
        }
    }

    private func moblinCloudTipWheelOfLuck(name: String, message: String, count: Int) {
        guard let widget = getMoblinCloudWheelOfLuckWidget() else {
            return
        }
        getWheelOfLuckEffect(id: widget.id)?.spin(name: name, message: message, count: min(max(count, 1), 10))
    }

    private func moblinCloudAppendChatMessage(name: String, text: String) {
        appendChatMessage(platform: nil,
                          messageId: nil,
                          displayName: name,
                          user: name,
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

    private func fetchTwitchChannelName(stream: SettingsStream) async -> String? {
        await withCheckedContinuation { continuation in
            createTwitchApi(stream: stream).getUserInfo { info in
                continuation.resume(returning: info?.login.trim())
            }
        }
    }

    private func fetchYouTubeHandle(stream: SettingsStream) async -> String? {
        await withCheckedContinuation { continuation in
            getYouTubeApi(stream: stream) { youTubeApi in
                guard let youTubeApi else {
                    continuation.resume(returning: nil)
                    return
                }
                youTubeApi.listChannels {
                    switch $0 {
                    case let .success(response):
                        let handle = response.items.first?.snippet.customUrl?.trim().trimmingPrefix("@")
                        continuation.resume(returning: handle.map { String($0) })
                    case .authError, .error:
                        continuation.resume(returning: nil)
                    }
                }
            }
        }
    }

    private func fetchKickChannelName(stream: SettingsStream) async -> String? {
        await withCheckedContinuation { continuation in
            createKickApi(stream: stream).getUser { user in
                continuation.resume(returning: user?.username.trim())
            }
        }
    }
}

@MainActor
class MoblinCloud {
    private weak var model: Model?
    private var streamer: RemoteControlStreamer?
    private var requestingStatus = false
    private var requestingPreview = false

    init(model: Model, url: URL, streamerId: String) {
        self.model = model
        streamer = RemoteControlStreamer(clientUrl: url, password: "", streamerId: streamerId, delegate: self)
    }

    func start() {
        streamer?.start()
    }

    func stop() {
        streamer?.stop()
        streamer = nil
    }

    func isConnected() -> Bool {
        streamer?.isConnected() ?? false
    }

    func connectionErrorMessage() -> String {
        streamer?.connectionErrorMessage ?? ""
    }

    func sendWheelOfLuck(wheel: RemoteControlWheelOfLuck?) {
        streamer?.sendWheelOfLuck(wheel: wheel)
    }

    func sendIcon(id: String) {
        streamer?.sendIcon(id: id)
    }

    func sendMediaShare(state: RemoteControlMediaShareState) {
        streamer?.sendMediaShare(state: state)
    }

    func sendLive(on: Bool) {
        streamer?.sendLive(on: on)
    }

    func performRequest(
        data: RemoteControlStreamerRequest,
        onSuccess: @escaping (RemoteControlStreamerResponse?) -> Void,
        onError: @escaping (String?) -> Void
    ) {
        guard let streamer else {
            onError(nil)
            return
        }
        streamer.performRequest(data: data, onSuccess: onSuccess, onError: onError)
    }

    func stateChanged(state: RemoteControlState) {
        guard requestingStatus else {
            return
        }
        streamer?.stateChanged(state: state)
    }

    func isRequestingPreview() -> Bool {
        requestingPreview
    }

    func sendPreview(preview: Data) {
        guard requestingPreview, let streamer, streamer.isConnected() else {
            return
        }
        streamer.sendPreview(preview: preview)
    }

    func sendPeriodicStatus() {
        guard requestingStatus, let streamer, streamer.isConnected(), let model else {
            return
        }
        let (general, topLeft, topRight) = model.remoteControlGetStatus()
        streamer.sendStatus(general: general, topLeft: topLeft, topRight: topRight)
    }

    private func setRequestingStatus(_ on: Bool) {
        requestingStatus = on
    }

    private func setRequestingPreview(_ on: Bool) {
        requestingPreview = on
        model?.setLowFpsImage()
    }
}

extension MoblinCloud: RemoteControlStreamerDelegate {
    func remoteControlStreamerConnected() {
        setRequestingStatus(false)
        setRequestingPreview(false)
        model?.updateMoblinCloudStatus()
        model?.moblinCloudSendWheelOfLuck()
        model?.moblinCloudSendIcon()
        model?.moblinCloudSendMediaShare()
        model?.moblinCloudSendLive()
    }

    func remoteControlStreamerDisconnected() {
        setRequestingStatus(false)
        setRequestingPreview(false)
        model?.moblinCloudPlacesDisconnected()
        model?.tally.hide()
        model?.updateMoblinCloudStatus()
    }

    func remoteControlStreamerWrongPassword() {}

    func remoteControlStreamerGetStatus()
        -> (RemoteControlStatusGeneral, RemoteControlStatusTopLeft, RemoteControlStatusTopRight)
    {
        model?.remoteControlGetStatus() ?? (.init(), .init(), .init())
    }

    func remoteControlStreamerGetSettings() -> RemoteControlSettings {
        model?.remoteControlGetSettings() ?? RemoteControlSettings(
            streams: [],
            scenes: [],
            autoSceneSwitchers: nil,
            bitratePresets: [],
            mics: [],
            srt: .init(connectionPrioritiesEnabled: false, connectionPriorities: [])
        )
    }

    func remoteControlStreamerSetStream(id: UUID) -> Bool {
        model?.remoteControlSetStream(id: id) ?? false
    }

    func remoteControlStreamerSetScene(id: UUID) -> Bool {
        model?.remoteControlSetScene(id: id) ?? false
    }

    func remoteControlStreamerSetAutoSceneSwitcher(id: UUID?) -> Bool {
        model?.remoteControlSetAutoSceneSwitcher(id: id) ?? false
    }

    func remoteControlStreamerSetMic(id: String) -> Bool {
        model?.remoteControlSetMic(id: id) ?? false
    }

    func remoteControlStreamerSetTalkbackMic(id _: String) {}

    func remoteControlStreamerSetBitratePreset(id: UUID) -> Bool {
        model?.remoteControlSetBitratePreset(id: id) ?? false
    }

    func remoteControlStreamerSetRecord(on: Bool) {
        model?.remoteControlSetRecord(on: on)
    }

    func remoteControlStreamerSetLive(on: Bool) {
        model?.remoteControlSetLive(on: on)
    }

    func remoteControlStreamerShowTally(message: String, background: RgbColor, foreground: RgbColor) {
        model?.tally.show(message: message, background: background, foreground: foreground)
    }

    func remoteControlStreamerHideTally() {
        model?.tally.hide()
    }

    func remoteControlStreamerSetPreviewStream(on: Bool) {
        model?.remoteControlSetPreviewStream(on: on)
    }

    func remoteControlStreamerSetDebugLogging(on _: Bool) {}

    func remoteControlStreamerSetZoom(x: Float) {
        model?.remoteControlSetZoom(x: x)
    }

    func remoteControlStreamerSetZoomPreset(id: UUID) -> Bool {
        model?.setZoomPreset(id: id) ?? false
    }

    func remoteControlStreamerSetMute(on: Bool) {
        model?.setMuteOn(value: on)
    }

    func remoteControlStreamerSetStealthMode(on: Bool) {
        model?.setStealthMode(on: on)
    }

    func remoteControlStreamerSetTorch(on: Bool, level: Float?) {
        model?.remoteControlSetTorch(on: on, level: level)
    }

    func remoteControlStreamerReloadBrowserWidgets() {
        model?.reloadBrowserWidgets()
    }

    func remoteControlStreamerSetSrtConnectionPriority(id: UUID, priority: Int, enabled: Bool) -> Bool {
        model?.remoteControlSetSrtConnectionPriority(id: id, priority: priority, enabled: enabled) ?? false
    }

    func remoteControlStreamerSetSrtConnectionPrioritiesEnabled(enabled: Bool) {
        model?.remoteControlSetSrtConnectionPrioritiesEnabled(enabled: enabled)
    }

    func remoteControlStreamerSetMoblinCloudAlertsWidget(id: UUID?) -> Bool {
        model?.remoteControlSetMoblinCloudAlertsWidget(id: id) ?? false
    }

    func remoteControlStreamerSetMoblinCloudWheelOfLuckWidget(id: UUID?) -> Bool {
        model?.remoteControlSetMoblinCloudWheelOfLuckWidget(id: id) ?? false
    }

    func remoteControlStreamerSetMoblinCloudMediaShareWidget(id: UUID?) -> Bool {
        model?.remoteControlSetMoblinCloudMediaShareWidget(id: id) ?? false
    }

    func remoteControlStreamerSkipMoblinCloudMediaShare() -> Bool {
        model?.remoteControlSkipMoblinCloudMediaShare() ?? false
    }

    func remoteControlStreamerTwitchEventSubNotification(message _: String) {}

    func remoteControlStreamerChatMessages(history _: Bool, messages _: [RemoteControlChatMessage]) {}

    func remoteControlStreamerStartPreview() {
        setRequestingPreview(true)
    }

    func remoteControlStreamerStopPreview() {
        setRequestingPreview(false)
    }

    func remoteControlStreamerSetRemoteSceneSettings(data _: RemoteControlRemoteSceneSettings) {}

    func remoteControlStreamerSetRemoteSceneData(data _: RemoteControlRemoteSceneData) {}

    func remoteControlStreamerInstantReplay() -> Bool {
        model?.instantReplay() ?? false
    }

    func remoteControlStreamerSaveReplay() -> Bool {
        model?.saveReplay() ?? false
    }

    func remoteControlStreamerStartStatus(interval _: Int) {
        setRequestingStatus(true)
        if let model {
            streamer?.stateChanged(state: model.createRemoteControlStateChanged())
        }
        sendPeriodicStatus()
    }

    func remoteControlStreamerStopStatus() {
        setRequestingStatus(false)
    }

    func remoteControlStreamerGetScoreboardSports() -> [String] {
        []
    }

    func remoteControlStreamerSetScoreboardSport(sportId _: String) {}

    func remoteControlStreamerUpdateScoreboard(config _: RemoteControlScoreboardMatchConfig) {}

    func remoteControlStreamerToggleScoreboardClock() {}

    func remoteControlStreamerSetScoreboardDuration(minutes _: Int) {}

    func remoteControlStreamerSetScoreboardClock(time _: String) {}

    func remoteControlStreamerWhip(url _: String,
                                   method _: String,
                                   headers _: [SettingsHttpHeader],
                                   body _: Data,
                                   onCompleted: @escaping (Int, [SettingsHttpHeader], Data) -> Void)
    {
        onCompleted(404, [], Data())
    }

    func remoteControlStreamerSetFilter(filter: RemoteControlFilter, on: Bool) {
        model?.remoteControlSetFilter(filter: filter, on: on)
    }

    func remoteControlStreamerTriggerReaction(reaction: RemoteControlReaction) {
        model?.handleRemoteControlTriggerReaction(reaction: reaction)
    }

    func remoteControlStreamerMoveToGimbalPreset(id _: UUID) -> Bool {
        false
    }

    func remoteControlStreamerSetGimbalTracking(on: Bool) {
        model?.setGimbalTracking(on: on)
    }

    func remoteControlStreamerSetGimbalMovement(x _: Float, y _: Float) {}

    func remoteControlStreamerAnimateGimbal(motion _: SettingsGimbalMotion) {}

    func remoteControlStreamerSaveGimbalPreset() {}

    func remoteControlStreamerImportSettings(settings _: Data, onCompleted: @escaping (Bool) -> Void) {
        onCompleted(false)
    }

    func remoteControlStreamerStartStats(filter _: RemoteControlStartStatsFilter?) {}

    func remoteControlStreamerStopStats() {}

    func remoteControlStreamerStartMacro(id: UUID) -> Bool {
        model?.remoteControlStartMacro(id: id) ?? false
    }

    func remoteControlStreamerStopMacro(id: UUID) -> Bool {
        model?.remoteControlStopMacro(id: id) ?? false
    }

    func remoteControlStreamerSendMessage(name: String?, text: String) {
        model?.remoteControlSendMessage(name: name, text: text)
    }

    func remoteControlStreamerMusic(command: RemoteControlMusicCommand,
                                    onCompleted: @escaping (RemoteControlResult, RemoteControlResponse?)
                                        -> Void)
    {
        guard let model else {
            onCompleted(.error(message: nil), nil)
            return
        }
        model.remoteControlMusic(command: command, onCompleted: onCompleted)
    }

    func remoteControlStreamerTip(
        name: String,
        message: String,
        kind: RemoteControlTipKind,
        requestId: String
    ) {
        model?.moblinCloudTip(name: name, message: message, kind: kind, requestId: requestId)
    }

    func remoteControlStreamerGetScenes() -> [SettingsScene] {
        model?.remoteControlGetScenes() ?? []
    }

    func remoteControlStreamerGetWidgets(secrets: Bool) -> [SettingsWidget] {
        model?.remoteControlGetWidgets(secrets: secrets) ?? []
    }

    func remoteControlStreamerCreateScene(scene: SettingsScene) -> Bool {
        model?.remoteControlCreateScene(scene: scene) ?? false
    }

    func remoteControlStreamerUpdateScene(scene: SettingsScene) -> Bool {
        model?.remoteControlUpdateScene(scene: scene) ?? false
    }

    func remoteControlStreamerPatchScene(id: UUID, patch: RemoteControlJsonValue) throws -> Bool {
        try model?.remoteControlPatchScene(id: id, patch: patch) ?? false
    }

    func remoteControlStreamerDeleteScene(id: UUID) -> Bool {
        model?.remoteControlDeleteScene(id: id) ?? false
    }

    func remoteControlStreamerGetStream(id: UUID, secrets: Bool) -> SettingsStream? {
        model?.remoteControlGetStream(id: id, secrets: secrets)
    }

    func remoteControlStreamerCreateStream(stream: SettingsStream, secrets: Bool) -> Bool {
        model?.remoteControlCreateStream(stream: stream, secrets: secrets) ?? false
    }

    func remoteControlStreamerUpdateStream(stream: SettingsStream, secrets: Bool) -> Bool {
        model?.remoteControlUpdateStream(stream: stream, secrets: secrets) ?? false
    }

    func remoteControlStreamerPatchStream(id: UUID, patch: RemoteControlJsonValue,
                                          secrets: Bool) throws -> Bool
    {
        try model?.remoteControlPatchStream(id: id, patch: patch, secrets: secrets) ?? false
    }

    func remoteControlStreamerDeleteStream(id: UUID) -> Bool {
        model?.remoteControlDeleteStream(id: id) ?? false
    }

    func remoteControlStreamerGetChat(secrets: Bool) -> SettingsChat? {
        model?.remoteControlGetChat(secrets: secrets)
    }

    func remoteControlStreamerUpdateChat(chat: SettingsChat, secrets: Bool) -> Bool {
        model?.remoteControlUpdateChat(chat: chat, secrets: secrets) ?? false
    }

    func remoteControlStreamerPatchChat(patch: RemoteControlJsonValue, secrets: Bool) throws -> Bool {
        try model?.remoteControlPatchChat(patch: patch, secrets: secrets) ?? false
    }

    func remoteControlStreamerPlatformAction(
        platform: RemoteControlPlatform,
        action: RemoteControlPlatformAction,
        onCompleted: @escaping (RemoteControlPlatformActionResult) -> Void
    ) {
        guard let model else {
            onCompleted(.refused)
            return
        }
        model.remoteControlPlatformAction(platform: platform, action: action, onCompleted: onCompleted)
    }

    func remoteControlStreamerGetMacros() -> [SettingsMacrosMacro]? {
        model?.remoteControlGetMacros()
    }

    func remoteControlStreamerCreateMacro(macro: SettingsMacrosMacro) -> Bool {
        model?.remoteControlCreateMacro(macro: macro) ?? false
    }

    func remoteControlStreamerUpdateMacro(macro: SettingsMacrosMacro) -> Bool {
        model?.remoteControlUpdateMacro(macro: macro) ?? false
    }

    func remoteControlStreamerDeleteMacro(id: UUID) -> Bool {
        model?.remoteControlDeleteMacro(id: id) ?? false
    }

    func remoteControlStreamerSetMacrosOrder(ids: [UUID]) -> Bool {
        model?.remoteControlSetMacrosOrder(ids: ids) ?? false
    }

    func remoteControlStreamerPatchMacro(id: UUID, patch: RemoteControlJsonValue) throws -> Bool {
        try model?.remoteControlPatchMacro(id: id, patch: patch) ?? false
    }

    func remoteControlStreamerGetAudio() -> SettingsAudio? {
        model?.remoteControlGetAudio()
    }

    func remoteControlStreamerUpdateAudio(audio: SettingsAudio) -> Bool {
        model?.remoteControlUpdateAudio(audio: audio) ?? false
    }

    func remoteControlStreamerPatchAudio(patch: RemoteControlJsonValue) throws -> Bool {
        try model?.remoteControlPatchAudio(patch: patch) ?? false
    }

    func remoteControlStreamerGetDisplay() -> SettingsDisplay? {
        model?.remoteControlGetDisplay()
    }

    func remoteControlStreamerUpdateDisplay(display: SettingsDisplay) -> Bool {
        model?.remoteControlUpdateDisplay(display: display) ?? false
    }

    func remoteControlStreamerPatchDisplay(patch: RemoteControlJsonValue) throws -> Bool {
        try model?.remoteControlPatchDisplay(patch: patch) ?? false
    }

    func remoteControlStreamerGetCamera() -> SettingsCamera? {
        model?.remoteControlGetCamera()
    }

    func remoteControlStreamerUpdateCamera(camera: SettingsCamera) -> Bool {
        model?.remoteControlUpdateCamera(camera: camera) ?? false
    }

    func remoteControlStreamerPatchCamera(patch: RemoteControlJsonValue) throws -> Bool {
        try model?.remoteControlPatchCamera(patch: patch) ?? false
    }

    func remoteControlStreamerGetLocation(secrets: Bool) -> SettingsLocation? {
        model?.remoteControlGetLocation(secrets: secrets)
    }

    func remoteControlStreamerUpdateLocation(location: SettingsLocation, secrets: Bool) -> Bool {
        model?.remoteControlUpdateLocation(location: location, secrets: secrets) ?? false
    }

    func remoteControlStreamerPatchLocation(patch: RemoteControlJsonValue, secrets: Bool) throws -> Bool {
        try model?.remoteControlPatchLocation(patch: patch, secrets: secrets) ?? false
    }

    func remoteControlStreamerResetLocationData(split: Bool) {
        model?.remoteControlResetLocationData(split: split)
    }

    func remoteControlStreamerGetIngests(secrets: Bool) -> RemoteControlIngests? {
        model?.remoteControlGetIngests(secrets: secrets)
    }

    func remoteControlStreamerUpdateIngests(ingests: RemoteControlIngests, secrets: Bool) -> Bool {
        model?.remoteControlUpdateIngests(ingests: ingests, secrets: secrets) ?? false
    }

    func remoteControlStreamerPatchIngests(patch: RemoteControlJsonValue, secrets: Bool) throws -> Bool {
        try model?.remoteControlPatchIngests(patch: patch, secrets: secrets) ?? false
    }

    func remoteControlStreamerCreateWidget(widget: SettingsWidget, sceneIds: [UUID], secrets: Bool) -> Bool {
        model?.remoteControlCreateWidget(widget: widget, sceneIds: sceneIds, secrets: secrets) ?? false
    }

    func remoteControlStreamerUpdateWidget(widget: SettingsWidget, secrets: Bool) -> Bool {
        model?.remoteControlUpdateWidget(widget: widget, secrets: secrets) ?? false
    }

    func remoteControlStreamerPatchWidget(id: UUID, patch: RemoteControlJsonValue,
                                          secrets: Bool) throws -> Bool
    {
        try model?.remoteControlPatchWidget(id: id, patch: patch, secrets: secrets) ?? false
    }

    func remoteControlStreamerDeleteWidget(id: UUID) -> Bool {
        model?.remoteControlDeleteWidget(id: id) ?? false
    }

    func remoteControlStreamerGetAlertsMediaGallery() -> SettingsAlertsMediaGallery {
        model?.remoteControlGetAlertsMediaGallery() ?? SettingsAlertsMediaGallery()
    }

    func remoteControlStreamerGetVideoSources() -> [RemoteControlVideoSource] {
        model?.remoteControlGetVideoSources() ?? []
    }

    func remoteControlStreamerGetEditorOptions() -> RemoteControlEditorOptions {
        model?.remoteControlGetEditorOptions() ?? RemoteControlEditorOptions.empty()
    }

    func remoteControlStreamerSetScoreboardPlayers(players: [SettingsWidgetScoreboardPlayer]) -> Bool {
        model?.remoteControlSetScoreboardPlayers(players: players) ?? false
    }

    func remoteControlStreamerGetVideoSourceSnapshot(id: UUID, onCompleted: @escaping (Data?) -> Void) {
        guard let model else {
            onCompleted(nil)
            return
        }
        model.remoteControlGetVideoSourceSnapshot(id: id, onCompleted: onCompleted)
    }
}
