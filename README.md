# MiniFan

macOS 菜单栏风扇控制小工具，为 Apple Silicon 打造。纯 Swift + C，不依赖 Qt，App 体积约 170 KB，常驻内存 40 MB 左右。

菜单栏一枚旋转的小风扇，右侧上行是控制温度、下行是真实转速，点开切档位。

## 功能

- **温度采集**：走 IOHID 温度传感器，按名字前缀分成三组
  - `pACC MTR Temp Sensor*`（性能核心簇，主温控源）
  - `GPU MTR Temp Sensor*` / `SOC MTR Temp Sensor*`（GPU 与 SoC，辅助）
  - `gas gauge battery`（电池，只显示，不参与控速）
- **读数模式**：平均 / 最热，菜单切换。平均取组内均值，最热取组内最大值，控制输入取 P 核组与 GPU/SOC 组的较大值
- **四档策略**
  - 自动：风扇交还 macOS 系统管理（`F0Md = 0`）
  - 静音：默认 60°C 起转 1199 RPM，85°C 到 4000 RPM
  - 性能：默认 50°C 起转 2000 RPM，80°C 到 6500 RPM
  - 全速：直接跑到硬件上限（本机 7199 RPM）
- **参数可调**：静音、性能的起转温度、起转转速、上限温度、上限转速都在菜单里按档位选择，存 `~/Library/Application Support/MiniFan/config.json`
- **防抖与兜底**：降温滞回 2.5°C、转速变化限速 300 RPM/s、传感器 95°C 无条件拉满、退出与休眠恢复自动
- **低权限面**：特权 helper 只开放 `set <rpm>` / `auto` / `status` 三个操作，转速在 helper 内钳制到硬件上下限（`F0Mn`–`F0Mx`）
- **开机自启动**：首次启动自动注册系统登录项（`SMAppService`），菜单里可随时关；注册失败时退回 `~/Library/LaunchAgents` 的 LaunchAgent

## 安装

**方式一：pkg 安装包（推荐）**

1. 双击 `MiniFan-0.1.4.pkg`
2. 点「继续」→「安装」，输入一次管理员密码
3. 安装器会把 `MiniFan.app` 放进「应用程序」，同时把特权 helper 装到 `/Library/PrivilegedHelperTools/com.minifan.smcwrite`
4. 从「应用程序」打开 MiniFan，菜单栏出现风扇图标
5. 之前装过 Macs Fan Control 之类风扇控制软件，先退出它，避免两边抢 SMC

**方式二：DMG 压缩包**

1. 打开 `MiniFan-0.1.4.dmg`，把 `MiniFan.app` 拖进「应用程序」
2. 双击 `双击我输入密码.command` 安装特权 helper；或终端执行：
   ```sh
   sudo install -o root -g wheel -m 4755 com.minifan.smcwrite /Library/PrivilegedHelperTools/com.minifan.smcwrite
   ```
3. 打开 MiniFan

没装 helper 时程序仍能启动和显示温度、转速，但切档位控速不会生效。

## 菜单说明

| 菜单项 | 作用 |
|---|---|
| 首行 `xx.x°C · xxxx RPM · 平均` | 当前控制温度、实际转速、读数模式 |
| 次行 `P xx · GPU/SOC xx · 电池 xx` | 三组传感器当前读数 |
| 档位 | 自动 / 静音 / 性能 / 全速 |
| 读数模式 | 平均 / 最热 |
| 静音参数、性能参数 | 各自 4 个子项：起转温度、起转转速、上限温度、上限转速 |
| 开机自启动 | 勾选即开机自动运行，再点一下取消 |
| 退出（恢复自动） | 退出并把风扇交还系统 |

## 从源码构建

需要 Xcode Command Line Tools（`xcode-select --install`）。

```sh
zsh scripts/build.sh            # 编译并生成 build/MiniFan.app
zsh scripts/package_pkg.sh      # 打包 dist/MiniFan-0.1.4.pkg
zsh scripts/package_dmg.sh      # 打包 dist/MiniFan-0.1.4.dmg
```

源码结构：

```
Sources/
  CSMCKit/     AppleSMC 读写桥与 IOHID 温度采集（C，来自 MmABC123/Fanline，MIT）
  Core/        ThermalReader 温度分组、FanController 控速与曲线、Config 配置
  App/         MenuBarView 菜单栏视图、main 菜单与轮询
  Helper/      setuid root 最小特权 helper
scripts/
  build.sh、install-helper.sh、generate_icon.swift、package_dmg.sh
```

## 兼容性

只在测试机 MacBookPro17,1（MacBook Pro 13 英寸 M1，macOS 27.3.1）上验证过。其他 Apple Silicon 机型理论可用，但传感器名字与风扇键可能不同，需自行确认。Intel Mac 不支持。

## 许可

MIT。`Sources/CSMCKit` 的底层代码来自 [MmABC123/Fanline](https://github.com/MmABC123/Fanline)，MIT 协议，见 `LICENSE-CSMCKit.txt`。
