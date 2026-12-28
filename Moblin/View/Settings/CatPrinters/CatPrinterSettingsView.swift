import SwiftUI

private func formatCatPrinterState(state: CatPrinterState?) -> String {
    if state == nil || state == .disconnected {
        String(localized: "Disconnected")
    } else if state == .discovering {
        String(localized: "Discovering")
    } else if state == .connecting {
        String(localized: "Connecting")
    } else if state == .connected {
        String(localized: "Connected")
    } else {
        String(localized: "Unknown")
    }
}

struct CatPrinterSelectDeviceView: View {
    @ObservedObject var device: SettingsCatPrinter

    private func onDeviceChange(value: String) {
        guard let deviceId = UUID(uuidString: value),
              let peripheral = catPrinterScanner.discoveredPeripherals
                  .first(where: { $0.identifier == deviceId })
        else {
            return
        }
        device.bluetoothPeripheralName = peripheral.name
        device.bluetoothPeripheralId = deviceId
    }

    var body: some View {
        NavigationLink {
            CatPrinterScannerSettingsView(
                onChange: onDeviceChange,
                selectedId: device.bluetoothPeripheralId?.uuidString ?? String(localized: "Select device")
            )
        } label: {
            GrayTextView(text: device.bluetoothPeripheralName ?? String(localized: "Select device"))
        }
    }
}

struct CatPrinterSettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var catPrinters: SettingsCatPrinters
    @ObservedObject var device: SettingsCatPrinter
    @ObservedObject var status: StatusTopRight

    private func state() -> String {
        formatCatPrinterState(state: status.catPrinterState)
    }

    private func canEnable() -> Bool {
        device.bluetoothPeripheralId != nil
    }

    var body: some View {
        Form {
            Section {
                NameEditView(name: $device.name, existingNames: catPrinters.devices)
            }
            Section {
                CatPrinterSelectDeviceView(device: device)
                    .disabled(model.isCatPrinterEnabled(device: device))
            } header: {
                Text("Device")
            }
            Section {
                Toggle(isOn: $device.enabled) {
                    Text("Enabled")
                }
                .onChange(of: device.enabled) { _ in
                    if device.enabled {
                        model.enableCatPrinter(device: device)
                    } else {
                        model.disableCatPrinter(device: device)
                    }
                }
                .disabled(!canEnable())
            }
            Section {
                Toggle(isOn: $device.printChat) {
                    Text("Print chat")
                }
                Toggle(isOn: $device.printSnapshots) {
                    Text("Print snapshots")
                }
                NavigationLink {
                    Form {
                        NavigationLink {
                            TwitchAlertsSettingsView(
                                title: String(localized: "Twitch"),
                                alerts: device.printTwitch
                            )
                        } label: {
                            TwitchLogoAndNameView()
                        }
                        NavigationLink {
                            KickAlertsSettingsView(title: String(localized: "Kick"),
                                                   alerts: device.printKick,
                                                   showBans: false)
                        } label: {
                            KickLogoAndNameView()
                        }
                    }
                    .navigationTitle("Print alerts")
                } label: {
                    Text("Print alerts")
                }
            }
            Section {
                Toggle(isOn: $device.faxMeowSound) {
                    Text("Fax meow sound")
                }
                .onChange(of: device.faxMeowSound) { _ in
                    model.catPrinterSetFaxMeowSound(device: device)
                }
            }
            if device.enabled {
                Section {
                    HCenter {
                        Text(state())
                    }
                }
                Section {
                    TextButtonView("Test") {
                        model.catPrinterPrintTestImage(device: device)
                    }
                }
            }
        }
        .onAppear {
            model.setCurrentCatPrinter(device: device)
        }
        .navigationTitle("Cat printer")
    }
}
