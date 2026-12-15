# TapMate · 毛绒史迪仔 for Mac

史迪仔会跟着你敲键盘、看鼠标。赶稿时他会跟着冒汗，你停下来摸摸他的头，他也会往你手边蹭。

**[下载 Mac 版 1.1.1](https://github.com/A97ya/TapMate-Stitch/releases/download/v1.1.1/TapMate-Stitch-macOS.zip)**　·　[校验文件](https://github.com/A97ya/TapMate-Stitch/releases/download/v1.1.1/SHA256SUMS)　·　[发布页](https://github.com/A97ya/TapMate-Stitch/releases/tag/v1.1.1)

支持 macOS 12 及以上，同一个安装包适用于 Apple 芯片和 Intel Mac。非官方同人项目。

![Mac 版实际渲染的七种情绪](https://github.com/A97ya/TapMate-Stitch/releases/download/v1.1.1/TapMate-Stitch-preview.png)

## 一句话部署

把下面这句话发给能在你的 Mac 上执行命令的助手。

> 帮我把 GitHub 上的 A97ya/TapMate-Stitch Mac 版安装到本机并启动，保留原有存档。

助手可以执行下面的命令。如果已有旧版在运行，请先从菜单栏正常退出。命令会校验安装脚本和下载包，将应用安装到 `~/Applications/TapMate.app` 并启动。更新时保留旧应用的隐藏备份。

```bash
bash -c 'set -eu; f=$(mktemp); cleanup() { rm -f "$f"; }; trap cleanup EXIT; curl -fsSL --retry 2 https://raw.githubusercontent.com/A97ya/TapMate-Stitch/v1.1.1/scripts/install-macos.sh -o "$f"; echo "bb08c50b07f7ecfb46a3316dd59e402070d7c3454e16490b5873560241e8c2fc  $f" | shasum -a 256 -c -; bash "$f"'
```

也可以手动下载并解压，移动到个人“应用程序”文件夹后打开。应用使用临时签名，未经 Apple 公证。首次打开可能被系统拦截，请核对来源和校验值后参考 [Apple 打开未公证应用的说明](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)。

## 试试这七种小情绪

右键点史迪仔，打开 **表情预览** 就能逐个看。预览不会改变亲密度，也不用等到深夜。

| 你在做什么 | 史迪仔会怎样 |
| --- | --- |
| 两秒内敲至少 9 次键 | 咬紧牙关，边冒汗边交替拍键盘，停手后偷偷抬头 |
| 连按 4 次删除键或按住约 0.85 秒 | 双爪捂眼，放下一只爪子偷看。需要单独开启连续删除反应 |
| 1.8 秒内向同一方向快速画约一圈半 | 眼睛跟着打转，晃两下趴下再回神。左右摆动不会触发 |
| 白天持续用键鼠 45 分钟 | 端来冒热气的咖啡。停用键鼠 5 分钟会重新计时 |
| 当地时间 23 点至早上 6 点间持续活动 90 秒 | 打哈欠、抱着月亮枕头打瞌睡，每小时最多提醒一次 |
| 相隔 6 小时后重新打开，或长时间没有操作后回来 | 张开双臂扑过来，再收手抱抱 |
| 4 秒内在头上分开单击 3 次 | 脸红、歪头蹭蹭。双击仍然是翻跟头 |

右键菜单里可以关闭 **情绪互动**。关闭 **主动互动** 也会暂停这些反应。专注计时、手动睡眠、游戏和探险优先。拖动可移动桌宠，滚轮可调大小。

## 输入和存档

- 普通打字只用系统按键总数的变化量，鼠标位置用于视线和动作。桌宠不会读取输入的文字或剪贴板，也不上传这些信息。
- **连续删除反应** 默认关闭。需要时在右键菜单中开启，并在 macOS 的“隐私与安全性 → 输入监控”中允许 TapMate 后重新打开。该选项只查询退格和向前删除键是否按下。系统没有授权时此项不可用，仍可通过预览查看。关掉键鼠联动或隐藏桌宠时停止采样。
- 本地进度位于 `~/Library/Application Support/TapMate-Stitch/progress.json`，兼容 1.0 存档，新增互动偏好和上次运行时间。不会把输入内容、按键记录或鼠标轨迹写入存档。

## 从源码运行测试

在装有 Xcode 命令行工具的 Mac 上执行 `bash tests/mac.sh`。它会构建通用应用，在临时目录中检查输入模拟、存档兼容、动作绘制、窗口启动、升级和同名应用保护。构建产物和预览图在 `dist/` 中。
