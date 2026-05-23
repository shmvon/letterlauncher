import Foundation
import AppKit

struct AppInfo: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let url: URL
    let icon: NSImage
    
    static func == (lhs: AppInfo, rhs: AppInfo) -> Bool {
        return lhs.url == rhs.url
    }
}

@MainActor
class AppDiscoverer: ObservableObject {
    static let shared = AppDiscoverer()
    
    @Published var apps: [AppInfo] = []
    
    private init() {}
    
    func discoverApps() {
        DispatchQueue.global(qos: .userInitiated).async {
            let fileManager = FileManager.default
            let homeDir = NSHomeDirectory()
            let searchPaths = [
                "/Applications",
                "/System/Applications",
                "/System/Applications/Utilities",
                "\(homeDir)/Applications"
            ]
            
            var discoveredApps: [AppInfo] = []
            var uniqueURLs = Set<URL>()
            
            for path in searchPaths {
                let url = URL(fileURLWithPath: path)
                
                if let enumerator = fileManager.enumerator(at: url, includingPropertiesForKeys: [.isApplicationKey, .isAliasFileKey], options: [.skipsPackageDescendants, .skipsHiddenFiles]) {
                    for case let fileURL as URL in enumerator {
                        do {
                            let resourceValues = try fileURL.resourceValues(forKeys: [.isApplicationKey, .isAliasFileKey])
                            
                            var targetURL = fileURL
                            
                            // Resolve aliases
                            if resourceValues.isAliasFile == true {
                                targetURL = try URL(resolvingAliasFileAt: fileURL, options: .withoutUI)
                            }
                            
                            // Check if the target is an application
                            let targetValues = try targetURL.resourceValues(forKeys: [.isApplicationKey])
                            
                            if targetValues.isApplication == true {
                                if !uniqueURLs.contains(targetURL) {
                                    uniqueURLs.insert(targetURL)
                                    
                                    let nameVals = try targetURL.resourceValues(forKeys: [.localizedNameKey])
                                    let name = nameVals.localizedName ?? targetURL.deletingPathExtension().lastPathComponent
                                    
                                    let icon = NSWorkspace.shared.icon(forFile: targetURL.path)
                                    
                                    let appInfo = AppInfo(name: name, url: targetURL, icon: icon)
                                    discoveredApps.append(appInfo)
                                }
                                enumerator.skipDescendants()
                            }
                        } catch {
                            // Ignore errors for individual files (e.g. permissions)
                        }
                    }
                }
            }
            
            let sortedApps = discoveredApps.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            
            DispatchQueue.main.async {
                self.apps = sortedApps
            }
        }
    }
}
