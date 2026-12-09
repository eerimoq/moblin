import Foundation
@testable import Moblin
import Testing

struct ChatterinoPlusSuite {
    @Test
    func olderStreamKeepsItsProviders() throws {
        let data = Data(#"{"bttvEmotes":true,"ffzEmotes":false,"seventvEmotes":true}"#.utf8)
        let settings = try JSONDecoder().decode(SettingsStreamChat.self, from: data)
        #expect(settings.chatterinoPlus == nil)
        #expect(settings.seventvEmotes && settings.bttvEmotes)
    }

    @Test
    func choicesSurviveCopyAndReload() throws {
        let settings = SettingsStreamChat()
        let options = ChatterinoOptions(
            enabled: true,
            badges: true,
            paints: true,
            effects: false,
            animations: false
        )
        settings.chatterinoPlus = options
        let encoded = try JSONEncoder().encode(settings.clone())
        let loaded = try JSONDecoder().decode(SettingsStreamChat.self, from: encoded)
        #expect(loaded.chatterinoPlus == options)
    }

    @MainActor
    @Test
    func modifiersOnlyConsumeWordsBeforeThirdPartyEmotes() {
        var id = 0
        let segments = makeEmotes(["Wave"]).createSegments(text: "+spin text +SPIN +wide Wave +wide", id: &id)
        let result = ChatterinoPlus.apply(rules: ["+spin": .spin, "+wide": .growX], to: segments)
        #expect(result.compactMap(\.text) == ["+spin ", "text ", "", "", "+wide "])
        #expect(result.first { $0.url != nil }?.chatterinoEffects == [.spin, .growX])
        #expect(segments.count == result.count + 2)
    }

    @MainActor
    @Test
    func nativeEmoteKeepsLiteralModifier() {
        let segments = [
            ChatPostSegment(id: 0, text: "+wide "),
            ChatPostSegment(id: 1, url: .init(moving: nil, still: nil)),
        ]
        let result = ChatterinoPlus.apply(rules: ["+wide": .growX], to: segments)
        #expect(result.first?.text == "+wide ")
        #expect(result.last?.chatterinoEffects == nil)
    }
}

private final class ChatterinoApiFixture: URLProtocol {
    override static func canInit(with _: URLRequest) -> Bool {
        true
    }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let url = request.url else { return }
        let json: String
        switch (url.lastPathComponent, url.query) {
        case ("roster", nil):
            json = """
            {"version":"one","users":[{"id":"1","login":"tester","badge":true,"badge_id":"m2","paint":9}],
            "paints":{"9":{"spec":{"type":"linear","stops":[[0,"#ff0000"],[1,"#0000ff"]],
            "anim":{"kind":"slide","speed":2}}}},
            "badges":{"set":{"m2":{"urls":{"2x":"https://example.com/m2.png"}}}}}
            """
        case ("roster", "since=one"):
            json = #"{"since":"one","version":"two","changes":[{"login":"tester","user":null}]}"#
        case ("effects", nil):
            json = """
            {"effects":[{"code":"+wide","provider":"plus","position":"before","applies_to":"third_party",
            "case_sensitive":false,"requires":"plus_subscriber","effect":"grow_x"}]}
            """
        default:
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        client?.urlProtocol(
            self,
            didReceive: HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!,
            cacheStoragePolicy: .notAllowed
        )
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@MainActor
extension ChatterinoPlusSuite {
    @Test
    func subscriberOptionsAndRemoval() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [ChatterinoApiFixture.self]
        let client = ChatterinoPlus(session: URLSession(configuration: config))
        var id = 0
        let post = ChatPost(id: 1, messageId: nil, displayName: "Tester", user: "tester", userId: "1",
                            userColor: .init(red: 0, green: 0, blue: 0), userBadges: [],
                            segments: makeEmotes(["Wave"]).createSegments(text: "+wide Wave", id: &id),
                            timestamp: "", timestampTime: .now, isAction: false, isSubscriber: false,
                            bits: nil, highlight: nil, live: true, filter: nil, platform: .twitch,
                            sourceChannelIcon: nil, state: ChatPostState())
        try await client.refresh {}
        var options = ChatterinoOptions()
        #expect(client.appearance(post: post, options: options) == nil)
        options.enabled = true
        let all = try #require(client.appearance(post: post, options: options))
        #expect(all.badge?.lastPathComponent == "m2.png")
        #expect(all.paint?.stops?.count == 2)
        #expect(all.animations)
        #expect(all.segments?.first?.chatterinoEffects == [.growX])
        options.effects = false
        options.animations = false
        let still = try #require(client.appearance(post: post, options: options))
        #expect(still.badge == all.badge && still.paint == all.paint)
        #expect(!still.animations && still.segments == nil)
        options.badges = false
        #expect(client.appearance(post: post, options: options)?.badge == nil)
        #expect(client.appearance(post: post, options: options)?.paint != nil)
        options.paints = false
        #expect(client.appearance(post: post, options: options)?.paint == nil)
        try await client.refresh {}
        #expect(client.appearance(post: post, options: options) == nil)
    }
}
