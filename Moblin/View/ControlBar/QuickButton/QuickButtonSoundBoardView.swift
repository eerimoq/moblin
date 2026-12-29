import SwiftUI

private func bundledSoundImage(name: String) -> String {
    switch name {
    case "Notification 2":
        "SoundNotification2"
    case "Boing":
        "SoundBoing"
    case "Cash register":
        "SoundCashRegister"
    case "Dingaling":
        "SoundDingaling"
    case "Level up":
        "SoundLevelUp"
    case "Notification":
        "SoundNotification"
    case "SFX magic":
        "SoundSfxMagic"
    case "Whoosh":
        "SoundWhoosh"
    case "Coin dropping":
        "SoundCoinDropping"
    case "Fart":
        "SoundFart"
    case "Fart 2":
        "SoundFart2"
    case "Bad chili fart":
        "SoundBadChiliFart"
    case "Perfect fart":
        "SoundPerfectFart"
    default:
        "SoundCustom"
    }
}

private struct SoundView: View {
    let model: Model
    @ObservedObject var sound: SettingsAlertsMediaGalleryItem
    let image: String

    var body: some View {
        BoardButtonView(image: image, title: sound.name) {
            model.playSoundBoardSound(soundId: sound.id)
        }
    }
}

struct QuickButtonSoundBoardView: View {
    let model: Model
    @ObservedObject var gallery: SettingsAlertsMediaGallery

    var body: some View {
        Form {
            Section {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) {
                    ForEach(gallery.bundledSounds) { sound in
                        SoundView(model: model, sound: sound, image: bundledSoundImage(name: sound.name))
                    }
                    ForEach(gallery.customSounds) { sound in
                        SoundView(model: model, sound: sound, image: "SoundCustom")
                    }
                }
                .boardGrid()
            }
            ShortcutSectionView {
                NavigationLink {
                    SoundGalleryView(gallery: gallery) {}
                } label: {
                    Label("My sounds", systemImage: "speaker.wave.2")
                }
            }
        }
        .navigationTitle("Sound board")
    }
}
