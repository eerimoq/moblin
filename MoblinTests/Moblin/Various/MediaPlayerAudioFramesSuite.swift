import AVFoundation
@testable import Moblin
import Testing

private struct Input {
    let start: Int
    let count: Int
}

private let uneven = [Input(start: 0, count: 8192), Input(start: 8192, count: 1500)]
private let shortGap = [
    Input(start: 0, count: 1040),
    Input(start: 1050, count: 600),
    Input(start: 1645, count: 403),
]

private struct OutputBlock: Equatable {
    let start: Int64
    let count: UInt32
}

private struct BlockCase: CustomTestStringConvertible {
    let testDescription: String
    let inputs: [Input]
    let starts: [Int64]
}

private struct SampleCase: CustomTestStringConvertible {
    let testDescription: String
    let inputs: [Input]
    let channels: UInt32
    let samples: [Float]
}

private func unevenSamples() -> [Float] {
    (1 ... 9692).map(Float.init) + Array(repeating: 0, count: 548)
}

private func samplesWithShortGap() -> [Float] {
    (1 ... 1040).map(Float.init) + Array(repeating: 0, count: 10) + (1051 ... 2048).map(Float.init)
}

private func makeInput(_ input: Input, channels: UInt32) throws -> CMSampleBuffer {
    let sampleRate: CMTimeScale = 48000
    let format = try #require(AVAudioFormat(commonFormat: .pcmFormatFloat32,
                                            sampleRate: Double(sampleRate),
                                            channels: channels,
                                            interleaved: true))
    let pcm = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: UInt32(input.count)))
    pcm.frameLength = UInt32(input.count)
    let samples = try #require(pcm.floatChannelData?[0])
    for index in 0 ..< input.count {
        let value = Float(input.start + index + 1)
        samples[index * Int(channels)] = value
        if channels == 2 {
            samples[index * 2 + 1] = -value
        }
    }
    return try #require(pcm.makeSampleBuffer(CMTime(value: Int64(input.start), timescale: sampleRate)))
}

struct MediaPlayerAudioFramesSuite {
    @Test(arguments: [
        BlockCase(testDescription: "uneven buffers plus a padded tail",
                  inputs: uneven,
                  starts: Array(stride(from: 0, to: 10240, by: 1024)).map(Int64.init)),
        BlockCase(testDescription: "short gap and overlapping samples", inputs: shortGap, starts: [0, 1024]),
        BlockCase(testDescription: "long gap preserves the next timestamp",
                  inputs: [Input(start: 0, count: 1040), Input(start: 6400, count: 2048)],
                  starts: [0, 1024, 6400, 7424]),
    ])
    private func emitsFixedSizeBlocksAtSourcePositions(testCase: BlockCase) throws {
        let inputs = try testCase.inputs.map { try makeInput($0, channels: 2) }
        let player = try #require(MediaPlayerAudioFrames(sampleBuffer: inputs[0]))
        var blocks: [OutputBlock] = []
        func collect(_ buffer: AVAudioPCMBuffer, _ time: CMTime) {
            blocks.append(OutputBlock(start: time.value, count: buffer.frameLength))
        }

        inputs.forEach { player.append($0, output: collect) }
        player.finish(output: collect)
        player.finish(output: collect)

        #expect(blocks == testCase.starts.map { OutputBlock(start: $0, count: 1024) })
    }

    @Test(arguments: [
        SampleCase(testDescription: "uneven mono buffers",
                   inputs: uneven,
                   channels: 1,
                   samples: unevenSamples()),
        SampleCase(testDescription: "uneven stereo buffers",
                   inputs: uneven,
                   channels: 2,
                   samples: unevenSamples().flatMap { [$0, -$0] }),
        SampleCase(testDescription: "fill a short gap and trim overlapping samples",
                   inputs: shortGap,
                   channels: 1,
                   samples: samplesWithShortGap()),
    ])
    private func preservesSamplesAndPadsOnlyMissingValues(testCase: SampleCase) throws {
        let inputs = try testCase.inputs.map { try makeInput($0, channels: testCase.channels) }
        let player = try #require(MediaPlayerAudioFrames(sampleBuffer: inputs[0]))
        var samples: [Float] = []
        func collect(_ buffer: AVAudioPCMBuffer, _: CMTime) {
            samples += UnsafeBufferPointer(start: buffer.floatChannelData?[0],
                                           count: Int(buffer.frameLength * testCase.channels))
        }

        inputs.forEach { player.append($0, output: collect) }
        player.finish(output: collect)

        #expect(samples == testCase.samples)
    }

    @Test
    func finalPositionIncludesPadding() throws {
        let input = try makeInput(Input(start: 0, count: 1040), channels: 1)
        let player = try #require(MediaPlayerAudioFrames(sampleBuffer: input))

        player.append(input) { _, _ in }
        player.finish { _, _ in }

        #expect(player.end.value == 2048)
    }
}
