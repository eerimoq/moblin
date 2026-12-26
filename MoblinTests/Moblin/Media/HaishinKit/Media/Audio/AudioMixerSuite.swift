import AVFoundation
@testable import Moblin
import Testing

private let startIndex: Int64 = 480_000
private let cameraId = UUID()

struct AudioMixerSuite {
    struct FormatCase: CustomTestStringConvertible {
        let buffered: Bool
        let commonFormat: AVAudioCommonFormat
        let numberOfChannels: Int
        let interleaved: Bool

        var testDescription: String {
            let sampleFormat = commonFormat == .pcmFormatInt16 ? "Int16" : "Float32"
            return "\(buffered ? "buffered" : "builtin") \(sampleFormat), \(numberOfChannels) channels"
        }
    }

    struct GainCase: CustomTestStringConvertible {
        let sourceGain: Float
        let masterGain: Float
        let masterMuted: Bool

        var testDescription: String {
            "gain \(sourceGain), master gain \(masterGain), muted \(masterMuted)"
        }
    }

    struct ClipCase: CustomTestStringConvertible {
        let testDescription: String
        let value: Float
        let masterGain: Float
        let expected: Float
    }

    struct DelayCase: CustomTestStringConvertible {
        let delay: Double
        let frame: Int
        let latency: Int64

        var testDescription: String {
            "\(delay) s"
        }
    }

    struct BuiltinDelayCase: CustomTestStringConvertible {
        let builtinDelay: Double
        let frame: Int

        var testDescription: String {
            "\(builtinDelay) s"
        }
    }

    struct PacingCase: CustomTestStringConvertible {
        let testDescription: String
        let offsets: [Int: Int]
        let skippedTicks: Set<Int>
        let blocksPerTick: [Int: Int]
    }

    struct DelayChangeCase: CustomTestStringConvertible {
        let testDescription: String
        let delays: [Int: Double]
    }

    struct PullCase: CustomTestStringConvertible {
        let delay: Double
        let lookahead: Int64

        var testDescription: String {
            "\(delay) s"
        }
    }

    struct MonoCase: CustomTestStringConvertible {
        let left: Float
        let right: Float
        let expected: Float

        var testDescription: String {
            "left \(left) and right \(right)"
        }
    }

    struct ChannelCase: CustomTestStringConvertible {
        let testDescription: String
        let channelsMap: [Int: Int]
        let left: Int
        let right: Int
    }

    @Test(arguments: [
        FormatCase(buffered: false, commonFormat: .pcmFormatFloat32, numberOfChannels: 2, interleaved: false),
        FormatCase(buffered: true, commonFormat: .pcmFormatInt16, numberOfChannels: 2, interleaved: true),
        FormatCase(buffered: true, commonFormat: .pcmFormatInt16, numberOfChannels: 1, interleaved: true),
    ])
    func passesThrough(_ testCase: FormatCase) {
        let mixer = AudioMixer()
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        let format = createFormat(testCase.commonFormat, testCase.numberOfChannels, testCase.interleaved)
        mixer.update(settings: createMixerSettings([
            createSettings(cameraId: testCase.buffered ? cameraId : nil),
        ]))
        let output = Output()
        for tick in 0 ..< 60 {
            if testCase.buffered {
                bufferedAudios.append(cameraId, createSampleBuffer(format, tick))
            } else {
                mixer.appendBuiltin(createSampleBuffer(format, tick), createTime(tick))
            }
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let frames = 256 ..< output.end
        #expect(output.isContinuous)
        #expect(output.presentationTimeStamps.first == startIndex - 2400)
        #expect(output.samples(0, -2400 ..< 0) == [Float](repeating: 0, count: 2400))
        #expect(output.samples(0, frames) == createNoise(0, frames))
        #expect(output.samples(1, frames) == createNoise(testCase.numberOfChannels - 1, frames))
    }

    @Test
    func sumsSources() {
        let mixer = AudioMixer()
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        let builtinFormat = createFormat(.pcmFormatFloat32, 2, false)
        let bufferedFormat = createFormat(.pcmFormatInt16, 2, true)
        mixer.update(settings: createMixerSettings([
            createSettings(id: "builtin"),
            createSettings(id: "buffered", cameraId: cameraId, gain: 0.25),
        ]))
        let output = Output()
        for tick in 0 ..< 40 {
            mixer.appendBuiltin(createSampleBuffer(builtinFormat, tick), createTime(tick))
            bufferedAudios.append(
                cameraId,
                createSampleBuffer(bufferedFormat, tick) { createNoise($0 + 2, $1) }
            )
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let frames = 256 ..< output.end
        let left = zip(createNoise(0, frames), createNoise(2, frames)).map { $0 + 0.25 * $1 }
        let right = zip(createNoise(1, frames), createNoise(3, frames)).map { $0 + 0.25 * $1 }
        #expect(output.isContinuous)
        #expect(output.samples(0, frames) == left)
        #expect(output.samples(1, frames) == right)
    }

    @Test(arguments: [
        ClipCase(testDescription: "positive sum", value: 0.75, masterGain: 1, expected: 1),
        ClipCase(testDescription: "negative sum", value: -0.75, masterGain: 1, expected: -1),
        ClipCase(testDescription: "+24 dB output gain", value: 0.1, masterGain: 15.85, expected: 1),
    ])
    func clipsAtFullScale(_ testCase: ClipCase) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([
            createSettings(id: "builtin"),
            createSettings(id: "buffered", cameraId: cameraId),
        ]))
        mixer.setMasterGain(testCase.masterGain)
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        let output = Output()
        for tick in 0 ..< 40 {
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, _ in testCase.value }, createTime(tick))
            bufferedAudios.append(cameraId, createSampleBuffer(format, tick) { _, _ in testCase.value })
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        #expect(output.isContinuous)
        #expect(output.samples(0, 4096 ..< output.end).allSatisfy { $0 == testCase.expected })
        #expect(output.samples(1, 4096 ..< output.end).allSatisfy { $0 == testCase.expected })
    }

    @Test(arguments: [
        GainCase(sourceGain: 0.25, masterGain: 1, masterMuted: false),
        GainCase(sourceGain: 1, masterGain: 0.25, masterMuted: false),
        GainCase(sourceGain: 1, masterGain: 1, masterMuted: true),
    ])
    func rampsGainChanges(_ testCase: GainCase) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        for tick in 0 ..< 40 {
            if tick == 10 {
                mixer.setMasterGain(testCase.masterGain)
                mixer.setMasterMuted(testCase.masterMuted)
            } else if tick == 20 {
                mixer.update(settings: createMixerSettings([createSettings(gain: testCase.sourceGain)]))
            }
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, _ in 0.5 }, createTime(tick))
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let gain = testCase.masterMuted ? 0 : 0.5 * testCase.sourceGain * testCase.masterGain
        let samples = output.samples(1, 4096 ..< output.end)
        #expect(output.isContinuous)
        #expect(output.presentationTimeStamps.count == 40)
        #expect(samples.first == 0.5)
        #expect(samples.last == gain)
        #expect(calcMaximumStep(samples) < (0.5 - gain) / 1024 + 1e-6)
    }

    @Test(arguments: [
        DelayCase(delay: 0, frame: 30000, latency: 2400),
        DelayCase(delay: 0.0001, frame: 30005, latency: 2400),
        DelayCase(delay: 2, frame: 126_000, latency: 2400),
        DelayCase(delay: -0.2, frame: 20400, latency: 12000),
        DelayCase(delay: -0.5, frame: 6000, latency: 26400),
    ])
    func delaysContent(_ testCase: DelayCase) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings(delay: testCase.delay)]))
        let output = Output()
        for tick in 0 ..< 130 {
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, frame in frame == 30000 ? 0.5 : 0 },
                                createTime(tick))
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        #expect(mixer.latency == testCase.latency)
        #expect(output.isContinuous)
        #expect(output.presentationTimeStamps.first == startIndex - testCase.latency)
        #expect(output.frames { $0 != 0 } == [testCase.frame])
        #expect(output.samples(0, testCase.frame ..< testCase.frame + 1) == [0.5])
        #expect(output.samples(1, testCase.frame ..< testCase.frame + 1) == [0.5])
    }

    @Test(arguments: [
        BuiltinDelayCase(builtinDelay: 0, frame: 30000),
        BuiltinDelayCase(builtinDelay: 0.07, frame: 33360),
    ])
    func builtinDelayMovesContentOnce(_ testCase: BuiltinDelayCase) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        for tick in 0 ..< 60 {
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, frame in frame == 30000 ? 0.5 : 0 },
                                createTime(tick),
                                delay: testCase.builtinDelay)
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        #expect(output.isContinuous)
        #expect(output.presentationTimeStamps.first == startIndex - 2400)
        #expect(output.frames { $0 != 0 } == [testCase.frame])
    }

    @Test(arguments: [1, 2])
    func rendersAtOutputSampleRate(_ numberOfChannels: Int) {
        let mixer = AudioMixer(format: .init(sampleRate: 44100, numberOfChannels: numberOfChannels))
        let format = createFormat(.pcmFormatFloat32, 2, false)
        mixer.update(settings: createMixerSettings(
            [createSettings()],
            outputFormat: .init(sampleRate: 44100, numberOfChannels: numberOfChannels)
        ))
        var blocks: [(presentationTimeStamp: CMTime, frames: Int, format: String)] = []
        var samples: [Float] = []
        for tick in 0 ..< 60 {
            mixer.appendBuiltin(createSampleBuffer(format, tick, createSine), createTime(tick))
            mixer.renderBlocks(now: createTime(tick + 1)) { block in
                let buffer = block.buffer
                blocks.append((block.presentationTimeStamp,
                               Int(buffer.frameLength),
                               "\(buffer.format.sampleRate) \(buffer.format.channelCount)"))
                samples += UnsafeBufferPointer(
                    start: buffer.floatChannelData![0],
                    count: Int(buffer.frameLength)
                )
            }
        }
        let peak = samples.map { abs($0) }.max() ?? 0
        #expect(blocks.count >= 50)
        #expect(blocks.allSatisfy {
            $0.presentationTimeStamp.timescale == 44100 && $0.frames == 1024
                && $0.format == "44100.0 \(numberOfChannels)"
        })
        #expect(zip(blocks, blocks.dropFirst()).allSatisfy {
            $1.presentationTimeStamp.value - $0.presentationTimeStamp.value == 1024
        })
        #expect(abs(peak - 0.5) < 0.02)
    }

    @Test
    func convertsDelaysAtOutputSampleRate() {
        let mixer = AudioMixer(format: .init(sampleRate: 44100))
        mixer.update(settings: createMixerSettings(
            [createSettings(delay: -0.2)],
            outputFormat: .init(sampleRate: 44100)
        ))
        #expect(mixer.latency == 2400 + 8820)
    }

    @Test(arguments: [
        MonoCase(left: 0.2, right: 0.6, expected: 0.4),
        MonoCase(left: 1, right: -1, expected: 0),
        MonoCase(left: -0.5, right: -0.5, expected: -0.5),
    ])
    func averagesChannelsToMono(_ testCase: MonoCase) {
        let mixer = AudioMixer(format: .init(numberOfChannels: 1))
        let format = createFormat(.pcmFormatFloat32, 2, false)
        mixer.update(settings: createMixerSettings(
            [createSettings()],
            outputFormat: .init(numberOfChannels: 1)
        ))
        var last: [Float] = []
        var channelCounts: Set<AVAudioChannelCount> = []
        for tick in 0 ..< 20 {
            mixer.appendBuiltin(
                createSampleBuffer(format, tick) { channel, _ in
                    channel == 0 ? testCase.left : testCase.right
                },
                createTime(tick)
            )
            mixer.renderBlocks(now: createTime(tick + 1)) { block in
                let buffer = block.buffer
                channelCounts.insert(buffer.format.channelCount)
                last = Array(UnsafeBufferPointer(start: buffer.floatChannelData![0],
                                                 count: Int(buffer.frameLength)))
            }
        }
        #expect(channelCounts == [1])
        #expect(!last.isEmpty)
        #expect(last.allSatisfy { abs($0 - testCase.expected) < 1e-6 })
    }

    @Test(arguments: [
        PacingCase(testDescription: "ticks on block boundaries",
                   offsets: Dictionary(uniqueKeysWithValues: (10 ..< 40)
                       .map { ($0, $0 % 2 == 0 ? -96 : 96) }),
                   skippedTicks: [],
                   blocksPerTick: [:]),
        PacingCase(testDescription: "late tick", offsets: [20: 1536], skippedTicks: [], blocksPerTick: [:]),
        PacingCase(testDescription: "early tick", offsets: [20: -400], skippedTicks: [], blocksPerTick: [:]),
        PacingCase(testDescription: "missed ticks",
                   offsets: [:],
                   skippedTicks: [20, 21, 22],
                   blocksPerTick: [20: 0, 21: 0, 22: 0, 23: 3]),
    ])
    func rendersOneBlockPerTick(_ testCase: PacingCase) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        var blocksPerTick: [Int] = []
        for tick in 0 ..< 50 {
            mixer.appendBuiltin(createSampleBuffer(format, tick), createTime(tick))
            var blocks = 0
            if !testCase.skippedTicks.contains(tick) {
                let offset = Int64(testCase.offsets[tick] ?? 0)
                let now = CMTime(value: createTime(tick + 1).value + offset, timescale: 48000)
                mixer.renderBlocks(now: now) { block in
                    output.append(block)
                    blocks += 1
                }
            }
            blocksPerTick.append(blocks)
        }
        #expect(output.isContinuous)
        #expect(blocksPerTick == (0 ..< 50).map { testCase.blocksPerTick[$0] ?? 1 })
    }

    @Test
    func negativeDelayPausesDelivery() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 2, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        var blocksPerTick: [Int] = []
        for tick in 0 ..< 60 {
            if tick == 20 {
                mixer.update(settings: createMixerSettings([createSettings(delay: -0.2)]))
            } else if tick == 40 {
                mixer.update(settings: createMixerSettings([createSettings()]))
            }
            mixer.appendBuiltin(createSampleBuffer(format, tick), createTime(tick))
            var blocks = 0
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
                blocks += 1
            }
            blocksPerTick.append(blocks)
        }
        let early = 20 * 1024 - 2400 + 256 ..< 30 * 1024 - 2400
        let late = 30 * 1024 - 2400 + 256 ..< output.end
        let earlyContent = createNoise(0, early.lowerBound + 9600 ..< early.upperBound + 9600)
        #expect(mixer.latency == 2400)
        #expect(output.isContinuous)
        #expect(output.presentationTimeStamps.count == 60)
        #expect(blocksPerTick[20 ..< 30].allSatisfy { $0 == 0 })
        #expect(output.samples(0, early) == earlyContent)
        #expect(output.samples(1, late) == createNoise(1, late))
    }

    @Test(arguments: [
        DelayChangeCase(testDescription: "half a period", delays: [20: 0.0105]),
        DelayChangeCase(
            testDescription: "slider drag",
            delays: Dictionary(uniqueKeysWithValues: (20 ..< 40).map { ($0, Double($0 - 19) * 0.0123) })
        ),
    ])
    func delayChangesCrossfade(_ testCase: DelayChangeCase) throws {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        for tick in 0 ..< 80 {
            if let delay = testCase.delays[tick] {
                mixer.update(settings: createMixerSettings([createSettings(delay: delay)]))
            }
            mixer.appendBuiltin(createSampleBuffer(format, tick, createSine), createTime(tick))
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let samples = output.samples(0, 2048 ..< output.end)
        let peak = try #require(samples.map { abs($0) }.max())
        #expect(output.isContinuous)
        #expect(peak <= 0.5)
        #expect(calcMaximumStep(samples) < peak * (2 * maximumSineStep + 2 * Float.pi / 512))
    }

    @Test
    func delayChangesSeekOnceToNewest() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        for tick in 0 ..< 40 {
            if tick == 20 {
                mixer.update(settings: createMixerSettings([createSettings(delay: 0.0123)]))
                mixer.update(settings: createMixerSettings([createSettings(delay: 0.0246)]))
                mixer.update(settings: createMixerSettings([createSettings(delay: 0.0369)]))
            }
            mixer.appendBuiltin(createSampleBuffer(format, tick, createSine), createTime(tick))
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let seek = 20 * 1024 - 2400
        let frames = seek + 256 ..< output.end
        let crossfade = output.samples(0, seek - 1 ..< seek + 257)
        let delayed = createSine(frames.lowerBound - 1771 ..< frames.upperBound - 1771)
        #expect(output.isContinuous)
        #expect(output.samples(0, 256 ..< seek) == createSine(256 ..< seek))
        #expect(output.samples(0, frames) == delayed)
        #expect(calcMaximumStep(crossfade) < maximumSineStep + Float.pi / 512)
    }

    @Test
    func delayChangeToUnwrittenInputFadesOut() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        for tick in 0 ..< 60 {
            if tick < 20 {
                mixer.appendBuiltin(createSampleBuffer(format, tick) { _, _ in 0.5 }, createTime(tick))
            }
            if tick == 20 {
                mixer.update(settings: createMixerSettings([createSettings(delay: -0.2)]))
            }
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let end = 20 * 1024
        #expect(output.isContinuous)
        #expect(output.samples(0, 4096 ..< end - 256).allSatisfy { $0 == 0.5 })
        #expect(output.samples(0, end - 256 ..< end) == createFallingFade().map { 0.5 * $0 })
        #expect(output.samples(0, end ..< output.end).allSatisfy { $0 == 0 })
    }

    @Test
    func channelsMapChangeCrossfades() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 2, false)
        mixer.update(settings: createMixerSettings([createSettings()], channelsMap: [0: 0, 1: 0]))
        let output = Output()
        for tick in 0 ..< 40 {
            if tick == 20 {
                mixer.update(settings: createMixerSettings([createSettings()], channelsMap: [0: 1, 1: 1]))
            }
            mixer.appendBuiltin(createSampleBuffer(format, tick) { channel, _ in channel == 0 ? 0.5 : 0.25 },
                                createTime(tick))
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let samples = output.samples(1, 4096 ..< output.end)
        #expect(output.isContinuous)
        #expect(samples.first == 0.5)
        #expect(samples.last == 0.25)
        #expect(calcMaximumStep(samples) < 0.25 / 1024 + 1e-6)
        #expect(mixer.sources.count == 1)
    }

    @Test
    func removedSourcesFadeOut() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([
            createSettings(id: "builtin"),
            createSettings(id: "buffered", cameraId: cameraId),
        ]))
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        let output = Output()
        for tick in 0 ..< 50 {
            if tick == 20 {
                mixer.update(settings: createMixerSettings([createSettings(id: "builtin")]))
            } else if tick == 30 {
                mixer.update(settings: createMixerSettings([]))
            }
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, _ in 0.25 }, createTime(tick))
            bufferedAudios.append(cameraId, createSampleBuffer(format, tick) { _, _ in 0.5 })
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let samples = output.samples(0, 4096 ..< output.end)
        #expect(output.isContinuous)
        #expect(output.presentationTimeStamps.count == 50)
        #expect(samples.first == 0.75)
        #expect(output.samples(0, 20 * 1024 ..< 27 * 1024).allSatisfy { $0 == 0.25 })
        #expect(samples.suffix(15 * 1024).allSatisfy { $0 == 0 })
        #expect(calcMaximumStep(samples) < 0.5 / 1024 + 1e-6)
        #expect(mixer.sources.isEmpty)
        #expect(mixer.builtinInput == nil)
        #expect(mixer.bufferedInputs.isEmpty)
    }

    @Test
    func replacedSourceDoesNotReplay() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings(id: "usb")]))
        let output = Output()
        for tick in 0 ..< 160 {
            if tick == 60 {
                mixer.update(settings: createMixerSettings([createSettings(id: "builtin", delay: 1.5)]))
            }
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, frame in
                frame == 30000 || frame == 70000 ? 0.5 : 0
            }, createTime(tick))
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        #expect(output.isContinuous)
        #expect(output.frames { $0 != 0 } == [30000, 142_000])
        #expect(output.samples(0, 142_000 ..< 142_001) == [0.5])
    }

    @Test(arguments: [600, 672, 928])
    func stalledSourceFadesOut(_ lastFrameLength: Int) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 2, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        for tick in 0 ..< 40 {
            if tick < 20 {
                let frameLength = tick == 19 ? lastFrameLength : 1024
                let sampleBuffer = createSampleBuffer(format, tick, frameLength: frameLength) { _, _ in 0.5 }
                mixer.appendBuiltin(sampleBuffer, createTime(tick))
            }
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let end = 19 * 1024 + lastFrameLength
        #expect(output.isContinuous)
        #expect(output.presentationTimeStamps.count == 40)
        #expect(output.samples(0, 4096 ..< end - 256).allSatisfy { $0 == 0.5 })
        #expect(output.samples(0, end - 256 ..< end) == createFallingFade().map { 0.5 * $0 })
        #expect(output.samples(1, end ..< output.end).allSatisfy { $0 == 0 })
    }

    @Test
    func backwardResyncSilencesSource() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        for tick in 0 ..< 40 {
            let early = CMTime(value: tick == 20 ? 3300 : 0, timescale: 48000)
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, _ in 0.5 }, createTime(tick) - early)
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let cut = 20 * 1024 - 2400
        let end = 21 * 1024 - 3300
        let resync = 21 * 1024
        #expect(output.isContinuous)
        #expect(output.samples(0, 4096 ..< cut).allSatisfy { $0 == 0.5 })
        #expect(output.samples(0, cut ..< end) == createFallingFade().suffix(end - cut).map { 0.5 * $0 })
        #expect(output.samples(0, end ..< resync).allSatisfy { $0 == 0 })
        #expect(output.samples(0, resync ..< resync + 256) == createRisingFade().map { 0.5 * $0 })
        #expect(output.samples(0, resync + 256 ..< output.end).allSatisfy { $0 == 0.5 })
    }

    @Test
    func stalledSourceFadesBackIn() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        for tick in 0 ..< 50 {
            if tick < 20 || tick >= 30 {
                mixer.appendBuiltin(createSampleBuffer(format, tick) { _, _ in 0.5 }, createTime(tick))
            }
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let samples = output.samples(0, 4096 ..< output.end)
        #expect(output.isContinuous)
        #expect(samples.contains(0))
        #expect(samples.suffix(5 * 1024).allSatisfy { $0 == 0.5 })
        #expect(calcMaximumStep(samples) < 0.5 * Float.pi / 512 + 1e-6)
    }

    @Test(arguments: [1200, 4800])
    func lateInputPlays(_ lateFrames: Int64) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 2, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        for tick in 0 ..< 50 {
            let now = CMTime(value: createTime(tick + 1).value + lateFrames, timescale: 48000)
            mixer.renderBlocks(now: now) { output.append($0) }
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, _ in 0.5 }, createTime(tick))
            mixer.measureLatency(now: now)
        }
        #expect(mixer.latency == lateFrames + 1792)
        #expect(output.isContinuous)
        #expect(output.left.suffix(5 * 1024).allSatisfy { $0 == 0.5 })
    }

    @Test
    func inputPlaysWithoutMoreLatencyWhenItBecomesLate() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 2, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        for tick in 0 ..< 70 {
            let lateFrames: Int64 = tick < 20 ? 0 : 4800
            let now = CMTime(value: createTime(tick + 1).value + lateFrames, timescale: 48000)
            mixer.renderBlocks(now: now) { output.append($0) }
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, _ in 0.5 }, createTime(tick))
            mixer.measureLatency(now: now)
            if tick == 19 {
                #expect(mixer.latency == 2400)
                #expect(mixer.builtinInput?.isMeasuringLatency == false)
            }
        }
        #expect(mixer.latency == 2400)
        #expect(mixer.builtinInput?.isMeasuringLatency == false)
        #expect(output.isContinuous)
        #expect(output.samples(0, 4096 ..< output.end).allSatisfy { $0 == 0.5 })
    }

    @Test
    func singleLateInputKeepsLatency() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 2, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        for tick in 0 ..< 30 {
            mixer.appendBuiltin(createSampleBuffer(format, tick), createTime(tick))
            mixer.measureLatency(now: createTime(tick == 5 ? tick + 10 : tick + 1))
        }
        #expect(mixer.latency == 2400)
    }

    @Test
    func tooLateInputKeepsLatency() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 2, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        for tick in 0 ..< 30 {
            mixer.appendBuiltin(createSampleBuffer(format, tick), createTime(tick))
            mixer.measureLatency(now: createTime(tick + 40))
        }
        #expect(mixer.latency == 2400)
    }

    @Test
    func skipsForwardWhenOneSecondBehind() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings(cameraId: cameraId)]))
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        let output = Output()
        var blocksPerTick: [Int] = []
        for tick in 0 ..< 100 {
            bufferedAudios.append(cameraId, createSampleBuffer(format, tick, createSine))
            guard tick < 20 || tick >= 90 else {
                continue
            }
            var blocks = 0
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
                blocks += 1
            }
            blocksPerTick.append(blocks)
        }
        let steps = zip(output.presentationTimeStamps, output.presentationTimeStamps.dropFirst())
            .map { $1 - $0 }
        let skipped = 91 * 1024 - 3424
        let samples = Array(output.left.suffix(10 * 1024))
        let fade = skipped ..< skipped + 256
        let frames = skipped + 256 ..< skipped + 10 * 1024
        #expect(blocksPerTick.allSatisfy { $0 == 1 })
        #expect(steps.filter { $0 != 1024 } == [Int64(71 * 1024)])
        #expect(output.presentationTimeStamps[20] == startIndex + Int64(skipped))
        #expect(Array(samples[0 ..< 256]) == zip(createSine(fade), createRisingFade()).map(*))
        #expect(samples.suffix(frames.count) == createSine(frames))
    }

    @Test(arguments: [2, 9, 70, 200])
    func playsAllBuiltinAfterStall(_ stalledTicks: Int) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        let stall = 20 ..< 20 + stalledTicks
        for tick in 0 ..< stall.upperBound + 20 {
            if tick == stall.upperBound {
                mixer.renderBlocks(now: createTime(tick)) { output.append($0) }
                for stalledTick in stall {
                    mixer.appendBuiltin(createSampleBuffer(format, stalledTick), createTime(stalledTick))
                }
            }
            guard !stall.contains(tick) else {
                continue
            }
            mixer.appendBuiltin(createSampleBuffer(format, tick), createTime(tick))
            mixer.renderBlocks(now: createTime(tick + 1)) { output.append($0) }
        }
        let frames = 256 ..< output.end
        #expect(output.isContinuous)
        #expect(output.end > (stall.upperBound + 16) * 1024)
        #expect(output.samples(0, frames) == createNoise(0, frames))
    }

    @Test
    func builtinWrittenLateIsPlayed() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        for tick in 0 ..< 50 {
            if tick < 20 || tick >= 30 {
                mixer.appendBuiltin(createSampleBuffer(format, tick), createTime(tick))
            } else if tick == 29 {
                for lateTick in 20 ..< 30 {
                    mixer.appendBuiltin(createSampleBuffer(format, lateTick), createTime(lateTick))
                }
            }
            mixer.renderBlocks(now: createTime(tick + 1)) { output.append($0) }
        }
        let frames = 256 ..< output.end
        #expect(output.isContinuous)
        #expect(output.samples(0, frames) == createNoise(0, frames))
    }

    @Test
    func stopsWaitingForBuiltinAfterTenTicks() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        var blocksPerTick: [Int] = []
        for tick in 0 ..< 45 {
            if tick < 20 {
                mixer.appendBuiltin(createSampleBuffer(format, tick), createTime(tick))
            }
            var blocks = 0
            mixer.renderBlocks(now: createTime(tick + 1)) { _ in blocks += 1 }
            blocksPerTick.append(blocks)
        }
        #expect(blocksPerTick == [Int](repeating: 1, count: 22) + [Int](repeating: 0, count: 10) + [10]
            + [Int](repeating: 1, count: 12))
    }

    @Test
    func delayedInputIsKeptAcrossLateTick() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([
            createSettings(id: "delayed", cameraId: cameraId, delay: 2),
            createSettings(id: "early", delay: -0.5),
        ]))
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        let output = Output()
        for tick in 0 ..< 320 {
            bufferedAudios.append(cameraId, createSampleBuffer(format, tick) { _, _ in 0.5 })
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, _ in 0 }, createTime(tick))
            guard !(150 ..< 160).contains(tick) else {
                continue
            }
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        #expect(mixer.latency == 26400)
        #expect(output.isContinuous)
        #expect(output.samples(0, -26400 ..< 96000).allSatisfy { $0 == 0 })
        #expect(output.samples(0, 96256 ..< output.end).allSatisfy { $0 == 0.5 })
    }

    @Test
    func overwrittenInputIsSilent() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings(delay: 2)]))
        let output = Output()
        for tick in 0 ..< 250 {
            let ahead = CMTime(value: tick < 150 ? 0 : 432_000, timescale: 48000)
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, _ in 0.5 }, createTime(tick) + ahead)
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let overwritten = 150 * 1024 - 2400
        #expect(output.isContinuous)
        #expect(output.samples(0, 96256 ..< overwritten).allSatisfy { $0 == 0.5 })
        #expect(output.samples(0, overwritten ..< output.end).allSatisfy { $0 == 0 })
    }

    @Test(arguments: [
        ChannelCase(testDescription: "channels 3 and 4", channelsMap: [0: 2, 1: 3], left: 2, right: 3),
        ChannelCase(testDescription: "channel 2 on both sides", channelsMap: [0: 1, 1: 1], left: 1, right: 1),
        ChannelCase(testDescription: "silent left", channelsMap: [0: -1, 1: 2], left: -1, right: 2),
        ChannelCase(testDescription: "missing channels", channelsMap: [0: 4, 1: 7], left: 0, right: 1),
    ])
    func picksChannels(_ testCase: ChannelCase) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 4, false)
        mixer.update(settings: createMixerSettings([createSettings()], channelsMap: testCase.channelsMap))
        let output = Output()
        for tick in 0 ..< 20 {
            mixer.appendBuiltin(createSampleBuffer(format, tick), createTime(tick))
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let frames = 256 ..< output.end
        #expect(output.samples(0, frames) == createNoise(testCase.left, frames))
        #expect(output.samples(1, frames) == createNoise(testCase.right, frames))
    }

    @Test(arguments: [1, 2])
    func sendsSourceToBothChannels(_ numberOfChannels: Int) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, numberOfChannels, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        let output = Output()
        for tick in 0 ..< 20 {
            mixer.appendBuiltin(
                createSampleBuffer(format, tick) { 0.5 * createNoise($0, $1) },
                createTime(tick)
            )
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let frames = 256 ..< output.end
        #expect(output.isContinuous)
        #expect(output.samples(0, frames) == createNoise(0, frames).map { 0.5 * $0 })
        #expect(output.samples(1, frames) == createNoise(numberOfChannels - 1, frames).map { 0.5 * $0 })
    }

    @Test
    func sourceWithoutGainStaysSilentUntilGainIsSet() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings(gain: 0)]))
        let output = Output()
        for tick in 0 ..< 40 {
            if tick == 20 {
                mixer.update(settings: createMixerSettings([createSettings()]))
            }
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, _ in 0.5 }, createTime(tick))
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let samples = output.samples(0, 0 ..< output.end)
        #expect(output.isContinuous)
        #expect(output.samples(0, 0 ..< 16 * 1024).allSatisfy { $0 == 0 })
        #expect(samples.last == 0.5)
        #expect(calcMaximumStep(samples) < 0.5 / 1024 + 1e-6)
    }

    @Test(arguments: [1, 2])
    func statusHasInputFormatAndPeak(_ numberOfChannels: Int) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, numberOfChannels, false, sampleRate: 44100)
        mixer.update(settings: createMixerSettings([
            createSettings(id: "mic", cameraId: cameraId, gain: 0),
            createSettings(id: "builtin"),
        ], isMonitoring: true))
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        for tick in 0 ..< 30 {
            bufferedAudios.append(cameraId, createSampleBuffer(format, tick) { _, _ in 0.5 })
            while mixer.renderNextBlock(now: createTime(tick + 1)) != nil {}
        }
        let status = mixer.takeStatus()
        #expect(status.inputs.keys.sorted() == ["mic"])
        #expect(status.inputs["mic"]?.format == .init(sampleRate: 44100, numberOfChannels: numberOfChannels))
        #expect((status.inputs["mic"]?.peak ?? 0) >= 0.5)
        #expect(mixer.takeStatus().inputs["mic"]?.peak == 0)
    }

    @Test
    func statusHasOutputPeak() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings()], isMonitoring: true))
        mixer.setMasterGain(0.5)
        for tick in 0 ..< 20 {
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, _ in 0.5 }, createTime(tick))
            while mixer.renderNextBlock(now: createTime(tick + 1)) != nil {}
            if tick == 10 {
                _ = mixer.takeStatus()
            }
        }
        #expect(mixer.takeStatus().outputPeak == 0.25)
        #expect(mixer.takeStatus().outputPeak == 0)
    }

    @Test
    func statusHasNoPeaksWhenNotMonitoring() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings()]))
        for tick in 0 ..< 20 {
            mixer.appendBuiltin(createSampleBuffer(format, tick) { _, _ in 0.5 }, createTime(tick))
            while mixer.renderNextBlock(now: createTime(tick + 1)) != nil {}
        }
        let status = mixer.takeStatus()
        #expect(status.inputs["mic"]?.peak == 0)
        #expect(status.outputPeak == 0)
    }

    @Test(arguments: [0, 0.5])
    func heldInputPlaysDirectlyWhenGainIsSet(_ delay: Double) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatInt16, 1, true)
        mixer.update(settings: createMixerSettings([createSettings(
            cameraId: cameraId,
            gain: 0,
            delay: delay
        )]))
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        let output = Output()
        for tick in 0 ..< 80 {
            if tick == 60 {
                #expect(mixer.bufferedInputs[cameraId]?.input.numberOfChannels == 0)
                mixer.update(settings: createMixerSettings([createSettings(
                    cameraId: cameraId,
                    delay: delay
                )]))
                #expect(mixer.bufferedInputs[cameraId]?.heldSampleBuffers.isEmpty == true)
            }
            bufferedAudios.append(cameraId, createSampleBuffer(format, tick) { _, _ in 0.5 })
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let rampStart = 61 * 1024 - 2400 - 1024
        #expect(output.isContinuous)
        #expect(output.samples(0, 0 ..< rampStart).allSatisfy { $0 == 0 })
        #expect(output.samples(0, rampStart + 1024 ..< output.end).allSatisfy { $0 == 0.5 })
        #expect(calcMaximumStep(output.samples(0, 0 ..< output.end)) < 0.5 / 1024 + 1e-6)
    }

    @Test(arguments: [33, 50, 70])
    func inputPlaysDirectlyWhenGainIsSetAgain(_ setAgainTick: Int) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatInt16, 1, true)
        mixer.update(settings: createMixerSettings([createSettings(cameraId: cameraId, delay: 0.5)]))
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        let output = Output()
        for tick in 0 ..< 90 {
            if tick == 30 {
                mixer.update(settings: createMixerSettings([createSettings(
                    cameraId: cameraId,
                    gain: 0,
                    delay: 0.5
                )]))
            } else if tick == setAgainTick {
                mixer.update(settings: createMixerSettings([createSettings(cameraId: cameraId, delay: 0.5)]))
            }
            bufferedAudios.append(cameraId, createSampleBuffer(format, tick) { _, _ in 0.5 })
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let rampStart = (setAgainTick + 1) * 1024 - 2400 - 1024
        #expect(output.isContinuous)
        #expect(output.samples(0, rampStart - 1024 ..< rampStart).allSatisfy { $0 == 0 })
        #expect(output.samples(0, rampStart + 1024 ..< output.end).allSatisfy { $0 == 0.5 })
    }

    @Test
    func idleInputIsFreedAndHoldsFewSampleBuffers() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatInt16, 1, true)
        mixer.update(settings: createMixerSettings([createSettings(cameraId: cameraId)]))
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        for tick in 0 ..< 60 {
            if tick == 20 {
                #expect(mixer.bufferedInputs[cameraId]?.input.numberOfChannels == 1)
                mixer.update(settings: createMixerSettings([createSettings(cameraId: cameraId, gain: 0)]))
            }
            bufferedAudios.append(cameraId, createSampleBuffer(format, tick))
            while mixer.renderNextBlock(now: createTime(tick + 1)) != nil {}
        }
        #expect(mixer.bufferedInputs[cameraId]?.input.numberOfChannels == 0)
        #expect(mixer.bufferedInputs[cameraId]?.heldSampleBuffers.count == 7)
    }

    @Test
    func monitoringConvertsHeldInput() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatInt16, 2, true)
        mixer.update(settings: createMixerSettings([createSettings(cameraId: cameraId, gain: 0)]))
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        for tick in 0 ..< 3 {
            bufferedAudios.append(cameraId, createSampleBuffer(format, tick))
            while mixer.renderNextBlock(now: createTime(tick + 1)) != nil {}
        }
        #expect(mixer.bufferedInputs[cameraId]?.heldSampleBuffers.count == 2)
        #expect(mixer.takeStatus().inputs.isEmpty)
        mixer.update(settings: createMixerSettings(
            [createSettings(cameraId: cameraId, gain: 0)],
            isMonitoring: true
        ))
        #expect(mixer.takeStatus().inputs["mic"]?.format == .init(sampleRate: 48000, numberOfChannels: 2))
    }

    @Test(arguments: [
        PullCase(delay: 0, lookahead: 1536),
        PullCase(delay: 0.5, lookahead: 1536),
        PullCase(delay: -0.2, lookahead: 11136),
    ])
    func pullsBufferedInputPastEndOfBlockLookahead(_ testCase: PullCase) {
        let mixer = AudioMixer()
        mixer.update(settings: createMixerSettings([
            createSettings(cameraId: cameraId, delay: testCase.delay),
        ]))
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        let output = Output()
        for tick in 0 ..< 20 {
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        #expect(bufferedAudios.ends.map(\.value) == output.presentationTimeStamps
            .map { $0 + testCase.lookahead })
    }

    @Test(arguments: [0, 1])
    func pullsBufferedInputWithoutGain(_ gain: Float) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatInt16, 1, true)
        mixer.update(settings: createMixerSettings([createSettings(cameraId: cameraId, gain: gain)]))
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        for tick in 0 ..< 40 {
            bufferedAudios.append(cameraId, createSampleBuffer(format, tick))
            while mixer.renderNextBlock(now: createTime(tick + 1)) != nil {}
        }
        #expect(bufferedAudios.sampleBuffers[cameraId]?.count == 1)
    }

    @Test
    func bufferedInputNeedsNoLatency() {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatFloat32, 1, false)
        mixer.update(settings: createMixerSettings([createSettings(cameraId: cameraId)]))
        let bufferedAudios = BufferedAudios()
        mixer.delegate = bufferedAudios
        let output = Output()
        for tick in 0 ..< 40 {
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
            bufferedAudios.append(cameraId, createSampleBuffer(format, tick) { _, _ in 0.5 })
        }
        #expect(mixer.latency == 2400)
        #expect(output.isContinuous)
        #expect(output.samples(0, 4096 ..< output.end).allSatisfy { $0 == 0.5 })
    }

    @Test(arguments: [48000.0, 44100])
    func playsBufferedAudioWithoutGaps(_ sampleRate: Double) {
        let mixer = AudioMixer()
        let format = createFormat(.pcmFormatInt16, 1, true, sampleRate: sampleRate)
        mixer.update(settings: createMixerSettings([createSettings(cameraId: cameraId)]))
        let bufferedAudio = BufferedAudioDelegate()
        mixer.delegate = bufferedAudio
        let output = Output()
        for tick in 0 ..< 400 {
            let presentationTimeStamp = createTime(0) + CMTime(value: Int64(1024 * tick),
                                                               timescale: CMTimeScale(sampleRate))
            let sampleBuffer = createSampleBuffer(format, 1024 * tick, presentationTimeStamp) { _, frame in
                Float(0.5 * sin(2 * Double.pi * 1000 * Double(frame) / sampleRate))
            }
            bufferedAudio.bufferedAudio.appendSampleBuffer(sampleBuffer)
            while let block = mixer.renderNextBlock(now: createTime(tick + 1)) {
                output.append(block)
            }
        }
        let samples = output.samples(0, 8192 ..< output.end)
        let peaks = stride(from: 0, to: samples.count - 127, by: 128).map {
            samples[$0 ..< $0 + 128].map { abs($0) }.max() ?? 0
        }
        #expect(output.isContinuous)
        #expect(peaks.allSatisfy { abs($0 - 0.5) < 0.01 })
        #expect(calcMaximumStep(samples) < 1.01 * maximumSineStep)
    }

    @Test
    func sharesOneInputPerDevice() {
        let mixer = AudioMixer()
        mixer.update(settings: createMixerSettings([
            createSettings(id: "1"),
            createSettings(id: "2"),
            createSettings(id: "3", cameraId: cameraId),
            createSettings(id: "4", cameraId: cameraId),
        ]))
        #expect(mixer.sources.count == 4)
        #expect(mixer.builtinInput != nil)
        #expect(Array(mixer.bufferedInputs.keys) == [cameraId])
    }
}

private final class BufferedAudios: AudioMixerDelegate {
    private(set) var sampleBuffers: [UUID: [CMSampleBuffer]] = [:]
    private(set) var ends: [CMTime] = []

    func append(_ cameraId: UUID, _ sampleBuffer: CMSampleBuffer) {
        sampleBuffers[cameraId, default: []].append(sampleBuffer)
    }

    func audioMixerGetBufferedSampleBuffer(cameraId: UUID,
                                           before presentationTimeStamp: CMTime) -> CMSampleBuffer?
    {
        if ends.last != presentationTimeStamp {
            ends.append(presentationTimeStamp)
        }
        guard let sampleBuffer = sampleBuffers[cameraId]?.first,
              sampleBuffer.presentationTimeStamp < presentationTimeStamp
        else {
            return nil
        }
        return sampleBuffers[cameraId]?.removeFirst()
    }
}

private final class BufferedAudioDelegate: AudioMixerDelegate {
    let bufferedAudio = BufferedAudio(cameraId: cameraId,
                                      name: "",
                                      latency: 0.1,
                                      manualOutput: true,
                                      driftTracker: nil)

    func audioMixerGetBufferedSampleBuffer(cameraId _: UUID,
                                           before presentationTimeStamp: CMTime) -> CMSampleBuffer?
    {
        bufferedAudio.getNextSampleBuffer(before: presentationTimeStamp)
    }
}

private final class Output {
    private(set) var presentationTimeStamps: [Int64] = []
    private(set) var left: [Float] = []
    private(set) var right: [Float] = []
    private var timescales: Set<CMTimeScale> = []

    var isContinuous: Bool {
        timescales == [48000]
            && zip(presentationTimeStamps, presentationTimeStamps.dropFirst()).allSatisfy { $1 - $0 == 1024 }
    }

    var end: Int {
        left.count - offset
    }

    private var offset: Int {
        Int(startIndex - (presentationTimeStamps.first ?? startIndex))
    }

    func append(_ block: AudioMixerBlock) {
        presentationTimeStamps.append(block.presentationTimeStamp.value)
        timescales.insert(block.presentationTimeStamp.timescale)
        let buffer = block.buffer
        let count = Int(buffer.frameLength)
        left += UnsafeBufferPointer(start: buffer.floatChannelData![0], count: count)
        right += UnsafeBufferPointer(start: buffer.floatChannelData![1], count: count)
    }

    func samples(_ channel: Int, _ frames: Range<Int>) -> [Float] {
        Array((channel == 0 ? left : right)[frames.lowerBound + offset ..< frames.upperBound + offset])
    }

    func frames(where predicate: (Float) -> Bool) -> [Int] {
        left.indices.filter { predicate(left[$0]) }.map { $0 - offset }
    }
}

private func createMixerSettings(_ sources: [AudioMixerSourceSettings],
                                 channelsMap: [Int: Int] = [0: 0, 1: 1],
                                 outputFormat: AudioMixerOutputFormat = .init(),
                                 isMonitoring: Bool = false) -> AudioMixerSettings
{
    AudioMixerSettings(sources: sources,
                       channelsMap: channelsMap,
                       outputFormat: outputFormat,
                       isMonitoring: isMonitoring)
}

private func createSettings(id: String = "mic",
                            cameraId: UUID? = nil,
                            gain: Float = 1,
                            delay: Double = 0) -> AudioMixerSourceSettings
{
    AudioMixerSourceSettings(id: id,
                             cameraId: cameraId,
                             gain: gain,
                             delay: delay)
}

private func createTime(_ tick: Int) -> CMTime {
    CMTime(value: startIndex + Int64(1024 * tick), timescale: 48000)
}

private func createSampleBuffer(_ format: AVAudioFormat,
                                _ tick: Int,
                                frameLength: Int = 1024,
                                _ value: (Int, Int) -> Float = createNoise) -> CMSampleBuffer
{
    createSampleBuffer(format, 1024 * tick, createTime(tick), frameLength: frameLength, value)
}
