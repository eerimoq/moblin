//
//  BlackSharkCoolerDevicesSettingsView.swift
//  Moblin
//
//  Created by Krister Berntsen on 09/06/2025.
//

import SwiftUI

private struct CreateBlackSharkCoolerDeviceView: View {
    let blackSharkCoolerDevices: SettingsBlackSharkCoolerDevices
    @Binding var presenting: Bool
    @StateObject private var device = SettingsBlackSharkCoolerDevice()
    @State private var existingNames: [String] = []
    @State private var name = ""

    private func create() {
        device.name = makeCreateName(
            name: name,
            baseName: SettingsBlackSharkCoolerDevice.baseName,
            existingNames: blackSharkCoolerDevices.devices
        )
        blackSharkCoolerDevices.devices.append(device)
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                CreateNameSectionView(name: $name,
                                      baseName: SettingsBlackSharkCoolerDevice.baseName,
                                      existingNames: existingNames)
                Section {
                    BlackSharkCoolerSelectDeviceView(device: device)
                } header: {
                    Text("Device")
                }
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(nameInUseError(name: name.trim(), existingNames: existingNames) != nil
                        || device.bluetoothPeripheralId == nil)
                }
            }
            .onAppear {
                existingNames = blackSharkCoolerDevices.devices.map(\.name)
            }
            .navigationTitle("Create cooler")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

struct BlackSharkCoolerDevicesSettingsView: View {
    let model: Model
    @ObservedObject var blackSharkCoolerDevices: SettingsBlackSharkCoolerDevices
    @State private var presentingCreate = false

    var body: some View {
        Form {
            Section {
                IntegrationImageView(imageName: "BlackSharkMagCooler4Pro", height: 180)
            }
            Section {
                List {
                    ForEach(blackSharkCoolerDevices.devices) { device in
                        BlackSharkCoolerDeviceSettingsView(
                            model: model,
                            blackSharkCoolerDevices: blackSharkCoolerDevices,
                            device: device,
                            status: model.statusTopRight
                        )
                        .contextMenuDeleteButton {
                            blackSharkCoolerDevices.devices.removeAll { $0.id == device.id }
                        }
                    }
                    .onDelete { offsets in
                        blackSharkCoolerDevices.devices.remove(atOffsets: offsets)
                    }
                }
                CreateButtonView {
                    presentingCreate = true
                }
                .sheet(isPresented: $presentingCreate) {
                    CreateBlackSharkCoolerDeviceView(
                        blackSharkCoolerDevices: blackSharkCoolerDevices,
                        presenting: $presentingCreate
                    )
                }
            } footer: {
                SwipeLeftToDeleteHelpView(kind: String(localized: "a cooler"))
            }
        }
        .navigationTitle("Black Shark coolers")
    }
}
