import SwiftUI

private func chatBotCommandNameError(value: String) -> String? {
    isValidNonEmpty(value: SettingsWidgetAlertsChatBotCommand.cleanName(name: value))
}

private struct ChatBotCommandView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var alert: SettingsWidgetAlertsAlert
    let command: SettingsWidgetAlertsChatBotCommand
    @State var name: String

    private func onSubmit(value: String) {
        command.name = SettingsWidgetAlertsChatBotCommand.cleanName(name: value)
        name = command.name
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
                    TextEditNavigationView(title: String(localized: "Name"),
                                           value: name,
                                           onChange: chatBotCommandNameError,
                                           onSubmit: onSubmit)
                } footer: {
                    Text("Trigger with chat message '!moblin alert \(name)'")
                }
                AlertMediaView(alert: alert)
                AlertPositionView(alert: alert)
                AlertColorsView(
                    alert: alert,
                    textColor: alert.textColor.color(),
                    accentColor: alert.accentColor.color()
                )
                AlertFontView(
                    alert: alert,
                    fontSize: Float(alert.fontSize),
                    fontDesign: alert.fontDesign,
                    fontWeight: alert.fontWeight
                )
                AlertTextToSpeechView(alert: alert, ttsDelay: alert.textToSpeechDelay)
                Section {
                    TextButtonView("Test") {
                        model.testAlert(alert: .chatBotCommand(name, alertTestNames.randomElement()!))
                    }
                }
            }
            .navigationTitle("Command")
        } label: {
            Text(name.capitalized)
        }
    }
}

private struct CreateChatBotCommandView: View {
    let model: Model
    let chatBot: SettingsWidgetAlertsChatBot
    @Binding var presenting: Bool
    @State private var name = ""

    private func cleanName() -> String {
        SettingsWidgetAlertsChatBotCommand.cleanName(name: name)
    }

    private func create() {
        let command = SettingsWidgetAlertsChatBotCommand()
        command.name = cleanName()
        chatBot.commands.append(command)
        model.fixAlertMedias()
        model.updateAlertsSettings()
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(String("myname"), text: $name)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                } header: {
                    Text("Name")
                } footer: {
                    Text(
                        "Trigger with chat message '!moblin alert \(cleanName())'"
                    )
                }
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(chatBotCommandNameError(value: name) != nil)
                }
            }
            .navigationTitle("Create command")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

struct WidgetAlertsChatBotSettingsView: View {
    let model: Model
    @ObservedObject var chatBot: SettingsWidgetAlertsChatBot
    @State private var presentingCreate = false

    private func deleteCommand(at indexes: IndexSet) {
        chatBot.commands.remove(atOffsets: indexes)
        model.updateAlertsSettings()
    }

    var body: some View {
        Form {
            Section {
                List {
                    ForEach(chatBot.commands) { command in
                        ChatBotCommandView(
                            alert: command.alert,
                            command: command,
                            name: command.name
                        )
                        .contextMenuDeleteButton {
                            if let offsets = makeOffsets(chatBot.commands, command.id) {
                                deleteCommand(at: offsets)
                            }
                        }
                    }
                    .onDelete(perform: deleteCommand)
                }
                CreateButtonView {
                    presentingCreate = true
                }
                .sheet(isPresented: $presentingCreate) {
                    CreateChatBotCommandView(model: model, chatBot: chatBot, presenting: $presentingCreate)
                }
            } footer: {
                VStack(alignment: .leading) {
                    Text("Trigger alerts with chat bot commands.")
                    Text("")
                    SwipeLeftToDeleteHelpView(kind: String(localized: "a command"))
                }
            }
        }
        .navigationTitle("Chat bot")
    }
}
