import SwiftUI

/// Panel and tile styling, kept in line with AppSalute's switcher overlay.
enum LauncherStyle {
    static let panelCornerRadius: CGFloat = 24
    static let tileCornerRadius: CGFloat = 16
    static let panelBorder = Color.primary.opacity(0.12)
    /// Outline for unselected tiles (no fill, so they don't read as boxes in a box).
    static let tileOutline = Color.primary.opacity(0.08)
}

struct LauncherView: View {
    @StateObject private var state = ViewState.shared
    @StateObject private var settings = SettingsManager.shared
    
    // A fixed number of columns, shared with the Up/Down navigation in ViewState.
    // (An adaptive grid picks its own count, which the arrow keys can't know.)
    let columns = Array(repeating: GridItem(.flexible(minimum: 94), spacing: 8), count: ViewState.columnCount)
    
    var body: some View {
        VStack(spacing: 0) {
            // Header bar
            HStack {
                Text(state.mode == .favorites ? "★  Favorites" : "All Applications")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.primary)
                Spacer()
                Text("Type to jump  ·  Space ★  ·  ↵ launch  ·  ⎋ close")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 4)
            
            // Content
            if state.displayedApps.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    if state.mode == .favorites {
                        Image(systemName: "star.slash")
                            .font(.system(size: 38))
                            .foregroundColor(.secondary)
                        Text("No Favourite Apps")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.secondary)
                        Text("Open All Applications and click ★ on any app.")
                            .font(.caption)
                            .foregroundColor(.secondary.opacity(0.7))
                    } else {
                        ProgressView()
                            .scaleEffect(1.5)
                        Text("Loading Apps…")
                            .padding(.top, 6)
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(Array(state.displayedApps.enumerated()), id: \.element.id) { index, app in
                                AppItemView(
                                    app: app,
                                    isSelected: index == state.selectedAppIndex,
                                    activeLetter: state.activeLetter
                                )
                                // Use app.id, NOT index, so SwiftUI doesn't reuse
                                // stale cached views when switching between modes
                                .id(app.id)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    if state.selectedAppIndex == index {
                                        state.launchSelectedApp()
                                    } else {
                                        state.selectedAppIndex = index
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 14)
                    }
                    .onChange(of: state.selectedAppIndex) { newIndex in
                        // Scroll to the app's UUID, not the integer index
                        if state.displayedApps.indices.contains(newIndex) {
                            withAnimation(.easeInOut(duration: 0.12)) {
                                proxy.scrollTo(state.displayedApps[newIndex].id, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
        .frame(width: 780, height: 540)
        // Empty areas (header, margins) drag the panel; tiles keep their own clicks
        .background(WindowDragArea())
        .background(
            RoundedRectangle(cornerRadius: LauncherStyle.panelCornerRadius, style: .continuous)
                .fill(.thinMaterial)
        )
        .clipShape(RoundedRectangle(cornerRadius: LauncherStyle.panelCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: LauncherStyle.panelCornerRadius, style: .continuous)
                .strokeBorder(LauncherStyle.panelBorder, lineWidth: 1)
        )
    }
}

struct AppItemView: View {
    let app: AppInfo
    let isSelected: Bool
    let activeLetter: String?
    
    @ObservedObject private var state = ViewState.shared
    @StateObject private var settings = SettingsManager.shared
    
    var isFav: Bool {
        settings.isFavorite(appPath: app.url.path)
    }
    
    var matchesActiveLetter: Bool {
        guard let letter = activeLetter else { return false }
        return app.name.lowercased().hasPrefix(letter)
    }
    
    var backgroundColor: Color {
        if isSelected {
            return Color.accentColor.opacity(0.2)
        } else if matchesActiveLetter {
            return Color.primary.opacity(0.12)
        } else {
            return Color.clear
        }
    }
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 5) {
                Image(nsImage: app.icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 52, height: 52)
                    
                Text(app.name)
                    .font(.system(size: 10.5))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .truncationMode(.tail)
                    .foregroundColor(isSelected ? .primary : .secondary)
            }
            .frame(width: 84, height: 88)
            .padding(6)
            .background(
                RoundedRectangle(cornerRadius: LauncherStyle.tileCornerRadius, style: .continuous)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LauncherStyle.tileCornerRadius, style: .continuous)
                    .strokeBorder(
                        isSelected ? Color.accentColor : LauncherStyle.tileOutline,
                        lineWidth: isSelected ? 2 : 1
                    )
            )
            .animation(.easeOut(duration: 0.12), value: isSelected)
            .animation(.easeOut(duration: 0.2), value: matchesActiveLetter)
            
            // Star button
            if isSelected || isFav {
                Button(action: {
                    settings.toggleFavorite(appPath: app.url.path)
                }) {
                    Image(systemName: isFav ? "star.fill" : "star")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(isFav ? (state.mode == .favorites ? Color(red: 0.72, green: 0.72, blue: 0.74) : .yellow) : .white.opacity(0.9))
                        .padding(3)
                        .background(Circle().fill(Color.black.opacity(0.4)))
                }
                .buttonStyle(.plain)
                .offset(x: 3, y: -3)
            }
        }
    }
}

/// A transparent AppKit view that moves its window when dragged. Used as the panel background,
/// so dragging the header or the margins moves the launcher.
struct WindowDragArea: NSViewRepresentable {
    final class DragView: NSView {
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }

    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}
