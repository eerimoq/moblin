import SwiftUI

enum AnchorPoint {
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight
    case center
}

func calculatePositioningRectangle(_ positionAnchorPoint: AnchorPoint?,
                                   _ cropX: Double,
                                   _ cropY: Double,
                                   _ cropWidth: Double,
                                   _ cropHeight: Double,
                                   _ position: CGPoint,
                                   _ size: CGSize,
                                   _ positionOffset: CGSize) -> (Double, Double, Double, Double)
{
    var xTopLeft = cropX
    var yTopLeft = cropY
    var xBottomRight = xTopLeft + cropWidth
    var yBottomRight = yTopLeft + cropHeight
    let positionX = ((position.x) / size.width + positionOffset.width)
        .clamped(to: 0 ... 1)
    let positionY = ((position.y) / size.height + positionOffset.height)
        .clamped(to: 0 ... 1)
    let minimumWidth = 0.05
    let minimumHeight = 0.04
    switch positionAnchorPoint {
    case .topLeft:
        if positionX + minimumWidth < xBottomRight {
            xTopLeft = positionX
        }
        if positionY + minimumHeight < yBottomRight {
            yTopLeft = positionY
        }
    case .topRight:
        if positionX > xTopLeft + minimumWidth {
            xBottomRight = positionX
        }
        if positionY + minimumHeight < yBottomRight {
            yTopLeft = positionY
        }
    case .bottomLeft:
        if positionX + minimumWidth < xBottomRight {
            xTopLeft = positionX
        }
        if positionY > yTopLeft + minimumHeight {
            yBottomRight = positionY
        }
    case .bottomRight:
        if positionX > xTopLeft + minimumWidth {
            xBottomRight = positionX
        }
        if positionY > yTopLeft + minimumHeight {
            yBottomRight = positionY
        }
    case .center:
        let halfWidth = cropWidth / 2
        let halfHeight = cropHeight / 2
        var x = cropX
        var y = cropY
        if positionX - halfWidth >= 0, positionX + halfWidth <= 1 {
            x = positionX - halfWidth
        }
        if positionY - halfHeight >= 0, positionY + halfHeight <= 1 {
            y = positionY - halfHeight
        }
        xTopLeft = x
        yTopLeft = y
        xBottomRight = x + cropWidth
        yBottomRight = y + cropHeight
    case nil:
        break
    }
    return (xTopLeft, yTopLeft, xBottomRight, yBottomRight)
}

func drawPositioningRectangle(_ context: GraphicsContext, _ rectangle: CGRect) {
    let path = Path(rectangle)
    context.fill(path, with: .color(.white.opacity(0.25)))
    context.stroke(path, with: .color(.white), lineWidth: 1.5)
    for corner in [
        CGPoint(x: rectangle.minX, y: rectangle.minY),
        CGPoint(x: rectangle.maxX, y: rectangle.minY),
        CGPoint(x: rectangle.maxX, y: rectangle.maxY),
        CGPoint(x: rectangle.minX, y: rectangle.maxY),
    ] {
        let handle = Path(ellipseIn: CGRect(x: corner.x - 6, y: corner.y - 6, width: 12, height: 12))
        context.fill(handle, with: .color(.white))
        context.stroke(handle, with: .color(.black), lineWidth: 1)
    }
}

func calculatePositioningAnchorPoint(_ location: CGPoint,
                                     _ size: CGSize,
                                     _ cropX: Double,
                                     _ cropY: Double,
                                     _ cropWidth: Double,
                                     _ cropHeight: Double) -> (AnchorPoint?, CGSize)
{
    let x = location.x / size.width
    let y = location.y / size.height
    let xTopLeft = cropX
    let yTopLeft = cropY
    let xBottomRight = cropX + cropWidth
    let yBottomRight = cropY + cropHeight
    let xCenter = xTopLeft + cropWidth / 2
    let yCenter = yTopLeft + cropHeight / 2
    let xCenterTopLeft = xTopLeft + cropWidth / 4
    let yCenterTopLeft = yTopLeft + cropHeight / 4
    let xCenterBottomRight = xBottomRight - cropWidth / 4
    let yCenterBottomRight = yBottomRight - cropHeight / 4
    if x > xCenterTopLeft && x < xCenterBottomRight && y > yCenterTopLeft && y < yCenterBottomRight {
        return (.center, .init(width: CGFloat(xCenter - x), height: CGFloat(yCenter - y)))
    } else if x + 0.1 < xTopLeft || x > xBottomRight + 0.1 || y + 0.1 < yTopLeft || y > yBottomRight +
        0.1
    {
        return (.center, .init(width: CGFloat(xCenter - x), height: CGFloat(yCenter - y)))
    } else if x < xCenterTopLeft, y < yCenterTopLeft {
        return (.topLeft, .init(width: CGFloat(xTopLeft - x), height: CGFloat(yTopLeft - y)))
    } else if x > xCenterBottomRight, y < yCenterTopLeft {
        return (.topRight, .init(width: CGFloat(xBottomRight - x), height: CGFloat(yTopLeft - y)))
    } else if x < xCenterTopLeft, y > yCenterBottomRight {
        return (.bottomLeft, .init(width: CGFloat(xTopLeft - x), height: CGFloat(yBottomRight - y)))
    } else if x > xCenterBottomRight, y > yCenterBottomRight {
        return (.bottomRight, .init(width: CGFloat(xBottomRight - x), height: CGFloat(yBottomRight - y)))
    } else {
        return (nil, .zero)
    }
}

struct WidgetVideoSourceSettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var widget: SettingsWidget
    @ObservedObject var videoSource: SettingsWidgetVideoSource
    @ObservedObject var videoSources: VideoSources
    @State private var presentingScreenCaptureAlert = false

    private func onCameraChange(cameraId: String) {
        model.videoSourceWidgetSetCamera(widget: widget,
                                         settingsCameraId: model
                                             .cameraIdToSettingsCameraId(cameraId: cameraId))
        #if !targetEnvironment(macCatalyst)
        if model.isScreenCaptureCamera(cameraId: cameraId) {
            presentingScreenCaptureAlert = true
        }
        #endif
    }

    private func setEffectSettings() {
        model.videoSourceWidgetSettingsChanged(widget: widget)
    }

    var body: some View {
        Section {
            NavigationLink {
                VideoSourcePickerView(
                    model: model,
                    onChange: onCameraChange,
                    items: videoSources.all().map {
                        InlinePickerItem(id: $0.id, text: $0.name)
                    },
                    selectedId: model.getCameraId(videoSourceWidget: videoSource)
                )
            } label: {
                HStack {
                    Text("Video source")
                    Spacer()
                    GrayTextView(text: model.getCameraPositionName(videoSourceWidget: videoSource))
                }
            }
            .alert(startScreenCatptureHelp, isPresented: $presentingScreenCaptureAlert) {
                Button("Got it") {
                    presentingScreenCaptureAlert = false
                }
            }
        }
        Section {
            VideoSourceRotationView(selectedRotation: $videoSource.rotation)
                .onChange(of: videoSource.rotation) { _ in
                    setEffectSettings()
                }
            Toggle("Mirror", isOn: $videoSource.mirror)
                .onChange(of: videoSource.mirror) { _ in
                    setEffectSettings()
                }
        }
        Section {
            Toggle("Enabled", isOn: $videoSource.trackFaceEnabled)
                .onChange(of: videoSource.trackFaceEnabled) { _ in
                    setEffectSettings()
                }
            HStack {
                Text("Zoom")
                Slider(
                    value: $videoSource.trackFaceZoom,
                    in: 0 ... 1,
                    step: 0.01
                )
                .onChange(of: videoSource.trackFaceZoom) { _ in
                    setEffectSettings()
                }
            }
        } header: {
            Text("Face tracking")
        }
        Section {
            Toggle("Enabled", isOn: $videoSource.faceEffectsEnabled)
                .onChange(of: videoSource.faceEffectsEnabled) { _ in
                    model.sceneUpdated()
                }
        } header: {
            Text("Face effects")
        } footer: {
            Text("Show reactions, face effects, beauty and face positioned alerts on this video source.")
        }
        WidgetEffectsView(model: model, widget: widget)
    }
}
