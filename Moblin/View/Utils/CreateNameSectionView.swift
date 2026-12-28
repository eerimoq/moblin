import SwiftUI

struct CreateNameSectionView: View {
    @Binding var name: String
    let baseName: String
    let existingNames: [String]

    var body: some View {
        Section {
            TextField(baseName, text: $name)
                .disableAutocorrection(true)
        } header: {
            Text("Name")
        } footer: {
            if let message = nameInUseError(name: name.trim(), existingNames: existingNames) {
                Text(message)
                    .foregroundStyle(.red)
                    .bold()
            }
        }
    }
}
