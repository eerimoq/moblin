import SwiftUI

struct StreamDoinkSettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var stream: SettingsStream
    @State private var loggedIn = false
    @State private var streamKey = ""
    @State private var ingest: DoinkApiIngest?
    @State private var info: DoinkApiSettings?
    @State private var loadError: String?
    @State private var urlToConfirm: String?
    @State private var presentingOverwriteConfirm = false

    private func credential() -> String? {
        loggedIn ? stream.doinkAccessToken : doinkStreamKey(url: stream.url)
    }

    private func onLoggedIn() {
        loggedIn = true
        loadIngest(overwriteUrl: true)
    }

    private func logout() {
        model.doinkLogout(stream: stream)
        loggedIn = false
        loadIngest()
    }

    private func loadIngest(overwriteUrl: Bool = false) {
        loadError = nil
        guard let credential = credential() else {
            ingest = nil
            info = nil
            stream.doinkChannelName = ""
            return
        }
        DoinkApi(accessTokenOrStreamKey: credential).getStream {
            switch $0 {
            case let .success(doinkStream):
                ingest = doinkStream.ingest
                info = doinkStream.settings
                stream.doinkChannelName = doinkStream.ingest.handle
                if overwriteUrl, !doinkStream.ingest.regions.contains(where: { $0.srtlaUrl == stream.url }) {
                    setUrl(url: doinkStream.ingest.srtlaUrl)
                }
            case .authError:
                if loggedIn {
                    logout()
                } else {
                    loadError = String(localized: "Invalid stream key")
                }
            case .error:
                loadError = String(localized: "Failed to load")
            }
        }
    }

    private func streamKeyFailed(message: String) {
        streamKey = ""
        model.makeErrorToast(title: message)
    }

    private func loadStreamKey(streamKey: String) {
        guard !streamKey.isEmpty else {
            return
        }
        DoinkApi(accessTokenOrStreamKey: streamKey).getStream {
            guard streamKey == self.streamKey else {
                return
            }
            switch $0 {
            case let .success(doinkStream):
                ingest = doinkStream.ingest
                setUrl(url: doinkStream.ingest.srtlaUrl)
            case .authError:
                streamKeyFailed(message: String(localized: "Invalid stream key"))
            case .error:
                streamKeyFailed(message: String(localized: "Failed to load"))
            }
        }
    }

    private func setUrl(url: String) {
        urlToConfirm = url
        presentingOverwriteConfirm = true
    }

    private func applyUrl(url: String) {
        stream.url = url
        if let ingest {
            stream.doinkChannelName = ingest.handle
        }
        model.reloadStreamIfEnabled(stream: stream)
    }

    var body: some View {
        Form {
            if #available(iOS 17.4, *) {
                Section {
                    if loggedIn {
                        TextButtonView("Logout") {
                            logout()
                        }
                    } else {
                        TextButtonView("Login") {
                            model.doinkLogin(stream: stream, onComplete: onLoggedIn)
                        }
                        .disabled(model.isLive || model.isRecording)
                    }
                } footer: {
                    if !loggedIn {
                        Text("Optional, but simplifies the setup.")
                    }
                }
            }
            if credential() == nil {
                Section {
                    TextEditNavigationView(title: String(localized: "Stream key"),
                                           value: streamKey,
                                           onChange: {
                                               $0.isEmpty || $0.count >= doinkStreamKeyMinimumLength
                                                   ? nil
                                                   : String(localized: "Invalid stream key")
                                           },
                                           onSubmit: {
                                               streamKey = $0
                                               loadStreamKey(streamKey: $0)
                                           },
                                           sensitive: true)
                        .disabled(model.isLive || model.isRecording)
                }
            }
            if credential() != nil {
                Section {
                    if let ingest {
                        DoinkIngestView(ingest: ingest, url: Binding(get: {
                            stream.url
                        }, set: {
                            setUrl(url: $0)
                        }))
                        .disabled(model.isLive || model.isRecording)
                    } else {
                        HStack {
                            Text("Region")
                            Spacer()
                            if let loadError {
                                Text(loadError)
                            } else {
                                ProgressView()
                            }
                        }
                    }
                } header: {
                    Text("Ingest")
                }
            }
            if !loggedIn, let credential = credential() {
                DoinkEndStreamView(model: model, api: DoinkApi(accessTokenOrStreamKey: credential))
            }
            if loggedIn {
                DoinkStreamSettingsView(model: model,
                                        stream: stream,
                                        api: DoinkApi(accessTokenOrStreamKey: stream.doinkAccessToken),
                                        info: $info,
                                        loadError: loadError,
                                        reload: { loadIngest() },
                                        logout: logout)
            }
        }
        .navigationTitle(String("doink.tv"))
        .alert(
            "Overwrite Settings → Streams → \(stream.name) → URL?",
            isPresented: $presentingOverwriteConfirm
        ) {
            Button("Yes", role: .destructive) {
                if let urlToConfirm {
                    applyUrl(url: urlToConfirm)
                }
            }
            Button("No", role: .cancel) {
                streamKey = ""
            }
        }
        .onAppear {
            loggedIn = !stream.doinkAccessToken.isEmpty
            loadIngest()
        }
    }
}
