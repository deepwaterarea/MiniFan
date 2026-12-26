import Foundation
import IOKit
import CSMCKit

struct CurveConfig: Codable {
    var startTemp: Double
    var startRPM: Double
    var maxTemp: Double
    var maxRPM: Double

    static let quiet = CurveConfig(startTemp: 60, startRPM: 1199, maxTemp: 85, maxRPM: 4000)
    static let performance = CurveConfig(startTemp: 50, startRPM: 2000, maxTemp: 80, maxRPM: 6500)

    func target(for temp: Double, minRPM: Double, maxRPM hardwareMax: Double) -> Double {
        let span = max(1.0, maxTemp - startTemp)
        let ratio = min(1.0, max(0.0, (temp - startTemp) / span))
        // Interpolate to the curve's own ceiling, then clamp to hardware limits.
        let raw = startRPM + ratio * (maxRPM - startRPM)
        return min(hardwareMax, max(minRPM, raw))
    }
}

struct FanState {
    let currentRPM: Double
    let targetRPM: Double
    let minRPM: Double
    let maxRPM: Double
    let isManual: Bool
}

/// AppleSMC fan telemetry and minimal privileged writes.
final class FanController {
    private var conn: io_connect_t = 0
    private let helperPath = "/Library/PrivilegedHelperTools/com.minifan.smcwrite"

    init?() {
        guard csmc_open(&conn) == kIOReturnSuccess else { return nil }
    }

    deinit {
        if conn != 0 { _ = csmc_close(conn) }
    }

    func state() -> FanState {
        let minRPM = readDouble("F0Mn") ?? 1199
        let maxRPM = readDouble("F0Mx") ?? 7199
        return FanState(
            currentRPM: readDouble("F0Ac") ?? 0,
            targetRPM: readDouble("F0Tg") ?? 0,
            minRPM: minRPM,
            maxRPM: maxRPM,
            isManual: (readDouble("F0Md") ?? 0) == 1
        )
    }

    /// Linear interpolation between the two curve endpoints, clamped to hardware limits.
    func computeTarget(temp: Double, curve: CurveConfig, state: FanState) -> Double {
        if temp >= 95 { return state.maxRPM }
        return curve.target(for: temp, minRPM: state.minRPM, maxRPM: state.maxRPM)
    }

    /// Rate-limit changes to avoid audible hunting.
    func smoothTarget(desired: Double, previousTarget: Double, elapsed: TimeInterval,
                      maxRPMPerSecond: Double = 300) -> Double {
        let maxStep = maxRPMPerSecond * max(0.1, elapsed)
        let delta = desired - previousTarget
        if abs(delta) <= maxStep { return desired }
        return previousTarget + (delta > 0 ? maxStep : -maxStep)
    }

    @discardableResult
    func applyRPM(_ rpm: Double) -> Bool {
        let state = state()
        let clamped = min(state.maxRPM, max(state.minRPM, rpm))
        return runHelper(["set", String(Int(clamped.rounded()))])
    }

    @discardableResult
    func restoreAuto() -> Bool {
        runHelper(["auto"])
    }

    var helperInstalled: Bool {
        FileManager.default.isExecutableFile(atPath: helperPath)
    }

    private func readDouble(_ key: String) -> Double? {
        var dataType: UInt32 = 0
        var dataSize: UInt32 = 0
        var bytes = [UInt8](repeating: 0, count: 32)
        let kr = csmc_read_key(conn, key, &dataType, &dataSize, &bytes)
        guard kr == kIOReturnSuccess else { return nil }
        var value: Double = 0
        guard csmc_decode_double(dataType, dataSize, bytes, &value) else { return nil }
        return value
    }

    private func runHelper(_ args: [String]) -> Bool {
        guard helperInstalled else { return false }
        let task = Process()
        task.launchPath = helperPath
        task.arguments = args
        do {
            try task.run()
            task.waitUntilExit()
            return task.terminationStatus == 0
        } catch {
            return false
        }
    }
}
