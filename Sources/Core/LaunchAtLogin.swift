import Foundation
import ServiceManagement

/// Registers MiniFan to start at login. Prefers the modern SMAppService login item;
/// falls back to a per-user LaunchAgent when that API is unavailable.
enum LaunchAtLogin {
    private static var agentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/com.minifan.app.plist")
    }

    private static var appBinary: String {
        "/Applications/MiniFan.app/Contents/MacOS/MiniFan"
    }

    static var isEnabled: Bool {
        if SMAppService.mainApp.status == .enabled { return true }
        return FileManager.default.fileExists(atPath: agentURL.path)
    }

    @discardableResult
    static func enable() -> Bool {
        if SMAppService.mainApp.status == .enabled { return true }
        do {
            try SMAppService.mainApp.register()
            if SMAppService.mainApp.status == .enabled { return true }
        } catch {
            // fall through to LaunchAgent
        }
        return installAgent()
    }

    static func disable() {
        try? SMAppService.mainApp.unregister()
        removeAgent()
    }

    private static func installAgent() -> Bool {
        let plist: [String: Any] = [
            "Label": "com.minifan.app",
            "ProgramArguments": [appBinary],
            "RunAtLoad": true,
            "LimitLoadToSessionType": "Aqua",
            "ProcessType": "Interactive"
        ]
        guard let data = try? PropertyListSerialization.data(
            fromPropertyList: plist, format: .xml, options: 0) else { return false }
        let dir = agentURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        do {
            try data.write(to: agentURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    private static func removeAgent() {
        guard FileManager.default.fileExists(atPath: agentURL.path) else { return }
        try? FileManager.default.removeItem(at: agentURL)
        let p = Process()
        p.launchPath = "/bin/launchctl"
        p.arguments = ["bootout", "gui/\(getuid())/com.minifan.app"]
        try? p.run()
        p.waitUntilExit()
    }
}
