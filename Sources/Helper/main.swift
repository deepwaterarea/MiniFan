import Foundation
import IOKit
import CSMCKit

// Minimal setuid-root SMC helper. Only three operations; no arbitrary SMC key writes.
_ = csmc_elevate_root()

let args = Array(CommandLine.arguments.dropFirst())
var conn: io_connect_t = 0
guard csmc_open(&conn) == kIOReturnSuccess else {
    fputs("AppleSMC open failed\n", stderr)
    exit(1)
}
defer { _ = csmc_close(conn) }

func readDouble(_ key: String) -> Double? {
    var type: UInt32 = 0, size: UInt32 = 0
    var bytes = [UInt8](repeating: 0, count: 32)
    guard csmc_read_key(conn, key, &type, &size, &bytes) == kIOReturnSuccess else { return nil }
    var value: Double = 0
    guard csmc_decode_double(type, size, bytes, &value) else { return nil }
    return value
}

let minRPM = readDouble("F0Mn") ?? 1199
let maxRPM = readDouble("F0Mx") ?? 7199

switch args.first {
case "status":
    print(String(format: "%.0f %.0f %.0f %.0f",
                 readDouble("F0Ac") ?? 0, readDouble("F0Tg") ?? 0, minRPM, maxRPM))
case "auto":
    let ok = csmc_write_double(conn, "F0Md", 0) && csmc_write_double(conn, "F0Tg", 0)
    exit(ok ? 0 : 1)
case "set":
    guard args.count >= 2, let requested = Double(args[1]), requested.isFinite else { exit(2) }
    let clamped = min(maxRPM, max(minRPM, requested))
    let ok = csmc_write_double(conn, "F0Tg", clamped) && csmc_write_double(conn, "F0Md", 1)
    exit(ok ? 0 : 1)
default:
    fputs("usage: smcwrite status | auto | set <rpm>\n", stderr)
    exit(2)
}
