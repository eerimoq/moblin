import SwiftUI

private struct CreateKeyboardKeyView: View {
    let model: Model
    let keyboard: SettingsKeyboard
    @Binding var presenting: Bool
    @State private var key = ""
    @State private var function: SettingsControllerFunction = .unused
    @State private var functionData: SettingsControllerFunctionData = .init()

    private func create() {
        let keyboardKey = SettingsKeyboardKey()
        keyboardKey.key = key
        keyboardKey.function = function
        keyboardKey.functionData = functionData
        keyboard.keys.append(keyboardKey)
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("", text: $key)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onChange(of: key) { key in
                            guard key.count > 1 else {
                                return
                            }
                            self.key = String(key.suffix(1))
                        }
                } header: {
                    Text("Key")
                }
                Section {
                    ControllerButtonView(model: model,
                                         functions: SettingsControllerFunction.allCases,
                                         function: $function,
                                         functionData: $functionData)
                }
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(key.isEmpty)
                }
            }
            .navigationTitle("Create keyboard key")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

struct KeyboardSettingsView: View {
    let model: Model
    @ObservedObject var keyboard: SettingsKeyboard
    @State private var presentingCreate = false

    var body: some View {
        Form {
            Section {
                Text("Use a keyboard to zoom, set scene, and more.")
            }
            Section {
                List {
                    ForEach(keyboard.keys) { key in
                        KeyboardKeySettingsView(model: model, key: key)
                            .contextMenuDeleteButton {
                                keyboard.keys.removeAll { $0.id == key.id }
                            }
                    }
                    .onDelete { indexSet in
                        keyboard.keys.remove(atOffsets: indexSet)
                    }
                }
                CreateButtonView {
                    presentingCreate = true
                }
                .sheet(isPresented: $presentingCreate) {
                    CreateKeyboardKeyView(model: model, keyboard: keyboard, presenting: $presentingCreate)
                }
            } footer: {
                SwipeLeftToDeleteHelpView(kind: String(localized: "a key"))
            }
        }
        .navigationTitle("Keyboard")
    }
}
