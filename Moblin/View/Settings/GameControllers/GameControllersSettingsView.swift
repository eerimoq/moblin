import SwiftUI

struct GameControllersSettingsView: View {
    let model: Model
    @ObservedObject var gameControllers: SettingsGameControllers

    private func gameControllerIndex(gameController: SettingsGameController) -> Int {
        if let index = gameControllers.controllers.firstIndex(where: { gameController2 in
            gameController.id == gameController2.id
        }) {
            index + 1
        } else {
            1
        }
    }

    var body: some View {
        Form {
            Section {
                TradingCardView(name: "GameController",
                                background: Color(red: 0x8F / 255, green: 0xBC / 255, blue: 0xF0 / 255))
            }
            Section {
                Text("Use game controllers to zoom, set scene, and more, from a distance.")
            }
            Section {
                List {
                    ForEach(gameControllers.controllers) { gameController in
                        NavigationLink {
                            GameControllersControllerSettingsView(
                                model: model,
                                gameController: gameController
                            )
                        } label: {
                            Text("Controller \(gameControllerIndex(gameController: gameController))")
                        }
                        .contextMenuDeleteButton {
                            gameControllers.controllers.removeAll { $0.id == gameController.id }
                        }
                    }
                    .onDelete { indexSet in
                        gameControllers.controllers.remove(atOffsets: indexSet)
                    }
                }
                CreateButtonView {
                    gameControllers.controllers.append(SettingsGameController())
                }
            } footer: {
                SwipeLeftToDeleteHelpView(kind: String(localized: "a controller"))
            }
        }
        .navigationTitle("Game controllers")
    }
}
