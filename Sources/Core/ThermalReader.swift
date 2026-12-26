import Foundation
import CSMCKit

enum ReadMode: String, Codable {
    case average = "平均"
    case peak = "最热"
}

struct GroupReading {
    let name: String
    let average: Double
    let peak: Double
    let count: Int

    func value(for mode: ReadMode) -> Double {
        mode == .average ? average : peak
    }
}

struct ThermalSample {
    let pacc: GroupReading
    let gpuSoc: GroupReading
    let battery: GroupReading
    let mode: ReadMode
    /// Highest of P-core and GPU/SOC groups under the active mode, used as the fan-curve input.
    /// Battery is display-only: under normal operation it is 20-30C below the silicon.
    let controlTemp: Double
    /// Overall hottest individual sensor, for display.
    let hottestSensor: Double
}

final class ThermalReader {
    func sample(mode: ReadMode) -> ThermalSample? {
        var raw = MiniFanThermal()
        guard minifan_read_thermals(&raw) > 0 else { return nil }

        let pacc = GroupReading(name: "P 核", average: raw.paccAvg, peak: raw.paccPeak, count:Int(raw.paccCount))
        let gpuSoc = GroupReading(name: "GPU/SOC", average: raw.gpuSocAvg, peak: raw.gpuSocPeak, count: Int(raw.gpuSocCount))
        let battery = GroupReading(name: "电池", average: raw.batteryAvg, peak: raw.batteryPeak, count: Int(raw.batteryCount))

        var controlling: [Double] = []
        if raw.paccCount > 0 { controlling.append(pacc.value(for: mode)) }
        if raw.gpuSocCount > 0 { controlling.append(gpuSoc.value(for: mode)) }
        let control = controlling.max() ?? pacc.value(for: mode)

        return ThermalSample(
            pacc: pacc,
            gpuSoc: gpuSoc,
            battery: battery,
            mode: mode,
            controlTemp: control,
            hottestSensor: raw.hottest
        )
    }
}
