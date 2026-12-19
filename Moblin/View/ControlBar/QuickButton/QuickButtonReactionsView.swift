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
                    Text(reaction.toString())
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, minHeight: 44)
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
