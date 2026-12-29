import SwiftUI

private struct EffectLabelView: View {
    let model: Model
    @ObservedObject var effect: SettingsVideoEffect

    var body: some View {
        Toggle(isOn: $effect.enabled) {
            HStack {
                DraggableItemPrefixView()
                Text(effect.type.toString())
            }
        }
        .onChange(of: effect.enabled) { _ in
            model.resetSelectedScene(changeScene: false)
        }
    }
}

private struct EffectView: View {
    @EnvironmentObject var model: Model
    let widget: SettingsWidget
    @ObservedObject var effect: SettingsVideoEffect

    var body: some View {
        switch effect.type {
        case .grayScale, .sepia, .whirlpool, .pinch:
            EffectLabelView(model: model, effect: effect)
        default:
            NavigationLink {
                Form {
                    switch effect.type {
                    case .shape:
                        ShapeEffectView(model: model, widget: widget, effect: effect, shape: effect.shape)
                    case .removeBackground:
                        RemoveBackgroundEffectView(model: model,
                                                   widget: widget,
                                                   effect: effect,
                                                   removeBackground: effect.removeBackground)
                    case .dewarp360:
                        Dewarp360EffectView(model: model,
                                            widget: widget,
                                            effect: effect,
                                            dewarp360: effect.dewarp360)
                    case .anamorphicLens:
                        AnamorphicLensEffectView(model: model,
                                                 widget: widget,
                                                 effect: effect,
                                                 anamorphicLens: effect.anamorphicLens)
                    case .lut:
                        LutEffectView(model: model,
                                      color: model.database.camera.color,
                                      widget: widget,
                                      effect: effect,
                                      lut: effect.lut)
                    case .opacity:
                        OpacityEffectView(
                            model: model,
                            widget: widget,
                            effect: effect,
                            opacity: effect.opacity
                        )
                    case .mask:
                        MaskEffectView(model: model, widget: widget, effect: effect, mask: effect.mask)
                    default:
                        EmptyView()
                    }
                }
                .navigationTitle(effect.type.toString())
            } label: {
                EffectLabelView(model: model, effect: effect)
            }
        }
    }
}

struct WidgetEffectsView: View {
    let model: Model
    @ObservedObject var widget: SettingsWidget
    @State private var presentingCreateWizard = false
    @State private var newEffect = SettingsVideoEffect()

    private func deleteEffect(at offsets: IndexSet) {
        widget.effects.remove(atOffsets: offsets)
        model.resetSelectedScene(changeScene: false)
    }

    var body: some View {
        Section {
            ForEach(widget.effects) { effect in
                EffectView(widget: widget, effect: effect)
                    .contextMenuDeleteButton {
                        if let offsets = makeOffsets(widget.effects, effect.id) {
                            deleteEffect(at: offsets)
                        }
                    }
            }
            .onMove { froms, to in
                widget.effects.move(fromOffsets: froms, toOffset: to)
                model.resetSelectedScene(changeScene: false)
            }
            .onDelete(perform: deleteEffect)
            CreateButtonView {
                newEffect = SettingsVideoEffect()
                presentingCreateWizard = true
            }
            .sheet(isPresented: $presentingCreateWizard) {
                NavigationStack {
                    WidgetEffectWizardSettingsView(model: model,
                                                   widget: widget,
                                                   effect: newEffect,
                                                   presentingCreateWizard: $presentingCreateWizard)
                        .navigationBarTitleDisplayMode(.inline)
                }
            }
        } header: {
            Text("Effects")
        } footer: {
            SwipeLeftToDeleteHelpView(kind: String(localized: "an effect"))
        }
    }
}
