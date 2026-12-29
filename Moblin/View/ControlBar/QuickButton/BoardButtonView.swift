import SwiftUI

private let boardButtonCornerRadius = 16.0

struct BoardButtonView: View {
    let image: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            VStack(spacing: 4) {
                Color(.systemGray5)
                    .aspectRatio(1.5, contentMode: .fit)
                    .overlay {
                        Image(image)
                            .resizable()
                            .scaledToFit()
                    }
                    .clipShape(RoundedRectangle(cornerRadius: boardButtonCornerRadius))
                    .overlay {
                        RoundedRectangle(cornerRadius: boardButtonCornerRadius)
                            .strokeBorder(Color.primary.opacity(0.25), lineWidth: 1)
                    }
                Text(title)
                    .font(.caption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .buttonStyle(.plain)
    }
}
