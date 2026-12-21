import Foundation
import SwiftUI

extension Model {
    func updateViewersKick() -> StreamingPlatformStatus {
        if let platformStatus = kickPlatformStatus?.platformStatus {
            StreamingPlatformStatus(platform: .kick, status: platformStatus)
        } else {
            StreamingPlatformStatus(platform: .kick, status: .unknown)
        }
    }

    func kickLogin(stream: SettingsStream, onComplete: (() -> Void)? = nil) {
        kickAuthOnComplete = { accessToken in
            storeKickAccessTokenInKeychain(streamId: stream.id, accessToken: accessToken)
            stream.kickLoggedIn = true
            stream.kickWantsToBeLoggedIn = true
            stream.kickNotLoggedInCount = 0
            stream.kickAccessToken = accessToken
            self.createStreamWizard.showKickAuth = false
            self.createKickApi(stream: stream).getUser { userData in
                guard let userData else {
                    onComplete?()
                    return
                }
                stream.kickChannelName = userData.username
                getKickChannelInfo(channelName: userData.username) { channelInfo in
                    if let channelInfo {
                        stream.kickChannelId = String(channelInfo.chatroom.id)
                        stream.kickSlug = channelInfo.slug
                        stream.kickChatroomChannelId = String(channelInfo.chatroom.channel_id)
                    }
                    if stream.enabled {
                        self.kickAccessTokenUpdated()
                    }
                    onComplete?()
                }
            }
        }
    }

    func kickLogout(stream: SettingsStream) {
        stream.kickAccessToken = ""
        removeKickAccessTokenInKeychain(streamId: stream.id)
        stream.kickLoggedIn = false
        stream.kickWantsToBeLoggedIn = false
        stream.kickChannelName = ""
        stream.kickChannelId = nil
        stream.kickSlug = nil
        stream.kickChatroomChannelId = nil
        if stream.enabled {
            kickAccessTokenUpdated()
        }
    }

    func isKickPusherConfigured() -> Bool {
        database.chat.enabled && stream.kickChannelName != ""
    }

    func isKickPusherConnected() -> Bool {
        kickPusher?.isConnected() ?? false
    }

    func hasKickPusherEmotes() -> Bool {
        kickPusher?.hasEmotes() ?? false
    }

    func isKickViewersConfigured() -> Bool {
        stream.kickChannelName != ""
    }

    func reloadKickViewers() {
        kickPlatformStatus?.stop()
        if isKickViewersConfigured() {
            kickPlatformStatus = KickPlatformStatus()
            kickPlatformStatus!.start(channelName: stream.kickChannelName)
        }
    }

    func reloadKickPusher() {
        kickPusher?.stop()
        kickPusher = nil
        setTextToSpeechStreamerMentions()
        if isKickPusherConfigured(),
           !isRemoteControlChatAndEvents(platform: .kick),
           let channelId = stream.kickChannelId,
           let chatroomChannelId = stream.kickChatroomChannelId
        {
            kickPusher = KickPusher(
                delegate: self,
                channelName: stream.kickChannelName,
                channelId: channelId,
                chatroomChannelId: chatroomChannelId,
                settings: stream.chat
            )
            kickPusher!.start()
        }
        updateChatMoreThanOneChatConfigured()
    }

    func kickChannelNameUpdated() {
        reloadViewers()
        reloadKickPusher()
        reloadKickViewers()
        resetChat()
    }

    func kickAccessTokenUpdated() {
        reloadViewers()
        reloadKickPusher()
        reloadKickViewers()
        resetChat()
    }

    func updateKickChannelInfoIfNeeded() {
        guard !stream.kickChannelName.isEmpty,
              stream.kickChannelId == nil || stream.kickSlug == nil || stream.kickChatroomChannelId == nil
        else {
            return
        }
        getKickChannelInfo(channelName: stream.kickChannelName) { channelInfo in
            if let channelInfo {
                self.stream.kickChannelId = String(channelInfo.chatroom.id)
                self.stream.kickSlug = channelInfo.slug
                self.stream.kickChatroomChannelId = String(channelInfo.chatroom.channel_id)
            }
            self.kickChannelNameUpdated()
        }
    }

    func makeNotLoggedInToKickToastIfNeeded() {
        guard stream.kickWantsToBeLoggedIn, !stream.kickLoggedIn else {
            return
        }
        stream.kickNotLoggedInCount += 1
        if stream.kickNotLoggedInCount >= maxNotLoggedInToastCount {
            stream.kickWantsToBeLoggedIn = false
        }
        makeNotLoggedInToToast(platform: .kick)
    }

    func sendKickChatMessage(message: String) {
        createKickApi(stream: stream).sendMessage(message: message)
    }

    func banKickUser(user: String,
                     duration: Int? = nil,
                     reason: String? = nil,
                     onComplete: @escaping (OperationResult) -> Void)
    {
        createKickApi(stream: stream).banUser(
            user: user,
            duration: duration,
            reason: reason,
            onComplete: onComplete
        )
    }

    func unbanKickUser(user: String, onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).unbanUser(user: user, onComplete: onComplete)
    }

    func modKickUser(user: String, onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).addModerator(user: user, onComplete: onComplete)
    }

    func unmodKickUser(user: String, onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).removeModerator(user: user, onComplete: onComplete)
    }

    func vipKickUser(user: String, onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).addVip(user: user, onComplete: onComplete)
    }

    func unvipKickUser(user: String, onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).removeVip(user: user, onComplete: onComplete)
    }

    func hostKickChannel(channel: String, onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).hostChannel(channel: channel, onComplete: onComplete)
    }

    func searchKickChannels(query: String, onComplete: @escaping ([KickLiveSearchChannel]?) -> Void) {
        kickSearchChannelsTimer.startSingleShot(timeout: 0.5) {
            self.createKickApi(stream: self.stream).searchLiveChannels(query: query, onComplete: onComplete)
        }
    }

    func enableKickSlowMode(messageInterval: Int, onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).enableSlowMode(messageInterval: messageInterval, onComplete: onComplete)
    }

    func disableKickSlowMode(onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).disableSlowMode(onComplete: onComplete)
    }

    func enableKickFollowersMode(followingMinDuration: Int, onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).enableFollowersMode(
            minimumDuration: followingMinDuration,
            onComplete: onComplete
        )
    }

    func disableKickFollowersMode(onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).disableFollowersMode(onComplete: onComplete)
    }

    func setKickEmoteOnlyMode(enabled: Bool, onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).setEmoteOnlyMode(enabled: enabled, onComplete: onComplete)
    }

    func setKickSubscribersOnlyMode(enabled: Bool, onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).setSubscribersOnlyMode(enabled: enabled, onComplete: onComplete)
    }

    func setKickShowViewCount(enabled: Bool, onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).setShowViewCount(
            channelId: stream.kickChatroomChannelId ?? "",
            enabled: enabled,
            onComplete: onComplete
        )
    }

    func createKickPoll(title: String,
                        options: [String],
                        duration: Int,
                        resultDisplayDuration: Int,
                        onComplete: @escaping (OperationResult) -> Void)
    {
        createKickApi(stream: stream).createPoll(
            title: title,
            options: options,
            duration: duration,
            resultDisplayDuration: resultDisplayDuration,
            onComplete: onComplete
        )
    }

    func deleteKickPoll(onComplete: @escaping (OperationResult) -> Void) {
        createKickApi(stream: stream).deletePoll {
            onComplete($0)
        }
    }

    func createKickPrediction(title: String,
                              outcomes: [String],
                              duration: Int,
                              onComplete: @escaping (OperationResult) -> Void)
    {
        createKickApi(stream: stream).createPrediction(title: title,
                                                       outcomes: outcomes,
                                                       duration: duration,
                                                       onComplete: onComplete)
    }

    func deleteKickMessage(messageId: String) {
        createKickApi(stream: stream).deleteMessage(messageId: messageId)
    }

    func getKickStreamInfo(
        stream: SettingsStream,
        onComplete: @escaping (NetworkResponse<KickStreamInfo>) -> Void
    ) {
        createKickApi(stream: stream).getStreamInfo(onComplete: onComplete)
    }

    func setKickStreamTitle(
        stream: SettingsStream,
        title: String,
        onComplete: @escaping (OperationResult) -> Void
    ) {
        createKickApi(stream: stream).setStreamTitle(title: title, onComplete: onComplete)
    }

    func searchKickCategories(
        stream: SettingsStream,
        query: String,
        onComplete: @escaping ([KickCategory]?) -> Void
    ) {
        kickSearchCategoriesTimer.startSingleShot(timeout: 0.5) {
            self.createKickApi(stream: stream).searchCategories(query: query) { categories in
                guard let categories else {
                    onComplete(nil)
                    return
                }
                onComplete(sortedBySearchPrefix(categories, searchText: query) { $0.name })
            }
        }
    }

    func fetchKickCategories(
        stream: SettingsStream,
        query: String,
        onComplete: @escaping ([KickCategory]?) -> Void
    ) {
        createKickApi(stream: stream).searchCategories(query: query, onComplete: onComplete)
    }

    func setKickStreamCategory(stream: SettingsStream, categoryId: Int) {
        createKickApi(stream: stream).setStreamCategory(categoryId: categoryId) {
            if !$0.isSuccessful() {
                self.makeErrorToast(title: "Failed to set stream category")
            }
        }
    }

    func getKickChatterInfo(user: String, onComplete: @escaping (ChatterInfo?) -> Void) {
        createKickApi(stream: stream).getChatterInfo(user: user) { chatterInfo in
            guard let chatterInfo else {
                onComplete(nil)
                return
            }
            getKickChannelInfo(channelName: user) { channelInfo in
                let accountCreated = channelInfo?.chatroom.created_at
                let bio = channelInfo?.user?.bio
                let followers = channelInfo?.followersCount
                onComplete(chatterInfo.toChatterInfo(
                    accountCreated: accountCreated,
                    bio: bio,
                    followers: followers
                ))
            }
        }
    }

    func createKickApi(stream: SettingsStream) -> KickApi {
        let kickApi = KickApi(channelId: stream.kickChannelId ?? "",
                              slug: stream.kickSlug ?? "",
                              accessToken: stream.kickAccessToken)
        kickApi.onUnauthorized = { [weak self] in
            self?.kickApiUnauthorized(stream: stream)
        }
        return kickApi
    }

    private func kickApiUnauthorized(stream: SettingsStream) {
        guard stream.kickLoggedIn else {
            return
        }
        stream.kickLoggedIn = false
        makeNotLoggedInToToast(platform: .kick)
    }

    private func appendKickChatAlertMessage(
        user: String,
        text: String,
        title: String,
        color: Color,
        image: String,
        kind: ChatHighlightKind
    ) {
        var id = 0
        appendChatMessage(platform: .kick,
                          messageId: nil,
                          displayName: user,
                          user: user,
                          userId: nil,
                          userColor: nil,
                          userBadges: [],
                          segments: makeChatPostTextSegments(text: text, id: &id),
                          timestamp: statusOther.digitalClock,
                          timestampTime: .now,
                          isAction: false,
                          isSubscriber: false,
                          isModerator: false,
                          isOwner: false,
                          bits: nil,
                          highlight: .init(
                              kind: kind,
                              barColor: color,
                              image: image,
                              titleSegments: [ChatPostSegment(id: 0, text: title)]
                          ),
                          live: true)
    }
}

extension Model: KickPusherDelegate {
    func kickPusherMakeErrorToast(title: String, subTitle: String?) {
        makeErrorToast(title: title, subTitle: subTitle)
    }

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
    ) {
        appendChatMessage(platform: .kick,
                          messageId: messageId,
                          displayName: user,
                          user: user,
                          userId: userId,
                          userColor: userColor,
                          userBadges: userBadges,
                          segments: segments,
                          timestamp: statusOther.digitalClock,
                          timestampTime: .now,
                          isAction: false,
                          isSubscriber: isSubscriber,
                          isModerator: isModerator,
                          isOwner: false,
                          bits: nil,
                          highlight: highlight,
                          live: true)
    }

    func kickPusherDeleteMessage(messageId: String) {
        deleteChatMessage(messageId: messageId)
    }

    func kickPusherDeleteUser(userId: String) {
        deleteChatUser(userId: userId)
    }

    func kickPusherSubscription(event: KickPusherSubscriptionEvent) {
        let text = String(localized: "just subscribed! They've been subscribed for \(event.months) months!")
        if stream.kickToastAlerts.subscriptions {
            makeToast(title: "🎉 \(event.username) \(text)")
        }
        if stream.kickChatAlerts.subscriptions {
            appendKickChatAlertMessage(
                user: event.username,
                text: text,
                title: String(localized: "New subscriber"),
                color: .cyan,
                image: "party.popper",
                kind: .other
            )
        }
        playAlert(alert: .kickSubscription(event: event))
        printEventCatPrinters(event: .kickSubscription, username: event.username, message: text)
        macrosEventOccurred(MacroEvent(event: .kickSubscription, amount: event.months))
        latestSubscriber = event.username
    }

    func kickPusherGiftedSubscription(event: KickPusherGiftedSubscriptionsEvent) {
        let user = event.gifter_username
        let text =
            String(localized: """
            just gifted \(event.gifted_usernames.count) subscription(s)! \
            They've gifted \(event.gifter_total) in total!
            """)
        if stream.kickToastAlerts.giftedSubscriptions {
            makeToast(title: "🎁 \(user) \(text)")
        }
        if stream.kickChatAlerts.giftedSubscriptions {
            appendKickChatAlertMessage(
                user: user,
                text: text,
                title: String(localized: "Gift subscriptions"),
                color: .cyan,
                image: "gift",
                kind: .other
            )
        }
        playAlert(alert: .kickGiftedSubscriptions(event: event))
        printEventCatPrinters(event: .kickGiftedSubscriptions, username: user, message: text)
        macrosEventOccurred(MacroEvent(event: .kickGiftSubscriptions, amount: event.gifted_usernames.count))
        latestSubscriber = user
    }

    func kickPusherRewardRedeemed(event: KickPusherRewardRedeemedEvent) {
        let user = event.username
        let baseText = String(localized: "redeemed \(event.reward_title)")
        let text = event.user_input.isEmpty ? baseText : "\(baseText): \(event.user_input)"
        if stream.kickToastAlerts.rewards {
            makeToast(title: "🎁 \(user) \(text)")
        }
        if stream.kickChatAlerts.rewards {
            appendKickChatAlertMessage(
                user: user,
                text: text,
                title: String(localized: "Reward Redeemed"),
                color: .green,
                image: "medal.star",
                kind: .other
            )
        }
        playAlert(alert: .kickReward(event: event))
        printEventCatPrinters(event: .kickReward, username: user, message: text)
        macrosEventOccurred(MacroEvent(event: .kickReward, text: event.reward_title))
    }

    func kickPusherStreamHost(event: KickPusherStreamHostEvent) {
        let user = event.host_username
        let text = String(localized: "is now hosting with \(event.number_viewers) viewers!")
        if stream.kickToastAlerts.hosts {
            makeToast(title: "📺 \(user) \(text)")
        }
        if stream.kickChatAlerts.hosts {
            appendKickChatAlertMessage(
                user: user,
                text: text,
                title: String(localized: "Host"),
                color: .orange,
                image: "person.3",
                kind: .other
            )
        }
        playAlert(alert: .kickHost(event: event))
        printEventCatPrinters(event: .kickHost, username: user, message: text)
        macrosEventOccurred(MacroEvent(event: .kickRaid, amount: event.number_viewers))
    }

    func kickPusherUserBanned(event: KickPusherUserBannedEvent) {
        let text: String
        let title: String
        if event.permanent {
            text = String(localized: "was banned from chat!")
            title = String(localized: "User banned")
        } else {
            text = String(localized: "was timed out from chat!")
            title = String(localized: "User timed out")
        }
        if stream.kickChatAlerts.bans {
            appendKickChatAlertMessage(
                user: event.user.username,
                text: text,
                title: title,
                color: .red,
                image: "nosign",
                kind: .other
            )
        }
    }

    func kickPusherKicksGifted(event: KickPusherKicksGiftedEvent) {
        let user = event.sender.username
        let amount = countFormatter.format(event.gift.amount)
        let text = String(localized: "sent \(event.gift.name) 💎 \(amount)")
        let giftMessage = event.message ?? ""
        let message = giftMessage.isEmpty ? text : "\(text) \(giftMessage)"
        if stream.kickToastAlerts.isKicksEnabled(amount: event.gift.amount) {
            makeToast(title: "\(user) \(message)")
        }
        if stream.kickChatAlerts.isKicksEnabled(amount: event.gift.amount) {
            appendKickChatAlertMessage(
                user: user,
                text: message,
                title: String(localized: "Kicks"),
                color: .green,
                image: "suit.diamond",
                kind: .other
            )
        }
        playAlert(alert: .kickKicks(event: event))
        printEventCatPrinters(event: .kickKicks(amount: event.gift.amount), username: user, message: message)
        macrosEventOccurred(MacroEvent(event: .kickKicks, amount: event.gift.amount))
    }
}
