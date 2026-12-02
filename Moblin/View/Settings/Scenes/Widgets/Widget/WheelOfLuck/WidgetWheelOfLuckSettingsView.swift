import SwiftUI

let wheelOfLuckOptionWeights = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 20, 40, 60, 80, 100]

private struct WheelOfLuckWidgetView: View {
    let model: Model
    @ObservedObject var widget: SettingsWidget
    let effect: WheelOfLuckEffect
    let indented: Bool

    var body: some View {
        HStack(spacing: 20) {
            if indented {
                Text("")
                Text("").frame(width: iconWidth)
            }
            Spacer()
            Button {
                widget.wheelOfLuck.shuffle()
                model.updateWheelOfLuckEffect(widget: widget)

            } label: {
                Image(systemName: "shuffle")
                    .font(.title)
            }
            Button {
                effect.spin()
            } label: {
                Image(systemName: "play")
                    .font(.title)
            }
        }
        .buttonStyle(.borderless)
    }
}

private struct OptionView: View {
    let model: Model
    let widget: SettingsWidget
    @ObservedObject var wheelOfLuck: SettingsWidgetWheelOfLuck
    @ObservedObject var options: SettingsWidgetWheelOfLuckOption

    private func updateEffect() {
        model.updateWheelOfLuckEffect(widget: widget)
    }

    private func calcPercent() -> Int {
        100 * options.weight / wheelOfLuck.totalWeight
    }

    private func functions() -> [SettingsControllerFunction] {
        SettingsControllerFunction.allCases.filter {
            ![.zoomIn, .zoomOut, .gimbalUp, .gimbalDown, .gimbalLeft, .gimbalRight, .gimbalPreset]
                .contains($0)
        }
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    TextEditNavigationView(title: "Text", value: options.text) {
                        options.text = $0
                        updateEffect()
                    }
                    Picker("Weight", selection: $options.weight) {
                        ForEach(wheelOfLuckOptionWeights, id: \.self) {
                            Text(String($0))
                        }
                    }
                    .onChange(of: options.weight) { _ in
                        wheelOfLuck.updateTotalWeight()
                        updateEffect()
                    }
                }
                Section {
                    ControllerButtonView(model: model,
                                         functions: functions(),
                                         function: $options.function,
                                         functionData: $options.functionData)
                } header: {
                    Text("Action")
                } footer: {
                    Text("Executed when the wheel stops on this option.")
                }
            }
            .navigationTitle("Option")
        } label: {
            HStack {
                DraggableItemPrefixView()
                Text(options.text)
                Spacer()
                Text(String("\(calcPercent())%"))
            }
        }
    }
}

private struct ResultView: View {
    let result: WheelOfLuckSpinResult

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(result.text)
                    .bold()
                Spacer()
                Text(result.date.formatted(date: .omitted, time: .standard))
                    .foregroundStyle(.secondary)
            }
            if !result.name.isEmpty {
                Text(result.name)
            }
            if !result.message.isEmpty {
                Text(result.message)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct RecentResultsView: View {
    @ObservedObject var wheelOfLuck: SettingsWidgetWheelOfLuck

    var body: some View {
        ForEach(wheelOfLuck.results.prefix(3)) { result in
            HStack {
                Text("")
                Text("").frame(width: iconWidth)
                ResultView(result: result)
            }
        }
    }
}

struct WidgetWheelOfLuckQuickButtonControlsView: View {
    let model: Model
    @ObservedObject var widget: SettingsWidget

    var body: some View {
        if let effect = model.getWheelOfLuckEffect(id: widget.id) {
            WheelOfLuckWidgetView(model: model, widget: widget, effect: effect, indented: true)
        }
        RecentResultsView(wheelOfLuck: widget.wheelOfLuck)
    }
}

struct WheelOfLuckWidgetOptionsView: View {
    @Binding var value: String
    @FocusState private var editingText: Bool

    var body: some View {
        Section {
            MultiLineTextFieldView(value: $value, placeholder: String(localized: "My text"))
                .focused($editingText)
        } header: {
            Text("Options")
        } footer: {
            MultiLineTextFieldDoneButtonView(editingText: $editingText)
        }
    }
}

struct WidgetWheelOfLuckSettingsView: View {
    let model: Model
    let widget: SettingsWidget
    @ObservedObject var wheelOfLuck: SettingsWidgetWheelOfLuck

    private func updateEffect() {
        model.updateWheelOfLuckEffect(widget: widget)
    }

    private func deleteOption(at offsets: IndexSet) {
        wheelOfLuck.options.remove(atOffsets: offsets)
        wheelOfLuck.updateText()
        wheelOfLuck.updateTotalWeight()
        updateEffect()
    }

    var body: some View {
        if wheelOfLuck.advanced {
            Section {
                ForEach(wheelOfLuck.options) { option in
                    OptionView(model: model, widget: widget, wheelOfLuck: wheelOfLuck, options: option)
                        .contextMenuDeleteButton(disabled: wheelOfLuck.options.count < 2) {
                            if let offsets = makeOffsets(wheelOfLuck.options, option.id) {
                                deleteOption(at: offsets)
                            }
                        }
                }
                .onMove { froms, to in
                    wheelOfLuck.options.move(fromOffsets: froms, toOffset: to)
                    wheelOfLuck.updateText()
                    updateEffect()
                }
                .onDelete(perform: deleteOption)
                .deleteDisabled(wheelOfLuck.options.count < 2)
                CreateButtonView {
                    wheelOfLuck.options.append(SettingsWidgetWheelOfLuckOption())
                    wheelOfLuck.updateText()
                    wheelOfLuck.updateTotalWeight()
                    updateEffect()
                }
            } header: {
                Text("Options")
            }
        } else {
            WheelOfLuckWidgetOptionsView(value: $wheelOfLuck.text)
                .onChange(of: wheelOfLuck.text) { _ in
                    wheelOfLuck.optionsFromText(text: wheelOfLuck.text)
                    updateEffect()
                }
                .onAppear {
                    wheelOfLuck.optionsFromText(text: wheelOfLuck.text)
                    updateEffect()
                }
        }
        Section {
            Toggle("Advanced", isOn: $wheelOfLuck.advanced)
        }
        Section {
            Toggle("Only show when spinning", isOn: $wheelOfLuck.onlyShowWhenSpinning)
                .onChange(of: wheelOfLuck.onlyShowWhenSpinning) { _ in
                    updateEffect()
                }
        }
        Section {
            if let effect = model.getWheelOfLuckEffect(id: widget.id) {
                WheelOfLuckWidgetView(model: model, widget: widget, effect: effect, indented: false)
            }
        }
        Section {
            ForEach(wheelOfLuck.results) { result in
                ResultView(result: result)
                    .contextMenuDeleteButton {
                        if let offsets = makeOffsets(wheelOfLuck.results, result.id) {
                            wheelOfLuck.results.remove(atOffsets: offsets)
                        }
                    }
            }
            .onDelete { offsets in
                wheelOfLuck.results.remove(atOffsets: offsets)
            }
        } header: {
            Text("Results")
        }
    }
}
