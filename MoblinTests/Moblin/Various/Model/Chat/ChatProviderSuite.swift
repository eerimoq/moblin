@testable import Moblin
import Testing

struct SenderPost {
    let user: String?
    var hasDisplayName = true
    var deleted = false
}

struct RecentSenderNamesCase: CustomTestStringConvertible {
    let name: String
    let posts: [SenderPost]
    var pendingPosts: [SenderPost] = []
    let names: [String]

    var testDescription: String {
        name
    }
}

@MainActor
struct ChatProviderSuite {
    private func makePost(id: Int) -> ChatPost {
        ChatPost(
            id: id,
            messageId: nil,
            displayName: "user",
            user: "user",
            userColor: .init(red: 0, green: 0, blue: 0),
            userBadges: [],
            segments: [],
            timestamp: "",
            timestampTime: .now,
            isAction: false,
            isSubscriber: false,
            bits: nil,
            highlight: nil,
            live: true,
            filter: nil,
            platform: nil,
            sourceChannelIcon: nil,
            isFromOtherChannel: false,
            state: ChatPostState()
        )
    }

    @Test
    func oldestPostFirst() {
        let chat = ChatProvider()
        for id in 0 ..< 3 {
            chat.appendMessage(post: makePost(id: id))
        }
        chat.update()
        #expect(chat.posts.map(\.id) == [0, 1, 2])
    }

    @Test
    func dropsOldestWhenFull() {
        let chat = ChatProvider()
        for id in 0 ..< maximumNumberOfChatMessages + 10 {
            chat.appendMessage(post: makePost(id: id))
        }
        chat.update()
        #expect(chat.posts.count == maximumNumberOfChatMessages)
        #expect(chat.posts.first?.id == 10)
        #expect(chat.posts.last?.id == maximumNumberOfChatMessages + 9)
    }

    @Test
    func pausedKeepsPostsUntilEndReached() {
        let chat = ChatProvider()
        chat.appendMessage(post: makePost(id: 0))
        chat.update()
        chat.pause()
        chat.appendMessage(post: makePost(id: 1))
        chat.appendMessage(post: makePost(id: 2))
        chat.update()
        #expect(chat.paused)
        #expect(chat.pausedPostsCount == 2)
        #expect(chat.posts.map(\.id) == [0])
        chat.endReachedWhenPaused()
        #expect(!chat.paused)
        #expect(chat.posts.map(\.id) == [0, 1, 2])
    }

    @Test
    func pausedDropsOldestWhenFull() {
        let chat = ChatProvider()
        chat.pause()
        let count = 2 * maximumNumberOfChatMessages + 10
        for id in 0 ..< count {
            chat.appendMessage(post: makePost(id: id))
        }
        chat.update()
        #expect(chat.pausedPostsCount == 2 * maximumNumberOfChatMessages)
        chat.endReachedWhenPaused()
        #expect(chat.posts.count == maximumNumberOfChatMessages)
        #expect(chat.posts.first?.id == count - maximumNumberOfChatMessages)
        #expect(chat.posts.last?.id == count - 1)
    }

    private func makeSenderPost(_ senderPost: SenderPost) -> ChatPost {
        let post = ChatPost(
            id: 0,
            messageId: nil,
            displayName: senderPost.hasDisplayName ? senderPost.user?.uppercased() : nil,
            user: senderPost.user,
            userColor: .init(red: 0, green: 0, blue: 0),
            userBadges: [],
            segments: [],
            timestamp: "",
            timestampTime: .now,
            isAction: false,
            isSubscriber: false,
            bits: nil,
            highlight: nil,
            live: true,
            filter: nil,
            platform: nil,
            sourceChannelIcon: nil,
            isFromOtherChannel: false,
            state: ChatPostState()
        )
        post.state.deleted = senderPost.deleted
        return post
    }

    private func makeChat(_ testCase: RecentSenderNamesCase) -> ChatProvider {
        let chat = ChatProvider()
        for post in testCase.posts {
            chat.appendMessage(post: makeSenderPost(post))
        }
        chat.update()
        for post in testCase.pendingPosts {
            chat.appendMessage(post: makeSenderPost(post))
        }
        return chat
    }

    @Test(arguments: [
        RecentSenderNamesCase(name: "no chat", posts: [], names: []),
        RecentSenderNamesCase(name: "newest first",
                              posts: [SenderPost(user: "a"), SenderPost(user: "b"), SenderPost(user: "c")],
                              names: ["C", "B", "A"]),
        RecentSenderNamesCase(name: "duplicates removed",
                              posts: [SenderPost(user: "a"), SenderPost(user: "b"), SenderPost(user: "a")],
                              names: ["A", "B"]),
        RecentSenderNamesCase(name: "deleted skipped",
                              posts: [SenderPost(user: "a"), SenderPost(user: "b", deleted: true)],
                              names: ["A"]),
        RecentSenderNamesCase(name: "without user skipped",
                              posts: [SenderPost(user: "a"), SenderPost(user: nil)],
                              names: ["A"]),
        RecentSenderNamesCase(name: "without display name skipped",
                              posts: [SenderPost(user: "a"), SenderPost(user: "b", hasDisplayName: false)],
                              names: ["A"]),
        RecentSenderNamesCase(name: "pending posts skipped",
                              posts: [SenderPost(user: "a")],
                              pendingPosts: [SenderPost(user: "b")],
                              names: ["A"]),
        RecentSenderNamesCase(name: "at most 10",
                              posts: (0 ..< 15).map { SenderPost(user: "u\($0)") },
                              names: (5 ..< 15).reversed().map { "U\($0)" }),
    ])
    func recentSenderNames(testCase: RecentSenderNamesCase) {
        let chat = makeChat(testCase)
        #expect(chat.recentSenderNames(maximum: 10) == testCase.names)
    }
}
