import SwiftUI

private struct TwitchView: View {
    let model: Model
    @ObservedObject var stream: SettingsStream
    @Binding var title: String?
    @Binding var category: String?

    var body: some View {
        Section {
            if stream.twitchLoggedIn {
                TwitchStreamLiveSettingsView(model: model, stream: stream, title: $title, category: $category)
            }
        } header: {
            TwitchLogoAndNameView(channel: stream.twitchChannelName)
        }
    }
}

private struct KickView: View {
    let model: Model
    @ObservedObject var stream: SettingsStream
    @Binding var title: String?
    @Binding var category: String?

    var body: some View {
        Section {
            if stream.kickLoggedIn {
                KickStreamLiveSettingsView(model: model, stream: stream, title: $title, category: $category)
            }
        } header: {
            KickLogoAndNameView(channel: stream.kickChannelName)
        }
    }
}

private struct YouTubeView: View {
    let model: Model
    @ObservedObject var debug: SettingsDebug
    @ObservedObject var stream: SettingsStream

    var body: some View {
        Section {
            StreamYouTubeScheduleStreamView(model: model, stream: stream)
        } header: {
            YouTubeLogoAndNameView(handle: stream.youTubeHandle)
        }
    }
}

private struct SoopView: View {
    @ObservedObject var stream: SettingsStream

    var body: some View {
        Section {} header: {
            SoopLogoAndNameView(channel: stream.soopChannelName)
        }
    }
}

private struct GoLiveNotificationView: View {
    let model: Model
    @ObservedObject var stream: SettingsStream
    @State private var sending = false

    var body: some View {
        Section {
            if !stream.goLiveNotificationDiscordWebhookUrl.isEmpty {
                NavigationLink {
                    Form {
                        GoLiveNotificationDiscordTextSettingsView(stream: stream)
                    }
                    .navigationTitle("Discord")
                } label: {
                    DiscordLogoAndNameView()
                }
            }
            Button {
                sending = true
                model.sendGoLiveNotification {
                    sending = false
                }
            } label: {
                HCenter {
                    if sending {
                        ProgressView()
                    } else {
                        Text("Send")
                    }
                }
            }
            .disabled(sending || !model.isGoLiveNotificationConfigured())
        } header: {
            Text("Go live notification")
        }
    }
}

private struct ShortcutView: View {
    let model: Model
    let database: Database
    @ObservedObject var stream: SettingsStream

    var body: some View {
        ShortcutSectionView {
            StreamingPlatformsShortcutView(model: model, stream: stream)
            NavigationLink {
                GoLiveNotificationSettingsView(stream: stream)
            } label: {
                Label("Go live notification", systemImage: "dot.radiowaves.left.and.right")
            }
            NavigationLink {
                MoblinCloudSettingsView(
                    model: model,
                    database: database,
                    moblinCloud: database.moblinCloud
                )
            } label: {
                Label("Moblin Cloud", systemImage: "cloud")
            }
        }
    }
}

private struct MoblinCloudView: View {
    let model: Model
    @ObservedObject var moblinCloud: SettingsMoblinCloud

    var body: some View {
        if moblinCloud.enabled {
            Section {
                QuickButtonLivePlaceView(model: model, places: model.moblinCloudPlaces)
            } header: {
                Text("Moblin Cloud")
            }
        }
    }
}

struct QuickButtonLiveView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var stream: SettingsStream
    @State private var twitchTitle: String?
    @State private var twitchCategory: String?
    @State private var kickTitle: String?
    @State private var kickCategory: String?

    private func anyStreamingPlatformConfigured() -> Bool {
        if !stream.twitchChannelName.isEmpty {
            return true
        }
        if !stream.kickChannelName.isEmpty {
            return true
        }
        if !stream.youTubeHandle.isEmpty {
            return true
        }
        if !stream.soopChannelName.isEmpty {
            return true
        }
        return false
    }

    private func isGoLiveNotificationConfigured() -> Bool {
        !stream.goLiveNotificationDiscordWebhookUrl.isEmpty || stream.goLiveNotificationMoblinWebsite
    }

    var body: some View {
        Form {
            if stream !== fallbackStream {
                if !anyStreamingPlatformConfigured() {
                    Text("No 'Streaming platform' is configured.")
                }
                if !stream.twitchChannelName.isEmpty {
                    TwitchView(model: model, stream: stream, title: $twitchTitle, category: $twitchCategory)
                }
                if !stream.kickChannelName.isEmpty {
                    KickView(model: model, stream: stream, title: $kickTitle, category: $kickCategory)
                }
                if !stream.youTubeHandle.isEmpty {
                    YouTubeView(model: model, debug: database.debug, stream: stream)
                }
                if !stream.soopChannelName.isEmpty {
                    SoopView(stream: stream)
                }
                if isGoLiveNotificationConfigured() {
                    GoLiveNotificationView(model: model, stream: stream)
                }
                MoblinCloudView(model: model, moblinCloud: database.moblinCloud)
                ShortcutView(model: model, database: database, stream: stream)
            }
        }
        .navigationTitle("Stream")
        .onAppear {
            model.moblinCloudLoadPlaces()
            loadTwitchStreamInfo(model: model, stream: stream, loggedIn: stream.twitchLoggedIn) {
                twitchTitle = $0
                twitchCategory = $1
            }
            loadKickStreamInfo(model: model, stream: stream, loggedIn: stream.kickLoggedIn) {
                kickTitle = $0
                kickCategory = $1
            }
        }
    }
}
