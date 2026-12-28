import SwiftUI

private struct NicknameView: View {
    let model: Model
    @ObservedObject var nickname: SettingsChatNickname

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    TextEditNavigationView(title: "User",
                                           value: nickname.user,
                                           onChange: isValidNonEmpty,
                                           onSubmit: { value in
                                               nickname.user = value
                                               model.reloadChatMessages()
                                           })
                    TextEditNavigationView(title: "Nickname",
                                           value: nickname.nickname,
                                           onChange: isValidNonEmpty,
                                           onSubmit: { value in
                                               nickname.nickname = value
                                               model.reloadChatMessages()
                                           })
                }
                Section {
                    TextButtonView("Test") {
                        model.previewTextToSpeech(
                            username: nickname.nickname,
                            message: "This is a test message"
                        )
                    }
                    .disabled(nickname.nickname.isEmpty)
                }
            }
            .navigationTitle("Nickname")
        } label: {
            HStack {
                DraggableItemPrefixView()
                Text(nickname.user)
                Spacer()
                GrayTextView(text: nickname.nickname)
            }
        }
    }
}

private struct CreateNicknameView: View {
    let model: Model
    let nicknames: SettingsChatNicknames
    @Binding var presenting: Bool
    @State private var user = ""
    @State private var nickname = ""

    private func create() {
        let item = SettingsChatNickname()
        item.user = user.trim()
        item.nickname = nickname.trim()
        nicknames.nicknames.append(item)
        model.reloadChatMessages()
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("", text: $user)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                } header: {
                    Text("User")
                }
                Section {
                    TextField("", text: $nickname)
                        .disableAutocorrection(true)
                } header: {
                    Text("Nickname")
                }
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(isValidNonEmpty(value: user.trim()) != nil
                        || isValidNonEmpty(value: nickname.trim()) != nil)
                }
            }
            .navigationTitle("Create nickname")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

struct ChatNicknamesSettingsView: View {
    let model: Model
    @ObservedObject var nicknames: SettingsChatNicknames
    @State private var presentingCreate = false

    private func deleteNickname(at offsets: IndexSet) {
        nicknames.nicknames.remove(atOffsets: offsets)
        model.reloadChatMessages()
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    List {
                        ForEach(nicknames.nicknames) { nickname in
                            NicknameView(model: model, nickname: nickname)
                                .contextMenuDeleteButton {
                                    if let offsets = makeOffsets(nicknames.nicknames, nickname.id) {
                                        deleteNickname(at: offsets)
                                    }
                                }
                        }
                        .onMove { froms, to in
                            nicknames.nicknames.move(fromOffsets: froms, toOffset: to)
                        }
                        .onDelete(perform: deleteNickname)
                    }
                    CreateButtonView {
                        presentingCreate = true
                    }
                    .sheet(isPresented: $presentingCreate) {
                        CreateNicknameView(model: model, nicknames: nicknames, presenting: $presentingCreate)
                    }
                } footer: {
                    SwipeLeftToDeleteHelpView(kind: String(localized: "a nickname"))
                }
            }
            .navigationTitle("Nicknames")
        } label: {
            HStack {
                Text("Nicknames")
                Spacer()
                GrayTextView(text: String(nicknames.nicknames.count))
            }
        }
    }
}
