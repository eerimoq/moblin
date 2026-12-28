import SwiftUI

private struct CornerRadiusView: View {
    @ObservedObject var shape: SettingsVideoEffectShape
    let updateWidget: () -> Void

    var body: some View {
        Section {
            HStack {
                Slider(
                    value: $shape.cornerRadius,
                    in: 0 ... 1,
                    step: 0.01
                )
                .onChange(of: shape.cornerRadius) { _ in
                    updateWidget()
                }
                Text(String(Int(shape.cornerRadius * 100)))
                    .frame(width: 35)
            }
        } header: {
            Text("Corner radius")
        }
    }
}

private struct BorderView: View {
    @ObservedObject var shape: SettingsVideoEffectShape
    let updateWidget: () -> Void

    var body: some View {
        Section {
            HStack {
                Text("Width")
                Slider(
                    value: $shape.borderWidth,
                    in: 0 ... 1.0,
                    step: 0.01
                )
                .onChange(of: shape.borderWidth) { _ in
                    updateWidget()
                }
            }
            RgbColorPickerView(title: "Color", color: $shape.borderColorColor) {
                shape.borderColor = $0
                updateWidget()
            }
        } header: {
            Text("Border")
        }
    }
}

struct ShapeEffectView: View {
    let model: Model
    let widget: SettingsWidget
    let effect: SettingsVideoEffect
    let shape: SettingsVideoEffectShape

    private func updateWidget() {
        model.shapeEffectSettingsChanged(widget: widget, effect: effect)
    }

    var body: some View {
        CornerRadiusView(shape: shape, updateWidget: updateWidget)
        BorderView(shape: shape, updateWidget: updateWidget)
    }
}
