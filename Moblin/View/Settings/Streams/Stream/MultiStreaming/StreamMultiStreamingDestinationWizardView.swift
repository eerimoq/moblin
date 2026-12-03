import SwiftUI

private struct DestinationWizardView: View {
    let multiStreaming: SettingsStreamMultiStreaming
    @Binding var presentingCreateWizard: Bool
    let onCreated: (SettingsStreamMultiStreamingDestination) -> Void
    @State private var existingNames: [String] = []
    @State private var name = ""
    @State private var url = ""
    @State private var presentingExamples = false

    private func isValidName() -> String? {
        if existingNames.contains(name) {
            return String(localized: "The name '\(name)' is already in use.")
        }
        return nil
    }

    private func urlError() -> String? {
        let url = cleanUrl(url: url)
        if url.isEmpty {
            return nil
        }
        return isValidUrl(url: url, allowedSchemes: ["rtmp", "rtmps"])
    }

    private func createDisabled() -> Bool {
        isValidName() != nil || cleanUrl(url: url).isEmpty || urlError() != nil
    }

    private func create() {
        let destination = SettingsStreamMultiStreamingDestination()
        destination.name = if name.isEmpty {
            makeUniqueName(name: SettingsStreamMultiStreamingDestination.baseName,
                           existingNames: multiStreaming.destinations)
        } else {
            name
        }
        destination.url = cleanUrl(url: url)
        presentingCreateWizard = false
        onCreated(destination)
    }

    var body: some View {
        Form {
            Section {
                TextField(SettingsStreamMultiStreamingDestination.baseName, text: $name)
                    .disableAutocorrection(true)
            } header: {
                Text("Name")
            } footer: {
                if let message = isValidName() {
                    Text(message)
                        .foregroundStyle(.red)
                        .bold()
                }
            }
            Section {
                TextField(String("rtmp://foobar.org:3321/app/5678"), text: $url)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                TextButtonView("Examples") {
                    presentingExamples = true
                }
                .sheet(isPresented: $presentingExamples) {
                    NavigationView {
                        Form {
                            ForEach(rtmpExamples, id: \.1) { title, url in
                                Section(title) {
                                    UrlCopyView(url)
                                }
                            }
                        }
                        .navigationTitle("Examples")
                        .toolbar {
                            CloseToolbar(presenting: $presentingExamples)
                        }
                    }
                }
            } header: {
                Text("URL")
            } footer: {
                if let error = urlError() {
                    FormFieldError(error: error)
                }
            }
            Section {
                TextButtonView("Create") {
                    create()
                }
                .disabled(createDisabled())
            }
        }
        .onAppear {
            existingNames = multiStreaming.destinations.map(\.name)
        }
        .navigationTitle("Create destination wizard")
        .toolbar {
            CloseToolbar(presenting: $presentingCreateWizard)
        }
    }
}

struct StreamMultiStreamingDestinationWizardSheetView: View {
    let multiStreaming: SettingsStreamMultiStreaming
    @Binding var presentingCreateWizard: Bool
    let onCreated: (SettingsStreamMultiStreamingDestination) -> Void

    var body: some View {
        NavigationStack {
            DestinationWizardView(multiStreaming: multiStreaming,
                                  presentingCreateWizard: $presentingCreateWizard,
                                  onCreated: onCreated)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}
