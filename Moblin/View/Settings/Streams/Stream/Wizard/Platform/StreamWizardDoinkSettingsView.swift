import SwiftUI

struct StreamWizardDoinkSettingsView: View {
    let model: Model
    @ObservedObject var createStreamWizard: CreateStreamWizard
    @ObservedObject var stream: SettingsStream
    var platform: String?
    @State private var streamKey = ""
    @State private var loggedIn = false
    @State private var ingest: DoinkApiIngest?

    private func loadIngest(credential: String) {
        ingest = nil
        guard !credential.isEmpty else {
            return
        }
        DoinkApi(accessTokenOrStreamKey: credential).getStream {
            guard case let .success(doinkStream) = $0,
                  credential == streamKey.trim() || credential == stream.doinkAccessToken
            else {
                return
            }
            ingest = doinkStream.ingest
            stream.url = doinkStream.ingest.srtlaUrl
            stream.doinkChannelName = doinkStream.ingest.handle
        }
    }

    private func onLoginComplete() {
        loggedIn = true
        loadIngest(credential: stream.doinkAccessToken)
    }

    var body: some View {
        Form {
            if #available(iOS 17.4, *) {
                Section {
                    if !loggedIn {
                        TextButtonView("Login") {
                            model.doinkLogin(stream: stream, onComplete: onLoginComplete)
                        }
                    } else {
                        TextButtonView("Logout") {
                            model.doinkLogout(stream: stream)
                            loggedIn = false
                            streamKey = ""
                            ingest = nil
                        }
                    }
                } footer: {
                    Text("Optional, but simplifies the setup.")
                }
            }
            if !loggedIn {
                Section {
                    TextField(String("dk_okF4f455GRWEF443fFr23GRbt5rEvokF4f455GRWEF443"), text: $streamKey)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .onChange(of: streamKey) { _ in
                            let streamKey = streamKey.trim()
                            loadIngest(credential: streamKey
                                .count >= doinkStreamKeyMinimumLength ? streamKey : "")
                        }
                } header: {
                    Text("Stream key")
                } footer: {
                    if let platform {
                        Text("Your doink.tv stream key, not your \(platform) stream key.")
                    }
                }
            }
            if let ingest {
                Section {
                    Text(ingest.handle)
                } header: {
                    Text("Channel name")
                }
                Section {
                    DoinkIngestView(ingest: ingest, url: $stream.url)
                }
            }
            Section {
                NavigationLink {
                    if let platform {
                        StreamWizardNetworkSetupDoinkTargetsSettingsView(model: model,
                                                                         createStreamWizard: createStreamWizard,
                                                                         platform: platform)
                    } else {
                        StreamWizardGeneralSettingsView(model: model, createStreamWizard: createStreamWizard)
                    }
                } label: {
                    WizardNextButtonView()
                }
                .disabled(ingest == nil)
            }
        }
        .onAppear {
            if platform != nil {
                createStreamWizard.networkSetup = .doink
            } else {
                createStreamWizard.platform = .doink
                createStreamWizard.networkSetup = .doink
                createStreamWizard.name = makeUniqueName(name: String("doink.tv"),
                                                         existingNames: model.database.streams)
            }
            loggedIn = !stream.doinkAccessToken.isEmpty
            if ingest == nil {
                loadIngest(credential: stream.doinkAccessToken)
            }
        }
        .navigationTitle(String("doink.tv"))
        .toolbar {
            CreateStreamWizardToolbar(createStreamWizard: createStreamWizard)
        }
    }
}
