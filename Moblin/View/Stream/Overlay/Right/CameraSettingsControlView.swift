import SwiftUI

private struct CameraSettingButtonView: View {
    var title: LocalizedStringKey
    var value: String
    var locked: Bool
    var on: Bool
    var height: Double

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.subheadline)
            HStack(spacing: 0) {
                Text(value)
                if locked {
                    Image(systemName: "lock")
                }
            }
            .font(.footnote)
            .padding(.trailing, 7)
        }
        .frame(maxWidth: cameraButtonWidth, maxHeight: height)
        .background(pickerBackgroundColor)
        .foregroundStyle(.white)
        .cornerRadius(7)
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .stroke(on ? .white : pickerBorderColor)
        )
    }
}

private struct NotSupportedForThisCameraView: View {
    var body: some View {
        Text("Not supported for this camera")
            .foregroundStyle(.white)
            .padding(.vertical, 5)
            .padding(.horizontal, 7)
            .frame(height: sliderHeight)
            .background(backgroundColor)
            .cornerRadius(7)
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .stroke(pickerBorderColor)
            )
            .padding(.bottom, 5)
    }
}

private struct TitleView: View {
    let title: LocalizedStringKey

    var body: some View {
        Text(title)
            .font(.footnote)
            .foregroundStyle(.white)
            .padding(.trailing, 7)
    }
}

private struct SliderAndLockView: View {
    let model: Model
    var step: Float = 0.01
    @Binding var value: Float
    @Binding var locked: Bool
    @Binding var editingLocked: Bool
    let onEditingChanged: (Bool) -> Void
    let setManual: (Float) -> Void
    let setAuto: () -> Void

    var body: some View {
        HStack {
            Slider(
                value: $value,
                in: 0 ... 1,
                step: step,
                label: { EmptyView() },
                onEditingChanged: onEditingChanged
            )
            .onChange(of: value) { _ in
                if editingLocked {
                    setManual(value)
                }
            }
            Button {
                if locked {
                    setAuto()
                } else {
                    setManual(value)
                }
                model.updateImageButtonState()
            } label: {
                Image(systemName: locked ? "lock" : "lock.open")
                    .font(.title2)
                    .foregroundStyle(.white)
            }
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 7)
        .frame(width: sliderWidth, height: sliderHeight)
        .background(backgroundColor)
        .cornerRadius(7)
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .stroke(pickerBorderColor)
        )
        .padding(.bottom, 5)
    }
}

private struct ExposureBiasView: View {
    let model: Model
    @ObservedObject var camera: CameraState

    var body: some View {
        TitleView(title: "EXPOSURE BIAS")
        Slider(
            value: $camera.bias,
            in: -2 ... 2,
            step: 0.1,
            label: { EmptyView() },
            onEditingChanged: { begin in
                guard !begin else {
                    return
                }
                model.setExposureBias(bias: camera.bias)
                model.updateImageButtonState()
            }
        )
        .onChange(of: camera.bias) { _ in
            model.setExposureBias(bias: camera.bias)
            model.updateImageButtonState()
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 7)
        .frame(width: sliderWidth, height: sliderHeight)
        .background(backgroundColor)
        .cornerRadius(7)
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .stroke(pickerBorderColor)
        )
        .padding(.bottom, 5)
    }
}

private struct WhiteBalanceView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var camera: CameraState

    var body: some View {
        TitleView(title: "WHITE BALANCE")
        if model.isCameraSupportingManualWhiteBalance() {
            SliderAndLockView(model: model,
                              value: $camera.lockedWhiteBalance,
                              locked: $camera.isWhiteBalanceLocked,
                              editingLocked: $camera.editingLockedWhiteBalance,
                              onEditingChanged: { begin in
                                  camera.editingLockedWhiteBalance = begin
                                  guard !begin else {
                                      return
                                  }
                                  model.setManualWhiteBalance(factor: camera.lockedWhiteBalance)
                              },
                              setManual: model.setManualWhiteBalance,
                              setAuto: model.setAutoWhiteBalance)
        } else {
            NotSupportedForThisCameraView()
        }
    }
}

private struct IsoView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var camera: CameraState

    var body: some View {
        TitleView(title: "ISO")
        if model.isCameraSupportingManualExposureAndIso() {
            SliderAndLockView(model: model,
                              value: $camera.lockedIso,
                              locked: $camera.isExposureAndIsoLocked,
                              editingLocked: $camera.editingLockedIso,
                              onEditingChanged: { begin in
                                  camera.editingLockedIso = begin
                                  guard !begin else {
                                      return
                                  }
                                  model.setManualIso(factor: camera.lockedIso)
                              },
                              setManual: model.setManualIso,
                              setAuto: model.setAutoExposureAndIso)
        } else {
            NotSupportedForThisCameraView()
        }
    }
}

private struct ExposureView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var camera: CameraState

    var body: some View {
        TitleView(title: "EXPOSURE")
        if model.isCameraSupportingManualExposureAndIso() {
            SliderAndLockView(model: model,
                              step: model.getExposureFactorStep(),
                              value: $camera.lockedExposure,
                              locked: $camera.isExposureAndIsoLocked,
                              editingLocked: $camera.editingLockedExposure,
                              onEditingChanged: { begin in
                                  camera.editingLockedExposure = begin
                                  guard !begin else {
                                      return
                                  }
                                  model.setManualExposure(factor: camera.lockedExposure)
                              },
                              setManual: model.setManualExposure,
                              setAuto: model.setAutoExposureAndIso)
        } else {
            NotSupportedForThisCameraView()
        }
    }
}

struct FocusView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var camera: CameraState

    var body: some View {
        TitleView(title: "FOCUS")
        if model.isCameraSupportingManualFocus() {
            SliderAndLockView(model: model,
                              value: $camera.lockedFocus,
                              locked: $camera.isFocusLocked,
                              editingLocked: $camera.editingLockedFocus,
                              onEditingChanged: { begin in
                                  camera.editingLockedFocus = begin
                                  guard !begin else {
                                      return
                                  }
                                  model.setManualFocus(lensPosition: camera.lockedFocus)
                              },
                              setManual: model.setManualFocus,
                              setAuto: model.setAutoFocus)
        } else {
            NotSupportedForThisCameraView()
        }
    }
}

private struct ButtonsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var display: SettingsDisplay
    @ObservedObject var camera: CameraState
    @ObservedObject var show: CameraShow

    private func formatExposureBias() -> String {
        var value = formatOneDecimal(camera.bias)
        if camera.bias >= 0 {
            value = "+\(value)"
        }
        return value
    }

    private func formatWhiteBalance() -> String {
        String(Int(minimumWhiteBalanceTemperature +
                (maximumWhiteBalanceTemperature - minimumWhiteBalanceTemperature) * camera
                .lockedWhiteBalance))
    }

    private func formatIso() -> String {
        guard let device = model.cameraDevice else {
            return ""
        }
        return String(Int(factorToIso(device: device, factor: camera.lockedIso)))
    }

    private func formatFocus() -> String {
        String(Int(camera.lockedFocus * 100))
    }

    private func height() -> Double {
        if display.zoomAndSceneBigButtons {
            segmentHeightBig
        } else {
            segmentHeight
        }
    }

    var body: some View {
        let height = height()
        HStack {
            Button {
                show.toggle(buttonType: .bias)
            } label: {
                CameraSettingButtonView(
                    title: "EXB",
                    value: formatExposureBias(),
                    locked: true,
                    on: show.type == .bias,
                    height: height
                )
            }
            Button {
                show.toggle(buttonType: .whiteBalance)
            } label: {
                CameraSettingButtonView(
                    title: "WB",
                    value: formatWhiteBalance(),
                    locked: camera.isWhiteBalanceLocked,
                    on: show.type == .whiteBalance,
                    height: height
                )
            }
            Button {
                show.toggle(buttonType: .iso)
            } label: {
                CameraSettingButtonView(
                    title: "ISO",
                    value: formatIso(),
                    locked: camera.isExposureAndIsoLocked,
                    on: show.type == .iso,
                    height: height
                )
            }
            Button {
                show.toggle(buttonType: .exposure)
            } label: {
                CameraSettingButtonView(
                    title: "EXP",
                    value: formatExposure(exposure: camera.exposure),
                    locked: camera.isExposureAndIsoLocked,
                    on: show.type == .exposure,
                    height: height
                )
            }
            Button {
                show.toggle(buttonType: .focus)
            } label: {
                CameraSettingButtonView(
                    title: "FOC",
                    value: formatFocus(),
                    locked: camera.isFocusLocked,
                    on: show.type == .focus,
                    height: height
                )
            }
        }
    }
}

struct StreamOverlayRightCameraSettingsControlView: View {
    let model: Model
    let camera: CameraState
    @ObservedObject var show: CameraShow

    var body: some View {
        VStack(alignment: .trailing, spacing: 1) {
            switch show.type {
            case .bias:
                ExposureBiasView(model: model, camera: camera)
            case .whiteBalance:
                WhiteBalanceView(camera: camera)
            case .iso:
                IsoView(camera: camera)
            case .exposure:
                ExposureView(camera: camera)
            case .focus:
                FocusView(camera: camera)
            case nil:
                EmptyView()
            }
            ButtonsView(display: model.database.display, camera: camera, show: show)
                .onAppear {
                    model.startObservingFocus()
                    model.startObservingIso()
                    model.startObservingExposure()
                    model.startObservingWhiteBalance()
                }
                .onDisappear {
                    model.stopObservingFocus()
                    model.stopObservingIso()
                    model.stopObservingExposure()
                    model.stopObservingWhiteBalance()
                }
                .padding(.bottom, 5)
        }
    }
}
