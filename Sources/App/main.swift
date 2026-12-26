import AppKit
import Foundation

final class MenuHandler: NSObject {
    let block: () -> Void
    init(_ block: @escaping () -> Void) {
        self.block = block
        super.init()
    }
    @objc func run() { block() }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var barView: MenuBarView!
    private var menu: NSMenu!
    private var titleItem: NSMenuItem!
    private var detailItem: NSMenuItem!
    private var handlers: [MenuHandler] = []

    private let reader = ThermalReader()
    private let fan = FanController()
    private var config = AppConfig.load()
    private var timer: Timer?
    private var lastTick = Date()
    private var lastWrittenRPM: Double?
    private var coolAnchor: Double = 0
    private var holdingRPM: Double?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: MenuBarView.initialWidth)
        barView = MenuBarView()
        barView.onWidthChange = { [weak self] width in
            self?.statusItem.length = width
        }
        if let button = statusItem.button {
            button.title = ""
            barView.frame = button.bounds
            barView.autoresizingMask = [.width, .height]
            button.addSubview(barView)
        }
        // 默认开启开机自启动；用户手动关掉后不再强制注册
        if config.launchAtLogin ?? true {
            _ = LaunchAtLogin.enable()
        }
        rebuildMenu()
        startLoop()

        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(willSleep), name: NSWorkspace.willSleepNotification, object: nil
        )
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        fan?.restoreAuto()
    }

    @objc private func willSleep() {
        fan?.restoreAuto()
        lastWrittenRPM = nil
        holdingRPM = nil
    }

    private func startLoop() {
        tick()
        timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    private func tick() {
        guard let fan else { return }
        let now = Date()
        let elapsed = now.timeIntervalSince(lastTick)
        lastTick = now

        guard let sample = reader.sample(mode: config.mode) else { return }
        let state = fan.state()
        barView.update(temp: sample.controlTemp, rpm: state.currentRPM)
        titleItem.title = String(format: "%.1f°C · %.0f RPM · %@",
                                 sample.controlTemp, state.currentRPM, config.mode.rawValue)
        detailItem.title = String(format: "P %.1f · GPU/SOC %.1f · 电池 %.1f",
                                  sample.pacc.value(for: config.mode),
                                  sample.gpuSoc.value(for: config.mode),
                                  sample.battery.average)

        switch config.profile {
        case .auto:
            if state.isManual {
                _ = fan.restoreAuto()
                lastWrittenRPM = nil
                holdingRPM = nil
            }
        case .full:
            let target = state.maxRPM
            if abs(target - (lastWrittenRPM ?? -1)) > 20 {
                if fan.applyRPM(target) { lastWrittenRPM = target }
            }
        case .quiet, .performance:
            guard let curve = config.curve(for: config.profile) else { return }
            // 滞回：升温时锚点跟着涨；降温要跌破锚点 2.5°C 才把锚点放下来
            if coolAnchor == 0 || sample.controlTemp >= coolAnchor {
                coolAnchor = sample.controlTemp
            } else if sample.controlTemp <= coolAnchor - 2.5 {
                coolAnchor = sample.controlTemp
            }
            var desired = fan.computeTarget(temp: coolAnchor, curve: curve, state: state)
            if sample.controlTemp >= 95 { desired = state.maxRPM }
            let smoothed = fan.smoothTarget(desired: desired, previousTarget: holdingRPM ?? state.targetRPM,
                                            elapsed: elapsed)
            holdingRPM = smoothed
            if abs(smoothed - (lastWrittenRPM ?? -1)) > 20 {
                if fan.applyRPM(smoothed) { lastWrittenRPM = smoothed }
            }
        }
    }

    private func add(_ title: String, handler: (() -> Void)? = nil, checked: Bool = false,
                     enabled: Bool = true, to menu: NSMenu) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = enabled
        if checked { item.state = .on }
        if let block = handler {
            let h = MenuHandler(block)
            handlers.append(h)
            item.target = h
            item.action = #selector(MenuHandler.run)
        }
        menu.addItem(item)
    }

    private func rebuildMenu() {
        handlers.removeAll()
        let m = NSMenu()
        titleItem = NSMenuItem(title: "读取中…", action: nil, keyEquivalent: "")
        detailItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        m.addItem(titleItem)
        m.addItem(detailItem)
        m.addItem(NSMenuItem.separator())

        let profileMenu = NSMenu()
        for p in FanProfile.allCases {
            add(p.rawValue, handler: { [weak self] in
                self?.config.profile = p
                self?.config.save()
                self?.holdingRPM = nil
                self?.coolAnchor = 0
                self?.rebuildMenu()
                self?.tick()
            }, checked: config.profile == p, to: profileMenu)
        }
        let profileItem = NSMenuItem(title: "档位", action: nil, keyEquivalent: "")
        profileItem.submenu = profileMenu
        m.addItem(profileItem)

        let modeMenu = NSMenu()
        for mode in [ReadMode.average, ReadMode.peak] {
            add(mode.rawValue, handler: { [weak self] in
                self?.config.mode = mode
                self?.config.save()
                self?.coolAnchor = 0
                self?.rebuildMenu()
                self?.tick()
            }, checked: config.mode == mode, to: modeMenu)
        }
        let modeItem = NSMenuItem(title: "读数模式", action: nil, keyEquivalent: "")
        modeItem.submenu = modeMenu
        m.addItem(modeItem)

        for p in [FanProfile.quiet, FanProfile.performance] {
            let sub = NSMenu()
            let fields: [(String, String, [Double])] = [
                ("起转温度", "startTemp", AppConfig.startTemps),
                ("起转转速", "startRPM", AppConfig.startRPMs),
                ("上限温度", "maxTemp", AppConfig.maxTemps),
                ("上限转速", "maxRPM", AppConfig.maxRPMs)
            ]
            for (label, field, options) in fields {
                let fieldMenu = NSMenu()
                let current = value(for: field, in: p)
                for option in options {
                    add(String(format: "%g", option), handler: { [weak self] in
                        self?.config.set(option, for: field, in: p)
                        self?.coolAnchor = 0
                        self?.holdingRPM = nil
                        self?.rebuildMenu()
                        self?.tick()
                    }, checked: abs(current - option) < 0.5, to: fieldMenu)
                }
                let fieldItem = NSMenuItem(title: String(format: "%@：%g", label, current),
                                           action: nil, keyEquivalent: "")
                fieldItem.submenu = fieldMenu
                sub.addItem(fieldItem)
            }
            let item = NSMenuItem(title: "\(p.rawValue)参数", action: nil, keyEquivalent: "")
            item.submenu = sub
            m.addItem(item)
        }

        m.addItem(NSMenuItem.separator())
        add("开机自启动", handler: { [weak self] in
            guard let self else { return }
            if LaunchAtLogin.isEnabled {
                LaunchAtLogin.disable()
                self.config.launchAtLogin = false
            } else {
                let ok = LaunchAtLogin.enable()
                self.config.launchAtLogin = ok
            }
            self.config.save()
            self.rebuildMenu()
        }, checked: LaunchAtLogin.isEnabled, to: m)
        add(fan?.helperInstalled == true ? "退出（恢复自动）" : "退出", handler: {
            NSApp.terminate(nil)
        }, to: m)
        menu = m
        statusItem.menu = m
    }

    private func value(for field: String, in profile: FanProfile) -> Double {
        let c = config.curve(for: profile) ?? .quiet
        switch field {
        case "startTemp": return c.startTemp
        case "startRPM": return c.startRPM
        case "maxTemp": return c.maxTemp
        case "maxRPM": return c.maxRPM
        default: return 0
        }
    }
}

if CommandLine.arguments.contains("--status") {
    let reader = ThermalReader()
    let fan = FanController()
    if let s = reader.sample(mode: .average), let f = fan?.state() {
        print(String(format: "P核 avg=%.1f peak=%.1f (n=%d) | GPU/SOC avg=%.1f peak=%.1f (n=%d) | 电池 avg=%.1f (n=%d) | 最热单传=%.1f",
                     s.pacc.average, s.pacc.peak, s.pacc.count,
                     s.gpuSoc.average, s.gpuSoc.peak, s.gpuSoc.count,
                     s.battery.average, s.battery.count, s.hottestSensor))
        print(String(format: "控制温度：平均=%.1f  最热=%.1f",
                     max(s.pacc.average, s.gpuSoc.average), max(s.pacc.peak, s.gpuSoc.peak)))
        print(String(format: "风扇 %.0f RPM (目标 %.0f, 范围 %.0f-%.0f, 手动=%@)",
                     f.currentRPM, f.targetRPM, f.minRPM, f.maxRPM, f.isManual ? "YES" : "NO"))
        print("开机自启动: \(LaunchAtLogin.isEnabled ? "ON" : "OFF")")
    } else {
        print("sensor read failed")
    }
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
