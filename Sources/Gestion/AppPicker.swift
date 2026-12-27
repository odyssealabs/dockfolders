import SwiftUI

/// Les apps installées, à cocher. Reste ouvert pour en choisir plusieurs d'affilée.
struct AppPicker: View {
    let selected: Set<String>
    let toggle: (String) -> Void

    @State private var apps: [InstalledApp] = []
    @State private var search = ""
    @State private var isBrowsing = false
    @FocusState private var isSearching: Bool

    private var results: [InstalledApp] {
        search.isEmpty ? apps : apps.filter { $0.name.localizedStandardContains(search) }
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Rechercher une app", text: $search)
                .textFieldStyle(.roundedBorder)
                .focused($isSearching)
                .onSubmit { if let first = results.first { toggle(first.path) } }
                .padding(12)
            Divider()
            if results.isEmpty, !apps.isEmpty {
                ContentUnavailableView.search(text: search)
            } else {
                List(results) { app in
                    Button { toggle(app.path) } label: { row(app) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected.contains(app.path) ? .isSelected : [])
                }
                .listStyle(.plain)
            }
            Divider()
            Button("Choisir dans le Finder…") { isBrowsing = true }
                .buttonStyle(.link)
                .padding(10)
        }
        .frame(width: 300, height: 420)
        .onAppear {
            apps = InstalledApp.all()
            isSearching = true
        }
        .fileImporter(isPresented: $isBrowsing, allowedContentTypes: [.application], allowsMultipleSelection: true) { result in
            for url in (try? result.get()) ?? [] where !selected.contains(url.path) { toggle(url.path) }
        }
    }

    private func row(_ app: InstalledApp) -> some View {
        HStack(spacing: 10) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                .resizable()
                .frame(width: 26, height: 26)
            Text(app.name).lineLimit(1)
            Spacer()
            if selected.contains(app.path) {
                Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(.tint)
            }
        }
        .contentShape(.rect)
    }
}

struct InstalledApp: Identifiable {
    let path: String
    let name: String
    var id: String { path }

    /// Les apps des dossiers habituels et de leurs sous-dossiers directs (Utilitaires, etc.).
    static func all() -> [InstalledApp] {
        let roots = [URL(filePath: "/Applications"), URL(filePath: "/System/Applications"), URL.homeDirectory.appending(path: "Applications")]
        func contents(_ url: URL) -> [URL] {
            (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        }
        let entries = roots.flatMap(contents)
        let nested = entries.filter { $0.pathExtension.isEmpty && $0.hasDirectoryPath }.flatMap(contents)
        return (entries + nested)
            .filter { $0.pathExtension == "app" }
            .map { InstalledApp(path: $0.path, name: AppItem.displayName(atPath: $0.path)) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
