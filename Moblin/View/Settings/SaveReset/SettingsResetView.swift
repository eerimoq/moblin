import SwiftUI

struct SettingsResetView: View {
    let model: Model
    @State private var presentingResetConfirm: Bool = false

    var body: some View {
        HCenter {
            Button("Reset settings", role: .destructive) {
                presentingResetConfirm = true
            }
            .confirmationDialog("Are you sure?",
                                isPresented: $presentingResetConfirm,
                                titleVisibility: .visible)
            {
                Button("Reset settings", role: .destructive) {
                    model.resetSettings()
                }
            }
        }
    }
}
