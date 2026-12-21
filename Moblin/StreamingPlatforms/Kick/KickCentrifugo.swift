import Foundation

private let realtimeUrl = "https://web.kick.com/api/v1/realtime"

private struct UrlResponse: Decodable {
    struct Credentials: Decodable {
        var url: String?
    }

    struct Connection: Decodable {
        var provider: String
        var credentials: Credentials
    }

    struct Connections: Decodable {
        var mode: String
        var connections: [Connection]
    }

    var data: Connections
}

private struct TokenResponse: Decodable {
    struct Token: Decodable {
        var token: String
    }

    var data: Token
}

struct KickCentrifugoMessage: Decodable, Equatable {
    struct Empty: Decodable, Equatable {}

    struct Token: Decodable, Equatable {
        var ttl: Int?
    }

    struct Failure: Decodable, Equatable {
        var code: Int
        var message: String?
    }

    struct Event: Decodable, Equatable {
        var event: String
        var data: String
    }

    struct Publication: Decodable, Equatable {
        var data: Event
    }

    struct Push: Decodable, Equatable {
        var channel: String?
        var pub: Publication?
        var unsubscribe: Empty?
    }

    var id: Int?
    var connect: Token?
    var refresh: Token?
    var subscribe: Empty?
    var error: Failure?
    var push: Push?

    func isPing() -> Bool {
        self == KickCentrifugoMessage()
    }
}

func parseKickCentrifugoUrl(data: Data) -> URL? {
    guard let response = try? JSONDecoder().decode(UrlResponse.self, from: data),
          response.data.mode == "websocket",
          let connection = response.data.connections.first(where: { $0.provider == "centrifugo" }),
          let url = connection.credentials.url.flatMap({ URL(string: $0) }),
          url.scheme == "wss", url.host() != nil
    else {
        return nil
    }
    return url
}

func parseKickCentrifugoToken(data: Data) -> String? {
    guard let response = try? JSONDecoder().decode(TokenResponse.self, from: data),
          !response.data.token.isEmpty
    else {
        return nil
    }
    return response.data.token
}

func splitKickCentrifugoMessages(message: String) -> [String] {
    message.split(separator: "\n").map { String($0) }
}

@MainActor
protocol KickCentrifugoDelegate: AnyObject {
    func kickCentrifugoEvent(type: String, data: String)
}

@MainActor
final class KickCentrifugo {
    private let channelId: String
    private let chatroomChannelId: String
    private let chatChannel: String
    private let clientId = UUID().uuidString.lowercased()
    private var webSocket: WebSocketClient?
    private let urlRetryTimer = MainTimer()
    private let tokenTimer = MainTimer()
    private var connectDelay = 0.0
    private var commandId = 0
    private var chatSubscriptionId: Int?
    private var chatSubscribed = false
    private var generation = 0
    weak var delegate: (any KickCentrifugoDelegate)?

    init(channelId: String, chatroomChannelId: String) {
        self.channelId = channelId
        self.chatroomChannelId = chatroomChannelId
        chatChannel = "chatrooms.\(channelId).v2"
    }

    func start() {
        stop()
        fetchUrl()
    }

    func stop() {
        urlRetryTimer.stop()
        resetConnectionState()
        webSocket?.stop()
        webSocket = nil
    }

    func isConnected() -> Bool {
        chatSubscribed
    }

    private func resetConnectionState() {
        generation += 1
        tokenTimer.stop()
        commandId = 0
        chatSubscriptionId = nil
        chatSubscribed = false
    }

    private func reconnect() {
        resetConnectionState()
        webSocket?.start()
    }

    private func fetchUrl() {
        let body: [String: Any] = [
            "client": ["id": clientId, "type": "web"],
            "capabilities": ["accepted_providers": [["provider": "centrifugo"]]],
        ]
        post(path: "channels/\(chatroomChannelId)/chat/connection", body: body) { [weak self] data in
            guard let self else {
                return
            }
            guard let data, let url = parseKickCentrifugoUrl(data: data) else {
                logger.info("kick: centrifugo: \(channelId): Failed to fetch URL")
                urlRetryTimer.startSingleShot(timeout: 5) { [weak self] in
                    self?.fetchUrl()
                }
                return
            }
            webSocket = WebSocketClient(url: url)
            webSocket?.delegate = self
            webSocket?.start()
        }
    }

    private func fetchToken(command: String) {
        post(path: "auth/connection", body: ["client_id": clientId]) { [weak self] data in
            guard let self else {
                return
            }
            guard let data, let token = parseKickCentrifugoToken(data: data) else {
                logger.info("kick: centrifugo: \(channelId): Failed to fetch token")
                scheduleFetchToken(command: command, delay: 5)
                return
            }
            sendCommand(command, ["token": token])
        }
    }

    private func scheduleFetchToken(command: String, delay: Double) {
        tokenTimer.startSingleShot(timeout: delay) { [weak self] in
            self?.fetchToken(command: command)
        }
    }

    private func scheduleTokenRefresh(ttl: Int?) {
        guard let ttl else {
            return
        }
        scheduleFetchToken(command: "refresh", delay: Double(max(ttl - 60, ttl / 2)))
    }

    private func post(path: String, body: [String: Any], onComplete: @escaping (Data?) -> Void) {
        guard let url = URL(string: "\(realtimeUrl)/\(path)") else {
            return
        }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setContentType("application/json")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        let generation = generation
        httpRequest(request: request) { [weak self] data, response, error in
            guard let self, self.generation == generation else {
                return
            }
            guard error == nil, response?.http?.isSuccessful == true else {
                onComplete(nil)
                return
            }
            onComplete(data)
        }
    }

    private func subscribe(channel: String) {
        sendCommand("subscribe", ["channel": channel])
    }

    private func sendCommand(_ command: String, _ payload: [String: String]) {
        commandId += 1
        let message: [String: Any] = ["id": commandId, command: payload]
        guard let data = try? JSONSerialization.data(withJSONObject: message),
              let message = String(bytes: data, encoding: .utf8)
        else {
            return
        }
        webSocket?.send(string: message)
    }

    private func handleMessage(message: KickCentrifugoMessage) {
        if message.isPing() {
            webSocket?.send(string: "{}")
        } else if let connect = message.connect {
            handleConnect(connect: connect)
        } else if let refresh = message.refresh {
            scheduleTokenRefresh(ttl: refresh.ttl)
        } else if message.subscribe != nil {
            handleSubscribe(id: message.id)
        } else if let error = message.error {
            handleError(id: message.id, error: error)
        } else if let push = message.push {
            handlePush(push: push)
        }
    }

    private func handleConnect(connect: KickCentrifugoMessage.Token) {
        subscribe(channel: chatChannel)
        chatSubscriptionId = commandId
        subscribe(channel: "chatroom_\(channelId)")
        subscribe(channel: "chatrooms.\(channelId)")
        subscribe(channel: "channel_\(chatroomChannelId)")
        scheduleTokenRefresh(ttl: connect.ttl)
    }

    private func handleSubscribe(id: Int?) {
        guard id == chatSubscriptionId else {
            return
        }
        chatSubscribed = true
        connectDelay = 0
    }

    private func handleError(id: Int?, error: KickCentrifugoMessage.Failure) {
        logger.info("kick: centrifugo: \(channelId): Error \(error.code) \(error.message ?? "")")
        if chatSubscriptionId == nil || id == chatSubscriptionId {
            reconnect()
        }
    }

    private func handlePush(push: KickCentrifugoMessage.Push) {
        if let event = push.pub?.data {
            delegate?.kickCentrifugoEvent(type: event.event, data: event.data)
        } else if push.unsubscribe != nil, push.channel == chatChannel {
            reconnect()
        }
    }
}

extension KickCentrifugo: WebSocketClientDelegate {
    func webSocketClientConnected(_: WebSocketClient) {
        logger.debug("kick: Connected")
        scheduleFetchToken(command: "connect", delay: connectDelay)
        connectDelay = min(connectDelay + 1, 5)
    }

    func webSocketClientDisconnected(_: WebSocketClient) {
        logger.debug("kick: Disconnected")
        resetConnectionState()
    }

    func webSocketClientReceiveMessage(_: WebSocketClient, string: String) {
        let generation = generation
        for message in splitKickCentrifugoMessages(message: string) {
            guard self.generation == generation else {
                return
            }
            do {
                try handleMessage(message: JSONDecoder().decode(
                    KickCentrifugoMessage.self,
                    from: message.utf8Data
                ))
            } catch {
                logger.info("kick: centrifugo: \(channelId): Failed to decode message with error \(error)")
            }
        }
    }
}
