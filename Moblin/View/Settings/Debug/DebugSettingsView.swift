import Collections
import SwiftUI
import WebKit

private struct AudioMixerView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var debug: SettingsDebug

    var body: some View {
        Toggle("Audio mixer", isOn: $debug.audioMixer)
            .disabled(model.isLive || model.isRecording)
            .onChange(of: debug.audioMixer) { _ in
                if model.stream.enabled {
                    model.reloadStreamIfEnabled(stream: model.stream)
                } else {
                    model.reloadAudio()
                }
                if !debug.audioMixer {
                    model.setupAudio()
                }
            }
    }
}

struct DebugSettingsView: View {
    let model: Model
    @ObservedObject var debug: SettingsDebug
    @State var presentingLog: Bool = false
    @State var log: Deque<LogEntry> = []

    private func changeLogLines(value: String) -> String? {
        guard let lines = Int(value) else {
            return String(localized: "Not a number")
        }
        guard lines >= 1 else {
            return String(localized: "Too small")
        }
        guard lines <= 100_000 else {
            return String(localized: "Too big")
        }
        return nil
    }

    private func submitLogLines(value: String) {
        guard let lines = Int(value) else {
            return
        }
        debug.maximumLogLines = lines
    }

    private func reloadLog() {
        log = model.log
    }

    var body: some View {
        Form {
            Section {
                TextButtonView("Log") {
                    presentingLog = true
                }
                .fullScreenCover(isPresented: $presentingLog) {
                    DebugLogSettingsView(model: model,
                                         debug: debug,
                                         log: $log,
                                         presentingLog: $presentingLog,
                                         reloadLog: reloadLog,
                                         clearLog: { model.clearLog() })
                        .task {
                            reloadLog()
                        }
                }
            }
            FilesLocationView(model: model,
                              text: Text("Logs directory"),
                              path: model.logsStorage.storageDirectory())
            Section {
                Toggle("Debug logging", isOn: $debug.debugLogging)
                    .onChange(of: debug.debugLogging) { _ in
                        model.setDebugLogging(on: debug.debugLogging)
                    }
                TextEditNavigationView(
                    title: "Maximum log lines",
                    value: String(debug.maximumLogLines),
                    onChange: changeLogLines,
                    onSubmit: submitLogLines
                )
                Toggle("Debug overlay", isOn: $debug.debugOverlay)
                    .onChange(of: debug.debugOverlay) { _ in
                        model.updateDebugOverlay()
                    }
                Toggle("Show taps", isOn: $debug.showTaps)
                    .onChange(of: debug.showTaps) { _ in
                        model.updateShowTaps()
                    }
            }
            Section {
                NavigationLink {
                    DebugVideoSettingsView(model: model, debug: debug)
                } label: {
                    Text("Video")
                }
                Toggle("Bitrate drop fix", isOn: $debug.bitrateDropFix)
                    .onChange(of: debug.bitrateDropFix) { _ in
                        model.setBitrateDropFix()
                    }
                HStack {
                    Text("Data rate limit")
                    Slider(
                        value: $debug.dataRateLimitFactor,
                        in: 1.2 ... 2.5,
                        step: 0.1,
                        label: {
                            EmptyView()
                        },
                        onEditingChanged: { begin in
                            guard !begin else {
                                return
                            }
                            model.setBitrateDropFix()
                        }
                    )
                    Text(formatOneDecimal(debug.dataRateLimitFactor))
                        .frame(width: 40)
                }
                Toggle("Relaxed bitrate decrement after scene switch", isOn: $debug.relaxedBitrate)
                Toggle("Twitch rewards", isOn: $debug.twitchRewards)
                VStack(alignment: .leading) {
                    Text("Builtin audio and video delay")
                    HStack {
                        Slider(
                            value: $debug.builtinAudioAndVideoDelay,
                            in: 0.0 ... 4.0,
                            step: 0.01
                        )
                        Text(formatTwoDecimals(debug.builtinAudioAndVideoDelay))
                            .frame(width: 40)
                    }
                }
                AudioMixerView(debug: debug)
                Toggle(String("Enhanced Moblin SRT"), isOn: $debug.enhancedMoblinSrt)
                NavigationLink {
                    HttpProxySettingsView(
                        model: model,
                        status: model.statusOther,
                        httpProxy: model.database.httpProxy
                    )
                } label: {
                    Text("HTTP proxy")
                }
                Toggle("SRT(LA) packet padding", isOn: $debug.packetPadding)
                Toggle(String("Smooth map"), isOn: $debug.smoothMap)
                    .onChange(of: debug.smoothMap) { _ in
                        model.resetSelectedScene(changeScene: false)
                    }
            } header: {
                Text("Experimental")
            }
            Section {
                Toggle("Vertical movement", isOn: $debug.cameraManMoveVertically)
                    .onChange(of: debug.cameraManMoveVertically) { _ in
                        model.cameraManEffect.setSettings(moveVertically: debug.cameraManMoveVertically,
                                                          speed: debug.cameraManSpeed,
                                                          alwaysMove: debug.cameraManAlwaysMove)
                    }
                Toggle("Always move", isOn: $debug.cameraManAlwaysMove)
                    .onChange(of: debug.cameraManAlwaysMove) { _ in
                        model.cameraManEffect.setSettings(moveVertically: debug.cameraManMoveVertically,
                                                          speed: debug.cameraManSpeed,
                                                          alwaysMove: debug.cameraManAlwaysMove)
                    }
                HStack {
                    Text("Speed")
                    Slider(value: $debug.cameraManSpeed, in: 0.2 ... 4) { _ in
                        model.cameraManEffect.setSettings(moveVertically: debug.cameraManMoveVertically,
                                                          speed: debug.cameraManSpeed,
                                                          alwaysMove: debug.cameraManAlwaysMove)
                    }
                }
            } header: {
                Text("Camera man")
            }
        }
        .navigationTitle("Debug")
    }
}
