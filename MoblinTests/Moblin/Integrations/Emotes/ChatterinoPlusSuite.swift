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
        settings.chatterinoPlus = true
        let encoded = try JSONEncoder().encode(settings.clone())
        let loaded = try JSONDecoder().decode(SettingsStreamChat.self, from: encoded)
        #expect(loaded.chatterinoPlus == true)
    }

    @MainActor
    @Test
    func migratesTestBuildAppearanceOnce() throws {
        let data = Data("""
        {"streams":[{"enabled":true,"chat":{"chatterinoPlus":{"enabled":true,"badges":true,
        "animations":false,"effects":false,"paints":true}}}],"chat":{"animatedEmotes":true},
        "widgets":[{"type":"Chat","chat":{"animatedEmotes":true}}]}
        """.utf8)
        let db = try JSONDecoder().decode(Database.self, from: data)
        #expect(db.streams.first?.chat.chatterinoPlus == true)
        #expect(db.chat.usernamePaints && !db.chat.emoteEffects && !db.chat.animatedEmotes)
        let widget = try #require(db.widgets.first?.chat)
        #expect(widget.usernamePaints && !widget.emoteEffects && !widget.animatedEmotes)
        widget.animatedEmotes = true
        db.chat.usernamePaints = false
        let saved = try JSONDecoder().decode(Database.self, from: JSONEncoder().encode(db))
        #expect(!saved.chat.usernamePaints && !saved.chat.animatedEmotes)
        #expect(saved.widgets.first?.chat.animatedEmotes == true)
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
        #expect(client.appearance(post: post, enabled: false) == nil)
        let all = try #require(client.appearance(post: post, enabled: true))
        #expect(all.badge?.lastPathComponent == "m2.png")
        #expect(all.paint?.stops?.count == 2)
        #expect(all.segments?.first?.chatterinoEffects == [.growX])
        var decorated = post
        decorated.chatterino = all
        let staticLine = ChatLineStyle(fontSize: 16, animatedEmotes: false)
            .makeContent(post: decorated, platform: false, deleted: false)
        for item in staticLine.items {
            switch item {
            case let .text(_, style): #expect(!style.motion)
            case let .image(image): #expect(!image.motion)
            }
        }
        let animatedLine = ChatLineStyle(fontSize: 16, badges: true, animatedEmotes: true)
            .makeContent(post: decorated, platform: false, deleted: false)
        #expect(animatedLine.items
            .contains {
                if case let .text(_, style) = $0 {
                    return style.paint != nil && style.motion
                }; return false
            })
        #expect(animatedLine.items
            .contains {
                if case let .image(image) = $0 {
                    return image.effects == [.growX] && image.motion
                }; return false
            })
        let plainLine = ChatLineStyle(fontSize: 16, badges: false, usernamePaints: false, emoteEffects: false)
            .makeContent(post: decorated, platform: false, deleted: false)
        #expect(plainLine.items
            .contains {
                if case let .text(text, _) = $0 {
                    return text == "+wide "
                }; return false
            })
        for item in plainLine.items {
            switch item {
            case let .text(_, style): #expect(style.paint == nil)
            case let .image(image):
                #expect(image.effects.isEmpty)
                #expect(try image.source != .url(#require(all.badge)))
            }
        }
        try await client.refresh {}
        #expect(client.appearance(post: post, enabled: true) == nil)
    }
}
