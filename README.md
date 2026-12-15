# TapMate · 毛绒史迪仔

敲键盘时，史迪仔跟着你打字。打得快了会龇牙，停下来会歪头看你。拖动它、和它猜拳，或者喂颗草莓，还能看到更多表情。

## 一句话部署

把这句话发给能操作本机的 AI 助手。

> 帮我把 GitHub 上的 A97ya/TapMate-Stitch 部署到本机并启动。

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
- 右键选「一起玩」可以喂草莓、跳舞、打盹。点对话框里的「猜拳」试试它的眨眼坏笑。
- 「显示和互动」可以关掉键鼠联动或隐藏键盘和鼠标。通过通知区的图标可以找回桌宠或退出。

键鼠联动在本机处理按键次数和指针位置。进度和偏好保存在 `%LOCALAPPDATA%\TapMate\buddy.xml`。退出后可删除程序和快捷方式，保留存档供下次使用。

个人制作的非官方同人项目。史迪仔（Stitch）角色相关权利归原权利人所有。
