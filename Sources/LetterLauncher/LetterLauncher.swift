import SwiftUI
import AppKit
import Combine

// AppKit entry point instead of a SwiftUI `App`: a SwiftUI app needs at least one scene, and the
// placeholder `Settings { EmptyView() }` opened as an empty "LetterLauncher Settings" window
// whenever the app was opened again from Finder. Without SwiftUI scenes there is no window but the overlay.
@main
@MainActor
enum LetterLauncher {
    // NSApplication.delegate is weak: keep a strong reference for the app's lifetime
    private static let appDelegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.delegate = appDelegate
        app.run()
    }
}

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    var overlayWindow: LauncherPanel?
    private var cancellables = Set<AnyCancellable>()
    var statusItem: NSStatusItem?
    private let statusItemContextMenu = NSMenu()
    
    private var navigationMonitor: Any?
    private var clickOutsideMonitor: Any?
    
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)
    }
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        setupOverlayWindow()
        setupMenuBar()
        setupHotkeys()
        
        ViewState.shared.$isVisible
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isVisible in
                if isVisible {
                    self?.showLauncher()
                } else {
                    self?.hideLauncher()
                }
            }
            .store(in: &cancellables)
            
        AppDiscoverer.shared.discoverApps()
    }
    
    func setupHotkeys() {
        HotkeyManager.shared.onFavorites = {
            DispatchQueue.main.async {
                if ViewState.shared.isVisible && ViewState.shared.mode == .favorites {
                    ViewState.shared.hide()
                } else {
                    ViewState.shared.show(mode: .favorites)
                }
            }
        }
        
        HotkeyManager.shared.onAllApps = {
            DispatchQueue.main.async {
                if ViewState.shared.isVisible && ViewState.shared.mode == .allApps {
                    ViewState.shared.hide()
                } else {
                    ViewState.shared.show(mode: .allApps)
                }
            }
        }
        
        HotkeyManager.shared.onHotkeyRecorded = { [weak self] config in
            DispatchQueue.main.async {
                NSApplication.shared.abortModal()
                self?.updateMenuTitles()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    let alert = NSAlert()
                    alert.messageText = "Hotkey saved!"
                    alert.informativeText = "New shortcut: \(config.displayString)"
                    alert.addButton(withTitle: "OK")
                    NSApplication.shared.activate(ignoringOtherApps: true)
                    alert.runModal()
                }
            }
        }
        
        HotkeyManager.shared.start()
    }
    
    func setupOverlayWindow() {
        // Use our custom LauncherPanel subclass so the panel can become key
        let panel = LauncherPanel(
            contentRect: NSRect(x: 0, y: 0, width: 780, height: 540),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false          // The SwiftUI view draws its own fine border, as in AppSalute
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        
        let hostingView = NSHostingView(rootView: LauncherView())
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView = hostingView
        // Remember where the user dragged the panel, also across launches
        panel.setFrameAutosaveName("LauncherPanel")
        if !panel.setFrameUsingName("LauncherPanel") {
            panel.center()
        }
        
        self.overlayWindow = panel
    }
    
    func showLauncher() {
        guard let panel = overlayWindow else { return }
        
        removeMonitors()
        
        // Keep the dragged position; re-center only if it is no longer on any screen (display unplugged)
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(panel.frame) }) {
            panel.center()
        }
        // Make key and activate: this steals focus from the previous app
        // so keystrokes go to our panel, not the text editor
        panel.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
        
        // Local monitor for navigation keys (fires because we're now active)
        navigationMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let handled = ViewState.shared.handleKeyDown(event)
            return handled ? nil : event
        }
        
        // Click-outside monitor to dismiss
        clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            DispatchQueue.main.async {
                guard let panel = self?.overlayWindow else { return }
                let mouse = NSEvent.mouseLocation
                if !panel.frame.contains(mouse) {
                    ViewState.shared.hide()
                }
            }
        }
    }
    
    func hideLauncher() {
        overlayWindow?.orderOut(nil)
        removeMonitors()
    }
    
    private func removeMonitors() {
        if let m = navigationMonitor { NSEvent.removeMonitor(m); navigationMonitor = nil }
        if let m = clickOutsideMonitor { NSEvent.removeMonitor(m); clickOutsideMonitor = nil }
    }
    
    func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button {
            let font = NSFont.systemFont(ofSize: 13, weight: .semibold)
            let descriptor = font.fontDescriptor.withSymbolicTraits(.italic)
            let italicFont = NSFont(descriptor: descriptor, size: 13) ?? font
            button.attributedTitle = NSAttributedString(
                string: "LL",
                attributes: [.font: italicFont]
            )
        }
        
        statusItemContextMenu.removeAllItems()
        statusItemContextMenu.addItem(NSMenuItem(title: "Favorites", action: #selector(showFavorites), keyEquivalent: ""))
        
        let setFavItem = NSMenuItem(title: "Set Favorites Hotkey…", action: #selector(recordFavorites), keyEquivalent: "")
        setFavItem.isAlternate = true
        setFavItem.keyEquivalentModifierMask = .option
        statusItemContextMenu.addItem(setFavItem)
        
        statusItemContextMenu.addItem(NSMenuItem(title: "All Apps", action: #selector(showAllApps), keyEquivalent: ""))
        
        let setAllItem = NSMenuItem(title: "Set All Apps Hotkey…", action: #selector(recordAllApps), keyEquivalent: "")
        setAllItem.isAlternate = true
        setAllItem.keyEquivalentModifierMask = .option
        statusItemContextMenu.addItem(setAllItem)
        
        statusItemContextMenu.addItem(NSMenuItem.separator())
        statusItemContextMenu.addItem(NSMenuItem(title: "About LetterLauncher", action: #selector(showAbout), keyEquivalent: ""))
        statusItemContextMenu.addItem(NSMenuItem.separator())
        statusItemContextMenu.addItem(NSMenuItem(title: "Quit LetterLauncher", action: #selector(quitApp), keyEquivalent: "q"))
        statusItemContextMenu.items.forEach { $0.target = self }
        statusItem?.menu = statusItemContextMenu
        updateMenuTitles()
    }
    
    func updateMenuTitles() {
        let fav = SettingsManager.shared.settings.favoritesHotkey
        let all = SettingsManager.shared.settings.allAppsHotkey
        statusItemContextMenu.items[0].title = "Favorites  \(fav.displayString)"
        statusItemContextMenu.items[2].title = "All Apps  \(all.displayString)"
    }
    
    @objc func recordFavorites() {
        startRecording(target: .favorites, name: "Favorites")
    }
    
    @objc func recordAllApps() {
        startRecording(target: .allApps, name: "All Apps")
    }
    
    func startRecording(target: HotkeyManager.RecordingTarget, name: String) {
        HotkeyManager.shared.recordingTarget = target
        let alert = NSAlert()
        alert.messageText = "Press your new \(name) hotkey"
        alert.informativeText = "Press any key combination now.\nThe window will close automatically."
        alert.addButton(withTitle: "Cancel")
        NSApplication.shared.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            HotkeyManager.shared.recordingTarget = .none
        }
    }

    @objc func showAbout() {
        let githubURL = URL(string: "https://github.com/shmvon/letterlauncher")!
        let supportURL = URL(string: "https://buymeacoffee.com/shmvon")!
        
        let alert = NSAlert()
        alert.messageText = "LetterLauncher"
        alert.informativeText = """
        A keyboard-first macOS app launcher. 
        
        Press the hotkey, type the first letter and navigate with the arrows to your app.
        Press space to assign favorites, and space to open. 
        
        © 2026, shmvon
        """
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "GitHub")
        alert.addButton(withTitle: "Buy Me a Coffee")
        
        NSApplication.shared.activate(ignoringOtherApps: true)
        switch alert.runModal() {
        case .alertSecondButtonReturn:
            NSWorkspace.shared.open(githubURL)
        case .alertThirdButtonReturn:
            NSWorkspace.shared.open(supportURL)
        default:
            break
        }
    }
    
    @objc func showFavorites() { ViewState.shared.show(mode: .favorites) }
    @objc func showAllApps() { ViewState.shared.show(mode: .allApps) }
    @objc func quitApp() { NSApplication.shared.terminate(nil) }
}
