import Foundation
import AppKit

// Custom panel subclass that can become the key window.
// Required so that when the launcher is shown, it captures all keyboard input
// and the previously active app stops receiving keystrokes.
class LauncherPanel: NSPanel {
    override var canBecomeKey: Bool { return true }
    override var canBecomeMain: Bool { return false }
}

final class HotkeyManager: @unchecked Sendable {
    static let shared = HotkeyManager()
    
    var onAllApps: (() -> Void)?
    var onFavorites: (() -> Void)?
    var onHotkeyRecorded: ((HotkeyConfig) -> Void)?
    
    enum RecordingTarget {
        case none, favorites, allApps
    }
    var recordingTarget: RecordingTarget = .none
    
    private var cachedAllAppsHotkey: HotkeyConfig?
    private var cachedFavoritesHotkey: HotkeyConfig?
    
    private var globalMonitor: Any?
    private var localMonitor: Any?
    
    private init() {}
    
    @MainActor func refreshCachedSettings() {
        cachedAllAppsHotkey = SettingsManager.shared.settings.allAppsHotkey
        cachedFavoritesHotkey = SettingsManager.shared.settings.favoritesHotkey
    }
    
    func start() {
        DispatchQueue.main.async { [weak self] in
            self?.refreshCachedSettings()
        }
        
        // Global monitor: fires when another app is active (launcher hidden or not key)
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleKeyEvent(event)
        }
        // Local monitor: fires when our app is active (launcher is key window)
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if self?.handleKeyEvent(event) == true {
                return nil // consume the event so it doesn't propagate
            }
            return event
        }
    }
    
    /// Returns true if the event was handled (hotkey matched or recorded)
    @discardableResult
    private func handleKeyEvent(_ event: NSEvent) -> Bool {
        // Recording mode: capture any key press as a new hotkey
        if recordingTarget != .none {
            let flags = event.modifierFlags
            let config = HotkeyConfig(
                keyCode: Int(event.keyCode),
                modifiers: flagsToArray(flags)
            )
            let target = recordingTarget
            recordingTarget = .none
            
            DispatchQueue.main.async { [weak self] in
                if target == .favorites {
                    SettingsManager.shared.settings.favoritesHotkey = config
                } else {
                    SettingsManager.shared.settings.allAppsHotkey = config
                }
                SettingsManager.shared.save()
                self?.refreshCachedSettings()
                self?.onHotkeyRecorded?(config)
            }
            return true
        }
        
        // Check against cached hotkeys
        guard let favConfig = cachedFavoritesHotkey,
              let allConfig = cachedAllAppsHotkey else { return false }
        
        if matchesHotkey(event: event, config: favConfig) {
            onFavorites?()
            return true
        }
        
        if matchesHotkey(event: event, config: allConfig) {
            onAllApps?()
            return true
        }
        
        return false
    }
    
    private func matchesHotkey(event: NSEvent, config: HotkeyConfig) -> Bool {
        guard Int(event.keyCode) == config.keyCode else { return false }
        // Only compare the 4 modifier keys we care about — ignore numericPad, function, etc.
        let eventMods = relevantModifiers(event.modifierFlags)
        let configMods = arrayToFlags(config.modifiers)
        return eventMods == configMods
    }
    
    /// Extracts only cmd/shift/opt/ctrl from the flags
    private func relevantModifiers(_ flags: NSEvent.ModifierFlags) -> NSEvent.ModifierFlags {
        var result: NSEvent.ModifierFlags = []
        if flags.contains(.command) { result.insert(.command) }
        if flags.contains(.shift) { result.insert(.shift) }
        if flags.contains(.option) { result.insert(.option) }
        if flags.contains(.control) { result.insert(.control) }
        return result
    }
    
    private func flagsToArray(_ flags: NSEvent.ModifierFlags) -> [String] {
        var result: [String] = []
        if flags.contains(.command) { result.append("cmd") }
        if flags.contains(.shift) { result.append("shift") }
        if flags.contains(.option) { result.append("opt") }
        if flags.contains(.control) { result.append("ctrl") }
        return result
    }
    
    private func arrayToFlags(_ arr: [String]) -> NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        for m in arr {
            switch m {
            case "cmd": flags.insert(.command)
            case "shift": flags.insert(.shift)
            case "opt": flags.insert(.option)
            case "ctrl": flags.insert(.control)
            default: break
            }
        }
        return flags
    }
}
