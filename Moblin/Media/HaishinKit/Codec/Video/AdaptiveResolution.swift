import CoreMedia

struct AdaptiveResolution {
    private var videoSize = CMVideoDimensions(width: 0, height: 0)
    private var latestChangeTime: Double?

    mutating func update(settings: VideoEncoderSettings,
                         presentationTimeStamp: CMTime) -> CMVideoDimensions
    {
        guard settings.adaptiveResolution else {
            return settings.videoSize
        }
        let newVideoSize = getVideoSize(settings: settings)
        guard newVideoSize != videoSize else {
            return videoSize
        }
        let time = presentationTimeStamp.seconds
        if newVideoSize.height > videoSize.height, let latestChangeTime, time - latestChangeTime < 3 {
            return videoSize
        }
        videoSize = newVideoSize
        latestChangeTime = time
        return videoSize
    }

    private func getVideoSize(settings: VideoEncoderSettings) -> CMVideoDimensions {
        guard let videoSize = getBitrateVideoSize(settings: settings),
              videoSize.height <= settings.videoSize.height
        else {
            return settings.videoSize
        }
        return videoSize
    }

    private func getBitrateVideoSize(settings: VideoEncoderSettings) -> CMVideoDimensions? {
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
