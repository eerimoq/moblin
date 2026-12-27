import CoreMedia

struct AdaptiveResolution {
    func update(settings: VideoEncoderSettings) -> CMVideoDimensions {
        guard settings.adaptiveResolution,
              let videoSize = getVideoSize(settings: settings),
              videoSize.height <= settings.videoSize.height
        else {
            return settings.videoSize
        }
        return videoSize
    }

    private func getVideoSize(settings: VideoEncoderSettings) -> CMVideoDimensions? {
        if settings.bitrate < settings.adaptiveResolution160Threshold {
            settings.videoSize.convertTo(dimension: 160)
        } else if settings.bitrate < settings.adaptiveResolution360Threshold {
            settings.videoSize.convertTo(dimension: 360)
        } else if settings.bitrate < settings.adaptiveResolution480Threshold {
            settings.videoSize.convertTo(dimension: 480)
        } else if settings.bitrate < settings.adaptiveResolution720Threshold {
            settings.videoSize.convertTo(dimension: 720)
        } else if settings.bitrate < settings.adaptiveResolution1080Threshold {
            settings.videoSize.convertTo(dimension: 1080)
        } else {
            settings.videoSize
        }
    }
}
