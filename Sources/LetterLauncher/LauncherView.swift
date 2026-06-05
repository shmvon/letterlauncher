import SwiftUI

struct LauncherView: View {
    @StateObject private var state = ViewState.shared
    @StateObject private var settings = SettingsManager.shared
    
    let columns = [
        GridItem(.adaptive(minimum: 94))
    ]
    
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
            .padding(.vertical, 11)
            
            Divider()
                .padding(.horizontal, 12)
            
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
        .background(.ultraThinMaterial)
        .cornerRadius(20)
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
            return Color.accentColor.opacity(0.9)
        } else if matchesActiveLetter {
            return Color.primary.opacity(0.12)
        } else {
            return Color.primary.opacity(0.025)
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
                    .foregroundColor(isSelected ? .white : .primary)
            }
            .frame(width: 84, height: 88)
            .padding(6)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(backgroundColor)
            )
            .scaleEffect(isSelected ? 1.04 : 1.0)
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
