import SwiftUI

private struct MacUpdateView: View {
    let model: Model
    @ObservedObject var macUpdate: MacUpdate

    var body: some View {
        Section {
            if let release = macUpdate.release {
                TextItemLocalizedView(name: "Available version", value: release.version)
                TextButtonView("Install") {
                    model.installMacUpdate()
                }
                .disabled(macUpdate.state != .idle)
                ExternalUrlButtonView(url: release.pageUrl.absoluteString) {
                    Text("Release notes")
                }
            }
            TextButtonView("Check for updates") {
                model.checkForMacUpdate(manual: true)
            }
            .disabled(macUpdate.state != .idle)
        } footer: {
            if macUpdate.state == .downloading {
                Text("Downloading the update. The installer opens when it is ready.")
            }
        }
    }
}

struct AboutSettingsView: View {
    let model: Model
    @State private var presentingVersionHistory: Bool = false

    var body: some View {
        Form {
            Section {
                TextItemLocalizedView(name: "Version", value: appVersion())
                NavigationLink {
                    AboutAttributionsSettingsView()
                } label: {
                    Text("Attributions")
                }
            }
            Section {
                TextButtonView("Version history") {
                    presentingVersionHistory = true
                }
                .sheet(isPresented: $presentingVersionHistory) {
                    ZStack {
                        AboutVersionHistorySettingsView()
                        CloseButtonTopRightView {
                            presentingVersionHistory = false
                        }
                    }
                }
            }
            if isMac() {
                MacUpdateView(model: model, macUpdate: model.macUpdate)
            }
            ExternalUrlButtonView(url: "https://moblin.app") {
                Text("Website")
            }
            ExternalUrlButtonView(url: "https://eerimoq.github.io/moblin/privacy-policy/en.html") {
                Text("Privacy policy")
            }
            ExternalUrlButtonView(url: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/") {
                Text("End-user license agreement (EULA)")
            }
        }
        .navigationTitle("About")
    }
}
