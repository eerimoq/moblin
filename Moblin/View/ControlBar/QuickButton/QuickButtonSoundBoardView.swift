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
    case "Applause":
        "SoundApplause"
    case "Cheering":
        "SoundCheering"
    case "Crowd cheer":
        "SoundCrowdCheer"
    case "Crowd gasp":
        "SoundCrowdGasp"
    case "Aww":
        "SoundAww"
    case "Boo":
        "SoundBoo"
    case "Tada":
        "SoundTada"
    case "Fanfare":
        "SoundFanfare"
    case "Sad trombone":
        "SoundSadTrombone"
    case "Drum roll":
        "SoundDrumRoll"
    case "Rimshot":
        "SoundRimshot"
    case "Airhorn":
        "SoundAirhorn"
    case "Referee whistle":
        "SoundRefereeWhistle"
    case "Wolf whistle":
        "SoundWolfWhistle"
    case "Boxing bell":
        "SoundBoxingBell"
    case "Crickets":
        "SoundCrickets"
    case "Heartbeat":
        "SoundHeartbeat"
    case "Glass shattering":
        "SoundGlassShattering"
    case "Splash":
        "SoundSplash"
    case "Burp":
        "SoundBurp"
    case "Rooster":
        "SoundRooster"
    case "Cow moo":
        "SoundCowMoo"
    case "Sheep":
        "SoundSheep"
    default:
        "SoundCustom"
    }
}

private enum SoundGroup: CaseIterable {
    case fartsAndBurps
    case crowd
    case animals
    case moments
    case signals
    case effects

    func toString() -> String {
        switch self {
        case .fartsAndBurps:
            String(localized: "Farts and burps")
        case .crowd:
            String(localized: "Crowd")
        case .animals:
            String(localized: "Animals")
        case .moments:
            String(localized: "Moments")
        case .signals:
            String(localized: "Signals")
        case .effects:
            String(localized: "Effects")
        }
    }
}

private func bundledSoundGroup(name: String) -> SoundGroup {
    switch name {
    case "Fart", "Fart 2", "Bad chili fart", "Perfect fart", "Burp":
        .fartsAndBurps
    case "Applause", "Cheering", "Crowd cheer", "Crowd gasp", "Aww", "Boo":
        .crowd
    case "Crickets", "Rooster", "Cow moo", "Sheep":
        .animals
    case "Tada", "Fanfare", "Level up", "Sad trombone", "Drum roll", "Rimshot", "SFX magic":
        .moments
    case "Airhorn", "Referee whistle", "Wolf whistle", "Boxing bell", "Dingaling", "Notification",
         "Notification 2", "Cash register", "Coin dropping":
        .signals
    default:
        .effects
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

private struct SoundGroupView: View {
    let model: Model
    let title: String
    let sounds: [SettingsAlertsMediaGalleryItem]
    let image: (String) -> String

    var body: some View {
        Section {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) {
                ForEach(sounds) { sound in
                    SoundView(model: model, sound: sound, image: image(sound.name))
                }
            }
            .boardGrid()
        } header: {
            Text(title)
        }
    }
}

struct QuickButtonSoundBoardView: View {
    let model: Model
    @ObservedObject var gallery: SettingsAlertsMediaGallery

    var body: some View {
        Form {
            if !gallery.customSounds.isEmpty {
                SoundGroupView(model: model,
                               title: String(localized: "My sounds"),
                               sounds: gallery.customSounds,
                               image: { _ in "SoundCustom" })
            }
            ForEach(SoundGroup.allCases, id: \.self) { group in
                SoundGroupView(model: model,
                               title: group.toString(),
                               sounds: gallery.bundledSounds
                                   .filter { bundledSoundGroup(name: $0.name) == group },
                               image: bundledSoundImage)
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
