import SwiftUI

private struct ReactionsGridView: View {
    let model: Model
    let reactions: [SettingsReaction]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) {
            ForEach(reactions, id: \.self) { reaction in
                BoardButtonView(image: reaction.image(), title: reaction.toString()) {
                    model.triggerReaction(reaction: reaction)
                }
            }
        }
        .boardGrid()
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
