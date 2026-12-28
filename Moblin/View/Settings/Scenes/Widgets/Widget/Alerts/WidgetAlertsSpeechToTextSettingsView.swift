import SwiftUI

private struct SpeechToTextStringView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var alert: SettingsWidgetAlertsAlert
    let string: SettingsWidgetAlertsSpeechToTextString
    @State var text: String

    private func onSubmit(value: String) {
        string.string = value
        text = value
        model.updateAlertsSettings()
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    Toggle(isOn: Binding(get: {
                        alert.enabled
                    }, set: { value in
                        alert.enabled = value
                        model.updateAlertsSettings()
                    })) {
                        Text("Enabled")
                    }
                }
                Section {
                    TextEditNavigationView(title: String(localized: "String"),
                                           value: text,
                                           onChange: isValidNonEmpty,
                                           onSubmit: onSubmit)
                } footer: {
                    Text("Trigger by saying '\(text)'.")
                }
                AlertMediaView(alert: alert)
                AlertPositionView(alert: alert)
                Section {
                    TextButtonView("Test") {
                        model.testAlert(alert: .speechToTextString(string.id))
                    }
                }
            }
            .navigationTitle("String")
        } label: {
            Text(text)
        }
    }
}

private struct CreateSpeechToTextStringView: View {
    let model: Model
    let speechToText: SettingsWidgetAlertsSpeechToText
    @Binding var presenting: Bool
    @State private var text = ""

    private func create() {
        let string = SettingsWidgetAlertsSpeechToTextString()
        string.string = text.trim()
        speechToText.strings.append(string)
        model.fixAlertMedias()
        model.updateAlertsSettings()
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("", text: $text)
                        .disableAutocorrection(true)
                } header: {
                    Text("String")
                } footer: {
                    if !text.trim().isEmpty {
                        Text("Trigger by saying '\(text.trim())'.")
                    }
                }
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(isValidNonEmpty(value: text.trim()) != nil)
                }
            }
            .navigationTitle("Create string")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

struct WidgetAlertsSpeechToTextSettingsView: View {
    let model: Model
    @ObservedObject var speechToText: SettingsWidgetAlertsSpeechToText
    @State private var presentingCreate = false

    private func deleteString(at indexes: IndexSet) {
        speechToText.strings.remove(atOffsets: indexes)
        model.updateAlertsSettings()
    }

    var body: some View {
        Form {
            Section {
                List {
                    ForEach(speechToText.strings) { string in
                        SpeechToTextStringView(alert: string.alert, string: string, text: string.string)
                            .contextMenuDeleteButton {
                                if let offsets = makeOffsets(speechToText.strings, string.id) {
                                    deleteString(at: offsets)
                                }
                            }
                    }
                    .onDelete(perform: deleteString)
                }
                CreateButtonView {
                    presentingCreate = true
                }
                .sheet(isPresented: $presentingCreate) {
                    CreateSpeechToTextStringView(
                        model: model,
                        speechToText: speechToText,
                        presenting: $presentingCreate
                    )
                }
            } footer: {
                VStack(alignment: .leading) {
                    Text("Trigger alerts when you say something.")
                    Text("")
                    SwipeLeftToDeleteHelpView(kind: String(localized: "a string"))
                }
            }
        }
        .navigationTitle("Speech to text")
    }
}
