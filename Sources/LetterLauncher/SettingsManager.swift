import Foundation

struct HotkeyConfig: Codable, Equatable {
    var keyCode: Int        // Hardware key code (keyboard-layout independent)
    var modifiers: [String] // e.g. ["cmd", "shift"]
    
    var displayString: String {
        var parts: [String] = []
        for m in modifiers {
            switch m {
            case "cmd": parts.append("⌘")
            case "shift": parts.append("⇧")
            case "opt": parts.append("⌥")
            case "ctrl": parts.append("⌃")
            default: parts.append(m)
            }
        }
        // Map common keycodes to readable names
        let keyName: String
        switch keyCode {
        case 0: keyName = "A"
        case 1: keyName = "S"
        case 2: keyName = "D"
        case 3: keyName = "F"
        case 4: keyName = "H"
        case 5: keyName = "G"
        case 6: keyName = "Z"
        case 7: keyName = "X"
        case 8: keyName = "C"
        case 9: keyName = "V"
        case 11: keyName = "B"
        case 12: keyName = "Q"
        case 13: keyName = "W"
        case 14: keyName = "E"
        case 15: keyName = "R"
        case 16: keyName = "Y"
        case 17: keyName = "T"
        case 18: keyName = "1"
        case 19: keyName = "2"
        case 20: keyName = "3"
        case 21: keyName = "4"
        case 22: keyName = "6"
        case 23: keyName = "5"
        case 24: keyName = "="
        case 25: keyName = "9"
        case 26: keyName = "7"
        case 27: keyName = "-"
        case 28: keyName = "8"
        case 29: keyName = "0"
        case 30: keyName = "]"
        case 31: keyName = "O"
        case 32: keyName = "U"
        case 33: keyName = "["
        case 34: keyName = "I"
        case 35: keyName = "P"
        case 36: keyName = "Return"
        case 37: keyName = "L"
        case 38: keyName = "J"
        case 39: keyName = "'"
        case 40: keyName = "K"
        case 41: keyName = ";"
        case 42: keyName = "\\"
        case 43: keyName = ","
        case 44: keyName = "/"
        case 45: keyName = "N"
        case 46: keyName = "M"
        case 47: keyName = "."
        case 48: keyName = "Tab"
        case 49: keyName = "Space"
        case 50: keyName = "`"
        case 53: keyName = "Esc"
        default: keyName = "Key\(keyCode)"
        }
        parts.append(keyName)
        return parts.joined(separator: "")
    }
}

struct AppSettings: Codable {
    var allAppsHotkey: HotkeyConfig
    var favoritesHotkey: HotkeyConfig
    var favorites: [String] // Full paths to app bundles
}

@MainActor
class SettingsManager: ObservableObject {
    static let shared = SettingsManager()
    
    @Published var settings: AppSettings
    private let settingsURL: URL
    
    private init() {
        let fileManager = FileManager.default
        let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!.appendingPathComponent("LetterLauncher")
        
        if !fileManager.fileExists(atPath: appSupportURL.path) {
            try? fileManager.createDirectory(at: appSupportURL, withIntermediateDirectories: true, attributes: nil)
        }
        
        settingsURL = appSupportURL.appendingPathComponent("settings.json")
        
        if let data = try? Data(contentsOf: settingsURL),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = decoded
        } else {
            // Default: Ctrl+J for favorites, Ctrl+Shift+J for all apps
            // KeyCode 38 = J on all keyboards (hardware layout independent)
            self.settings = AppSettings(
                allAppsHotkey: HotkeyConfig(keyCode: 38, modifiers: ["ctrl", "shift"]),
                favoritesHotkey: HotkeyConfig(keyCode: 38, modifiers: ["ctrl"]),
                favorites: []
            )
            save()
        }
    }
    
    func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        if let encoded = try? encoder.encode(settings) {
            try? encoded.write(to: settingsURL)
        }
    }
    
    func toggleFavorite(appPath: String) {
        if settings.favorites.contains(appPath) {
            settings.favorites.removeAll { $0 == appPath }
        } else {
            settings.favorites.append(appPath)
        }
        save()
    }
    
    func isFavorite(appPath: String) -> Bool {
        return settings.favorites.contains(appPath)
    }
}
