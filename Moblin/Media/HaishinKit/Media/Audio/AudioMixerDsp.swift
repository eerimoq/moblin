import Accelerate
import AVFoundation

let audioMixerFramesPerBlock = 1024
let audioMixerFadeFrames = 256
private let risingFade = (0 ..< audioMixerFadeFrames).map {
    0.5 - 0.5 * cos(Float.pi * (Float($0) + 0.5) / Float(audioMixerFadeFrames))
}

private let fallingFade = risingFade.map { 1 - $0 }

func makeAudioMixerIndex(_ time: CMTime, _ sampleRate: Double) -> Int64 {
    time.convertScale(Int32(sampleRate), method: .roundHalfAwayFromZero).value
}

func makeAudioMixerSamples(count: Int) -> UnsafeMutablePointer<Float> {
    let samples = UnsafeMutablePointer<Float>.allocate(capacity: count)
    samples.initialize(repeating: 0, count: count)
    return samples
}

func calcAudioMixerPeak(samples: UnsafePointer<Float>, count: Int) -> Float {
    var peak: Float = 0
    vDSP_maxmgv(samples, 1, &peak, vDSP_Length(count))
    return peak
}

func fadeInAudioMixerSamples(samples: UnsafeMutablePointer<Float>,
                             position: Int = 0,
                             count: Int = audioMixerFadeFrames)
{
    risingFade.withUnsafeBufferPointer { fade in
        vDSP_vmul(samples, 1, fade.baseAddress! + position, 1, samples, 1, vDSP_Length(count))
    }
}

func fadeOutAudioMixerSamples(samples: UnsafeMutablePointer<Float>,
                              position: Int = 0,
                              count: Int = audioMixerFadeFrames)
{
    fallingFade.withUnsafeBufferPointer { fade in
        vDSP_vmul(samples, 1, fade.baseAddress! + position, 1, samples, 1, vDSP_Length(count))
    }
}

func crossfadeAudioMixerSamples(from: UnsafePointer<Float>,
                                to: UnsafePointer<Float>,
                                output: UnsafeMutablePointer<Float>)
{
    let frames = vDSP_Length(audioMixerFadeFrames)
    vDSP_vmul(from, 1, fallingFade, 1, output, 1, frames)
    vDSP_vma(to, 1, risingFade, 1, output, 1, output, 1, frames)
}
