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

private struct Step {
    let bitrate: UInt32
    let time: Double
}

private func makeAdaptiveResolution(steps: [Step]) -> AdaptiveResolution {
    var adaptiveResolution = AdaptiveResolution()
    for step in steps {
        _ = adaptiveResolution.update(settings: makeSettings(bitrate: step.bitrate,
                                                             videoSize: .init(width: 1920, height: 1080),
                                                             adaptiveResolution: true,
                                                             thresholdsFactor: 1),
                                      presentationTimeStamp: CMTime(seconds: step.time))
    }
    return adaptiveResolution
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
        var adaptiveResolution = AdaptiveResolution()
        #expect(adaptiveResolution.update(settings: testCase.settings(),
                                          presentationTimeStamp: .zero) == testCase.expected)
    }

    struct ChangeCase: CustomTestStringConvertible {
        let name: String
        fileprivate let steps: [Step]
        let bitrate: UInt32
        let time: Double
        var adaptiveResolution = true
        let expected: CMVideoDimensions

        var testDescription: String {
            name
        }

        func settings() -> VideoEncoderSettings {
            makeSettings(bitrate: bitrate,
                         videoSize: .init(width: 1920, height: 1080),
                         adaptiveResolution: adaptiveResolution,
                         thresholdsFactor: 1)
        }
    }

    @Test(arguments: [
        ChangeCase(name: "Down during hold-off is immediate",
                   steps: [.init(bitrate: 1_000_000, time: 100)],
                   bitrate: 300_000,
                   time: 100.1,
                   expected: .init(width: 854, height: 480)),
        ChangeCase(name: "Down again during hold-off is immediate",
                   steps: [.init(bitrate: 1_000_000, time: 100), .init(bitrate: 300_000, time: 105)],
                   bitrate: 200_000,
                   time: 105.1,
                   expected: .init(width: 640, height: 360)),
        ChangeCase(name: "Up just before hold-off end is held",
                   steps: [.init(bitrate: 300_000, time: 100)],
                   bitrate: 1_000_000,
                   time: 102.9,
                   expected: .init(width: 854, height: 480)),
        ChangeCase(name: "Up at hold-off end",
                   steps: [.init(bitrate: 300_000, time: 100)],
                   bitrate: 1_000_000,
                   time: 103,
                   expected: .init(width: 1920, height: 1080)),
        ChangeCase(name: "Up just before hold-off end after down is held",
                   steps: [.init(bitrate: 1_000_000, time: 100), .init(bitrate: 300_000, time: 105)],
                   bitrate: 1_000_000,
                   time: 107.9,
                   expected: .init(width: 854, height: 480)),
        ChangeCase(name: "Up at hold-off end after down",
                   steps: [.init(bitrate: 1_000_000, time: 100), .init(bitrate: 300_000, time: 105)],
                   bitrate: 1_000_000,
                   time: 108,
                   expected: .init(width: 1920, height: 1080)),
        ChangeCase(name: "Dip restarts hold-off",
                   steps: [
                       .init(bitrate: 300_000, time: 100),
                       .init(bitrate: 1_000_000, time: 101),
                       .init(bitrate: 300_000, time: 102),
                   ],
                   bitrate: 1_000_000,
                   time: 104.9,
                   expected: .init(width: 854, height: 480)),
        ChangeCase(name: "Up at hold-off end after dip",
                   steps: [
                       .init(bitrate: 300_000, time: 100),
                       .init(bitrate: 1_000_000, time: 101),
                       .init(bitrate: 300_000, time: 102),
                   ],
                   bitrate: 1_000_000,
                   time: 105,
                   expected: .init(width: 1920, height: 1080)),
        ChangeCase(name: "Up just below threshold is held",
                   steps: [.init(bitrate: 300_000, time: 100)],
                   bitrate: 499_999,
                   time: 110,
                   expected: .init(width: 854, height: 480)),
        ChangeCase(name: "Up at threshold",
                   steps: [.init(bitrate: 300_000, time: 100)],
                   bitrate: 500_000,
                   time: 110,
                   expected: .init(width: 1280, height: 720)),
        ChangeCase(name: "Disabled during hold-off",
                   steps: [.init(bitrate: 300_000, time: 100)],
                   bitrate: 300_000,
                   time: 100.1,
                   adaptiveResolution: false,
                   expected: .init(width: 1920, height: 1080)),
    ])
    func change(testCase: ChangeCase) {
        var adaptiveResolution = makeAdaptiveResolution(steps: testCase.steps)
        #expect(adaptiveResolution.update(settings: testCase.settings(),
                                          presentationTimeStamp: CMTime(seconds: testCase.time)) == testCase
                .expected)
    }
}
