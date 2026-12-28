import SwiftUI

private struct DjiDeviceSettingsWrapperView: View {
    let model: Model
    @ObservedObject var djiDevices: SettingsDjiDevices
    @ObservedObject var device: SettingsDjiDevice

    var body: some View {
        NavigationLink {
            DjiDeviceSettingsView(
                model: model,
                djiDevices: djiDevices,
                device: device,
                status: model.statusTopRight
            )
        } label: {
            HStack {
                DraggableItemPrefixView()
                Text(device.name)
                Spacer()
                GrayTextView(text: formatDjiDeviceState(state: device.state))
            }
        }
    }
}

private struct CreateDjiDeviceView: View {
    let djiDevices: SettingsDjiDevices
    @Binding var presenting: Bool
    @StateObject private var device = SettingsDjiDevice()
    @State private var existingNames: [String] = []
    @State private var name = ""

    private func create() {
        device.name = makeCreateName(
            name: name,
            baseName: SettingsDjiDevice.baseName,
            existingNames: djiDevices.devices
        )
        djiDevices.devices.append(device)
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                CreateNameSectionView(name: $name,
                                      baseName: SettingsDjiDevice.baseName,
                                      existingNames: existingNames)
                DjiDeviceSelectDeviceSettingsView(device: device)
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(nameInUseError(name: name.trim(), existingNames: existingNames) != nil
                        || device.bluetoothPeripheralId == nil)
                }
            }
            .onAppear {
                existingNames = djiDevices.devices.map(\.name)
            }
            .navigationTitle("Create device")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

struct DjiDevicesSettingsView: View {
    let model: Model
    @ObservedObject var djiDevices: SettingsDjiDevices
    @State private var presentingCreate = false

    private func deleteDevice(at offsets: IndexSet) {
        model.removeDjiDevices(offsets: offsets)
    }

    var body: some View {
        Form {
            Section {
                IntegrationImageView(imageName: "DjiOa4", height: 180)
            }
            Section {
                List {
                    ForEach(djiDevices.devices) { device in
                        DjiDeviceSettingsWrapperView(model: model, djiDevices: djiDevices, device: device)
                            .contextMenuDeleteButton {
                                if let offsets = makeOffsets(djiDevices.devices, device.id) {
                                    deleteDevice(at: offsets)
                                }
                            }
                    }
                    .onMove { froms, to in
                        djiDevices.devices.move(fromOffsets: froms, toOffset: to)
                    }
                    .onDelete(perform: deleteDevice)
                }
                CreateButtonView {
                    presentingCreate = true
                }
                .sheet(isPresented: $presentingCreate) {
                    CreateDjiDeviceView(djiDevices: djiDevices, presenting: $presentingCreate)
                }
            } footer: {
                SwipeLeftToDeleteHelpView(kind: String(localized: "a device"))
            }
        }
        .navigationTitle("DJI devices")
    }
}
