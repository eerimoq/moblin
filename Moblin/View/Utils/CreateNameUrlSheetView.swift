import SwiftUI

private struct CreateNameUrlView<Item: Named>: View {
    let title: LocalizedStringKey
    let existingItems: [Item]
    let baseName: String
    let placeholder: String
    let allowedSchemes: [String]?
    let examples: [(LocalizedStringKey, String)]
    @Binding var presenting: Bool
    let onCreate: (String, String) -> Void
    @State private var existingNames: [String] = []
    @State private var name = ""
    @State private var url = ""

    private func urlError() -> String? {
        let url = cleanUrl(url: url)
        if url.isEmpty {
            return nil
        }
        return isValidUrl(url: url, allowedSchemes: allowedSchemes)
    }

    private func createDisabled() -> Bool {
        nameInUseError(name: name.trim(), existingNames: existingNames) != nil || cleanUrl(url: url)
            .isEmpty || urlError() != nil
    }

    private func create() {
        let name = makeCreateName(name: name, baseName: baseName, existingNames: existingItems)
        presenting = false
        onCreate(name, cleanUrl(url: url))
    }

    var body: some View {
        Form {
            CreateNameSectionView(name: $name, baseName: baseName, existingNames: existingNames)
            Section {
                TextField(placeholder, text: $url)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                if !examples.isEmpty {
                    UrlExamplesButtonView(examples: examples)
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
            existingNames = existingItems.map(\.name)
        }
        .navigationTitle(title)
        .toolbar {
            CloseToolbar(presenting: $presenting)
        }
    }
}

struct CreateNameUrlSheetView<Item: Named>: View {
    let title: LocalizedStringKey
    let existingItems: [Item]
    let baseName: String
    let placeholder: String
    let allowedSchemes: [String]?
    let examples: [(LocalizedStringKey, String)]
    @Binding var presenting: Bool
    let onCreate: (String, String) -> Void

    var body: some View {
        NavigationStack {
            CreateNameUrlView(title: title,
                              existingItems: existingItems,
                              baseName: baseName,
                              placeholder: placeholder,
                              allowedSchemes: allowedSchemes,
                              examples: examples,
                              presenting: $presenting,
                              onCreate: onCreate)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}
