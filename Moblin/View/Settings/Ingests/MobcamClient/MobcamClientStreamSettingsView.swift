import SwiftUI

private struct DeviceView: View {
    let model: Model
    @ObservedObject var mobcamClient: SettingsMobcamClient
    @ObservedObject var stream: SettingsMobcamClientStream
    @State private var attachedSerials: [String] = []

    private func serials() -> [String] {
        var serials = attachedSerials
        for device in mobcamClient.knownDevices where !serials.contains(device.serial) {
            serials.append(device.serial)
        }
        if !stream.serial.isEmpty, !serials.contains(stream.serial) {
            serials.append(stream.serial)
        }
        return serials
    }

    private func deviceName(serial: String) -> String {
        guard let name = mobcamClient.deviceName(serial: serial), !name.isEmpty else {
            return serial
        }
        return "\(name) (\(serial))"
    }

    var body: some View {
        Picker("Device", selection: $stream.serial) {
            Text("Any").tag("")
            ForEach(serials(), id: \.self) { serial in
                Text(deviceName(serial: serial)).tag(serial)
            }
        }
        .onChange(of: stream.serial) { _ in
            model.reloadMobcamClient()
        }
        .onAppear {
            listUsbmuxDevices { devices in
                DispatchQueue.main.async {
                    attachedSerials = devices.map(\.serial)
                }
            }
        }
    }
}

struct MobcamClientStreamDeviceView: View {
    let model: Model
    @ObservedObject var mobcamClient: SettingsMobcamClient
    @ObservedObject var stream: SettingsMobcamClientStream

    var body: some View {
        Section {
            Toggle("Enabled", isOn: $stream.enabled)
                .onChange(of: stream.enabled) { _ in
                    model.reloadMobcamClient()
                }
            DeviceView(model: model, mobcamClient: mobcamClient, stream: stream)
                .disabled(stream.enabled)
        } footer: {
            Text("The iPhone or iPad to receive from. Any connects to the first one found.")
        }
    }
}

struct MobcamClientStreamSettingsView: View {
    let model: Model
    @ObservedObject var mobcamClient: SettingsMobcamClient
    @ObservedObject var stream: SettingsMobcamClientStream

    private func submitPort(value: String) {
        guard let port = UInt16(value) else {
            return
        }
        stream.port = port
        model.reloadMobcamClient()
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    NameEditView(name: $stream.name, existingNames: mobcamClient.streams)
                        .onChange(of: stream.name) { _ in
                            model.updateMobcamVideoSourcesAndMics()
                        }
                        .disabled(stream.enabled)
                }
                Section {
                    DeviceView(model: model, mobcamClient: mobcamClient, stream: stream)
                        .disabled(stream.enabled)
                } footer: {
                    Text("The iPhone or iPad to receive from. Any connects to the first one found.")
                }
                Section {
                    TextEditNavigationView(
                        title: String(localized: "Port"),
                        value: String(stream.port),
                        onChange: isValidPort,
                        onSubmit: submitPort,
                        keyboardType: .numbersAndPunctuation
                    )
                    .disabled(stream.enabled)
                } footer: {
                    Text("The port in the stream URL in Moblin on the iPhone or iPad. 7790 by default.")
                }
                Section {
                    TextEditNavigationView(
                        title: String(localized: "Latency"),
                        value: String(stream.latency),
                        onChange: isValidIngestLatency,
                        onSubmit: {
                            guard let latency = Int32($0) else {
                                return
                            }
                            stream.latency = latency
                            model.reloadMobcamClient()
                        },
                        footers: [String(localized: "5 or more milliseconds. 100 ms by default.")],
                        keyboardType: .numbersAndPunctuation,
                        valueFormat: { "\($0) ms" }
                    )
                    .disabled(stream.enabled)
                } footer: {
                    Text("The higher, the lower risk of stuttering.")
                }
            }
            .navigationTitle("Stream")
        } label: {
            Toggle(isOn: $stream.enabled) {
                HStack {
                    Text(stream.name)
                }
            }
            .onChange(of: stream.enabled) { _ in
                model.reloadMobcamClient()
            }
        }
    }
}
