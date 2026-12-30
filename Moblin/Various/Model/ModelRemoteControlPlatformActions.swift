import Foundation

extension Model {
    func remoteControlPlatformAction(
        platform: RemoteControlPlatform,
        action: RemoteControlPlatformAction,
        onCompleted: @escaping (RemoteControlPlatformActionResult) -> Void
    ) {
        let onComplete: (OperationResult) -> Void = {
            onCompleted(RemoteControlPlatformActionResult(response: $0))
        }
        switch platform {
        case .twitch:
            guard stream.twitchLoggedIn else {
                onCompleted(.notLoggedIn)
                return
            }
            performTwitchAction(action: action, onComplete: onComplete)
        case .kick:
            guard stream.kickLoggedIn else {
                onCompleted(.notLoggedIn)
                return
            }
            performKickAction(action: action, onComplete: onComplete)
        }
    }

    private func performTwitchAction(action: RemoteControlPlatformAction,
                                     onComplete: @escaping (OperationResult) -> Void)
    {
        switch action {
        case let .createPoll(title: title, options: options, duration: duration):
            createTwitchPoll(title: title.trim(),
                             choices: options.map { $0.trim() },
                             duration: duration,
                             onComplete: onComplete)
        case let .createPrediction(title: title, options: options, duration: duration):
            createTwitchPrediction(title: title.trim(),
                                   outcomes: options.map { $0.trim() },
                                   predictionWindow: duration,
                                   onComplete: onComplete)
        case let .raid(channel: channel):
            createTwitchApi(stream: stream).getUserByLogin(login: channel) { user in
                guard let user else {
                    onComplete(.error)
                    return
                }
                self.startRaidTwitchChannel(channelId: user.id, onComplete: onComplete)
            }
        case let .runCommercial(duration: duration):
            startAds(seconds: duration, onComplete: onComplete)
        case let .sendAnnouncement(message: message, color: color):
            sendTwitchAnnouncement(message: message.trim(), color: color, onComplete: onComplete)
        case let .setSlowMode(duration: duration):
            setTwitchSlowMode(enabled: duration != nil, duration: duration, onComplete: onComplete)
        case let .setFollowersOnly(duration: duration):
            setTwitchFollowersMode(enabled: duration != nil,
                                   duration: (duration ?? 0) / 60,
                                   onComplete: onComplete)
        case let .setSubscribersOnly(on: on):
            setTwitchSubscribersOnlyMode(enabled: on, onComplete: onComplete)
        case let .setEmotesOnly(on: on):
            setTwitchEmoteOnlyMode(enabled: on, onComplete: onComplete)
        case .setShowViewCount:
            onComplete(.error)
        case let .ban(user: user, reason: reason):
            banTwitchUser(user: user, duration: nil, reason: reason, onComplete: onComplete)
        case let .timeout(user: user, duration: duration):
            banTwitchUser(user: user, duration: duration, reason: nil, onComplete: onComplete)
        case let .unban(user: user):
            unbanTwitchUser(user: user, onComplete: onComplete)
        case let .mod(user: user):
            modTwitchUser(user: user, onComplete: onComplete)
        case let .unmod(user: user):
            unmodTwitchUser(user: user, onComplete: onComplete)
        case let .vip(user: user):
            vipTwitchUser(user: user, onComplete: onComplete)
        case let .unvip(user: user):
            unvipTwitchUser(user: user, onComplete: onComplete)
        }
    }

    private func performKickAction(action: RemoteControlPlatformAction,
                                   onComplete: @escaping (OperationResult) -> Void)
    {
        switch action {
        case let .createPoll(title: title, options: options, duration: duration):
            createKickPoll(title: title.trim(),
                           options: options.map { $0.trim() },
                           duration: duration,
                           resultDisplayDuration: 15,
                           onComplete: onComplete)
        case let .createPrediction(title: title, options: options, duration: duration):
            createKickPrediction(title: title.trim(),
                                 outcomes: options.map { $0.trim() },
                                 duration: duration,
                                 onComplete: onComplete)
        case let .raid(channel: channel):
            hostKickChannel(channel: channel, onComplete: onComplete)
        case .runCommercial, .sendAnnouncement:
            onComplete(.error)
        case let .setSlowMode(duration: duration):
            if let duration {
                enableKickSlowMode(messageInterval: duration, onComplete: onComplete)
            } else {
                disableKickSlowMode(onComplete: onComplete)
            }
        case let .setFollowersOnly(duration: duration):
            if let duration {
                enableKickFollowersMode(followingMinDuration: duration / 60, onComplete: onComplete)
            } else {
                disableKickFollowersMode(onComplete: onComplete)
            }
        case let .setSubscribersOnly(on: on):
            setKickSubscribersOnlyMode(enabled: on, onComplete: onComplete)
        case let .setEmotesOnly(on: on):
            setKickEmoteOnlyMode(enabled: on, onComplete: onComplete)
        case let .setShowViewCount(on: on):
            setKickShowViewCount(enabled: on, onComplete: onComplete)
        case let .ban(user: user, reason: reason):
            banKickUser(user: user, duration: nil, reason: reason, onComplete: onComplete)
        case let .timeout(user: user, duration: duration):
            banKickUser(user: user, duration: duration, onComplete: onComplete)
        case let .unban(user: user):
            unbanKickUser(user: user, onComplete: onComplete)
        case let .mod(user: user):
            modKickUser(user: user, onComplete: onComplete)
        case let .unmod(user: user):
            unmodKickUser(user: user, onComplete: onComplete)
        case let .vip(user: user):
            vipKickUser(user: user, onComplete: onComplete)
        case let .unvip(user: user):
            unvipKickUser(user: user, onComplete: onComplete)
        }
    }
}
