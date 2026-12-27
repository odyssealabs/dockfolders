import SwiftUI
import UniformTypeIdentifiers

/// On modifie le dossier tel qu'il s'ouvrira : même plaque, même grille, nom au même endroit.
struct FolderEditor: View {
    let folder: FolderConfig
    let library: Library

    @State private var isPicking = false
    @State private var dragged: String?
    @FocusState private var isNaming: Bool

    private var state: Library.DockState { library.dockState(folder) }
    private var isBusy: Bool { library.busy.contains(folder.id) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                plate
                if folder.apps.count > FolderTile.maxApps {
                    Text("L'icône du Dock montre les \(FolderTile.maxApps) premières apps.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(folder.displayName)
        .navigationSubtitle(subtitle)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(actionTitle) { Task { await library.publish(folder.id) } }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canPublish)
                    .help(actionHelp)
            }
        }
        .onAppear {
            // Un dossier tout juste créé attend d'abord un nom.
            if folder.apps.isEmpty { isNaming = true }
        }
    }

    // MARK: Plaque

    private var plate: some View {
        let columns = PanelLayout.columns(for: folder.apps.count)
        return VStack(spacing: 18) {
            TextField("Nom du dossier", text: Binding(
                get: { folder.name },
                set: { library.rename(folder.id, to: $0) }
            ))
            .textFieldStyle(.plain)
            .font(.system(size: 24, weight: .semibold))
            .multilineTextAlignment(.center)
            .focused($isNaming)
            .onSubmit { isNaming = false }
            .padding(.vertical, 5)
            .padding(.horizontal, 12)
            .background(.primary.opacity(isNaming ? 0.08 : 0.04), in: .rect(cornerRadius: 10))
            .frame(maxWidth: 300)

            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(PanelLayout.cell.width), spacing: 0), count: columns),
                spacing: 0
            ) {
                ForEach(folder.apps, id: \.self) { path in
                    AppCell(app: library.item(path)) { withAnimation(.snappy) { library.remove(path, from: folder.id) } }
                        .opacity(dragged == path ? 0.35 : 1)
                        .onDrag {
                            dragged = path
                            return NSItemProvider(object: path as NSString)
                        }
                        .onDrop(of: [.fileURL, .text], delegate: drop(on: path))
                }
                addCell
            }

            if folder.apps.isEmpty {
                Text("Choisis des apps avec +, ou glisse-les ici depuis le Finder.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .background(.primary.opacity(0.05), in: .rect(cornerRadius: PanelLayout.cornerRadius, style: .continuous))
        .contentShape(.rect)
        .onDrop(of: [.fileURL, .text], delegate: drop(on: nil))
    }

    private var addCell: some View {
        Button { isPicking = true } label: {
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.secondary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .overlay { Image(systemName: "plus").font(.title2).foregroundStyle(.secondary) }
                    .frame(width: 61, height: 61)   // la taille visible d'une icône de 76 pt
                    .frame(width: PanelLayout.iconSide, height: PanelLayout.iconSide)
                Text("Ajouter")
                    .font(.system(size: 12, weight: .medium))
                    .frame(height: PanelLayout.labelHeight)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ajouter des apps")
        .frame(width: PanelLayout.cell.width, height: PanelLayout.cell.height, alignment: .top)
        .popover(isPresented: $isPicking, arrowEdge: .trailing) {
            AppPicker(
                selected: Set(folder.apps),
                toggle: { path in
                    withAnimation(.snappy) {
                        if folder.apps.contains(path) { library.remove(path, from: folder.id) } else { library.add([path], to: folder.id) }
                    }
                }
            )
        }
    }

    private func drop(on target: String?) -> AppDrop {
        AppDrop(dragged: $dragged, target: target, folder: folder, library: library)
    }

    // MARK: Dock

    private var canPublish: Bool {
        !isBusy && state != .current && !folder.apps.isEmpty && !folder.name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var actionTitle: String {
        if isBusy { return "Mise à jour…" }
        return state == .absent ? "Ajouter au Dock" : "Mettre à jour le Dock"
    }

    private var actionHelp: String {
        if folder.apps.isEmpty { return "Ajoute au moins une app." }
        if folder.name.trimmingCharacters(in: .whitespaces).isEmpty { return "Donne un nom au dossier." }
        return state == .current ? "Le Dock est à jour." : "Le Dock disparaît un instant, le temps de se relancer."
    }

    private var subtitle: String {
        let count = folder.apps.count
        let apps = count == 0 ? "Aucune app" : count == 1 ? "1 app" : "\(count) apps"
        return switch state {
        case .absent: "\(apps), pas dans le Dock"
        case .outdated: "\(apps), modifications à envoyer au Dock"
        case .current: "\(apps), à jour dans le Dock"
        }
    }
}

private struct AppCell: View {
    let app: AppItem
    let onRemove: () -> Void
    @State private var isHovered = false

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: app.icon)
                .resizable()
                .interpolation(.high)
                .frame(width: PanelLayout.iconSide, height: PanelLayout.iconSide)
                .opacity(app.isInstalled ? 1 : 0.35)
                .overlay(alignment: .topLeading) {
                    Button(action: onRemove) {
                        Image(systemName: "minus.circle.fill")
                            .font(.system(size: 19))
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, .black.opacity(0.65))
                    }
                    .buttonStyle(.plain)
                    .help("Retirer du dossier")
                    .opacity(isHovered ? 1 : 0)
                }
            Text(app.isInstalled ? app.name : "Introuvable")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(app.isInstalled ? .primary : .secondary)
                .lineLimit(1)
                .frame(width: PanelLayout.cell.width - 8, height: PanelLayout.labelHeight)
        }
        .frame(width: PanelLayout.cell.width, height: PanelLayout.cell.height, alignment: .top)
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .help(app.isInstalled ? "" : "\(app.name) n'est plus installée.")
        .contextMenu { Button("Retirer du dossier", action: onRemove) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.isInstalled ? app.name : "\(app.name), introuvable")
        .accessibilityAction(named: "Retirer du dossier", onRemove)
    }
}

/// Réorganise les apps du dossier, et accepte celles qui viennent du Finder.
private struct AppDrop: DropDelegate {
    @Binding var dragged: String?
    let target: String?     // nil : sur la plaque, donc à la fin
    let folder: FolderConfig
    let library: Library

    private func isReordering(_ info: DropInfo) -> Bool {
        dragged != nil && !info.hasItemsConforming(to: [.fileURL])
    }

    func validateDrop(info: DropInfo) -> Bool {
        isReordering(info) || info.hasItemsConforming(to: [.fileURL])
    }

    func dropEntered(info: DropInfo) {
        guard isReordering(info), let dragged, let target, dragged != target else { return }
        withAnimation(.snappy) { library.move(dragged, to: target, in: folder.id) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: isReordering(info) ? .move : .copy)
    }

    func performDrop(info: DropInfo) -> Bool {
        if isReordering(info) {
            dragged = nil
            return true
        }
        let index = target.flatMap { folder.apps.firstIndex(of: $0) }
        for provider in info.itemProviders(for: [.fileURL]) {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url, url.pathExtension == "app" else { return }
                Task { @MainActor in library.add([url.path], to: folder.id, at: index) }
            }
        }
        return true
    }
}
