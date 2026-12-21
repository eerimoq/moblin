import Foundation
@testable import Moblin
import Testing

private func connection(_ connections: String, mode: String = "websocket") -> String {
    #"{"data":{"connections":[\#(connections)],"mode":"\#(mode)"},"message":"success"}"#
}

struct KickRealtimeSuite {
    @Test(arguments: ["kick.com", ".kick.com", "www.KICK.com"])
    func acceptsKickDomains(domain: String) {
        #expect(isKickDomain(domain))
    }

    @Test(arguments: ["notkick.com", "kick.com.example.org", ""])
    func rejectsOtherDomains(domain: String) {
        #expect(!isKickDomain(domain))
    }

    struct Reply<Expected: Sendable>: CustomTestStringConvertible {
        let testDescription: String
        let json: String
        let expected: Expected?
    }

    @Test(arguments: [
        Reply(testDescription: "missing message", json: "", expected: nil),
        Reply(testDescription: "null message", json: #""message":null,"#, expected: nil),
        Reply(testDescription: "empty message", json: #""message":"","#, expected: ""),
        Reply(testDescription: "gift with message", json: #""message":"Nice!","#, expected: "Nice!"),
    ])
    func decodeKicksGifted(testCase: Reply<String>) throws {
        let json = #"""
        {
            \#(testCase.json)
            "sender": {"id": 42, "username": "viewer"},
            "gift": {"gift_id": "hell_yeah", "name": "Hell Yeah", "amount": 1, "character_limit": 0}
        }
        """#
        let event = try JSONDecoder().decode(KickPusherKicksGiftedEvent.self, from: json.utf8Data)
        #expect(event.message == testCase.expected)
        #expect(event.sender.username == "viewer")
        #expect(event.gift.name == "Hell Yeah")
        #expect(event.gift.amount == 1)
    }

    typealias CentrifugoUrlCase = Reply<URL>
    typealias CentrifugoTokenCase = Reply<String>
    typealias CentrifugoMessageCase = Reply<KickCentrifugoMessage>

    @Test(arguments: [
        CentrifugoUrlCase(
            testDescription: "centrifugo connection",
            json: connection(
                #"{"provider":"centrifugo","credentials": "# +
                    #"{"url":"wss://realtime.us-west-2.platform.kick.com/connection/websocket"}}"#
            ),
            expected: URL(string: "wss://realtime.us-west-2.platform.kick.com/connection/websocket")!
        ),
        CentrifugoUrlCase(
            testDescription: "rejects pusher connection",
            json: connection(
                #"{"provider":"pusher","credentials": "# +
                    #"{"app_key":"34bf7a0ff419a2a775b9","cluster":"us2"}}"#
            ),
            expected: nil
        ),
        CentrifugoUrlCase(
            testDescription: "skips unsupported provider before valid one",
            json: connection(
                #"{"provider":"unknown","credentials": "# +
                    #"{}}"# + "," +
                    #"{"provider":"centrifugo","credentials": "# +
                    #"{"url":"wss://realtime.us-east-1.platform.kick.com/connection/websocket"}}"#
            ),
            expected: URL(string: "wss://realtime.us-east-1.platform.kick.com/connection/websocket")!
        ),
        CentrifugoUrlCase(
            testDescription: "rejects non-websocket mode",
            json: connection(
                #"{"provider":"centrifugo","credentials": "# +
                    #"{"url":"wss://realtime.us-east-1.platform.kick.com/connection/websocket"}}"#,
                mode: "polling"
            ),
            expected: nil
        ),
        CentrifugoUrlCase(
            testDescription: "rejects http scheme for centrifugo",
            json: connection(
                #"{"provider":"centrifugo","credentials": "# +
                    #"{"url":"https://realtime.us-east-1.platform.kick.com/connection/websocket"}}"#
            ),
            expected: nil
        ),
        CentrifugoUrlCase(
            testDescription: "rejects missing url",
            json: connection(#"{"provider":"centrifugo","credentials":{}}"#),
            expected: nil
        ),
        CentrifugoUrlCase(
            testDescription: "rejects insecure websocket",
            json: connection(#"{"provider":"centrifugo","credentials":{"url":"ws://example.com"}}"#),
            expected: nil
        ),
        CentrifugoUrlCase(
            testDescription: "rejects invalid json",
            json: "not json",
            expected: nil
        ),
    ])
    func parseCentrifugoUrl(testCase: CentrifugoUrlCase) {
        #expect(parseKickCentrifugoUrl(data: testCase.json.utf8Data) == testCase.expected)
    }

    @Test(arguments: [
        CentrifugoTokenCase(
            testDescription: "valid token",
            json: #"{"data":{"token":"abc.def.ghi"},"message":"success"}"#,
            expected: "abc.def.ghi"
        ),
        CentrifugoTokenCase(
            testDescription: "empty token",
            json: #"{"data":{"token":""},"message":"success"}"#,
            expected: nil
        ),
        CentrifugoTokenCase(
            testDescription: "missing token",
            json: #"{"data":{}}"#,
            expected: nil
        ),
        CentrifugoTokenCase(
            testDescription: "invalid json",
            json: "not json",
            expected: nil
        ),
        CentrifugoTokenCase(
            testDescription: "missing data",
            json: "{}",
            expected: nil
        ),
    ])
    func parseCentrifugoToken(testCase: CentrifugoTokenCase) {
        #expect(parseKickCentrifugoToken(data: testCase.json.utf8Data) == testCase.expected)
    }

    @Test(arguments: [
        CentrifugoMessageCase(
            testDescription: "connect reply",
            json: #"{"id":1,"connect":{"client":"abc","version":"6.9.7 PRO","# +
                #""expires":true,"ttl":2699,"ping":25,"pong":true}}"#,
            expected: KickCentrifugoMessage(id: 1, connect: .init(ttl: 2699))
        ),
        CentrifugoMessageCase(
            testDescription: "connect reply without expiry",
            json: #"{"id":1,"connect":{"client":"abc"}}"#,
            expected: KickCentrifugoMessage(id: 1, connect: .init())
        ),
        CentrifugoMessageCase(
            testDescription: "refresh reply",
            json: #"{"id":2,"refresh":{"expires":true,"ttl":2700}}"#,
            expected: KickCentrifugoMessage(id: 2, refresh: .init(ttl: 2700))
        ),
        CentrifugoMessageCase(
            testDescription: "subscribe reply",
            json: #"{"id":3,"subscribe":{}}"#,
            expected: KickCentrifugoMessage(id: 3, subscribe: .init())
        ),
        CentrifugoMessageCase(
            testDescription: "error",
            json: #"{"id":1,"error":{"code":109,"message":"token expired"}}"#,
            expected: KickCentrifugoMessage(id: 1, error: .init(code: 109, message: "token expired"))
        ),
        CentrifugoMessageCase(
            testDescription: "event",
            json: #"{"push":{"channel":"chatrooms.77526.v2","pub":{"data":"# +
                #"{"event":"App\\Events\\ChatMessageEvent","data":"{\"content\":\"hi\"}"}}}}"#,
            expected: KickCentrifugoMessage(push: .init(
                channel: "chatrooms.77526.v2",
                pub: .init(data: .init(
                    event: "App\\Events\\ChatMessageEvent",
                    data: #"{"content":"hi"}"#
                ))
            ))
        ),
        CentrifugoMessageCase(
            testDescription: "server unsubscribe",
            json: #"{"push":{"channel":"chatrooms.77526.v2","unsubscribe":{"code":2500}}}"#,
            expected: KickCentrifugoMessage(push: .init(
                channel: "chatrooms.77526.v2",
                unsubscribe: .init()
            ))
        ),
    ])
    func decodeCentrifugoMessage(testCase: CentrifugoMessageCase) throws {
        #expect(try JSONDecoder()
            .decode(KickCentrifugoMessage.self, from: testCase.json.utf8Data) == testCase.expected)
    }

    @Test
    func emptyMessageIsPing() throws {
        #expect(try JSONDecoder().decode(KickCentrifugoMessage.self, from: "{}".utf8Data).isPing())
    }

    @Test(arguments: [#"{"id":1}"#, #"{"id":3,"subscribe":{}}"#, #"{"push":{}}"#])
    func otherMessageIsNotPing(json: String) throws {
        #expect(try !JSONDecoder().decode(KickCentrifugoMessage.self, from: json.utf8Data).isPing())
    }

    @Test
    func splitCentrifugoMessages() {
        #expect(splitKickCentrifugoMessages(message: "{\"id\":1}\n{}\n") == ["{\"id\":1}", "{}"])
    }

    @Test(arguments: ["\u{2028}", "\u{2029}", "\u{85}"])
    func splitCentrifugoMessagesKeepsUnicodeLineSeparators(separator: String) {
        let message = "{\"content\":\"a\(separator)b\"}"
        #expect(splitKickCentrifugoMessages(message: message) == [message])
    }
}
