import SwiftUI

private struct PlatformLogoAndNameView: View {
    let logo: String
    let name: String
    var channel: String = ""
    var scale = 1.0

    var body: some View {
        HStack {
            Image(logo)
                .resizable()
                .scaledToFit()
                .frame(width: 30 * scale, height: 25 * scale)
            if channel.isEmpty {
                Text(name)
            } else {
                Text(String("\(name) (\(channel))"))
            }
        }
    }
}

struct TwitchLogoAndNameView: View {
    var channel: String = ""

    var body: some View {
        PlatformLogoAndNameView(logo: "TwitchLogo", name: String(localized: "Twitch"), channel: channel)
    }
}

struct KickLogoAndNameView: View {
    var channel: String = ""

    var body: some View {
        PlatformLogoAndNameView(logo: "KickLogo", name: String(localized: "Kick"), channel: channel)
    }
}

struct YouTubeLogoAndNameView: View {
    var handle: String = ""

    var body: some View {
        PlatformLogoAndNameView(logo: "YouTubeLogo", name: String(localized: "YouTube"), channel: handle)
    }
}

struct OpenStreamingPlatformLogoAndNameView: View {
    var body: some View {
        PlatformLogoAndNameView(
            logo: "OpenStreamingPlatform",
            name: String(localized: "Open Streaming Platform")
        )
    }
}

struct SoopLogoAndNameView: View {
    var channel: String = ""

    var body: some View {
        PlatformLogoAndNameView(logo: "SoopLogo", name: String(localized: "SOOP"), channel: channel)
    }
}

struct DoinkLogoAndNameView: View {
    var body: some View {
        PlatformLogoAndNameView(logo: "DoinkLogo", name: "doink.tv")
    }
}

struct ObsLogoAndNameView: View {
    var body: some View {
        PlatformLogoAndNameView(logo: "ObsLogo", name: String(localized: "OBS"))
    }
}

struct DiscordLogoAndNameView: View {
    var body: some View {
        PlatformLogoAndNameView(logo: "DiscordLogo", name: String(localized: "Discord"))
    }
}

struct TtsMonsterLogoAndNameView: View {
    var body: some View {
        PlatformLogoAndNameView(logo: "TtsMonster", name: String(localized: "TTS.Monster"))
    }
}

struct ElevenLabsLogoAndNameView: View {
    var body: some View {
        PlatformLogoAndNameView(logo: "ElevenLabs", name: String(localized: "ElevenLabs"))
    }
}

struct MobcamLogoAndNameView: View {
    var body: some View {
        PlatformLogoAndNameView(logo: "MobcamLogo", name: String(localized: "Mobcam"), scale: 1.25)
    }
}

struct GithubLogoAndNameView: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        PlatformLogoAndNameView(logo: colorScheme == .light ? "GithubLogo" : "GithubWhiteLogo",
                                name: String(localized: "Github"))
    }
}

struct MoblinShopLogoAndNameView: View {
    var body: some View {
        PlatformLogoAndNameView(logo: "MoblinShopLogo", name: String(localized: "Moblin shop"), scale: 1.4)
    }
}

struct GrayTextView: View {
    let text: String

    var body: some View {
        Text(text)
            .foregroundStyle(.gray)
            .lineLimit(1)
    }
}

struct TokenExpiresInView: View {
    let expiresIn: Duration?

    var body: some View {
        if let expiresIn {
            Text("Expires in \(expiresIn.format()).")
        }
    }
}

struct StreamPlatformsSettingsView: View {
    let model: Model
    @ObservedObject var stream: SettingsStream

    var body: some View {
        NavigationLink {
            StreamTwitchSettingsView(stream: stream, loggedIn: stream.twitchLoggedIn)
        } label: {
            HStack {
                TwitchLogoAndNameView()
                Spacer()
                GrayTextView(text: stream.twitchChannelName)
            }
        }
        NavigationLink {
            StreamKickSettingsView(model: model, stream: stream)
        } label: {
            HStack {
                KickLogoAndNameView()
                Spacer()
                GrayTextView(text: stream.kickChannelName)
            }
        }
        NavigationLink {
            StreamYouTubeSettingsView(debug: model.database.debug, stream: stream)
        } label: {
            HStack {
                YouTubeLogoAndNameView()
                Spacer()
                GrayTextView(text: stream.youTubeHandle)
            }
        }
        NavigationLink {
            StreamSoopSettingsView(stream: stream)
        } label: {
            HStack {
                SoopLogoAndNameView()
                Spacer()
                GrayTextView(text: stream.soopChannelName)
            }
        }
        NavigationLink {
            StreamOpenStreamingPlatformSettingsView(stream: stream)
        } label: {
            OpenStreamingPlatformLogoAndNameView()
        }
        NavigationLink {
            StreamDoinkSettingsView(stream: stream)
        } label: {
            HStack {
                DoinkLogoAndNameView()
                Spacer()
                if !stream.doinkAccessToken.isEmpty {
                    GrayTextView(text: stream.doinkChannelName)
                }
            }
        }
    }
}

struct BackgroundStreamingFooterView: View {
    var body: some View {
        Text("Live stream and record when the app is in background mode.")
    }
}

struct AutoGoLiveFooterView: View {
    var body: some View {
        Text("Automatically go live when the app enters foreground.")
    }
}

private struct BackgroundStreamingView: View {
    let model: Model
    @ObservedObject var stream: SettingsStream

    var body: some View {
        Section {
            NavigationLink {
                Form {
                    Section {
                        Toggle("Show PiP", isOn: $stream.backgroundStreamingPiP)
                            .onChange(of: stream.backgroundStreamingPiP) { _ in
                                if stream.enabled {
                                    model.updatePictureInPicture()
                                }
                            }
                    } footer: {
                        Text("Make built-in and USB cameras not freeze in background mode.")
                    }
                }
                .navigationTitle("Background streaming")
            } label: {
                Toggle("Background streaming", isOn: $stream.backgroundStreaming)
                    .onChange(of: stream.backgroundStreaming) { _ in
                        if stream.enabled {
                            model.updatePictureInPicture()
                        }
                    }
            }
        } footer: {
            BackgroundStreamingFooterView()
        }
    }
}

struct StreamSettingsView: View {
    @EnvironmentObject private var model: Model
    @ObservedObject var database: Database
    @ObservedObject var stream: SettingsStream

    var body: some View {
        Form {
            Section {
                NameEditView(name: $stream.name, existingNames: database.streams)
            }
            Section("Destination") {
                NavigationLink {
                    StreamUrlSettingsView(stream: stream)
                } label: {
                    TextItemLocalizedView(name: "URL", value: stream.url, sensitive: true)
                }
                if database.showAllSettings {
                    switch stream.getProtocol() {
                    case .srt:
                        NavigationLink {
                            StreamSrtSettingsView(stream: stream, srt: stream.srt)
                        } label: {
                            Text("SRT(LA)")
                        }
                    case .rtmp:
                        NavigationLink {
                            StreamRtmpSettingsView(stream: stream)
                        } label: {
                            Text("RTMP")
                        }
                    case .rist:
                        NavigationLink {
                            StreamRistSettingsView(stream: stream)
                        } label: {
                            Text("RIST")
                        }
                    case .whip:
                        NavigationLink {
                            StreamWhipSettingsView(model: model, stream: stream, whip: stream.whip)
                        } label: {
                            Text("WHIP")
                        }
                    case .mobcam:
                        NavigationLink {
                            StreamMobcamSettingsView(stream: stream)
                        } label: {
                            Text("Mobcam")
                        }
                    }
                    if stream.getProtocol() != .mobcam {
                        StreamMultiStreamingSettingsView(
                            stream: stream,
                            multiStreaming: stream.multiStreaming
                        )
                    }
                }
            }
            Section("Media") {
                NavigationLink {
                    StreamVideoSettingsView(database: database, stream: stream)
                } label: {
                    Text("Video")
                }
                if database.showAllSettings {
                    NavigationLink {
                        StreamAudioSettingsView(
                            stream: stream,
                            bitrate: Float(stream.audioBitrate / 1000)
                        )
                    } label: {
                        Text("Audio")
                    }
                    NavigationLink {
                        StreamRecordingSettingsView(stream: stream, recording: stream.recording)
                    } label: {
                        IconAndTextSettingView(image: "record.circle", text: "Recording")
                    }
                }
                NavigationLink {
                    StreamReplaySettingsView(database: database,
                                             stream: stream,
                                             replay: stream.replay)
                } label: {
                    IconAndTextSettingView(image: "play", text: "Replay")
                }
                if database.showAllSettings {
                    NavigationLink {
                        StreamSnapshotSettingsView(model: model, stream: stream, recording: stream.recording)
                    } label: {
                        IconAndTextSettingView(image: "camera.aperture", text: "Snapshot")
                    }
                    NavigationLink {
                        StreamPreviewStreamSettingsView(
                            stream: stream,
                            previewStream: stream.previewStream,
                            debug: model.database.debug,
                            audio: model.database.audio
                        )
                    } label: {
                        IconAndTextSettingView(image: "video.circle", text: "Preview stream")
                    }
                }
                if !isMac() {
                    Toggle(isOn: $stream.portrait) {
                        Text("Portrait")
                    }
                    .disabled(stream.enabled && (model.isLive || model.isRecording))
                    .onChange(of: stream.portrait) { _ in
                        if stream.enabled {
                            model.setCurrentStream(stream: stream)
                            model.reloadStream()
                            model.resetSelectedScene(changeScene: false)
                            model.updateOrientation()
                            model.updateOrientationLock()
                        }
                    }
                }
            }
            Section("Streaming platforms") {
                StreamPlatformsSettingsView(model: model, stream: stream)
            }
            if !isMac() {
                BackgroundStreamingView(model: model, stream: stream)
            }
            if stream.getProtocol() == .mobcam {
                Section {
                    Toggle("Auto go live", isOn: $stream.autoGoLive)
                } footer: {
                    AutoGoLiveFooterView()
                }
            }
            Section {
                NavigationLink {
                    StreamObsRemoteControlSettingsView(stream: stream)
                } label: {
                    Toggle("OBS remote control", isOn: $stream.obsWebSocketEnabled)
                        .onChange(of: stream.obsWebSocketEnabled) { _ in
                            if stream.enabled {
                                model.obsWebSocketEnabledUpdated()
                            }
                        }
                }
                if database.showAllSettings {
                    NavigationLink {
                        GoLiveNotificationSettingsView(stream: stream)
                    } label: {
                        Text("Go live notification")
                    }
                    NavigationLink {
                        StreamRealtimeIrlSettingsView(model: model, stream: stream)
                    } label: {
                        Toggle("RealtimeIRL", isOn: Binding(get: {
                            stream.realtimeIrlEnabled
                        }, set: { value in
                            stream.realtimeIrlEnabled = value
                            if stream.enabled {
                                model.reloadLocation()
                            }
                        }))
                    }
                }
                NavigationLink {
                    StreamEmotesSettingsView(stream: stream)
                } label: {
                    Text("Emotes")
                }
            }
            if database.showAllSettings {
                Section {
                    NavigationLink {
                        TextEditView(
                            title: String(localized: "Estimated viewer delay"),
                            value: formatOneDecimal(stream.estimatedViewerDelay),
                            keyboardType: .numbersAndPunctuation
                        ) {
                            guard let latency = Float($0), latency >= 0.0, latency <= 15.0 else {
                                return
                            }
                            stream.estimatedViewerDelay = latency
                        }
                    } label: {
                        TextItemLocalizedView(
                            name: "Estimated viewer delay",
                            value: formatShortDuration(seconds: Int(stream.estimatedViewerDelay))
                        )
                    }
                } footer: {
                    Text("""
                    Estimated viewer delay, for example used to make it easier to take \
                    snapshots using the chat bot. It does not delay the stream.
                    """)
                }
            }
        }
        .navigationTitle("Stream")
    }
}
