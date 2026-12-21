import Foundation

private struct Badge: Decodable {
    var type: String
    // periphery:ignore
    var text: String?
    var count: Int?
}

private enum BadgeType {
    static let verified = "verified"
    static let staff = "staff"
    static let moderator = "moderator"
    static let og = "og"
    static let vip = "vip"
    static let bot = "bot"
    static let broadcaster = "broadcaster"
    static let founder = "founder"
    static let subscriber = "subscriber"
    static let subGifter = "sub_gifter"
}

private let badgesBaseUrl = "https://raw.githubusercontent.com/id3adeye/kickicons/refs/heads/main"

private nonisolated(unsafe) let emoteRegex = /\[emote:(\d+):([^\]]+)\]/

func createKickSegments(message: String, emotesManager: Emotes, id: inout Int) -> [ChatPostSegment] {
    var segments: [ChatPostSegment] = []
    var startIndex = message.startIndex
    for match in message[startIndex...].matches(of: emoteRegex) {
        let emoteId = match.output.1
        let textBeforeEmote = message[startIndex ..< match.range.lowerBound]
        let url = URL(string: "https://files.kick.com/emotes/\(emoteId)/fullsize")
            .map { ChatPostEmote(moving: $0, still: $0, name: String(match.output.2)) }
        segments += emotesManager.createSegments(text: String(textBeforeEmote), id: &id)
        segments.append(ChatPostSegment(id: id, url: url))
        id += 1
        startIndex = match.range.upperBound
    }
    if startIndex != message.endIndex {
        segments += emotesManager.createSegments(text: String(message[startIndex...]), id: &id)
    }
    return segments
}

private struct KickBadge {
    let months: Int
    let url: URL
}

private class KickBadges {
    private var subscriberBadges: [KickBadge] = []
    private let staticBadges: [String: URL] = [
        BadgeType.verified: URL(string: "\(badgesBaseUrl)/kick-verified.png")!,
        BadgeType.staff: URL(string: "\(badgesBaseUrl)/kick-staff.png")!,
        BadgeType.moderator: URL(string: "\(badgesBaseUrl)/kick-moderator.png")!,
        BadgeType.og: URL(string: "\(badgesBaseUrl)/kick-og.png")!,
        BadgeType.vip: URL(string: "\(badgesBaseUrl)/kick-vip.png")!,
        BadgeType.bot: URL(string: "\(badgesBaseUrl)/kick-bot.png")!,
        BadgeType.broadcaster: URL(string: "\(badgesBaseUrl)/kick-broadcaster.png")!,
        BadgeType.founder: URL(string: "\(badgesBaseUrl)/kick-founder.png")!,
        BadgeType.subGifter: URL(string: "\(badgesBaseUrl)/kick-sub_gifter.png")!,
    ]

    func setBadges(_ badges: [SubscriberBadge]) {
        subscriberBadges.removeAll()
        for badge in badges.sorted(by: { $0.months < $1.months }) {
            if let url = URL(string: badge.badge_image.src) {
                subscriberBadges.append(KickBadge(months: badge.months, url: url))
            }
        }
    }

    func getSubscriberBadgeUrl(months: Int) -> URL? {
        subscriberBadges.last(where: { months >= $0.months })?.url
    }

    func getStaticBadgeUrl(for badgeType: String) -> URL? {
        staticBadges[badgeType]
    }
}

private struct BadgeV2: Decodable {
    var image_url: String
    var selected: Bool
}

private struct Identity: Decodable {
    var color: String
    var badges: [Badge]
    var badges_v2: [BadgeV2]?
}

private struct Sender: Decodable {
    var id: Int?
    var username: String
    var identity: Identity
}

private struct OriginalSender: Decodable {
    var username: String
}

private struct OriginalMessage: Decodable {
    var content: String
}

private struct Metadata: Decodable {
    var original_sender: OriginalSender?
    var original_message: OriginalMessage?
}

private struct ChatMessageEvent: Decodable {
    var id: String?
    var type: String?
    var content: String
    var sender: Sender
    var metadata: Metadata?

    func isModerator() -> Bool {
        sender.identity.badges.contains(where: { $0.type == BadgeType.moderator })
    }

    func isSubscriber() -> Bool {
        sender.identity.badges.contains(where: { $0.type == BadgeType.subscriber })
    }
}

private struct Message: Decodable {
    var id: String
}

private struct MessageDeletedEvent: Decodable {
    var message: Message
}

struct User: Decodable {
    var id: Int
    // periphery:ignore
    var slug: String
    var username: String
}

struct Moderator: Decodable {
    // periphery:ignore
    var id: Int
    // periphery:ignore
    var slug: String
    // periphery:ignore
    var username: String
}

struct KickPusherUserBannedEvent: Decodable {
    // periphery:ignore
    var id: String
    var user: User
    // periphery:ignore
    var banned_by: Moderator
    var permanent: Bool
}

struct KickPusherSubscriptionEvent: Decodable {
    var username: String
    var months: Int
}

struct KickPusherGiftedSubscriptionsEvent: Decodable {
    var gifted_usernames: [String]
    var gifter_username: String
    var gifter_total: Int
}

struct KickPusherRewardRedeemedEvent: Decodable {
    var reward_title: String
    var username: String
    var user_input: String
}

struct KickPusherStreamHostEvent: Decodable {
    var host_username: String
    var number_viewers: Int
}

struct KickPusherKickSender: Decodable {
    // periphery:ignore
    var id: Int
    var username: String
}

struct KickPusherKickGift: Decodable {
    var name: String
    var amount: Int
}

struct KickPusherKicksGiftedEvent: Decodable {
    var message: String
    var sender: KickPusherKickSender
    var gift: KickPusherKickGift
}

extension KickPusherKicksGiftedEvent {
    private enum CodingKeys: CodingKey {
        case message, sender, gift
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        message = try container.decodeIfPresent(String.self, forKey: .message) ?? ""
        sender = try container.decode(KickPusherKickSender.self, forKey: .sender)
        gift = try container.decode(KickPusherKickGift.self, forKey: .gift)
    }
}

enum KickRealtimeProvider: Equatable {
    case pusher(URL)
    case centrifugo(URL)

    var url: URL {
        switch self {
        case let .pusher(url), let .centrifugo(url):
            url
        }
    }
}

enum KickCentrifugoMessage: Equatable {
    case ping
    case connect(expires: Bool, ttl: Int?)
    case refresh(expires: Bool, ttl: Int?)
    case subscribe(id: Int)
    case unsubscribe(channel: String)
    case disconnect(code: Int?, reason: String?)
    case error(id: Int?, code: Int?, message: String?)
    case event(type: String, data: Data)
}

private struct KickRealtimeCredentials: Decodable {
    let url: String?
    let app_key: String?
    let cluster: String?
}

private struct KickRealtimeConnection: Decodable {
    let provider: String
    let credentials: KickRealtimeCredentials
}

private struct KickRealtimeConnectionData: Decodable {
    let mode: String?
    let connections: [KickRealtimeConnection]
}

private struct KickRealtimeConnectionResponse: Decodable {
    let data: KickRealtimeConnectionData?
}

private struct KickRealtimeTokenData: Decodable {
    let token: String?
}

private struct KickRealtimeTokenResponse: Decodable {
    let data: KickRealtimeTokenData?
}

func parseKickRealtimeProvider(data: Data) -> KickRealtimeProvider? {
    guard let response = try? JSONDecoder().decode(KickRealtimeConnectionResponse.self, from: data),
          let connectionData = response.data,
          connectionData.mode == "websocket"
    else {
        return nil
    }
    for connection in connectionData.connections {
        switch connection.provider {
        case "centrifugo":
            if let urlString = connection.credentials.url,
               let url = URL(string: urlString),
               url.scheme == "wss", url.host() != nil
            {
                return .centrifugo(url)
            }
        case "pusher":
            if let appKey = connection.credentials.app_key,
               !appKey.isEmpty,
               let cluster = connection.credentials.cluster,
               !cluster.isEmpty,
               let url = URL(
                   string: "wss://ws-\(cluster).pusher.com/app/\(appKey)?protocol=7&client=js&version=7.6.0&flash=false"
               )
            {
                return .pusher(url)
            }
        default:
            continue
        }
    }
    return nil
}

func parseKickCentrifugoToken(data: Data) -> String? {
    guard let response = try? JSONDecoder().decode(KickRealtimeTokenResponse.self, from: data),
          let token = response.data?.token,
          !token.isEmpty
    else {
        return nil
    }
    return token
}

func decodeKickCentrifugoMessage(line: String) throws -> KickCentrifugoMessage? {
    let jsonObject = try JSONSerialization.jsonObject(with: line.utf8Data)
    guard let dict = jsonObject as? [String: Any] else {
        throw "Invalid Centrifugo message"
    }
    if dict.isEmpty {
        return .ping
    }
    if let connect = dict["connect"] as? [String: Any] {
        return .connect(
            expires: connect["expires"] as? Bool ?? false,
            ttl: connect["ttl"] as? Int
        )
    }
    if let refresh = dict["refresh"] as? [String: Any] {
        return .refresh(
            expires: refresh["expires"] as? Bool ?? false,
            ttl: refresh["ttl"] as? Int
        )
    }
    if dict["subscribe"] != nil, let id = dict["id"] as? Int {
        return .subscribe(id: id)
    }
    let push = dict["push"] as? [String: Any]
    if push?["unsubscribe"] != nil, let channel = push?["channel"] as? String {
        return .unsubscribe(channel: channel)
    }
    if let disconnect = (push?["disconnect"] ?? dict["disconnect"]) as? [String: Any] {
        return .disconnect(
            code: disconnect["code"] as? Int,
            reason: disconnect["reason"] as? String
        )
    }
    if let error = dict["error"] as? [String: Any] {
        return .error(
            id: dict["id"] as? Int,
            code: error["code"] as? Int,
            message: error["message"] as? String
        )
    }
    if let push,
       let pub = push["pub"] as? [String: Any],
       let pubData = pub["data"] as? [String: Any],
       let eventType = pubData["event"] as? String
    {
        if let dataString = pubData["data"] as? String {
            return .event(type: eventType, data: dataString.utf8Data)
        }
        if let rawData = pubData["data"], JSONSerialization.isValidJSONObject(rawData) {
            let encoded = try JSONSerialization.data(withJSONObject: rawData)
            return .event(type: eventType, data: encoded)
        }
        throw "Missing Centrifugo event data"
    }
    return nil
}

private func decode<T: Decodable>(_ type: T.Type, data: Data) throws -> T {
    try JSONDecoder().decode(type, from: data)
}

private func makeJsonPost(url: URL, body: [String: Any]) -> URLRequest {
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setContentType("application/json")
    request.httpBody = try? JSONSerialization.data(withJSONObject: body)
    return request
}

@MainActor
protocol KickPusherDelegate: AnyObject {
    func kickPusherMakeErrorToast(title: String, subTitle: String?)
    func kickPusherAppendMessage(
        messageId: String?,
        user: String,
        userId: String?,
        userColor: RgbColor?,
        userBadges: [URL],
        segments: [ChatPostSegment],
        isSubscriber: Bool,
        isModerator: Bool,
        highlight: ChatHighlight?
    )
    func kickPusherDeleteMessage(messageId: String)
    func kickPusherDeleteUser(userId: String)
    func kickPusherSubscription(event: KickPusherSubscriptionEvent)
    func kickPusherGiftedSubscription(event: KickPusherGiftedSubscriptionsEvent)
    func kickPusherRewardRedeemed(event: KickPusherRewardRedeemedEvent)
    func kickPusherStreamHost(event: KickPusherStreamHostEvent)
    func kickPusherUserBanned(event: KickPusherUserBannedEvent)
    func kickPusherKicksGifted(event: KickPusherKicksGiftedEvent)
}

@MainActor
final class KickPusher: NSObject {
    private var channelName: String
    private var channelId: String
    private var chatroomChannelId: String
    private let clientId = UUID().uuidString.lowercased()
    private var provider: KickRealtimeProvider?
    private var webSocket: WebSocketClient?
    private var emotes: Emotes
    private var badges: KickBadges
    private let settings: SettingsStreamChat
    private var connectRetryTimer = MainTimer()
    private var centrifugoTokenTimer = MainTimer()
    private var chatSubscribed = false
    private var chatSubscriptionId: Int?
    private var refreshId: Int?
    private var centrifugoCommandId = 0
    private var generation = 0
    private weak let delegate: (any KickPusherDelegate)?

    private var chatChannel: String {
        "chatrooms.\(channelId).v2"
    }

    init(
        delegate: any KickPusherDelegate,
        channelName: String,
        channelId: String,
        chatroomChannelId: String,
        settings: SettingsStreamChat
    ) {
        self.delegate = delegate
        self.channelName = channelName
        self.channelId = channelId
        self.chatroomChannelId = chatroomChannelId
        self.settings = settings.clone()
        emotes = Emotes()
        badges = KickBadges()
    }

    func start() {
        logger.debug("kick: Start")
        stopInternal()
        emotes.start(
            platform: .kick,
            channelId: channelId,
            onError: handleError,
            onOk: handleOk,
            settings: settings
        )
        fetchRealtimeProvider(generation: generation)
        fetchSubscriberBadges()
    }

    func stop() {
        logger.debug("kick: Stop")
        stopInternal()
    }

    func stopInternal() {
        emotes.stop()
        stopRealtimeConnection()
    }

    func isConnected() -> Bool {
        webSocket?.isConnected() == true && chatSubscribed
    }

    func hasEmotes() -> Bool {
        emotes.isReady()
    }

    func reloadEmotes() {
        emotes.reload()
    }

    private func stopRealtimeConnection() {
        generation += 1
        connectRetryTimer.stop()
        centrifugoTokenTimer.stop()
        chatSubscribed = false
        chatSubscriptionId = nil
        refreshId = nil
        centrifugoCommandId = 0
        provider = nil
        webSocket?.stop()
        webSocket = nil
    }

    private func restartRealtimeConnection() {
        stopRealtimeConnection()
        let generation = generation
        connectRetryTimer.startSingleShot(timeout: 2) { [weak self] in
            self?.fetchRealtimeProvider(generation: generation)
        }
    }

    private func markChatSubscribed() {
        chatSubscribed = true
        connectRetryTimer.stop()
    }

    private func fetchSubscriberBadges() {
        getKickChannelInfo(channelName: channelName) { [weak self] channelInfo in
            if let subscriberBadges = channelInfo?.subscriber_badges {
                self?.badges.setBadges(subscriberBadges)
            }
        }
    }

    private func realtimeConnectionUrl() -> URL {
        if chatroomChannelId.isEmpty {
            return URL(string: "https://web.kick.com/api/v1/realtime/connection")!
        }
        return URL(
            string: "https://web.kick.com/api/v1/realtime/channels/\(chatroomChannelId)/chat/connection"
        )!
    }

    private func fetchRealtimeProvider(generation: Int) {
        let request = makeJsonPost(url: realtimeConnectionUrl(), body: [
            "client": [
                "id": clientId,
                "type": "web",
            ],
            "capabilities": [
                "accepted_providers": [
                    ["provider": "pusher"],
                    ["provider": "centrifugo"],
                ],
            ],
        ])
        httpRequest(request: request) { [weak self] data, response, error in
            guard let self, self.generation == generation else {
                return
            }
            guard error == nil,
                  let data,
                  response?.http?.isSuccessful == true,
                  let provider = parseKickRealtimeProvider(data: data)
            else {
                logger.info("kick: realtime: \(channelId): Failed to get realtime connection")
                connectRetryTimer.startSingleShot(timeout: 5) { [weak self] in
                    self?.fetchRealtimeProvider(generation: generation)
                }
                return
            }
            startWebSocket(provider: provider)
        }
    }

    private func startWebSocket(provider: KickRealtimeProvider) {
        self.provider = provider
        connectRetryTimer.startSingleShot(timeout: 30) { [weak self] in
            self?.restartRealtimeConnection()
        }
        let webSocket = WebSocketClient(url: provider.url)
        webSocket.delegate = self
        self.webSocket = webSocket
        webSocket.start()
    }

    private func fetchCentrifugoToken(refresh: Bool) {
        let generation = generation
        let request = makeJsonPost(
            url: URL(string: "https://web.kick.com/api/v1/realtime/auth/connection")!,
            body: ["client_id": clientId]
        )
        httpRequest(request: request) { [weak self] data, response, error in
            guard let self, self.generation == generation else {
                return
            }
            guard error == nil,
                  let data,
                  response?.http?.isSuccessful == true,
                  let token = parseKickCentrifugoToken(data: data)
            else {
                logger.info("kick: realtime: \(channelId): Failed to fetch Centrifugo token")
                centrifugoTokenTimer.startSingleShot(timeout: refresh ? 15 : 5) { [weak self] in
                    self?.fetchCentrifugoToken(refresh: refresh)
                }
                return
            }
            if refresh {
                refreshId = sendCentrifugoCommand("refresh", ["token": token])
            } else {
                sendCentrifugoCommand("connect", ["token": token, "name": "js"])
            }
        }
    }

    private func scheduleCentrifugoRefresh(expires: Bool, ttl: Int?) {
        centrifugoTokenTimer.stop()
        guard expires, let ttl, ttl > 0 else {
            return
        }
        centrifugoTokenTimer.startSingleShot(timeout: Double(max(ttl - 60, ttl / 2))) { [weak self] in
            self?.fetchCentrifugoToken(refresh: true)
        }
    }

    private func channelsToSubscribe() -> [String] {
        [
            chatChannel,
            "chatroom_\(channelId)",
            "chatrooms.\(channelId)",
            "predictions-channel-\(channelId)",
            "channel_\(chatroomChannelId)",
        ]
    }

    private func handleError(title: String, subTitle: String) {
        delegate?.kickPusherMakeErrorToast(title: title, subTitle: subTitle)
    }

    private func handleOk(title: String) {
        delegate?.kickPusherMakeErrorToast(title: title, subTitle: nil)
    }

    private func handlePusherMessage(message: String) {
        do {
            guard let reply = try JSONSerialization.jsonObject(with: message.utf8Data) as? [String: Any],
                  let type = reply["event"] as? String
            else {
                return
            }
            if type == "pusher_internal:subscription_succeeded" {
                if reply["channel"] as? String == chatChannel {
                    markChatSubscribed()
                }
                return
            }
            guard let data = (reply["data"] as? String)?.utf8Data else {
                return
            }
            try handleEvent(type: type, data: data)
        } catch {
            logger.info("kick: pusher: \(channelId): Failed to process message: \(error)")
        }
    }

    private func handleCentrifugoMessage(message: String) {
        for rawLine in message.split(whereSeparator: \.isNewline) {
            let line = String(rawLine).trim()
            if line.isEmpty {
                continue
            }
            do {
                guard let decoded = try decodeKickCentrifugoMessage(line: line) else {
                    continue
                }
                switch decoded {
                case .ping:
                    webSocket?.send(string: "{}")
                case let .connect(expires, ttl):
                    for channel in channelsToSubscribe() {
                        let id = sendCentrifugoCommand("subscribe", ["channel": channel])
                        if channel == chatChannel {
                            chatSubscriptionId = id
                        }
                    }
                    scheduleCentrifugoRefresh(expires: expires, ttl: ttl)
                case let .refresh(expires, ttl):
                    scheduleCentrifugoRefresh(expires: expires, ttl: ttl)
                case let .subscribe(id):
                    if id == chatSubscriptionId {
                        markChatSubscribed()
                    }
                case let .unsubscribe(channel):
                    if channel == chatChannel {
                        restartRealtimeConnection()
                        return
                    }
                case let .disconnect(code, reason):
                    logger.info(
                        "kick: realtime: \(channelId): Centrifugo disconnect \(code ?? 0) \(reason ?? "")"
                    )
                    restartRealtimeConnection()
                    return
                case let .error(id, code, errorMessage):
                    logger.info(
                        "kick: realtime: \(channelId): Centrifugo error \(code ?? 0) \(errorMessage ?? "")"
                    )
                    if id == nil || chatSubscriptionId == nil || id == chatSubscriptionId || id == refreshId {
                        restartRealtimeConnection()
                        return
                    }
                case let .event(type, data):
                    try handleEvent(type: type, data: data)
                }
            } catch {
                logger.info("kick: realtime: \(channelId): Failed to process message: \(error)")
            }
        }
    }

    private func handleEvent(type: String, data: Data) throws {
        switch type {
        case "App\\Events\\ChatMessageEvent":
            try handleChatMessageEvent(event: decode(ChatMessageEvent.self, data: data))
        case "App\\Events\\MessageDeletedEvent":
            let event = try decode(MessageDeletedEvent.self, data: data)
            delegate?.kickPusherDeleteMessage(messageId: event.message.id)
        case "App\\Events\\UserBannedEvent":
            let event = try decode(KickPusherUserBannedEvent.self, data: data)
            delegate?.kickPusherDeleteUser(userId: String(event.user.id))
            delegate?.kickPusherUserBanned(event: event)
        case "App\\Events\\SubscriptionEvent":
            try delegate?.kickPusherSubscription(event: decode(KickPusherSubscriptionEvent.self, data: data))
        case "GiftedSubscriptionsEvent":
            try delegate?.kickPusherGiftedSubscription(
                event: decode(KickPusherGiftedSubscriptionsEvent.self, data: data)
            )
        case "RewardRedeemedEvent":
            try delegate?.kickPusherRewardRedeemed(event: decode(
                KickPusherRewardRedeemedEvent.self,
                data: data
            ))
        case "App\\Events\\StreamHostEvent":
            try delegate?.kickPusherStreamHost(event: decode(KickPusherStreamHostEvent.self, data: data))
        case "KicksGifted":
            try delegate?.kickPusherKicksGifted(event: decode(KickPusherKicksGiftedEvent.self, data: data))
        default:
            logger.debug("kick: realtime: \(channelId): Unsupported type: \(type)")
        }
    }

    private func handleChatMessageEvent(event: ChatMessageEvent) {
        var badgeUrls: [URL] = []
        if let badges = event.sender.identity.badges_v2 {
            for badge in badges where badge.selected {
                if let badgeUrl = URL(string: badge.image_url) {
                    badgeUrls.append(badgeUrl)
                }
            }
        }
        for badge in event.sender.identity.badges {
            if badge.type == BadgeType.subscriber, let months = badge.count {
                if let badgeUrl = badges.getSubscriberBadgeUrl(months: months) {
                    badgeUrls.append(badgeUrl)
                }
            } else if let badgeUrl = badges.getStaticBadgeUrl(for: badge.type) {
                badgeUrls.append(badgeUrl)
            }
        }
        delegate?.kickPusherAppendMessage(
            messageId: event.id,
            user: event.sender.username,
            userId: event.sender.id.map { String($0) },
            userColor: RgbColor.fromHex(string: event.sender.identity.color),
            userBadges: badgeUrls,
            segments: makeChatPostSegments(content: event.content),
            isSubscriber: event.isSubscriber(),
            isModerator: event.isModerator(),
            highlight: makeHighlight(message: event)
        )
    }

    func makeChatPostSegments(content: String) -> [ChatPostSegment] {
        var id = 0
        return createKickSegments(message: content, emotesManager: emotes, id: &id)
    }

    private func makeHighlight(message: ChatMessageEvent) -> ChatHighlight? {
        if message.type == "reply", let username = message.metadata?.original_sender?.username,
           let content = message.metadata?.original_message?.content
        {
            return ChatHighlight.makeReply(
                user: username,
                segments: makeChatPostSegments(content: content)
            )
        }
        return nil
    }

    private func sendJson(_ object: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let message = String(bytes: data, encoding: .utf8)
        else {
            return
        }
        webSocket?.send(string: message)
    }

    @discardableResult
    private func sendCentrifugoCommand(_ command: String, _ payload: [String: Any]) -> Int {
        centrifugoCommandId += 1
        sendJson([command: payload, "id": centrifugoCommandId])
        return centrifugoCommandId
    }
}

extension KickPusher: WebSocketClientDelegate {
    func webSocketClientConnected(_ webSocket: WebSocketClient) {
        guard webSocket === self.webSocket else {
            return
        }
        logger.debug("kick: Connected")
        switch provider {
        case .pusher:
            for channel in channelsToSubscribe() {
                sendJson(["event": "pusher:subscribe", "data": ["auth": "", "channel": channel]])
            }
        case .centrifugo:
            fetchCentrifugoToken(refresh: false)
        case nil:
            break
        }
    }

    func webSocketClientDisconnected(_ webSocket: WebSocketClient) {
        guard webSocket === self.webSocket else {
            return
        }
        logger.debug("kick: Disconnected")
        restartRealtimeConnection()
    }

    func webSocketClientReceiveMessage(_ webSocket: WebSocketClient, string: String) {
        guard webSocket === self.webSocket else {
            return
        }
        switch provider {
        case .pusher:
            handlePusherMessage(message: string)
        case .centrifugo:
            handleCentrifugoMessage(message: string)
        case nil:
            break
        }
    }
}
