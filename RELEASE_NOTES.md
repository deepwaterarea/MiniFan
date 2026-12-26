## MiniFan v0.1.4

macOS 菜单栏风扇控制小工具，给 Apple Silicon 用。纯 Swift + C，不依赖 Qt，App 体积约 170 KB，常驻内存 40 MB 左右。

菜单栏一枚旋转的小风扇：上行温度，下行真实转速（纯数字）。点开切档位、改曲线。

### 本版更新（v0.1.4）

- 新增开机自启动：打开一次后自动注册系统登录项，下次开机直接出现在菜单栏
- 菜单新增「开机自启动」开关，随时可以关掉
- 构建流程补上 ad-hoc 签名，安装包重新打包

### 此前更新

- v0.1.3：新增 pkg 安装包，双击装 App 和特权 helper
- v0.1.2：DMG 内安装脚本更名为「双击我输入密码.command」
- v0.1.1：修复曲线终点与降温滞回

### 安装

**方式一：pkg 安装包（推荐）**

1. 下载 `MiniFan-0.1.4.pkg`，双击打开
2. 点「继续」→「安装」，输入一次管理员密码
3. 安装完成后从「应用程序」打开 MiniFan，菜单栏出现风扇图标
4. 之前装过 Macs Fan Control 等其他风扇控制软件，先退出它，避免抢 SMC

**方式二：DMG**

1. 下载 `MiniFan-0.1.4.dmg` 并打开
2. 把 `MiniFan.app` 拖进「应用程序」
3. 双击 `双击我输入密码.command`，输入一次管理员密码安装特权 helper
   - 也可以终端执行：
     ```sh
     sudo install -o root -g wheel -m 4755 com.minifan.smcwrite /Library/PrivilegedHelperTools/com.minifan.smcwrite
     ```
4. 打开 MiniFan

不装 helper 也能启动、看温度和转速，但切档位控速不会生效。

### 首次打开被系统拦截

这个包没有做 Apple 开发者签名和公证。第一次打开 pkg 或 app 如果提示「无法验证开发者」「来自身份不明的开发者」：

- 访达里右键点它 → 打开 → 再点「打开」
- 或到 系统设置 → 隐私与安全性 → 仍要打开

### 功能

- 三组温度采集：`pACC`（性能核簇）、`GPU/SOC`、电池（仅显示）；控制输入取 P 核与 GPU/SOC 较大值
- 读数模式：平均 / 最热，菜单切换
- 四档策略：自动 / 静音 / 性能 / 全速
  - 静音默认 60°C→1199 RPM，85°C→4000 RPM
  - 性能默认 50°C→2000 RPM，80°C→6500 RPM
- 静音、性能两档的起转温度、起转转速、上限温度、上限转速可在菜单里按档位调整
- 防抖与兜底：降温滞回 2.5°C、转速变化限速 300 RPM/s、95°C 强制全速、退出/休眠恢复自动
- 特权 helper 只开放 `set <rpm>` / `auto` / `status`，转速钳制在硬件上下限内（本机 1199–7199 RPM）

### 系统要求

- Apple Silicon（M1 及以后）
- macOS 14 及以上
- 仅在 MacBook Pro 13 英寸 M1（MacBookPro17,1，macOS 27.3.1）上验证过；其他机型传感器名可能不同，需自行确认
- Intel Mac 不支持

### 校验

```
SHA-256  MiniFan-0.1.4.pkg
6462f6898281b3c8d2e5e276ce2f6f2618ee2573f4a7b694d5d3217af7d61168

SHA-256  MiniFan-0.1.4.dmg
c02cbfa7ece3fbd07b03cb8343128aa9204a07df6392520edfdf7f686f2b79ce
```

### 说明

- 本项目是菜单栏后台应用（`LSUIElement = true`），不在启动台显示；去「应用程序」或 Spotlight 搜 MiniFan 打开
- 源码在仓库 `Sources/`，构建：`zsh scripts/build.sh`，打包：`zsh scripts/package_pkg.sh` / `zsh scripts/package_dmg.sh`
- 开发过程与实测数据见 `DEVLOG.md`
- 底层 SMC 读写层来自 MmABC123/Fanline（MIT），其余代码 MIT
