import SwiftUI

struct ManagerView: View {
    @Bindable var library: Library
    @State private var pendingDeletion: FolderConfig?
    @FocusState private var isListFocused: Bool

    var body: some View {
        NavigationSplitView {
            List(library.folders, selection: $library.selection) { folder in
                SidebarRow(folder: folder, library: library)
                    .contextMenu {
                        Button("Supprimer…", systemImage: "trash", role: .destructive) { pendingDeletion = folder }
                    }
            }
            .focused($isListFocused)
            .onDeleteCommand { pendingDeletion = library.selection.flatMap { library[$0] } }
            .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 300)
            .toolbar {
                ToolbarItem {
                    Button("Nouveau dossier", systemImage: "plus") { library.create() }
                        .help("Nouveau dossier (⌘N)")
                }
            }
        } detail: {
            if let folder = library.selection.flatMap({ library[$0] }) {
                FolderEditor(folder: folder, library: library)
                    .id(folder.id)
            } else {
                ContentUnavailableView {
                    Label("Aucun dossier", systemImage: "square.grid.3x3")
                } description: {
                    Text("Crée un dossier, choisis ses apps, puis ajoute-le au Dock.")
                } actions: {
                    Button("Nouveau dossier") { library.create() }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        // Sinon le nom du dossier serait sélectionné dès l'ouverture, à la merci d'une touche.
        .task { isListFocused = library.selection != nil }
        .frame(minWidth: 640, minHeight: 480)
        .confirmationDialog(
            "Supprimer « \(pendingDeletion?.name ?? "") » ?",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            presenting: pendingDeletion
        ) { folder in
            Button("Supprimer", role: .destructive) { Task { await library.delete(folder.id) } }
        } message: { _ in
            Text("Le dossier disparaît aussi du Dock. Les apps qu'il contient restent installées.")
        }
        .alert(
            "Quelque chose n'a pas fonctionné",
            isPresented: Binding(get: { library.errorMessage != nil }, set: { if !$0 { library.errorMessage = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(library.errorMessage ?? "")
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            library.refresh()
        }
    }
}

private struct SidebarRow: View {
    let folder: FolderConfig
    let library: Library

    var body: some View {
        HStack(spacing: 10) {
            FolderTilePreview(apps: folder.apps.prefix(FolderTile.maxApps).map(library.item), side: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(folder.displayName).lineLimit(1)
                Text(status).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }

    private var status: String {
        switch library.dockState(folder) {
        case .absent: "Pas dans le Dock"
        case .outdated: "À mettre à jour"
        case .current: "Dans le Dock"
        }
    }
}

/// L'icône du dossier en miniature, avec les mêmes proportions que dans le Dock.
private struct FolderTilePreview: View {
    let apps: [AppItem]
    let side: CGFloat

    var body: some View {
        let plate = CGRect(x: 0, y: 0, width: side, height: side)
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: side * FolderTile.cornerRatio, style: .continuous)
                .fill(.primary.opacity(0.12))
            ForEach(Array(apps.enumerated()), id: \.element.id) { index, app in
                let frame = FolderTile.miniature(index, plate: plate)
                Image(nsImage: app.icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

extension FolderConfig {
    var displayName: String {
        name.trimmingCharacters(in: .whitespaces).isEmpty ? "Sans nom" : name
    }
}
