# TapMate · 毛绒史迪仔

敲键盘时，史迪仔跟着你打字。打得快了会龇牙，停下来会歪头看你。拖动它、和它猜拳，或者喂颗草莓，还能看到更多表情。

## 一句话部署

把这句话发给能操作本机的 AI 助手。

> 帮我把 GitHub 上的 A97ya/TapMate-Stitch 部署到本机并启动。

助手请先识别本机系统，再用下方对应的单行命令校验、安装并启动。无需登录 GitHub 或输入安装密码。若已有旧版在运行，先从托盘或菜单栏正常退出，保留存档。

[下载 Windows 版](https://github.com/A97ya/TapMate-Stitch/releases/download/v1.0.0/TapMate.exe) · [下载 Mac 通用版](https://github.com/A97ya/TapMate-Stitch/releases/download/v1.0.0/TapMate-Stitch-macOS.zip) · [校验值](https://github.com/A97ya/TapMate-Stitch/releases/download/v1.0.0/SHA256SUMS)

## macOS 12 及以上

Apple 芯片和 Intel Mac 使用同一个安装包。在「终端」粘贴下面一行，脚本会校验下载内容，将程序安装到 `~/Applications/TapMate.app` 并启动。

```bash
bash -c 'set -eu; f=$(mktemp); cleanup() { rm -f "$f"; }; trap cleanup EXIT; curl -fsSL --retry 2 https://raw.githubusercontent.com/A97ya/TapMate-Stitch/93f519eaa6f039d12ee8097e5c86cc5a97d718ad/scripts/install-macos.sh -o "$f"; echo "975fa79552230c421391db0ecba1439ae609037fbb80362f42ff156373c9d667  $f" | shasum -a 256 -c -; bash "$f"'
```

也可以解压上方的 Mac 通用版，把 `TapMate.app` 拖入「应用程序」并打开。此版本使用临时签名，未经 Apple 公证。首次启动时，系统可能会拦截应用。请先核实来源并查看 [Apple 关于打开应用的说明](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)。

已克隆仓库的用户可以在根目录运行 `bash scripts/install-macos.sh`。脚本支持 `--install-dir`、`--no-launch` 和 `--archive`。使用本地 ZIP 时，请先自行核对上面的 SHA-256 校验值。要在装有 Xcode 命令行工具的 Mac 上从源码构建并测试，运行 `bash tests/mac.sh`。

## Windows 10 / 11

需要 .NET Framework 4.8 或更新版本。安装在当前用户目录，首次安装会创建桌面快捷方式。支持已有毛绒版的升级，升级前请先在托盘菜单退出桌宠。

在 PowerShell 粘贴下面一行即可校验、安装并启动。

```powershell
& { $b=(Invoke-WebRequest -UseBasicParsing 'https://raw.githubusercontent.com/A97ya/TapMate-Stitch/main/scripts/install.ps1').RawContentStream.ToArray(); if ((Get-FileHash -InputStream ([IO.MemoryStream]::new($b)) -Algorithm SHA256).Hash -ne 'BB4A24E0D0DB7104DFF1C283A1C6C865A4AF2BBE0A694A7BA0429E570E84DBA9') { throw 'Installer hash mismatch' }; & ([scriptblock]::Create([Text.Encoding]::UTF8.GetString($b))) }
```

也可以直接[下载 TapMate.exe](https://raw.githubusercontent.com/A97ya/TapMate-Stitch/main/packages/TapMate.exe)。当前构建未做代码签名。

### 本地仓库安装

下载或克隆仓库后，在根目录打开 PowerShell，运行 `./scripts/install.ps1`。助手应先核对下方校验值。脚本支持 `-InstallDir`、`-NoLaunch` 和 `-NoShortcut`，遇到同名的未知程序会停止。系统限制运行脚本时，可用上面的一行命令。

| 文件 | SHA-256 |
| --- | --- |
| [TapMate.exe](packages/TapMate.exe) | `82EDD5DBB2E9F753A98EE24F610B8D4C1864DF3F8FE12CA8A20EEB4B62ED50A1` |
| [install.ps1](scripts/install.ps1) | `BB4A24E0D0DB7104DFF1C283A1C6C865A4AF2BBE0A694A7BA0429E570E84DBA9` |

## 怎么玩

- 单击摸头，双击翻跟头，按住拖动，滚轮缩放。
- 右键打开菜单，试试喂草莓、跳舞、猜拳和出门寻宝。Windows 版的动作在「一起玩」里。
- 想让它安静一会儿，可以关闭键鼠联动、隐藏键盘和鼠标，或者让它打盹。通过 Windows 托盘或 Mac 菜单栏的图标，可以找回桌宠或退出。

## 存档与卸载

键鼠联动在本机处理按键次数和指针位置。退出桌宠后可删除程序和快捷方式，保留以下文件就能在重新安装后继续使用原存档。

| 系统 | 存档位置 |
| --- | --- |
| Windows | `%LOCALAPPDATA%\TapMate\buddy.xml` |
| macOS | `~/Library/Application Support/TapMate-Stitch/progress.json` |

个人制作的非官方同人项目。史迪仔（Stitch）角色相关权利归原权利人所有。
