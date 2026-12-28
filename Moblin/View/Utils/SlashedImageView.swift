import SwiftUI

private struct SlashShape: Shape {
    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height) * 0.85
        var path = Path()
        path.move(to: CGPoint(x: rect.midX - side / 2, y: rect.midY - side / 2))
        path.addLine(to: CGPoint(x: rect.midX + side / 2, y: rect.midY + side / 2))
        return path
    }
}

struct SlashedImageView: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .mask {
                Rectangle()
                    .overlay {
                        SlashShape()
                            .stroke(style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
            }
            .overlay {
                SlashShape()
                    .stroke(style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            }
    }
}
