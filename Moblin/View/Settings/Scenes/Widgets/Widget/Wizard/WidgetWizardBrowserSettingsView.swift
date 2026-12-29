import SwiftUI

struct WidgetWizardBrowserSettingsView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var createWidgetWizard: CreateWidgetWizard
    @ObservedObject var browser: SettingsWidgetBrowser
    @Binding var presentingCreateWizard: Bool

    private func isValid() -> Bool {
        switch browser.source {
        case .url:
            isValidHttpUrl(url: browser.url) == nil
        case .files:
            !browser.fileName.isEmpty
        case .html:
            !browser.html.trim().isEmpty
        }
    }

    var body: some View {
        Form {
            Section {
                Picker("Source", selection: $browser.source) {
                    ForEach(SettingsWidgetBrowserSource.allCases, id: \.self) { source in
                        Text(source.toString())
                    }
                }
            }
            switch browser.source {
            case .url:
                Section {
                    TextField(String("https://example.com"), text: $browser.url)
                        .disableAutocorrection(true)
                        .textInputAutocapitalization(.never)
                        .submitLabel(.done)
                } header: {
                    Text("URL")
                } footer: {
                    if let message = isValidHttpUrl(url: browser.url) {
                        Text(message)
                            .foregroundStyle(.red)
                            .bold()
                    }
                }
            case .files:
                WidgetBrowserFilesPickerView(model: model, browser: browser)
            case .html:
                Section {
                    MultiLineTextFieldView(value: $browser.html, placeholder: "<html></html>")
                        .disableAutocorrection(true)
                        .textInputAutocapitalization(.never)
                } header: {
                    Text(String("HTML"))
                }
            }
            WidgetWizardCreateButtonView(model: model,
                                         createWidgetWizard: createWidgetWizard,
                                         presentingCreateWizard: $presentingCreateWizard)
                .disabled(!isValid())
        }
        .navigationTitle(basicWidgetSettingsTitle(createWidgetWizard))
        .toolbar {
            CloseToolbar(presenting: $presentingCreateWizard)
        }
    }
}
