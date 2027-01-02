import SwiftUI

struct SettingsBackupsView: View {
    @ObservedObject var model: Model
    @State private var backups: [SettingsBackup] = []
    @State private var selectedBackup: SettingsBackup?
    @State private var presentingRestoreConfirm = false
    @State private var restoring = false

    private func formatBackupDate(_ backup: SettingsBackup) -> String {
        backup.date.formatted(date: .abbreviated, time: .shortened)
    }

    private func deleteBackup(at offsets: IndexSet) {
        for offset in offsets {
            model.settingsBackups.delete(backup: backups[offset])
        }
        backups.remove(atOffsets: offsets)
    }

    private func restore(backup: SettingsBackup) {
        restoring = true
        model.restoreSettingsBackup(backup: backup) {
            restoring = false
        }
    }

    var body: some View {
        Form {
            Section {
                if backups.isEmpty {
                    Text("No backups yet.")
                } else {
                    List {
                        ForEach(backups) { backup in
                            Button {
                                selectedBackup = backup
                                presentingRestoreConfirm = true
                            } label: {
                                Text(formatBackupDate(backup))
                            }
                            .disabled(model.isLive || model.isRecording)
                        }
                        .onDelete(perform: deleteBackup)
                    }
                    .disabled(restoring)
                }
            } footer: {
                VStack(alignment: .leading) {
                    Text("""
                    A backup of your settings is saved when you open Moblin, if they have changed, \
                    at most once a day. The 10 latest are kept.
                    """)
                    Text("")
                    Text("""
                    Backups are only stored on this device and are deleted with the app. Export \
                    your settings to keep a copy elsewhere.
                    """)
                    if !backups.isEmpty {
                        Text("")
                        Text("Tap a backup to restore it.")
                        Text("")
                        SwipeLeftToDeleteHelpView(kind: String(localized: "a backup"))
                    }
                }
            }
        }
        .navigationTitle("Backups")
        .onAppear {
            backups = model.settingsBackups.list()
        }
        .confirmationDialog(
            """
            Are you sure you want to restore this backup? This will replace your current settings. \
            Changes made since your latest backup will be lost.
            """,
            isPresented: $presentingRestoreConfirm,
            titleVisibility: .visible,
            presenting: selectedBackup
        ) { backup in
            Button("Restore \(formatBackupDate(backup))", role: .destructive) {
                restore(backup: backup)
            }
        }
    }
}
