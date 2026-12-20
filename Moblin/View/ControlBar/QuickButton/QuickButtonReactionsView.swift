import SwiftUI

private struct ReactionsGridView: View {
    let model: Model
    let reactions: [SettingsReaction]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) {
            ForEach(reactions, id: \.self) { reaction in
                Button {
                    model.triggerReaction(reaction: reaction)
                } label: {
                    VStack(spacing: 4) {
                        Image(reaction.image())
                            .resizable()
                            .scaledToFit()
                            .frame(height: 50)
                        Text(reaction.toString())
                            .font(.caption)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
    }
}

struct QuickButtonReactionsView: View {
    let model: Model

    var body: some View {
        Form {
            if #available(iOS 17, *) {
                Section {
                    ReactionsGridView(
                        model: model,
                        reactions: SettingsReaction.allCases.filter { $0.isApple() }
                    )
                } header: {
                    Text("Apple")
                } footer: {
                    Text("Only works with the front camera.")
                }
            }
            Section {
                ReactionsGridView(model: model, reactions: SettingsReaction.allCases.filter { !$0.isApple() })
            } header: {
                Text("Moblin")
            } footer: {
                Text("Only works on faces in video sources with face effects enabled.")
            }
            FeatureVideosSectionView(videos: [.reactions])
        }
        .navigationTitle("Reactions")
    }
}
