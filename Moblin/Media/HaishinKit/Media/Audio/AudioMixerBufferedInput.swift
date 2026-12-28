import AVFoundation
import Collections

final class AudioMixerBufferedInput {
    private(set) var input: AudioMixerInput
    private(set) var heldSampleBuffers: Deque<CMSampleBuffer> = []
    private let sampleRate: Double

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        input = AudioMixerInput(isBuiltin: false, sampleRate: sampleRate)
    }

    func append(_ sampleBuffer: CMSampleBuffer, measurePeak: Bool) {
        input.append(sampleBuffer, sampleBuffer.presentationTimeStamp, measurePeak: measurePeak)
    }

    func hold(_ sampleBuffer: CMSampleBuffer, duration: Double) {
        let newest = sampleBuffer.presentationTimeStamp
        if let last = heldSampleBuffers.last, newest < last.presentationTimeStamp {
            heldSampleBuffers.removeAll()
            resetInput()
        }
        heldSampleBuffers.append(sampleBuffer)
        while heldSampleBuffers.count > 1,
              (newest - heldSampleBuffers[1].presentationTimeStamp).seconds >= duration
        {
            heldSampleBuffers.removeFirst()
            resetInput()
        }
    }

    func appendHeld(measurePeak: Bool) {
        for sampleBuffer in heldSampleBuffers {
            append(sampleBuffer, measurePeak: measurePeak)
        }
        heldSampleBuffers.removeAll()
    }

    private func resetInput() {
        if input.numberOfChannels > 0 {
            input = AudioMixerInput(isBuiltin: false, sampleRate: sampleRate)
        }
    }
}
