import Foundation
import Combine
import AppKit

enum ViewMode {
    case allApps
    case favorites
}

@MainActor
class ViewState: ObservableObject {
    static let shared = ViewState()

    /// Apps per grid row. LauncherView lays the grid out with exactly this many columns,
    /// so Up/Down (which move one row) always land on the app directly above or below.
    nonisolated static let columnCount = 7
    
    @Published var isVisible: Bool = false
    
    @Published var mode: ViewMode = .allApps
    
    @Published var selectedAppIndex: Int = 0
    @Published var displayedApps: [AppInfo] = []
    
    // Tracks the current letter being navigated to visually highlight matching apps
    @Published var activeLetter: String?
    private var letterTimer: Timer?
    
    private var allApps: [AppInfo] = []
    private var cancellables = Set<AnyCancellable>()
    
    private init() {
        AppDiscoverer.shared.$apps
            .receive(on: DispatchQueue.main)
            .sink { [weak self] newApps in
                self?.allApps = newApps
                self?.rebuildDisplayedApps()
            }
            .store(in: &cancellables)
            
        SettingsManager.shared.$settings
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.rebuildDisplayedApps()
            }
            .store(in: &cancellables)
    }
    
    private func rebuildDisplayedApps() {
        if mode == .favorites {
            let favSet = Set(SettingsManager.shared.settings.favorites)
            displayedApps = allApps.filter { favSet.contains($0.url.path) }
        } else {
            displayedApps = allApps
        }
        
        if selectedAppIndex >= displayedApps.count {
            selectedAppIndex = max(0, displayedApps.count - 1)
        }
    }
    
    func handleKeyDown(_ event: NSEvent) -> Bool {
        guard isVisible else { return false }
        
        if event.keyCode == 53 { // Esc
            hide()
            return true
        }
        
        if event.keyCode == 36 || event.keyCode == 76 { // Enter
            launchSelectedApp()
            return true
        }
        
        // Spacebar: toggle favorite
        if event.keyCode == 49 {
            toggleFavoriteOnSelected()
            return true
        }
        
        // Arrow keys
        if event.keyCode == 123 { // Left
            if selectedAppIndex > 0 { selectedAppIndex -= 1 }
            return true
        }
        if event.keyCode == 124 { // Right
            if selectedAppIndex < displayedApps.count - 1 { selectedAppIndex += 1 }
            return true
        }
        if event.keyCode == 125 { // Down
            selectedAppIndex = min(displayedApps.count - 1, selectedAppIndex + Self.columnCount)
            return true
        }
        if event.keyCode == 126 { // Up
            selectedAppIndex = max(0, selectedAppIndex - Self.columnCount)
            return true
        }
        
        // Letter jump — only compare cmd/shift/opt/ctrl, ignore function/numericPad
        let flags = event.modifierFlags
        let hasModifier = flags.contains(.command) || flags.contains(.option) || flags.contains(.control)
        if !hasModifier {
            if let chars = event.charactersIgnoringModifiers, let ch = chars.first, ch.isLetter {
                jumpToApp(startingWith: String(ch).lowercased())
                return true
            }
        }
        
        return false
    }
    
    private func jumpToApp(startingWith letter: String) {
        guard !displayedApps.isEmpty else { return }
        
        // Set the active letter to highlight apps starting with this letter
        activeLetter = letter
        letterTimer?.invalidate()
        letterTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: false) { [weak self] _ in
            DispatchQueue.main.async {
                self?.activeLetter = nil
            }
        }
        
        let matchingIndices = displayedApps.enumerated().compactMap { index, app -> Int? in
            app.name.lowercased().hasPrefix(letter) ? index : nil
        }
        
        guard !matchingIndices.isEmpty else { return }
        
        if let currentIndex = matchingIndices.firstIndex(of: selectedAppIndex) {
            let nextIndex = (currentIndex + 1) % matchingIndices.count
            selectedAppIndex = matchingIndices[nextIndex]
        } else {
            selectedAppIndex = matchingIndices.first!
        }
    }
    
    func toggleFavoriteOnSelected() {
        guard displayedApps.indices.contains(selectedAppIndex) else { return }
        let app = displayedApps[selectedAppIndex]
        let isCurrentlyFavorite = SettingsManager.shared.isFavorite(appPath: app.url.path)
        
        if isCurrentlyFavorite {
            let alert = NSAlert()
            alert.messageText = "Remove from Favorites?"
            alert.informativeText = "Are you sure you want to remove \(app.name) from your favorites?"
            alert.addButton(withTitle: "Remove")
            alert.addButton(withTitle: "Cancel")
            alert.alertStyle = .warning
            
            NSApplication.shared.activate(ignoringOtherApps: true)
            let response = alert.runModal()
            if response == .alertFirstButtonReturn {
                SettingsManager.shared.toggleFavorite(appPath: app.url.path)
            }
        } else {
            SettingsManager.shared.toggleFavorite(appPath: app.url.path)
        }
    }
    
    func launchSelectedApp() {
        guard displayedApps.indices.contains(selectedAppIndex) else { return }
        let app = displayedApps[selectedAppIndex]
        let config = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.openApplication(at: app.url, configuration: config) { _, error in
            if let error = error {
                print("Error launching app: \(error)")
            }
        }
        hide()
    }
    
    func hide() {
        isVisible = false
        activeLetter = nil
        letterTimer?.invalidate()
    }
    
    func show(mode: ViewMode) {
        self.mode = mode
        rebuildDisplayedApps()
        selectedAppIndex = 0
        isVisible = true
        
        if allApps.isEmpty {
            AppDiscoverer.shared.discoverApps()
        }
    }
}
