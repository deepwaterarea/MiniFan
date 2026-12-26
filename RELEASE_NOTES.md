## MiniFan v0.1.2

macOS 菜单栏风扇控制小工具，给 Apple Silicon 用。纯 Swift + C，不依赖 Qt，App 体积约 170 KB，常驻内存 40 MB 左右。

菜单栏一枚旋转的小风扇：上行温度，下行真实转速（纯数字）。点开切档位、改曲线。

### 本版更新（v0.1.1 → v0.1.2）

- 安装脚本改名为 `双击我输入密码.command`，双击后输入一次管理员密码即装好特权 helper

### v0.1.1 更新

- 修复曲线终点误用硬件上限 7199 的问题：静音/性能档设置的「上限转速」现在真正生效，不再一路冲向 7199
- 修复降温滞回把转速锁在历史高温对应值上的问题：温度回落 2.5°C 后转速会跟着降下来
- 切换档位、修改曲线参数、切换读数模式后立即按新参数生效

### 安装

1. 下载 `MiniFan-0.1.2.dmg` 并打开
2. 把 `MiniFan.app` 拖进「应用程序」
3. 双击 `双击我输入密码.command`，输入一次管理员密码安装特权 helper
   - 也可以终端执行：
     ```sh
     sudo install -o root -g wheel -m 4755 com.minifan.smcwrite /Library/PrivilegedHelperTools/com.minifan.smcwrite
     ```
4. 打开 MiniFan，菜单栏出现风扇图标
5. 之前装过 Macs Fan Control 等其他风扇控制软件，先退出它，避免抢 SMC

不装 helper 也能启动、看温度和转速，但切档位控速不会生效。

### 首次打开被系统拦截

这个包没有做 Apple 开发者签名和公证。第一次打开如果提示「无法验证开发者」：

- 访达里右键点 MiniFan.app → 打开 → 再点「打开」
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
SHA-256  MiniFan-0.1.2.dmg
2ee529e34fc236922ad00e904db09a278b542dc540d0979f4f31af9b524c86eb
```

### 说明

- 本项目是菜单栏后台应用（`LSUIElement = true`），不在启动台显示；去「应用程序」或 Spotlight 搜 MiniFan 打开
- 源码在仓库 `Sources/`，构建：`zsh scripts/build.sh`，打包：`zsh scripts/package_dmg.sh`
- 开发过程与实测数据见 `DEVLOG.md`
- 底层 SMC 读写层来自 MmABC123/Fanline（MIT），其余代码 MIT
