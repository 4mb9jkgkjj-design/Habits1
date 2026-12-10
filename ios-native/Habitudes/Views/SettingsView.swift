import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

struct SettingsView: View {
    @Environment(HabitStore.self) private var store
    @Environment(\.openURL) private var openURL
    @AppStorage("theme") private var theme = 0
    @AppStorage("accent") private var accentRaw = HabitColor.violet.rawValue

    @State private var exporting = false
    @State private var importing = false
    @State private var exportDoc: BackupDocument?
    @State private var message: String?
    @State private var askWipe = false
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined

    var body: some View {
        NavigationStack {
            Form {
                Section("Apparence") {
                    Picker("Thème", selection: $theme) {
                        Text("Auto").tag(0)
                        Text("Clair").tag(1)
                        Text("Sombre").tag(2)
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Couleur principale")
                        ColorRow(selection: Binding(
                            get: { HabitColor(rawValue: accentRaw) ?? .violet },
                            set: { accentRaw = $0.rawValue }
                        ))
                    }
                }

                Section("Habitudes") {
                    NavigationLink {
                        ReorderView()
                    } label: {
                        Label("Réorganiser", systemImage: "arrow.up.arrow.down")
                    }
                    NavigationLink {
                        ArchivedView()
                    } label: {
                        Label("Archivées", systemImage: "archivebox")
                            .badge(store.archived.count)
                    }
                }

                Section {
                    switch notificationStatus {
                    case .authorized, .provisional, .ephemeral:
                        Label("Notifications autorisées", systemImage: "bell.badge.fill")
                            .foregroundStyle(.green)
                    case .denied:
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        } label: {
                            Label("Autoriser dans Réglages", systemImage: "bell.slash.fill")
                        }
                    default:
                        Button {
                            Task {
                                _ = await Reminders.requestPermission()
                                await refreshStatus()
                            }
                        } label: {
                            Label("Autoriser les notifications", systemImage: "bell")
                        }
                    }
                } header: {
                    Text("Rappels")
                } footer: {
                    Text("Active un rappel dans chaque habitude (Modifier → Rappel).")
                }

                Section {
                    Button {
                        if let data = try? store.exportData() {
                            exportDoc = BackupDocument(data: data)
                            exporting = true
                        }
                    } label: {
                        Label("Exporter une sauvegarde", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        importing = true
                    } label: {
                        Label("Restaurer une sauvegarde", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Text("Données")
                } footer: {
                    Text("Tout reste sur ton iPhone : pas de compte, pas de pub, pas de suivi. Garde une sauvegarde dans Fichiers ou iCloud Drive, surtout avant de réinstaller l'app.")
                }

                Section {
                    Button("Tout effacer", role: .destructive) { askWipe = true }
                }

                Section("À propos") {
                    LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                    Text("App native SwiftUI inspirée de Streak, le tracker d'habitudes libre d'InlitX (GPLv3).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Réglages")
            .task { await refreshStatus() }
            .fileExporter(
                isPresented: $exporting,
                document: exportDoc,
                contentType: .json,
                defaultFilename: "habitudes-\(Day.today.key)"
            ) { result in
                if case .failure(let error) = result { message = error.localizedDescription }
                else { message = "Sauvegarde enregistrée." }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url):
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let data = try Data(contentsOf: url)
                        try store.importData(data)
                        message = "Sauvegarde restaurée : \(store.habits.count) habitude(s)."
                    } catch {
                        message = "Ce fichier n'est pas une sauvegarde valide."
                    }
                case .failure(let error):
                    message = error.localizedDescription
                }
            }
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            }
            .confirmationDialog("Effacer toutes les habitudes et leur historique ?", isPresented: $askWipe, titleVisibility: .visible) {
                Button("Tout effacer", role: .destructive) { store.deleteEverything() }
            } message: {
                Text("Exporte une sauvegarde avant si tu veux pouvoir revenir en arrière.")
            }
        }
    }

    private func refreshStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationStatus = settings.authorizationStatus
    }
}

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct ReorderView: View {
    @Environment(HabitStore.self) private var store

    var body: some View {
        List {
            ForEach(store.active) { habit in
                HStack(spacing: 12) {
                    HabitIconView(icon: habit.icon, color: habit.color.color, size: 32)
                    Text(habit.name)
                }
            }
            .onMove { store.move(from: $0, to: $1) }
        }
        .environment(\.editMode, .constant(.active))
        .navigationTitle("Réorganiser")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ArchivedView: View {
    @Environment(HabitStore.self) private var store

    var body: some View {
        List {
            if store.archived.isEmpty {
                Text("Aucune habitude archivée. Archiver met une habitude de côté sans perdre son historique.")
                    .foregroundStyle(.secondary)
            }
            ForEach(store.archived) { habit in
                HStack(spacing: 12) {
                    HabitIconView(icon: habit.icon, color: habit.color.color, size: 32)
                    Text(habit.name)
                    Spacer()
                    Button("Restaurer") { store.setArchived(habit.id, false) }
                        .buttonStyle(.bordered)
                }
                .swipeActions {
                    Button("Supprimer", role: .destructive) { store.delete(habit.id) }
                }
            }
        }
        .navigationTitle("Archivées")
        .navigationBarTitleDisplayMode(.inline)
    }
}
