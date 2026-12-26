# MiniFan 开发日志

## 2026-12-26

### 起因

想要一个比 Macs Fan Control 更轻的风扇小工具：界面按自己的习惯来，只保留核心功能，内存和体积压到最低。目标机器：MacBook Pro 13 英寸 M1（MacBookPro17,1），系统 macOS 27.3.1。

### 调研

先翻了 GitHub 上的同类开源项目，给选型做参考：

| 项目 | Stars | 协议 | 备注 |
|---|---|---|---|
| helson-lin/FanBar | 251 | GPL-3.0 | 最成熟，Apple 公证，签名 XPC helper |
| ProducerGuy/ThermalForge | 186 | MIT | 菜单栏 + CLI，daemon 带热保护 |
| leaperone/smctl | 162 | MIT | 纯 CLI，TOML 曲线 + 电池限充 |
| macfanpro/macfanpro | 21 | MIT | 18 种语言，CLI + 菜单栏 |
| MmABC123/Fanline | 8 | MIT | 约 3000 行，零依赖，结构最适合拿来改，SMC 底层直接复用 |
| W-Cyrus/macfanctl | 1 | MIT | SwiftUI 控制台 + CLI + MCP，功能最全但很新 |

结论：自己写。SMC 读写层直接借 Fanline 的 `CSMCKit`（MIT），其余自己实现。

### 摸清本机 M1 的情况

直接写探测程序读写 AppleSMC 和 IOHID 温度计，记录实测事实：

- 风扇 1 个，硬件范围 1199–7199 RPM，键 `FNum / F0Md / F0Tg / F0Ac / F0Mn / F0Mx`
- 本机 SMC 传统 CPU 温度键（`Tp*`、`TC*`）读不到，温度得走 IOHID 温度计，共 57 个服务
- 传感器分组（实测名字前缀）：
  - `pACC MTR Temp Sensor*`：性能核簇，7 个读数
  - `eACC MTR Temp Sensor*`：能效核簇
  - `GPU MTR Temp Sensor*`：2 个
  - `SOC MTR Temp Sensor0/1/2`：3 个，SoC 公共区域探针
  - `PMGR SOC Die Temp Sensor0/1/2`：电源管理器 SOC Die
  - `gas gauge battery`：电池
- Macs Fan Control 显示的「CPU Performance Cores Average」就是 pACC 组平均值，不显示单核峰值。最热单核峰值比平均高 2–3°C
- CPU 8 核：4 性能核 + 4 能效核
- `pmset -g therm` 检查无热警告、无降频时说明风扇慢转没有代价

### 资源占用实测

| 对象 | 运行内存 RSS | 磁盘 |
|---|---|---|
| Macs Fan Control 主进程 | 55.31 MB | 54 MB（内嵌 7 个 Qt 框架） |
| 纯 SMC 轮询（无界面） | 3.22 MB | 数十 KB |
| 菜单栏 + NSMenu（无编辑窗口） | 33–46 MB | — |
| 菜单栏 + NSWindow 编辑面板 | 44–55 MB | — |
| 最终 MiniFan | 40–46 MB | 约 170 KB |

关键发现：传感器数量对内存几乎没影响（1 个键 3.22 MB，17 个键 3.28 MB）；真正的大头是 UI 框架。AppKit 菜单栏基础开销 33 MB 以上，NSWindow 编辑面板再加 10–18 MB 且关掉不回落。所以编辑控件做成 NSMenu 里的档位选项，不建 NSWindow。

### 方案定稿

- 采集 3 组 IOHID 温度，控制输入 = max(P 核组, GPU/SOC 组)，电池只显示
- 读数模式：平均 / 最热，菜单切换，默认平均
- 4 档：自动 / 静音 / 性能 / 全速；静音与性能各 4 个参数走 NSMenu 档位编辑
- 特权 helper 只做 set / auto / status，转速钳制在硬件区间
- 安全兜底：95°C 强制全速、降温滞回 2.5°C、变化限速 300 RPM/s、退出/休眠恢复自动

### 实现过程中踩的坑

1. **Swift 调 CoreFoundation/IOHID 的手工内存管理**编译报错一堆（`CFRelease` 被标 unavailable、CFDictionaryCreate 指针类型不匹配）。把 IOHID 采集写成 C 函数 `minifan_read_thermals` 一次遍历分组返回，Swift 侧薄封装，问题解决
2. **NSStatusItem 的 button 加自定义 subview 不渲染**：改用 `statusItem.view`，再后来统一用 button subview + frame 布局；顺带发现当前会话环境里从命令行启动的进程菜单栏图标本来就不渲染，改用离屏渲染核对样式
3. **NSButton attributedTitle 带换行被裁**：两行字在按钮里只显示一行，弃用，改自定义 NSView 两个 NSTextField
4. **NSView 坐标原点在左下**：温度/转速上下写反了，调整 y 后修正
5. **CABasicAnimation 旋转跑偏**：图标绕错中心，转出边界只剩一点白；改成定时器每 1/25 秒重绘带旋转角度的图标（2 秒一圈），原地自转
6. **菜单栏留白过多**：原本固定宽度 76，文字后空了约 30px。改成按 NSTextFieldCell 实际绘制宽度动态算宽度，初始 63°C/4164 时宽度 55，100°C/7199 时 62
7. **按 NSString.size 算宽度导致文字被截断成「63...」**：漏了 NSTextFieldCell 内边距，改用 `cellSize(forBounds:)` 加余量
8. **应用图标缺失**：用 Swift 调 AppKit 画 1024 渐变圆角底 + SF Symbol 白色四叶风扇，`iconutil` 打包 icns，Info.plist 挂 `CFBundleIconFile`
9. **应用不出现启动台**：`LSUIElement = true` 设为菜单栏后台应用，Launchpad 不收录；Spotlight 和应用程序文件夹可正常打开

### 交付状态

- `/Applications/MiniFan.app`（176 KB 左右），helper 装在 `/Library/PrivilegedHelperTools/com.minifan.smcwrite`（4755 root:wheel）
- 菜单栏：旋转小风扇 + 上行温度 + 下行转速纯数字
- 配置：`~/Library/Application Support/MiniFan/config.json`
- 曲线算法：每度增量 = (上限转速 − 起转转速) ÷ (上限温度 − 起转温度)，默认静音 112 RPM/°C、性能 150 RPM/°C

### v0.1.1 修复

用户反馈 60°C 时转速偏低，复查曲线实现发现两个 bug：

1. `CurveConfig.target(for:minRPM:maxRPM:)` 把硬件上限 7199 当作曲线终点，静音档设的上限转速 4000 实际没生效，温度一过起转点就朝 7199 冲。改为用曲线自己的 maxRPM 插值，再钳到硬件范围。
2. 滞回逻辑把转速锁在历史高温算出的值上：coolAnchor 只增不减，2.5°C 阈值到达不了，降温时目标不回落。改为锚点跟随：升温锚点跟涨，降温跌破锚点 2.5°C 时锚点跟随下降。
3. 切档位、改参数、切读数模式时重置 coolAnchor 和 holdingRPM，立即按新参数生效。

修复后实测：72.7°C → 目标 2622 RPM、73.4°C → 2705 RPM，符合静音曲线 60→85°C、1199→4000（约 112 RPM/°C）。

### v0.1.2

- 安装脚本 `Install-Helper.command` 改名为 `双击我输入密码.command`，避免用户看不懂要做什么；DMG 重新打包。代码无改动。

### v0.1.3

- 新增 pkg 安装包（`scripts/package_pkg.sh`，用 pkgbuild）：payload 直接放 `Applications/MiniFan.app` 和 `Library/PrivilegedHelperTools/com.minifan.smcwrite`，postinstall 脚本负责 `chown root:wheel`、`chmod 4755`，并结束正在运行的旧实例
- 双击 pkg 进入系统安装器，自动要求管理员密码；DMG 方式保留为备选
- 修复 `package_dmg.sh` 清空整个 `dist/` 的问题，现在只清 staging 目录

### v0.1.4

- 新增开机自启动：`Sources/Core/LaunchAtLogin.swift`，默认首次启动用 `SMAppService.mainApp.register()` 注册系统登录项，失败退回 `~/Library/LaunchAgents/com.minifan.app.plist`；菜单新增「开机自启动」开关（`config.launchAtLogin`，可选字段兼容旧配置）
- `build.sh` 在打包 App 后加 ad-hoc `codesign`；`--status` 输出是否已注册开机自启
- 实测：装到 /Applications 后启动，`--status` 显示「开机自启动: ON」，`sfltool dumpbtm` 出现 `2.com.minifan.app`（/Applications/MiniFan.app），未使用 LaunchAgent 回退
