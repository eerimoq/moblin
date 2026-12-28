import SwiftUI

struct PositionEditView: View {
    let title: LocalizedStringKey
    @Binding var number: Double
    let onSubmit: () -> Void
    let incrementImageName: String
    let decrementImageName: String
    let mirror: Bool
    let total: Double
    var onEditing: (Bool) -> Void = { _ in }

    var body: some View {
        ValueEditCompactView(
            title: title,
            number: $number,
            minimum: -100,
            maximum: 100,
            total: total,
            onSubmit: onSubmit,
            incrementImageName: incrementImageName,
            decrementImageName: decrementImageName,
            mirror: mirror,
            onEditing: onEditing
        )
    }
}
