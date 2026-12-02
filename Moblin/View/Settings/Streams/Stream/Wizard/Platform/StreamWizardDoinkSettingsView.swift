import SwiftUI

struct StreamWizardDoinkSettingsView: View {
    let model: Model
    @ObservedObject var createStreamWizard: CreateStreamWizard
    @ObservedObject var stream: SettingsStream
    var platform: String?
    @State private var ingest: DoinkApiIngest?

    private func loggedIn() -> Bool {
        !stream.doinkAccessToken.isEmpty
    }

    private func loadIngest() {
        ingest = nil
        guard loggedIn() else {
            return
        }
        let accessToken = stream.doinkAccessToken
        DoinkApi(accessToken: accessToken).getStream {
            guard case let .success(doinkStream) = $0, accessToken == stream.doinkAccessToken else {
                return
            }
            ingest = doinkStream.ingest
            stream.url = doinkStream.ingest.srtlaUrl
            stream.doinkChannelName = doinkStream.ingest.handle
        }
    }

    var body: some View {
        Form {
            Section {
                if loggedIn() {
                    TextButtonView("Logout") {
                        model.doinkLogout(stream: stream)
                        ingest = nil
                    }
                } else if #available(iOS 17.4, *) {
                    TextButtonView("Login") {
                        model.doinkLogin(stream: stream, onComplete: loadIngest)
                    }
                } else {
                    Text("Requires iOS 17.4 or later.")
                }
            }
            if let ingest {
                Section {
                    HStack {
                        Text("Channel name")
                        Spacer()
                        GrayTextView(text: ingest.handle)
                    }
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
            if ingest == nil {
                loadIngest()
            }
        }
        .navigationTitle(String("doink.tv"))
        .toolbar {
            CreateStreamWizardToolbar(createStreamWizard: createStreamWizard)
        }
    }
}
