import SwiftUI

struct ChatMessageEmote: Identifiable {
    let id = UUID()
    let url: URL
    var stillUrl: URL?
    let range: ClosedRange<Int>
    var isGif = false
}

struct ChatPostEmote: Codable {
    let moving: URL?
    let still: URL?
    var name: String?

    func url(animated: Bool) -> URL? {
        if animated {
            moving ?? still
        } else {
            still ?? moving
        }
    }
}

struct ChatPostSegment: Identifiable, Codable {
    let id: Int
    var text: String?
    var url: ChatPostEmote?
    var bigGifUrl: ChatPostEmote?
    var thirdPartyEmote: Bool?
    var chatterinoEffects: [ChatterinoEffect]?
}

func makeChatPostTextSegments(text: String) -> [ChatPostSegment] {
    var id = 0
    return makeChatPostTextSegments(text: text, id: &id)
}

func makeChatPostTextSegments(text: String, id: inout Int) -> [ChatPostSegment] {
    var segments: [ChatPostSegment] = []
    for word in text.components(separatedBy: .whitespacesAndNewlines) where !word.isEmpty {
        segments.append(ChatPostSegment(id: id, text: "\(word) "))
        id += 1
    }
    return segments
}

enum ChatHighlightKind: Codable {
    case other
    case redemption
    case firstMessage
    case newFollower
    case reply
    case moderator
    case remoteControlAssistant
    case gigantifiedEmote
    case macroNotification
}

struct ChatHighlight {
    let kind: ChatHighlightKind
    let barColor: Color
    let image: String
    let titleSegments: [ChatPostSegment]?

    static func makeReply(user: String, segments: [ChatPostSegment]) -> ChatHighlight {
        let prefixText = String(localized: "Replying to \(user):")
        var id = 0
        var replySegments = makeChatPostTextSegments(text: prefixText, id: &id)
        var totalLength = prefixText.count
        for segment in segments {
            let textLength = segment.text?.count ?? 0
            let emoteLength = segment.url != nil ? 3 : 0
            let segmentLength = textLength + emoteLength
            if totalLength + segmentLength > 65 {
                let remainingLength = 65 - totalLength
                let truncatedText = if remainingLength > 3, let text = segment.text {
                    String(text.prefix(remainingLength - 3)) + "..."
                } else {
                    "..."
                }
                replySegments.append(ChatPostSegment(id: id, text: truncatedText))
                break
            }
            totalLength += segmentLength
            replySegments.append(ChatPostSegment(id: id, text: segment.text, url: segment.url))
            id += 1
        }
        return ChatHighlight(kind: .reply,
                             barColor: .clear,
                             image: "arrowshape.turn.up.left",
                             titleSegments: replySegments)
    }

    static func makeAnnouncement() -> ChatHighlight {
        ChatHighlight(
            kind: .other,
            barColor: .green,
            image: "horn.blast",
            titleSegments: makeChatPostTextSegments(text: String(localized: "Announcement"))
        )
    }

    static func makeFirstMessage() -> ChatHighlight {
        ChatHighlight(
            kind: .firstMessage,
            barColor: .yellow,
            image: "bubble.left",
            titleSegments: makeChatPostTextSegments(text: String(localized: "First time chatter"))
        )
    }

    static func makePaidMessage() -> ChatHighlight {
        ChatHighlight(
            kind: .other,
            barColor: .orange,
            image: "message",
            titleSegments: makeChatPostTextSegments(text: String(localized: "Super Chat"))
        )
    }

    static func makePaidSticker() -> ChatHighlight {
        ChatHighlight(
            kind: .other,
            barColor: .green,
            image: "doc.plaintext",
            titleSegments: makeChatPostTextSegments(text: String(localized: "Super Sticker"))
        )
    }

    static func makeMember() -> ChatHighlight {
        ChatHighlight(kind: .other,
                      barColor: .blue,
                      image: "medal",
                      titleSegments: makeChatPostTextSegments(text: String(localized: "Member")))
    }

    static func makeGiftedMemberships() -> ChatHighlight {
        ChatHighlight(
            kind: .other,
            barColor: .blue,
            image: "gift",
            titleSegments: makeChatPostTextSegments(text: String(localized: "Gifted Memberships"))
        )
    }

    static func makeJewels() -> ChatHighlight {
        ChatHighlight(
            kind: .other,
            barColor: .blue,
            image: "diamond",
            titleSegments: makeChatPostTextSegments(text: String(localized: "Jewels"))
        )
    }

    static func makeGigantifiedEmote() -> ChatHighlight {
        ChatHighlight(
            kind: .gigantifiedEmote,
            barColor: .purple,
            image: "arrow.up.backward.and.arrow.down.forward.square",
            titleSegments: makeChatPostTextSegments(text: String(localized: "Gigantified emote"))
        )
    }

    static func makeModerator() -> ChatHighlight {
        ChatHighlight(
            kind: .moderator,
            barColor: .green,
            image: "",
            titleSegments: nil
        )
    }

    static func makeRemoteControlAssistant() -> ChatHighlight {
        ChatHighlight(
            kind: .remoteControlAssistant,
            barColor: .green,
            image: "person.wave.2",
            titleSegments: makeChatPostTextSegments(text: String(localized: "Remote control assistant"))
        )
    }

    static func makeMacroNotification() -> ChatHighlight {
        ChatHighlight(
            kind: .macroNotification,
            barColor: .cyan,
            image: "increase.indent",
            titleSegments: makeChatPostTextSegments(text: String(localized: "Notification"))
        )
    }

    func toWatchProtocol() -> WatchProtocolChatHighlight {
        let watchProtocolKind: WatchProtocolChatHighlightKind = switch kind {
        case .redemption:
            .redemption
        case .other:
            .other
        case .newFollower:
            .redemption
        case .firstMessage:
            .other
        case .reply:
            .reply
        case .moderator:
            .moderator
        case .remoteControlAssistant:
            .other
        case .gigantifiedEmote:
            .other
        case .macroNotification:
            .other
        }
        let barColor = barColor.toRgb() ?? .init(red: 0, green: 255, blue: 0)
        return WatchProtocolChatHighlight(
            kind: watchProtocolKind,
            barColor: .init(red: barColor.red, green: barColor.green, blue: barColor.blue),
            image: image,
            title: titleNoEmotes()
        )
    }

    func titleNoEmotes() -> String? {
        titleSegments?.compactMap(\.text).joined()
    }

    func messageColor(defaultColor: Color = .white) -> Color {
        if kind == .reply {
            .gray
        } else {
            defaultColor
        }
    }

    func isAlert() -> Bool {
        kind != .reply
    }
}

@MainActor
class ChatPostState: ObservableObject {
    @Published var deleted: Bool

    init() {
        deleted = false
    }
}

struct ChatPost: Identifiable, Equatable, @unchecked Sendable {
    static func == (lhs: ChatPost, rhs: ChatPost) -> Bool {
        lhs.id == rhs.id
    }

    var id: Int
    let messageId: String?
    let displayName: String?
    let user: String?
    var userId: String?
    let userColor: RgbColor
    let userBadges: [URL]
    let segments: [ChatPostSegment]
    let timestamp: String
    let timestampTime: ContinuousClock.Instant
    let isAction: Bool
    let isSubscriber: Bool
    let bits: String?
    let highlight: ChatHighlight?
    let live: Bool
    let filter: SettingsChatFilter?
    let platform: Platform?
    let sourceChannelIcon: URL?
    var displayBadges: [URL] {
        guard let badge = chatterino?.badge else { return userBadges }
        return userBadges + [badge]
    }

    var chatterino: ChatterinoAppearance?
    let state: ChatPostState

    func isRedemption() -> Bool {
        switch highlight?.kind {
        case .other:
            true
        case .redemption:
            true
        case .newFollower:
            true
        default:
            false
        }
    }

    func isBigGif() -> Bool {
        segments.first?.bigGifUrl != nil
    }

    func text(emoteNames: Bool = false) -> String {
        segments.compactMap { segment -> String? in
            if emoteNames, let name = (segment.url ?? segment.bigGifUrl)?.name {
                "\(name) "
            } else {
                segment.text
            }
        }
        .joined()
        .trim()
    }

    func displayName(nicknames: SettingsChatNicknames, displayStyle: SettingsChatDisplayStyle) -> String {
        guard let displayName, let user else {
            return String(localized: "Unknown")
        }
        if let nickname = nicknames.getNickname(user: user) {
            return "\(nickname) @\(user)"
        }
        switch displayStyle {
        case .internationalNameAndUsername:
            if displayName.compare(user, options: .caseInsensitive) == .orderedSame {
                return displayName
            } else {
                return "\(displayName) (\(user))"
            }
        case .internationalName:
            return displayName
        case .username:
            return user
        }
    }

    func shortDisplayName(nicknames: SettingsChatNicknames) -> String {
        guard let displayName, let user else {
            return String(localized: "Unknown")
        }
        if let nickname = nicknames.getNickname(user: user) {
            return nickname
        }
        return displayName
    }
}

extension ChatHighlight {
    init(remoteControl highlight: RemoteControlChatHighlight) {
        kind = highlight.kind
        barColor = highlight.barColor.color()
        image = highlight.image
        titleSegments = highlight.titleSegments
    }

    func toRemoteControl() -> RemoteControlChatHighlight {
        RemoteControlChatHighlight(kind: kind,
                                   barColor: barColor.toRgb() ?? .init(red: 0, green: 255, blue: 0),
                                   image: image,
                                   titleSegments: titleSegments)
    }
}
