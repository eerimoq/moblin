import AVFAudio
import SwiftUI
import UniformTypeIdentifiers

@MainActor
private func loadSound(model: Model, soundId: UUID) -> AudioPlayer? {
    guard let url = model.makeAlertSoundUrl(soundId: soundId) else {
        return nil
    }
    return try? AudioPlayer(contentsOf: url)
}

private struct CustomSoundView: View {
    @EnvironmentObject var model: Model
    let media: SettingsAlertsMediaGalleryItem
    @State var showPicker = false
    @State var audioPlayer: AudioPlayer?

    private func onUrl(url: URL) {
        model.alertMediaStorage.add(id: media.id, url: url)
        audioPlayer = loadSound(model: model, soundId: media.id)
        model.updateAlertsSettings()
    }

    var body: some View {
        Form {
            Section {
                TextEditNavigationView(
                    title: String(localized: "Name"),
                    value: media.name,
                    onSubmit: {
                        media.name = $0
                    }
                )
            }
            Section {
                if let audioPlayer {
                    TextButtonView("Play") {
                        audioPlayer.play()
                    }
                }
            }
            Section {
                Button {
                    showPicker = true
                    model.onDocumentPickerUrl = onUrl
                } label: {
                    HCenter {
                        if audioPlayer != nil {
                            Text("Select another sound")
                        } else {
                            Text("Select sound")
                        }
                    }
                }
                .sheet(isPresented: $showPicker) {
                    DocumentPickerView(model: model, types: [.audio])
                }
            }
        }
        .navigationTitle("Sound")
    }
}

private struct SoundGalleryItemView: View {
    let model: Model
    @ObservedObject var sound: SettingsAlertsMediaGalleryItem

    var body: some View {
        NavigationLink {
            CustomSoundView(
                media: sound,
                audioPlayer: loadSound(model: model, soundId: sound.id)
            )
        } label: {
            Text(sound.name)
        }
    }
}

struct SoundGalleryView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var gallery: SettingsAlertsMediaGallery
    let onDeleted: () -> Void

    private func deleteSound(at offsets: IndexSet) {
        gallery.customSounds.remove(atOffsets: offsets)
        model.fixAlertMedias()
        onDeleted()
    }

    var body: some View {
        Form {
            Section {
                List {
                    ForEach(gallery.customSounds) { sound in
                        SoundGalleryItemView(model: model, sound: sound)
                            .contextMenuDeleteButton {
                                if let offsets = makeOffsets(gallery.customSounds, sound.id) {
                                    deleteSound(at: offsets)
                                }
                            }
                    }
                    .onDelete(perform: deleteSound)
                }
                TextButtonView("Add") {
                    gallery.customSounds.append(SettingsAlertsMediaGalleryItem(name: "My sound"))
                }
            } footer: {
                SwipeLeftToDeleteHelpView(kind: String(localized: "a sound"))
            }
        }
        .navigationTitle("My sounds")
    }
}

@MainActor
private var player: AudioPlayer?

private struct SoundSelectorView: View {
    let model: Model
    @ObservedObject var gallery: SettingsAlertsMediaGallery
    @Binding var soundId: UUID?

    var body: some View {
        Form {
            Section {
                Picker("", selection: $soundId) {
                    ForEach(gallery.allSounds()) { sound in
                        HStack {
                            Text(sound.name)
                            Spacer()
                            Button {
                                player = loadSound(model: model, soundId: sound.id)
                                player?.play()
                            } label: {
                                Image(systemName: "play.fill")
                            }
                        }
                        .tag(sound.id as UUID?)
                    }
                    Text("-- None --")
                        .tag(nil as UUID?)
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            Section {
                NavigationLink {
                    SoundGalleryView(gallery: gallery) {}
                } label: {
                    Text("My sounds")
                }
            }
        }
        .onDisappear {
            player = nil
        }
        .navigationTitle("Sound")
    }
}

struct SoundSelectorNavigationView: View {
    let model: Model
    @ObservedObject var gallery: SettingsAlertsMediaGallery
    let title: LocalizedStringKey
    @Binding var soundId: UUID?

    private func soundName() -> String {
        gallery.allSounds().first(where: { $0.id == soundId })?.name ?? String(localized: "-- None --")
    }

    var body: some View {
        NavigationLink {
            SoundSelectorView(model: model, gallery: gallery, soundId: $soundId)
        } label: {
            TextItemLocalizedView(name: title, value: soundName())
        }
    }
}
