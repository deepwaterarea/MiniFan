import Foundation

enum FanProfile: String, Codable, CaseIterable {
    case auto = "自动"
    case quiet = "静音"
    case performance = "性能"
    case full = "全速"
}

struct AppConfig: Codable {
    var mode: ReadMode = .average
    var profile: FanProfile = .auto
    var quiet: CurveConfig = .quiet
    var performance: CurveConfig = .performance
    /// nil = never toggled (default on); false = user turned it off
    var launchAtLogin: Bool?

    static let startTemps: [Double] = [45, 50, 55, 60, 65, 70]
    static let maxTemps: [Double] = [75, 80, 85, 90, 95]
    static let startRPMs: [Double] = [1199, 1500, 2000, 2500]
    static let maxRPMs: [Double] = [3500, 4000, 5000, 6000, 6500, 7199]

    private static var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MiniFan", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("config.json")
    }

    static func load() -> AppConfig {
        guard let data = try? Data(contentsOf: fileURL),
              let cfg = try? JSONDecoder().decode(AppConfig.self, from: data) else {
            return AppConfig()
        }
        return cfg
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: Self.fileURL, options: .atomic)
    }

    func curve(for profile: FanProfile) -> CurveConfig? {
        switch profile {
        case .quiet: return quiet
        case .performance: return performance
        default: return nil
        }
    }

    mutating func set(_ value: Double, for field: String, in profile: FanProfile) {
        switch (profile, field) {
        case (.quiet, "startTemp"): quiet.startTemp = value
        case (.quiet, "maxTemp"): quiet.maxTemp = value
        case (.quiet, "startRPM"): quiet.startRPM = value
        case (.quiet, "maxRPM"): quiet.maxRPM = value
        case (.performance, "startTemp"): performance.startTemp = value
        case (.performance, "maxTemp"): performance.maxTemp = value
        case (.performance, "startRPM"): performance.startRPM = value
        case (.performance, "maxRPM"): performance.maxRPM = value
        default: break
        }
        save()
    }
}
