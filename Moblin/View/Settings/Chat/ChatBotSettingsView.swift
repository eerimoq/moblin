import SwiftUI

private struct PermissionsSettingsInnerView: View {
    @ObservedObject var permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            Toggle("Moderators", isOn: $permissions.moderatorsEnabled)
            Toggle("Subscribers", isOn: $permissions.subscribersEnabled)
            Picker("Minimum subscriber tier", selection: $permissions.minimumSubscriberTier) {
                ForEach([3, 2, 1], id: \.self) { tier in
                    Text(String(tier))
                }
            }
            Toggle("Others", isOn: $permissions.othersEnabled)
        } header: {
            Text("Permissions")
        }
        Section {
            Picker("Cooldown", selection: $permissions.cooldown) {
                Text("-- None --")
                    .tag(nil as Int?)
                ForEach([1, 2, 3, 5, 10, 15, 30, 60], id: \.self) { cooldown in
                    Text("\(cooldown)s")
                        .tag(cooldown as Int?)
                }
            }
        } footer: {
            Text("Does not apply to you and your moderators.")
        }
        Section {
            Toggle("Send chat responses", isOn: $permissions.sendChatMessages)
        } footer: {
            Text("""
            Typically sends a chat message if the user is not allowed to execute the command. Some \
            commands responds on success as well.
            """)
        }
    }
}

private struct PermissionsSettingsView: View {
    let title: String
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        NavigationLink {
            Form {
                PermissionsSettingsInnerView(permissions: permissions)
            }
            .navigationTitle(title)
        } label: {
            Text(title)
        }
    }
}

private struct FixPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: "!moblin obs fix",
                permissions: permissions
            )
        } footer: {
            Text("Fix OBS input.")
        }
    }
}

private struct GimbalPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: String(localized: "!moblin gimbal preset <name>"),
                permissions: permissions
            )
        } footer: {
            Text("Move to given gimbal preset.")
        }
    }
}

private struct AlertPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: String(localized: "!moblin alert <name>"),
                permissions: permissions
            )
        } footer: {
            Text("Trigger alerts. Configure alert names in alert widgets.")
        }
    }
}

private struct FaxPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: String(localized: "!moblin fax <url>"),
                permissions: permissions
            )
        } footer: {
            Text("Fax the streamer images.")
        }
    }
}

private struct SnapshotPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand
    @ObservedObject var snapshot: SettingsChatBotCommandSnapshot

    var body: some View {
        Section {
            NavigationLink {
                Form {
                    Section {
                        Picker("Source", selection: $snapshot.source) {
                            ForEach(SettingsChatBotCommandSnapshotSource.allCases, id: \.self) { source in
                                Text(source.toString())
                            }
                        }
                        if snapshot.source == .webRemoteControl {
                            Picker("Use remote source", selection: $snapshot.webRemoteControlMode) {
                                ForEach(
                                    SettingsChatBotCommandSnapshotWebRemoteControlMode.allCases,
                                    id: \.self
                                ) {
                                    Text($0.toString())
                                }
                            }
                            TextEditNavigationView(
                                title: String(localized: "URL"),
                                value: snapshot.webRemoteControlUrl,
                                onChange: isValidHttpUrl,
                                onSubmit: { snapshot.webRemoteControlUrl = cleanUrl(url: $0) },
                                placeholder: "http://192.168.1.10:\(DefaultTcpPorts.remoteControlWeb)"
                            )
                        }
                    } footer: {
                        Text("""
                        Take the snapshot on this device, or fetch it from another device's web remote \
                        control.
                        """)
                    }
                    PermissionsSettingsInnerView(permissions: permissions)
                }
                .navigationTitle("!moblin snapshot <optional message>")
            } label: {
                Text("!moblin snapshot <optional message>")
            }
        } footer: {
            Text("Take snapshot.")
        }
    }
}

private struct ReactionPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: String(localized: "!moblin reaction <reaction>"),
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text("Perform reaction.")
                Text("")
                Text("""
                <reaction> is hearts, fireworks, balloons, confetti, lasers, glasses, sparkle, pope, \
                pizzachef, clown, poop, dragon, megacook or swarmit.
                """)
            }
        }
    }
}

private struct FilterPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: String(localized: "!moblin filter <filter> <on/off>"),
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text("Turn a filter on or off.")
                Text("")
                Text("<filter> is movie, grayscale, sepia, triple, pixellate or 4:3.")
                Text("")
                Text("<on/off> is on or off.")
            }
        }
    }
}

private struct ZoomPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: "!moblin zoom <x>",
                permissions: permissions
            )
        } footer: {
            Text("Set zoom for the current camera.")
        }
    }
}

private struct ScenePermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: String(localized: "!moblin scene <name>"),
                permissions: permissions
            )
        } footer: {
            Text("Switch to given scene.")
        }
    }
}

private struct StreamPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: "!moblin stream ...",
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text(String("!moblin stream start"))
                Text("Start the stream.")
                Text("")
                Text(String("!moblin stream stop"))
                Text("Stop the stream.")
                Text("")
                Text("!moblin stream title <title>")
                Text("Set stream title.")
                Text("")
                Text("!moblin stream category <category name>")
                Text("Set stream category.")
            }
        }
    }
}

private struct WidgetPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: String(localized: "!moblin widget ..."),
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text("!moblin widget <name> enable")
                Text("Enable given widget.")
                Text("")
                Text("!moblin widget <name> disable")
                Text("Disable given widget.")
                Text("")
                Text("!moblin widget <name> wheelofluck options <option 1> <option 2> ...")
                Text("Set options for given wheel of luck.")
                Text("")
                Text("!moblin widget <name> wheelofluck spin")
                Text("Spin given wheel of luck.")
                Text("")
                Text("!moblin widget <name> timer <number> add <seconds>")
                Text("Change timer value.")
            }
        }
    }
}

private struct LocationPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: "!moblin location ...",
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text(String("!moblin location on"))
                Text("Enables location tracking.")
                Text("")
                Text(String("!moblin location off"))
                Text("Disables location tracking.")
                Text("")
                Text(String("!moblin location data reset"))
                Text("Resets distances, average speed and slope.")
                Text("")
                Text(String("!moblin location data split"))
                Text("Reset split distance.")
            }
        }
    }
}

private struct MapPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: "!moblin map zoom out",
                permissions: permissions
            )
        } footer: {
            Text("Zoom out map widget temporarily.")
        }
    }
}

private struct TtsSayPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: "!moblin tts/say ...",
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text(String("!moblin tts on"))
                Text("Turn on chat text to speech.")
                Text("")
                Text(String("!moblin tts off"))
                Text("Turn off chat text to speech.")
                Text("")
                Text("!moblin say <message>")
                Text("Say given message.")
            }
        }
    }
}

private struct AiPermissionsSettingsView: View {
    @ObservedObject var permissions: SettingsChatBotPermissionsCommand
    let ai: SettingsOpenAi

    var body: some View {
        Section {
            NavigationLink {
                Form {
                    OpenAiSettingsView(ai: ai)
                    PermissionsSettingsInnerView(permissions: permissions)
                }
                .navigationTitle("!moblin ai ask <question>")
            } label: {
                Text("!moblin ai ask <question>")
            }
        } footer: {
            Text("Ask an AI a question.")
        }
    }
}

private struct TwitchPermissionsSettingsView: View {
    @ObservedObject var permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: "!moblin twitch ...",
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text(String("!moblin twitch raid <channel>"))
                Text("Raid given channel.")
            }
        }
    }
}

private struct MuteUnmutePermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: "!moblin mute/unmute",
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text(String("!moblin mute"))
                Text("Mute audio.")
                Text("")
                Text(String("!moblin unmute"))
                Text("Unmute audio.")
            }
        }
    }
}

private struct TorchPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: "!moblin torch ...",
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text(String("!moblin torch on"))
                Text("Turn the torch on.")
                Text("")
                Text(String("!moblin torch off"))
                Text("Turn the torch off.")
                Text("")
                Text(String("!moblin torch level <level>"))
                Text("Set torch level, from 1 to 100.")
            }
        }
    }
}

private struct VibratePermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: "!moblin vibrate ...",
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text(String("!moblin vibrate on [<seconds>] [<intensity>] [<sharpness>]"))
                Text("Vibrate the phone. Until turned off if no seconds is given.")
                Text("Intensity and sharpness from 1 to 100, default 100 and 50.")
                Text("")
                Text(String("!moblin vibrate off"))
                Text("Stop vibrating the phone.")
            }
        }
    }
}

private struct TeslaPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: "!moblin tesla ...",
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text(String("!moblin tesla trunk open"))
                Text("Open the trunk.")
                Text("")
                Text(String("!moblin tesla trunk close"))
                Text("Close the trunk.")
                Text("")
                Text(String("!moblin tesla media next"))
                Text("Next track.")
                Text("")
                Text(String("!moblin tesla media previous"))
                Text("Previous track.")
                Text("")
                Text(String("!moblin tesla media toggle-playback"))
                Text("Toggle playback.")
            }
        }
    }
}

private struct MacroPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: String(localized: "!moblin macro <run/cancel> <name>"),
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text("!moblin macro run <name>")
                Text("Run given macro.")
                Text("")
                Text("!moblin macro cancel <name>")
                Text("Cancel given macro.")
            }
        }
    }
}

private struct SendPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: String(localized: "!moblin send <message>"),
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text("!moblin send <message>")
                Text("Send given message.")
            }
        }
    }
}

private struct AppleMusicPermissionsSettingsView: View {
    let permissions: SettingsChatBotPermissionsCommand

    var body: some View {
        Section {
            PermissionsSettingsView(
                title: "!moblin music ...",
                permissions: permissions
            )
        } footer: {
            VStack(alignment: .leading) {
                Text("!moblin music add <song>")
                Text("Add given song to the queue.")
                Text("<song> is either a share link or text search.")
                Text("")
                Text(String("!moblin music play"))
                Text("Play.")
                Text("")
                Text(String("!moblin music pause"))
                Text("Pause.")
                Text("")
                Text(String("!moblin music next"))
                Text("Next song.")
                Text("")
                Text(String("!moblin music previous"))
                Text("Previous song.")
                Text("")
                Text(String("!moblin music status"))
                Text("Show status.")
                Text("")
                Text(String("!moblin music clear"))
                Text("Clear the queue.")
            }
        }
    }
}

private struct ChatBotCommandsSettingsView: View {
    @EnvironmentObject var model: Model

    private var permissions: SettingsChatBotPermissions {
        model.database.chat.botCommandPermissions
    }

    var body: some View {
        Form {
            AiPermissionsSettingsView(permissions: permissions.ai, ai: model.database.chat.botCommandAi)
            AlertPermissionsSettingsView(permissions: permissions.alert)
            FaxPermissionsSettingsView(permissions: permissions.fax)
            FilterPermissionsSettingsView(permissions: permissions.filter)
            FixPermissionsSettingsView(permissions: permissions.fix)
            GimbalPermissionsSettingsView(permissions: permissions.gimbal)
            LocationPermissionsSettingsView(permissions: permissions.location)
            MacroPermissionsSettingsView(permissions: permissions.macro)
            MapPermissionsSettingsView(permissions: permissions.map)
            MuteUnmutePermissionsSettingsView(permissions: permissions.audio)
            ReactionPermissionsSettingsView(permissions: permissions.reaction)
            ScenePermissionsSettingsView(permissions: permissions.scene)
            SnapshotPermissionsSettingsView(permissions: permissions.snapshot,
                                            snapshot: model.database.chat.botCommandSnapshot)
            StreamPermissionsSettingsView(permissions: permissions.stream)
            TeslaPermissionsSettingsView(permissions: permissions.tesla)
            TorchPermissionsSettingsView(permissions: permissions.torch)
            VibratePermissionsSettingsView(permissions: permissions.vibrate)
            SendPermissionsSettingsView(permissions: permissions.send)
            AppleMusicPermissionsSettingsView(permissions: permissions.music)
            TtsSayPermissionsSettingsView(permissions: permissions.tts)
            WidgetPermissionsSettingsView(permissions: permissions.widget)
            TwitchPermissionsSettingsView(permissions: permissions.twitch)
            ZoomPermissionsSettingsView(permissions: permissions.zoom)
        }
        .navigationTitle("Commands")
    }
}

private func chatBotAliasError(value: String) -> String? {
    guard !value.isEmpty else {
        return String(localized: "The alias must not be empty.")
    }
    guard value.starts(with: "!") else {
        return String(localized: "The alias must start with !.")
    }
    guard value.count > 1 else {
        return String(localized: "The alias is too short.")
    }
    guard !value.starts(with: "!moblin") else {
        return String(localized: "The alias must not start with !moblin.")
    }
    guard value.split(separator: " ").count == 1 else {
        return String(localized: "The alias must be exactly one word.")
    }
    return nil
}

private func chatBotAliasReplacementError(value: String) -> String? {
    guard !value.isEmpty else {
        return String(localized: "The replacement must not be empty.")
    }
    guard value.starts(with: "!moblin") else {
        return String(localized: "The replacement must start with !moblin.")
    }
    guard value.split(separator: " ").count > 1 else {
        return String(localized: "The replacement must be more than one word.")
    }
    return nil
}

private struct ChatBotAliasSettingsView: View {
    @ObservedObject var alias: SettingsChatBotAlias

    private func onAliasChange(value: String) -> String? {
        chatBotAliasError(value: value)
    }

    private func onReplacementChange(value: String) -> String? {
        chatBotAliasReplacementError(value: value)
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    NavigationLink {
                        TextEditView(
                            title: String(localized: "Alias"),
                            value: alias.alias,
                            onChange: onAliasChange
                        ) {
                            alias.alias = $0
                        }
                    } label: {
                        TextItemLocalizedView(name: "Alias", value: alias.alias)
                    }
                    NavigationLink {
                        TextEditView(
                            title: String(localized: "Replacement"),
                            value: alias.replacement,
                            onChange: onReplacementChange
                        ) {
                            alias.replacement = $0
                        }
                    } label: {
                        TextItemLocalizedView(name: "Replacement", value: alias.replacement)
                    }
                }
            }
            .navigationTitle("Alias")
        } label: {
            HStack {
                Text(alias.alias)
                Spacer()
                GrayTextView(text: alias.replacement)
            }
        }
    }
}

private struct ChatBotCustomCommandTextSettingsView: View {
    @EnvironmentObject var model: Model
    let customCommand: SettingsChatBotCustomCommand
    @State var value: String

    var body: some View {
        Form {
            TextWidgetTextView(value: $value)
            TextFormatWarningsView(model: model, location: model.database.location, value: $value)
            Section {
                TextWidgetSuggestionsView(widget: false, text: $value)
            }
            TextFormatVariablesView(model: model, widget: false, value: $value)
        }
        .onChange(of: value) { _ in
            customCommand.formatString = value
            model.chatBotCustomCommandsTextChanged()
        }
        .navigationTitle("Text")
    }
}

private struct ChatBotCustomCommandTextLinkView: View {
    @ObservedObject var customCommand: SettingsChatBotCustomCommand

    var body: some View {
        NavigationLink {
            ChatBotCustomCommandTextSettingsView(
                customCommand: customCommand,
                value: customCommand.formatString
            )
        } label: {
            TextItemLocalizedView(name: "Text", value: customCommand.formatString)
        }
    }
}

private struct ChatBotCustomCommandSettingsView: View {
    @ObservedObject var customCommand: SettingsChatBotCustomCommand

    private func onNameChange(value: String) -> String? {
        guard !value.isEmpty else {
            return String(localized: "The name must not be empty.")
        }
        return nil
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    NavigationLink {
                        TextEditView(
                            title: String(localized: "Name"),
                            value: customCommand.name,
                            onChange: onNameChange
                        ) {
                            customCommand.name = $0
                        }
                    } label: {
                        TextItemLocalizedView(name: "Name", value: customCommand.name)
                    }
                    ChatBotCustomCommandTextLinkView(customCommand: customCommand)
                } footer: {
                    Text("Send the text to chat when a user sends !moblin custom <name>.")
                }
                PermissionsSettingsInnerView(permissions: customCommand.permissions)
            }
            .navigationTitle("Command")
        } label: {
            HStack {
                Text(customCommand.name)
                Spacer()
                GrayTextView(text: customCommand.formatString)
            }
        }
    }
}

private struct CreateChatBotCustomCommandView: View {
    let model: Model
    let chat: SettingsChat
    @Binding var presenting: Bool
    @StateObject private var customCommand = SettingsChatBotCustomCommand()
    @State private var name = ""
    @State private var createAlias = false

    private func alias() -> String {
        "!\(name.trim().lowercased())"
    }

    private func aliasError() -> String? {
        if !createAlias || name.trim().isEmpty {
            return nil
        }
        return chatBotAliasError(value: alias())
    }

    private func create() {
        customCommand.name = name.trim()
        chat.customCommands.append(customCommand)
        if createAlias {
            let item = SettingsChatBotAlias()
            item.alias = alias()
            item.replacement = "!moblin custom \(customCommand.name)"
            chat.aliases.append(item)
        }
        model.chatBotCustomCommandsTextChanged()
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(String("myCommand"), text: $name)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                } header: {
                    Text("Name")
                } footer: {
                    Text("Send the text to chat when a user sends !moblin custom <name>.")
                }
                Section {
                    ChatBotCustomCommandTextLinkView(customCommand: customCommand)
                }
                Section {
                    Toggle("Create alias", isOn: $createAlias)
                } footer: {
                    if let aliasError = aliasError() {
                        FormFieldError(error: aliasError)
                    } else {
                        Text("Users can send !<name> instead of !moblin custom <name>.")
                    }
                }
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(name.trim().isEmpty || aliasError() != nil)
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

private struct ChatBotCustomCommandsSettingsView: View {
    let model: Model
    @ObservedObject var chat: SettingsChat
    @State private var presentingCreate = false

    var body: some View {
        Form {
            Section {
                List {
                    ForEach(chat.customCommands) { customCommand in
                        ChatBotCustomCommandSettingsView(customCommand: customCommand)
                            .contextMenuDeleteButton {
                                chat.customCommands.removeAll { $0.id == customCommand.id }
                                model.chatBotCustomCommandsTextChanged()
                            }
                    }
                    .onMove { froms, to in
                        chat.customCommands.move(fromOffsets: froms, toOffset: to)
                    }
                    .onDelete { offsets in
                        chat.customCommands.remove(atOffsets: offsets)
                        model.chatBotCustomCommandsTextChanged()
                    }
                }
                CreateButtonView {
                    presentingCreate = true
                }
                .sheet(isPresented: $presentingCreate) {
                    CreateChatBotCustomCommandView(model: model, chat: chat, presenting: $presentingCreate)
                }
            } footer: {
                VStack(alignment: .leading) {
                    Text("!moblin custom <name>")
                    Text("Send the text of the command with given name to chat.")
                }
            }
        }
        .navigationTitle("Custom commands")
    }
}

private struct CreateChatBotAliasView: View {
    let chat: SettingsChat
    @Binding var presenting: Bool
    @State private var alias = ""
    @State private var replacement = ""

    private func aliasError() -> String? {
        if alias.trim().isEmpty {
            return nil
        }
        return chatBotAliasError(value: alias.trim())
    }

    private func replacementError() -> String? {
        if replacement.trim().isEmpty {
            return nil
        }
        return chatBotAliasReplacementError(value: replacement.trim())
    }

    private func create() {
        let item = SettingsChatBotAlias()
        item.alias = alias.trim()
        item.replacement = replacement.trim()
        chat.aliases.append(item)
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(String("!myalias"), text: $alias)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                } header: {
                    Text("Alias")
                } footer: {
                    FormFieldError(error: aliasError() ?? "")
                }
                Section {
                    TextField(String("!moblin"), text: $replacement)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                } header: {
                    Text("Replacement")
                } footer: {
                    FormFieldError(error: replacementError() ?? "")
                }
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(chatBotAliasError(value: alias.trim()) != nil
                        || chatBotAliasReplacementError(value: replacement.trim()) != nil)
                }
            }
            .navigationTitle("Create alias")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

private struct ChatBotAliasesSettingsView: View {
    @ObservedObject var chat: SettingsChat
    @State private var presentingCreate = false

    var body: some View {
        Form {
            Section {
                List {
                    ForEach(chat.aliases) { alias in
                        ChatBotAliasSettingsView(alias: alias)
                            .contextMenuDeleteButton {
                                chat.aliases.removeAll { $0.id == alias.id }
                            }
                    }
                    .onMove { froms, to in
                        chat.aliases.move(fromOffsets: froms, toOffset: to)
                    }
                    .onDelete { offsets in
                        chat.aliases.remove(atOffsets: offsets)
                    }
                }
                CreateButtonView {
                    presentingCreate = true
                }
                .sheet(isPresented: $presentingCreate) {
                    CreateChatBotAliasView(chat: chat, presenting: $presentingCreate)
                }
            }
        }
        .navigationTitle("Aliases")
    }
}

private func drawChatBotCard(context: GraphicsContext, time: Double) {
    context.fill(Path(ellipseIn: CGRect(x: 65.52 - 4.08, y: 39.68 - 4.08, width: 8.16, height: 8.16)),
                 with: .color(Color(red: 0xFF / 255, green: 0x3B / 255, blue: 0x30 / 255)
                     .opacity(tradingCardPulseOpacity(time: time))))
}

struct ChatBotSettingsView: View {
    @EnvironmentObject var model: Model

    var body: some View {
        Form {
            Section {
                TradingCardView(name: "ChatBot",
                                background: Color(red: 0xEA / 255, green: 0xF4 / 255, blue: 0xEA / 255),
                                hasFront: false,
                                draw: drawChatBotCard)
            }
            Section {
                NavigationLink {
                    ChatBotCommandsSettingsView()
                } label: {
                    Text("Commands")
                }
                NavigationLink {
                    ChatBotCustomCommandsSettingsView(model: model, chat: model.database.chat)
                } label: {
                    Text("Custom commands")
                }
                NavigationLink {
                    ChatBotAliasesSettingsView(chat: model.database.chat)
                } label: {
                    Text("Aliases")
                }
            }
            Section {
                Toggle(isOn: Binding(get: {
                    model.database.chat.botSendLowBatteryWarning
                }, set: { value in
                    model.database.chat.botSendLowBatteryWarning = value
                }), label: {
                    Text("Send low battery message")
                })
            }
        }
        .navigationTitle("Bot")
    }
}
