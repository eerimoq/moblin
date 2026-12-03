import SwiftUI

func nameInUseError(name: String, existingNames: [String]) -> String? {
    if existingNames.contains(name) {
        return String(localized: "The name '\(name)' is already in use.")
    }
    return nil
}

struct NameEditView: View {
    @Binding var name: String
    var existingNames: [any Named] = []

    private func onChange(value: String) -> String? {
        if value.isEmpty {
            String(localized: "Empty names are not allowed.")
        } else if value == name {
            nil
        } else {
            nameInUseError(name: value, existingNames: existingNames.map(\.name))
        }
    }

    var body: some View {
        NavigationLink {
            TextEditView(title: String(localized: "Name"), value: name, capitalize: true,
                         onChange: onChange)
            {
                name = $0
            }
        } label: {
            TextItemLocalizedView(name: "Name", value: name)
        }
    }
}

func makeCreateName(name: String, baseName: String, existingNames: [some Named]) -> String {
    let name = name.trim()
    if name.isEmpty {
        return makeUniqueName(name: baseName, existingNames: existingNames)
    }
    return name
}
