import SwiftUI

struct FolderView: View {
    let folder: Folder
    let layout: PanelLayout
    let state: PanelState
    let onLaunch: (AppItem) -> Void
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black
                .opacity(state.isOpen ? 0.18 : 0)
                .contentShape(Rectangle())
                .onTapGesture(perform: onDismiss)
                .accessibilityHidden(true)
            // Animations réduites : fondu sur place, sans zoom.
            OpeningFolder(
                progress: state.reduceMotion || state.isOpen ? 1 : 0,
                folder: folder, layout: layout, onLaunch: onLaunch
            )
            .opacity(state.reduceMotion && !state.isOpen ? 0 : 1)
        }
        .ignoresSafeArea()
    }
}

/// Une seule valeur animée pilote tout : la plaque, les icônes et les libellés restent solidaires.
struct OpeningFolder: View, Animatable {
    var progress: CGFloat
    let folder: Folder
    let layout: PanelLayout
    let onLaunch: (AppItem) -> Void

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let container = layout.container(progress)
        let shape = RoundedRectangle(cornerRadius: layout.corner(progress), style: .continuous)
        let labels = ramp(progress, 0.55, 0.95)

        ZStack {
            Color.clear
                .contentShape(shape)
                .onTapGesture {}    // un clic entre deux icônes ne ferme pas le dossier
                .glassEffect(.regular, in: shape)
                .frame(width: container.width, height: container.height)
                .position(x: container.midX, y: container.midY)

            Text(folder.name)
                .font(.system(size: 24, weight: .semibold))
                .lineLimit(1)
                .frame(maxWidth: container.width - 40)
                .opacity(labels)
                .position(layout.title(progress))
                .accessibilityAddTraits(.isHeader)

            ForEach(Array(folder.apps.enumerated()), id: \.element.id) { index, app in
                let frame = layout.icon(index, progress)
                Button { onLaunch(app) } label: {
                    Image(nsImage: app.icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: frame.width, height: frame.height)
                }
                .buttonStyle(AppIconStyle())
                .accessibilityLabel(app.name)
                .position(x: frame.midX, y: frame.midY)
                .opacity(index < FolderTile.maxApps ? 1 : labels)

                Text(app.name)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .frame(width: 104, height: PanelLayout.labelHeight)
                    .opacity(labels)
                    .position(x: frame.midX, y: frame.maxY + PanelLayout.labelHeight / 2)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        // La plaque se détache de l'icône du Dock au lieu d'apparaître d'un coup.
        .opacity(ramp(progress, 0, 0.12))
    }
}

/// Comme sur iOS : l'icône s'assombrit sous le doigt.
private struct AppIconStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? -0.25 : 0)
            .contentShape(Rectangle())
    }
}
