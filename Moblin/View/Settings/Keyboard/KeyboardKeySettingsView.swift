import SwiftUI

private struct SelectedKeyView: View {
    @ObservedObject var key: SettingsKeyboardKey

    var body: some View {
        if key.key.isEmpty {
            Text("No key set")
                .foregroundStyle(.gray)
        } else {
            Text(key.key)
        }
    }
}

private struct KeyPickerView: View {
    @ObservedObject var key: SettingsKeyboardKey
    @State private var text = ""
    @FocusState var editingText: Bool
    @Environment(\.dismiss) var dismiss

    var body: some View {
        TextField(key.key, text: $text)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused($editingText)
            .onChange(of: text) { text in
                guard !text.isEmpty else {
                    return
                }
                key.key = text
                dismiss()
            }
            .onSubmit {
                dismiss()
            }
            .onAppear {
                editingText = true
            }
    }
}

struct KeyboardKeySettingsView: View {
    let model: Model
    @ObservedObject var key: SettingsKeyboardKey

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    NavigationLink {
                        Form {
                            KeyPickerView(key: key)
                        }
                        .navigationTitle("Key")
                    } label: {
                        HStack {
                            Text("Key")
                            Spacer()
                            SelectedKeyView(key: key)
                                .foregroundStyle(.gray)
                        }
                    }
                }
                Section {
                    ControllerButtonView(model: model,
                                         functions: SettingsControllerFunction.allCases,
                                         function: $key.function,
                                         functionData: $key.functionData)
                }
            }
            .navigationTitle("Keyboard key")
        } label: {
            HStack {
                SelectedKeyView(key: key)
                Spacer()
                Text(key.function.toString(
                    sceneName: model.getSceneName(id: key.functionData.sceneId ?? .init()),
                    widgetName: model.getWidgetName(id: key.functionData.widgetId ?? .init())
                ))
                .foregroundStyle(key.function.color())
            }
        }
    }
}
