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
        Reply(testDescription: "missing message", json: "", expected: ""),
        Reply(testDescription: "null message", json: #""message":null,"#, expected: ""),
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

    typealias RealtimeProviderCase = Reply<KickRealtimeProvider>
    typealias CentrifugoTokenCase = Reply<String>
    typealias CentrifugoMessageCase = Reply<KickCentrifugoMessage>

    @Test(arguments: [
        RealtimeProviderCase(
            testDescription: "centrifugo connection",
            json: connection(
                #"{"provider":"centrifugo","credentials": "# +
                    #"{"url":"wss://realtime.us-west-2.platform.kick.com/connection/websocket"}}"#
            ),
            expected: .centrifugo(
                URL(string: "wss://realtime.us-west-2.platform.kick.com/connection/websocket")!
            )
        ),
        RealtimeProviderCase(
            testDescription: "pusher connection",
            json: connection(
                #"{"provider":"pusher","credentials": "# +
                    #"{"app_key":"34bf7a0ff419a2a775b9","cluster":"us2"}}"#
            ),
            expected: .pusher(
                URL(
                    string: "wss://ws-us2.pusher.com/app/34bf7a0ff419a2a775b9" +
                        "?protocol=7&client=js&version=7.6.0&flash=false"
                )!
            )
        ),
        RealtimeProviderCase(
            testDescription: "skips unsupported provider before valid one",
            json: connection(
                #"{"provider":"unknown","credentials": "# +
                    #"{}}"# + "," +
                    #"{"provider":"centrifugo","credentials": "# +
                    #"{"url":"wss://realtime.us-east-1.platform.kick.com/connection/websocket"}}"#
            ),
            expected: .centrifugo(
                URL(string: "wss://realtime.us-east-1.platform.kick.com/connection/websocket")!
            )
        ),
        RealtimeProviderCase(
            testDescription: "rejects non-websocket mode",
            json: connection(
                #"{"provider":"centrifugo","credentials": "# +
                    #"{"url":"wss://realtime.us-east-1.platform.kick.com/connection/websocket"}}"#,
                mode: "polling"
            ),
            expected: nil
        ),
        RealtimeProviderCase(
            testDescription: "rejects http scheme for centrifugo",
            json: connection(
                #"{"provider":"centrifugo","credentials": "# +
                    #"{"url":"https://realtime.us-east-1.platform.kick.com/connection/websocket"}}"#
            ),
            expected: nil
        ),
        RealtimeProviderCase(
            testDescription: "rejects empty pusher credentials",
            json: connection(
                #"{"provider":"pusher","credentials": "# +
                    #"{"app_key":"","cluster":"us2"}}"#
            ),
            expected: nil
        ),
        RealtimeProviderCase(
            testDescription: "rejects insecure websocket",
            json: connection(#"{"provider":"centrifugo","credentials":{"url":"ws://example.com"}}"#),
            expected: nil
        ),
        RealtimeProviderCase(
            testDescription: "rejects invalid json",
            json: "not json",
            expected: nil
        ),
    ])
    func parseRealtimeProvider(testCase: RealtimeProviderCase) {
        #expect(parseKickRealtimeProvider(data: testCase.json.utf8Data) == testCase.expected)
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
            testDescription: "ping",
            json: "{}",
            expected: .ping
        ),
        CentrifugoMessageCase(
            testDescription: "connect reply",
            json: #"{"id":1,"connect":{"client":"abc","version":"6.9.7 PRO","# +
                #""expires":true,"ttl":2699,"ping":25,"pong":true}}"#,
            expected: .connect(expires: true, ttl: 2699)
        ),
        CentrifugoMessageCase(
            testDescription: "refresh reply",
            json: #"{"id":2,"refresh":{"expires":true,"ttl":2700}}"#,
            expected: .refresh(expires: true, ttl: 2700)
        ),
        CentrifugoMessageCase(
            testDescription: "subscribe reply",
            json: #"{"id":3,"subscribe":{}}"#,
            expected: .subscribe(id: 3)
        ),
        CentrifugoMessageCase(
            testDescription: "ignores subscription without command id",
            json: #"{"subscribe":{}}"#,
            expected: nil
        ),
        CentrifugoMessageCase(
            testDescription: "disconnect",
            json: #"{"disconnect":{"code":3000,"reason":"expired"}}"#,
            expected: .disconnect(code: 3000, reason: "expired")
        ),
        CentrifugoMessageCase(
            testDescription: "error",
            json: #"{"id":1,"error":{"code":109,"message":"token expired"}}"#,
            expected: .error(id: 1, code: 109, message: "token expired")
        ),
        CentrifugoMessageCase(
            testDescription: "push event with string payload",
            json: #"{"push":{"channel":"chatrooms.77526.v2","pub":{"data":"# +
                #"{"event":"App\\Events\\ChatMessageEvent","data":"{\"content\":\"hi\"}"}}}}"#,
            expected: .event(type: "App\\Events\\ChatMessageEvent", data: #"{"content":"hi"}"#.utf8Data)
        ),
        CentrifugoMessageCase(
            testDescription: "push event with object payload",
            json: #"{"push":{"channel":"chatrooms.77526.v2","pub":{"data":"# +
                #"{"event":"KicksGifted","data":{"message":"nice"}}}}}"#,
            expected: .event(type: "KicksGifted", data: #"{"message":"nice"}"#.utf8Data)
        ),
        CentrifugoMessageCase(
            testDescription: "server disconnect",
            json: #"{"push":{"disconnect":{"code":3000,"reason":"expired"}}}"#,
            expected: .disconnect(code: 3000, reason: "expired")
        ),
        CentrifugoMessageCase(
            testDescription: "server unsubscribe",
            json: #"{"push":{"channel":"chatrooms.77526.v2","unsubscribe":{}}}"#,
            expected: .unsubscribe(channel: "chatrooms.77526.v2")
        ),
    ])
    func decodeCentrifugoMessage(testCase: CentrifugoMessageCase) throws {
        #expect(try decodeKickCentrifugoMessage(line: testCase.json) == testCase.expected)
    }

    @Test(arguments: ["not json", "[]", #"{"push":{"pub":{"data":{"event":"KicksGifted"}}}}"#])
    func rejectsMalformedMessage(line: String) {
        #expect(throws: (any Error).self) {
            try decodeKickCentrifugoMessage(line: line)
        }
    }
}
