import AVFoundation
@testable import Moblin
import Testing

private func makeSettings(bitrate: UInt32,
                          videoSize: CMVideoDimensions,
                          adaptiveResolution: Bool,
                          thresholdsFactor: Double) -> VideoEncoderSettings
{
    var settings = VideoEncoderSettings()
    settings.videoSize = videoSize
    settings.bitrate = bitrate
    settings.adaptiveResolution = adaptiveResolution
    settings.updateAdtaptiveResolutionThresholds(factor: thresholdsFactor)
    return settings
}

struct AdaptiveResolutionSuite {
    struct SizeCase: CustomTestStringConvertible {
        let name: String
        let bitrate: UInt32
        var videoSize = CMVideoDimensions(width: 1920, height: 1080)
        var adaptiveResolution = true
        var thresholdsFactor = 1.0
        let expected: CMVideoDimensions

        var testDescription: String {
            name
        }

        func settings() -> VideoEncoderSettings {
            makeSettings(bitrate: bitrate,
                         videoSize: videoSize,
                         adaptiveResolution: adaptiveResolution,
                         thresholdsFactor: thresholdsFactor)
        }
    }

    @Test(arguments: [
        SizeCase(name: "Just below 160p threshold",
                 bitrate: 99999,
                 expected: .init(width: 284, height: 160)),
        SizeCase(name: "At 160p threshold",
                 bitrate: 100_000,
                 expected: .init(width: 640, height: 360)),
        SizeCase(name: "Just below 360p threshold",
                 bitrate: 249_999,
                 expected: .init(width: 640, height: 360)),
        SizeCase(name: "At 360p threshold",
                 bitrate: 250_000,
                 expected: .init(width: 854, height: 480)),
        SizeCase(name: "Just below 480p threshold",
                 bitrate: 499_999,
                 expected: .init(width: 854, height: 480)),
        SizeCase(name: "At 480p threshold",
                 bitrate: 500_000,
                 expected: .init(width: 1280, height: 720)),
        SizeCase(name: "Just below 720p threshold",
                 bitrate: 749_999,
                 expected: .init(width: 1280, height: 720)),
        SizeCase(name: "At 720p threshold",
                 bitrate: 750_000,
                 expected: .init(width: 1920, height: 1080)),
        SizeCase(name: "4K just below 1080p threshold",
                 bitrate: 1_499_999,
                 videoSize: .init(width: 3840, height: 2160),
                 expected: .init(width: 1920, height: 1080)),
        SizeCase(name: "4K at 1080p threshold",
                 bitrate: 1_500_000,
                 videoSize: .init(width: 3840, height: 2160),
                 expected: .init(width: 3840, height: 2160)),
        SizeCase(name: "Portrait",
                 bitrate: 300_000,
                 videoSize: .init(width: 1080, height: 1920),
                 expected: .init(width: 480, height: 854)),
        SizeCase(name: "Never larger than 720p stream",
                 bitrate: 1_000_000,
                 videoSize: .init(width: 1280, height: 720),
                 expected: .init(width: 1280, height: 720)),
        SizeCase(name: "Never larger than 360p stream",
                 bitrate: 600_000,
                 videoSize: .init(width: 640, height: 360),
                 expected: .init(width: 640, height: 360)),
        SizeCase(name: "Just below 160p threshold with factor 2",
                 bitrate: 199_999,
                 thresholdsFactor: 2,
                 expected: .init(width: 284, height: 160)),
        SizeCase(name: "At 160p threshold with factor 2",
                 bitrate: 200_000,
                 thresholdsFactor: 2,
                 expected: .init(width: 640, height: 360)),
        SizeCase(name: "Disabled",
                 bitrate: 50000,
                 adaptiveResolution: false,
                 expected: .init(width: 1920, height: 1080)),
    ])
    func size(testCase: SizeCase) {
        #expect(AdaptiveResolution().update(settings: testCase.settings()) == testCase.expected)
    }
}
