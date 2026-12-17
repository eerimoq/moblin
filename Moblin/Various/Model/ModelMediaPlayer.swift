import CoreMedia
import Foundation

@MainActor
class MediaPlayerPlayer: ObservableObject {
    @Published var playing = false
    @Published var position: Float = 0
    @Published var time = "0:00"
    @Published var fileName = "Media name"
    @Published var seeking = false
}

extension Model {
    func initMediaPlayers() {
        for settings in database.mediaPlayers.players {
            addMediaPlayer(settings: settings)
        }
        removeUnusedMediaPlayerFiles()
    }

    func reloadMediaPlayers() {
        for player in mediaPlayers.values {
            player.unload()
        }
        mediaPlayers.removeAll()
        initMediaPlayers()
    }

    private func removeUnusedMediaPlayerFiles() {
        for mediaId in mediaStorage.ids() {
            var found = false
            for player in database.mediaPlayers.players
                where player.playlist.contains(where: { $0.id == mediaId })
            {
                found = true
            }
            if !found {
                mediaStorage.remove(id: mediaId)
            }
        }
    }

    func addMediaPlayer(settings: SettingsMediaPlayer) {
        let mediaPlayer = MediaPlayer(settings: settings,
                                      mediaStorage: mediaStorage,
                                      colorRange: stream.colorRange)
        mediaPlayer.delegate = self
        mediaPlayers[settings.id] = mediaPlayer
    }

    func deleteMediaPlayer(playerId: UUID) {
        mediaPlayers.removeValue(forKey: playerId)
    }

    func updateMediaPlayerSettings(playerId: UUID, settings: SettingsMediaPlayer) {
        mediaPlayers[playerId]?.updateSettings(settings: settings)
    }

    func mediaPlayerTogglePlaying() {
        _ = setMediaPlayerPlaying(on: !mediaPlayerPlayer.playing)
    }

    func setMediaPlayerPlaying(on: Bool) -> Bool {
        guard let mediaPlayer = getCurrentMediaPlayer() else {
            return false
        }
        if on {
            mediaPlayer.play()
        } else {
            mediaPlayer.pause()
        }
        mediaPlayerPlayer.playing = on
        return true
    }

    func mediaPlayerNext() {
        getCurrentMediaPlayer()?.next()
    }

    func mediaPlayerPrevious() {
        getCurrentMediaPlayer()?.previous()
    }

    func mediaPlayerSeek(position: Double) {
        getCurrentMediaPlayer()?.seek(position: position)
    }

    func mediaPlayerSetSeeking(on: Bool) {
        getCurrentMediaPlayer()?.setSeeking(on: on)
    }

    private func getCurrentMediaPlayer() -> MediaPlayer? {
        guard let scene = getSelectedScene(), scene.videoSource.cameraPosition == .mediaPlayer,
              let mediaPlayerSettings = getMediaPlayer(id: scene.videoSource.mediaPlayerCameraId)
        else {
            return nil
        }
        return mediaPlayers[mediaPlayerSettings.id]
    }

    func deactivateAllMediaPlayers() {
        for mediaPlayer in mediaPlayers.values {
            mediaPlayer.deactivate()
        }
    }

    func updateMediaPlayerVideoSources() {
        videoSources.mediaPlayer = database.mediaPlayers.players.map {
            Camera(id: $0.id.uuidString, name: $0.camera())
        }
    }

    func updateMediaPlayerVideoSourcesAndMics() {
        updateMediaPlayerVideoSources()
        updateMediaPlayerMics()
    }

    func getMediaPlayer(idString: String) -> SettingsMediaPlayer? {
        database.mediaPlayers.players.first {
            idString == $0.id.uuidString
        }
    }

    func getMediaPlayer(id: UUID) -> SettingsMediaPlayer? {
        database.mediaPlayers.players.first {
            $0.id == id
        }
    }
}

extension Model: MediaPlayerDelegate {
    nonisolated func mediaPlayerFileLoaded(playerId: UUID, name: String) {
        let name = "Media player: \(name)"
        let latency = mediaPlayerLatency
        media.addBufferedVideo(cameraId: playerId, name: name, latency: latency)
        media.addBufferedAudio(cameraId: playerId, name: name, latency: latency)
    }

    nonisolated func mediaPlayerFileUnloaded(playerId: UUID) {
        media.removeBufferedVideo(cameraId: playerId)
        media.removeBufferedAudio(cameraId: playerId)
    }

    nonisolated func mediaPlayerStateUpdate(
        playerId _: UUID,
        name: String,
        playing: Bool,
        position: Double,
        time: String
    ) {
        DispatchQueue.main.async {
            self.mediaPlayerPlayer.playing = playing
            self.mediaPlayerPlayer.fileName = name
            if !self.mediaPlayerPlayer.seeking {
                self.mediaPlayerPlayer.position = Float(position)
            }
            self.mediaPlayerPlayer.time = time
        }
    }

    nonisolated func mediaPlayerVideoBuffer(playerId: UUID, sampleBuffer: CMSampleBuffer) {
        media.appendBufferedVideoSampleBuffer(cameraId: playerId, sampleBuffer: sampleBuffer)
    }

    nonisolated func mediaPlayerAudioBuffer(playerId: UUID, sampleBuffer: CMSampleBuffer) {
        media.appendBufferedAudioSampleBuffer(cameraId: playerId, sampleBuffer: sampleBuffer)
    }
}
