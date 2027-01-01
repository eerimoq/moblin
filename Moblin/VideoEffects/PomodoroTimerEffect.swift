import Combine
import MetalPetal
import SwiftUI

private struct PomodoroTimerView: View {
    @ObservedObject var settings: SettingsWidgetPomodoroTimer
    @ObservedObject var sceneWidget: SettingsSceneWidget
    let canvasSize: CGSize

    private var boxWidth: Double {
        toPixels(sceneWidget.layout.width, canvasSize.width)
    }

    private var boxHeight: Double {
        toPixels(sceneWidget.layout.height, canvasSize.height)
    }

    private var side: Double {
        min(boxHeight / SettingsWidgetPomodoroTimer.heightToSideRatio, boxWidth)
    }

    private var progress: Double {
        let total = settings.totalSecondsForCurrentPhase()
        guard total > 0 else {
            return 1.0
        }
        return Double(settings.secondsRemaining) / Double(total)
    }

    private var timeString: String {
        let minutes = settings.secondsRemaining / 60
        let seconds = settings.secondsRemaining % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    private func phaseColor() -> Color {
        switch settings.phase {
        case .focus:
            settings.focusColorColor
        case .shortBreak:
            settings.breakColorColor
        }
    }

    private func phaseIcon() -> String {
        switch settings.phase {
        case .focus:
            settings.focusIcon.rawValue
        case .shortBreak:
            settings.breakIcon.rawValue
        }
    }

    private func phaseName() -> String {
        switch settings.phase {
        case .focus:
            settings.focusName
        case .shortBreak:
            settings.breakName
        }
    }

    var body: some View {
        let padding = side * 0.06
        let cornerRadius = side * 0.08
        let barHeight = side * 0.07
        let barCornerRadius = barHeight / 2
        let phaseSize = side * 0.15
        let timerSize = side * 0.18
        let spacing = side * 0.04
        let width = boxWidth
        VStack(alignment: .leading, spacing: spacing) {
            HStack(spacing: spacing) {
                Image(systemName: phaseIcon())
                    .font(.system(size: phaseSize, weight: .semibold))
                    .foregroundStyle(phaseColor())
                Text(phaseName())
                    .lineLimit(1)
                    .font(.system(size: phaseSize, weight: .semibold))
                    .foregroundStyle(phaseColor())
                Spacer(minLength: 0)
                Text(timeString)
                    .lineLimit(1)
                    .font(.system(size: timerSize, weight: .bold, design: .monospaced))
                    .foregroundStyle(settings.foregroundColorColor)
            }
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: barCornerRadius)
                    .fill(settings.foregroundColorColor.opacity(0.2))
                    .frame(width: width - padding * 2, height: barHeight)
                RoundedRectangle(cornerRadius: barCornerRadius)
                    .fill(phaseColor())
                    .frame(width: max(0, (width - padding * 2) * progress), height: barHeight)
            }
            .frame(width: width - padding * 2, height: barHeight)
        }
        .padding(.top, padding / 2)
        .padding([.horizontal, .bottom], padding)
        .frame(width: width, height: boxHeight)
        .background(settings.backgroundColorColor)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}

final class PomodoroTimerEffect: VideoEffect, @unchecked Sendable {
    private let canvasSize: CGSize
    private var settings = SettingsWidgetPomodoroTimer()
    private var sceneWidget = SettingsSceneWidget(widgetId: .init())
    private var sceneWidgetPipeline = SettingsSceneWidget(widgetId: .init())
    private var renderer: ImageRenderer<PomodoroTimerView>?
    private var cancellable: AnyCancellable?
    private var timerImage: EffectImageCgImage?

    init(canvasSize: CGSize) {
        self.canvasSize = canvasSize
        super.init()
    }

    func setSceneWidget(sceneWidget: SettingsSceneWidget) {
        processorPipelineQueue.async {
            self.sceneWidgetPipeline.layout = sceneWidget.layout
        }
        self.sceneWidget.layout = sceneWidget.layout
    }

    @MainActor
    func setSettings(settings: SettingsWidgetPomodoroTimer) {
        guard settings !== self.settings else {
            return
        }
        self.settings = settings
        setup()
    }

    override func execute(_ image: CIImage, _: VideoEffectInfo) -> CIImage {
        timerImage?.getCiImage()
            .move(sceneWidgetPipeline.layout, image.extent.size)
            .cropped(to: image.extent)
            .composited(over: image) ?? image
    }

    override func executeMetalPetal(_ image: MTIImage, _: VideoEffectInfo) -> MTIImage {
        timerImage?.getMetalPetalImage().moveComposited(sceneWidgetPipeline.layout, image) ?? image
    }

    @MainActor
    private func setup() {
        cancellable?.cancel()
        renderer = ImageRenderer(content: PomodoroTimerView(settings: settings,
                                                            sceneWidget: sceneWidget,
                                                            canvasSize: canvasSize))
        cancellable = renderer?.objectWillChange.sink { [weak self] in
            guard let self else {
                return
            }
            setTimerImage(image: renderer?.cgImage)
        }
        setTimerImage(image: renderer?.cgImage)
    }

    private func setTimerImage(image: CGImage?) {
        let timerImage = image?.toEffectImage()
        processorPipelineQueue.async {
            self.timerImage = timerImage
        }
    }
}
