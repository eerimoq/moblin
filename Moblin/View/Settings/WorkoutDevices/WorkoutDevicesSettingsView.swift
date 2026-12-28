import SwiftUI

private struct CreateWorkoutDeviceView: View {
    let workoutDevices: SettingsWorkoutDevices
    @Binding var presenting: Bool
    @StateObject private var device = SettingsWorkoutDevice()
    @State private var existingNames: [String] = []
    @State private var name = ""

    private func create() {
        device.name = makeCreateName(
            name: name,
            baseName: SettingsWorkoutDevice.baseName,
            existingNames: workoutDevices.devices
        )
        workoutDevices.devices.append(device)
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                CreateNameSectionView(name: $name,
                                      baseName: SettingsWorkoutDevice.baseName,
                                      existingNames: existingNames)
                Section {
                    WorkoutDeviceSelectDeviceView(device: device)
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
                existingNames = workoutDevices.devices.map(\.name)
            }
            .navigationTitle("Create device")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

struct WorkoutDevicesSettingsView: View {
    let model: Model
    @ObservedObject var workoutDevices: SettingsWorkoutDevices
    @State private var presentingCreate = false

    var body: some View {
        Form {
            Section {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        Image("HeartRateDevice")
                            .resizable()
                            .aspectRatio(955 / 500, contentMode: .fit)
                            .layoutPriority(1)
                        Image("HeartRateDeviceCoros")
                            .resizable()
                            .aspectRatio(1, contentMode: .fit)
                    }
                    .aspectRatio(955 / 500 + 1, contentMode: .fit)
                    Image("CyclingPowerDevice")
                        .resizable()
                        .scaledToFit()
                }
                .aspectRatio(1 / (500 / 1455 + 500 / 931), contentMode: .fit)
                .integrationImageRow(height: 180)
            }
            Section {
                List {
                    ForEach(workoutDevices.devices) { device in
                        WorkoutDeviceSettingsView(model: model,
                                                  workoutDevices: workoutDevices,
                                                  device: device,
                                                  status: model.statusTopRight)
                            .contextMenuDeleteButton {
                                workoutDevices.devices.removeAll { $0.id == device.id }
                            }
                    }
                    .onDelete { offsets in
                        workoutDevices.devices.remove(atOffsets: offsets)
                    }
                }
                CreateButtonView {
                    presentingCreate = true
                }
                .sheet(isPresented: $presentingCreate) {
                    CreateWorkoutDeviceView(workoutDevices: workoutDevices, presenting: $presentingCreate)
                }
            } footer: {
                SwipeLeftToDeleteHelpView(kind: String(localized: "a device"))
            }
        }
        .navigationTitle("Workout devices")
    }
}
