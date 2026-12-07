import SwiftUI

private let animatedImageQueue = DispatchQueue(label: "com.eerimoq.animated-image")

class AnimatedImageUiView: UIView {
    private var data: Data?
    private var source: AnimatedImageSource?
    private var startTimes: [Double] = []
    private var totalDuration = 0.0
    private var startTime = ContinuousClock.now
    private var currentIndex = -1
    private var decoding = false
    private var displayLink: CADisplayLink?

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        layer.contentsGravity = .resizeAspect
        layer.actions = ["contents": NSNull()]
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setData(data: Data) {
        guard data != self.data else {
            return
        }
        self.data = data
        source = nil
        currentIndex = -1
        decoding = false
        layer.contents = nil
        updateDisplayLink()
        animatedImageQueue.async {
            let source = AnimatedImageSource(data: data)
            DispatchQueue.main.async {
                guard data == self.data else {
                    return
                }
                self.setSource(source: source)
            }
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updateDisplayLink()
    }

    private func setSource(source: AnimatedImageSource?) {
        self.source = source
        startTimes = []
        totalDuration = 0
        for duration in source?.durations ?? [] {
            startTimes.append(totalDuration)
            totalDuration += duration
        }
        startTime = .now
        showFrame(index: 0)
        updateDisplayLink()
    }

    private func updateDisplayLink() {
        let isAnimating = window != nil && (source?.frameCount ?? 0) > 1
        if isAnimating, displayLink == nil {
            let displayLink = CADisplayLink(target: self, selector: #selector(tick))
            displayLink.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
            displayLink.add(to: .main, forMode: .common)
            self.displayLink = displayLink
        } else if !isAnimating, displayLink != nil {
            displayLink?.invalidate()
            displayLink = nil
        }
    }

    @objc private func tick() {
        guard totalDuration > 0 else {
            return
        }
        let offset = startTime.duration(to: .now).seconds.truncatingRemainder(dividingBy: totalDuration)
        var index = startTimes.count - 1
        while index > 0, startTimes[index] > offset {
            index -= 1
        }
        showFrame(index: index)
    }

    private func showFrame(index: Int) {
        guard let source, index != currentIndex, !decoding else {
            return
        }
        currentIndex = index
        decoding = true
        animatedImageQueue.async {
            let frame = source.frame(at: index)
            DispatchQueue.main.async {
                guard source === self.source else {
                    return
                }
                self.decoding = false
                self.layer.contents = frame
            }
        }
    }
}

struct AnimatedImageView: UIViewRepresentable {
    let data: Data

    func makeUIView(context _: Context) -> AnimatedImageUiView {
        AnimatedImageUiView()
    }

    func updateUIView(_ view: AnimatedImageUiView, context _: Context) {
        view.setData(data: data)
    }
}
