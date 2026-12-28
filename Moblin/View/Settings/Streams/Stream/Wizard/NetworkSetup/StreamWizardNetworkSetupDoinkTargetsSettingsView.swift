import SwiftUI

struct StreamWizardNetworkSetupDoinkTargetsSettingsView: View {
    let model: Model
    @ObservedObject var createStreamWizard: CreateStreamWizard
    let platform: String
    @State private var info: DoinkApiSettings?

    private func api() -> DoinkApi {
        DoinkApi(accessToken: createStreamWizard.doinkStream.doinkAccessToken)
    }

    private func load() {
        api().getStream {
            if case let .success(doinkStream) = $0 {
                info = doinkStream.settings
            }
        }
    }

    private func targetPlatform() -> String {
        switch createStreamWizard.platform {
        case .twitch:
            "twitch"
        case .kick:
            "kick"
        default:
            "custom"
        }
    }

    private func targetKey() -> String {
        createStreamWizard.platform == .twitch ? createStreamWizard.directStreamKey : ""
    }

    var body: some View {
        Form {
            Section {
                Text("doink.tv sends your stream to these destinations. Add \(platform) to stream there.")
            }
            DoinkTargetsView(api: api(),
                             info: $info,
                             platform: targetPlatform(),
                             key: targetKey())
            { result in
                if case let .error(message) = result {
                    model.makeErrorToast(title: message ?? String(localized: "Failed to update doink.tv"))
                }
                load()
            }
            Section {
                NavigationLink {
                    StreamWizardGeneralSettingsView(model: model, createStreamWizard: createStreamWizard)
                } label: {
                    WizardNextButtonView()
                }
            }
        }
        .onAppear {
            load()
        }
        .navigationTitle("Multi streaming")
        .toolbar {
            CreateStreamWizardToolbar(createStreamWizard: createStreamWizard)
        }
    }
}
