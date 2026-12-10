# Clash Verge 一键屏蔽更新 / Clash Verge Update Blocker

> 一键屏蔽或恢复 Clash Verge Rev 的自动更新检查和启动时的更新弹窗；屏蔽与恢复是两个独立入口，全程静默运行，完成后弹窗提示结果。
>
> One click to block or restore Clash Verge Rev's automatic update check and the update prompt shown at startup. Blocking and restoring are separate entry points; everything runs silently and a dialog reports the result.

> [!WARNING]
> 仅限个人学习、研究和个人使用。使用前请阅读 [免责声明](DISCLAIMER.md)。
> For personal study, research and personal use only. Please read the [Disclaimer](DISCLAIMER.md) first.

## 功能 / Features

- 关闭（或重新开启）`verge.yaml` 里的 `auto_check_update` / turns `auto_check_update` in `verge.yaml` off (or back on)
- 清理已下载的 `pending_update.bin` / `pending_update.json`，并锁定 `update_cache` 目录的写入权限，阻止启动时弹出“立即安装” / removes downloaded pending update files and write-locks `update_cache`, so the "install now" prompt no longer appears at startup
- 在 hosts 里屏蔽（或移除屏蔽）更新服务器 `update.hwdns.net`，并刷新 DNS 缓存 / adds or removes a hosts entry for the update server `update.hwdns.net` and flushes the DNS cache
- 同时兼容 `io.github.clash-verge-rev.clash-verge-rev`、`.dev` 和旧版 `clash-verge` 配置目录 / works with the standard, `.dev` and legacy `clash-verge` config folders
- 屏蔽与恢复入口分开；自动请求管理员权限（修改 hosts 需要），取消授权则不做任何更改 / separate block and restore entries; requests administrator rights automatically (needed for hosts), and changes nothing if you decline

## 运行环境 / Requirements

- Windows 10 / 11，系统自带 Windows PowerShell 5.1（无需额外安装）/ built-in Windows PowerShell 5.1, no extra installs
- 已安装并至少打开过一次 Clash Verge Rev / Clash Verge Rev installed and opened at least once
- 修改 hosts 需要管理员权限，运行时会弹出 UAC 提示 / changing hosts needs administrator rights; a UAC prompt appears

## 安装 / Installation

[下载完整压缩包 / Download the complete zip](https://github.com/Luc1a4/clash-verge-update-blocker/releases/latest/download/clash-verge-update-blocker_v1.0.0.zip)

1. 把压缩包解压到一个固定文件夹（或克隆本仓库）。/ Extract the zip into a fixed folder (or clone this repository).
2. 双击 `Install First.bat`：检查 Windows PowerShell 5.1、所需系统组件和程序文件，并解除“来自网络”标记；结果写在 `install-result.txt`。/ Double-click `Install First.bat`: checks Windows PowerShell 5.1, the required system components and the program files, and removes the "downloaded from the internet" mark; the result is written to `install-result.txt`.

### 静默安装 / 命令行 (Silent install / CLI)

无人值守运行安装（不弹出窗口），退出码 `0` 表示成功 / Unattended install without a window; exit code `0` means success:

```powershell
$p = Start-Process -FilePath $env:ComSpec -ArgumentList '/c','"Install First.bat"' -WorkingDirectory (Get-Location) -WindowStyle Hidden -Wait -PassThru
$p.ExitCode
Get-Content -Encoding UTF8 .\install-result.txt
```

设置环境变量 `INSTALL_FIRST_QUIET=1` 时，安装失败也不弹提示框。/ With `INSTALL_FIRST_QUIET=1`, no error popup is shown if the install fails.

查看当前状态 / Show current status：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\ClashVergeUpdateBlocker.ps1 -Action Status -Silent
```

静默屏蔽 / 恢复更新（不弹窗；非管理员会自动提权，加 `-NoElevate` 则不提权、跳过 hosts）/ Block or restore updates silently (no dialog; elevates automatically; `-NoElevate` skips elevation and hosts)：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File .\scripts\ClashVergeUpdateBlocker.ps1 -Action Block -Silent
powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File .\scripts\ClashVergeUpdateBlocker.ps1 -Action Restore -Silent
```

`ClashVergeUpdateBlocker.ps1` 参数 / Parameters：`-Action Block|Restore|Status`、`-Silent`、`-NoElevate`、`-TargetUser`、`-TargetAppData`。
退出码 / Exit codes：`0` 成功 / success；`1` 失败或未找到 Clash Verge 配置目录 / failed or Clash Verge config folder not found；`1223` 取消了管理员授权 / elevation declined。

## 使用 / Usage

- 屏蔽更新 / Block updates：双击 `Clash Verge 一键屏蔽更新.vbs`，在管理员授权提示里选择“是”，等待结果弹窗。/ Double-click `Clash Verge 一键屏蔽更新.vbs`, accept the administrator prompt and wait for the result dialog.
- 恢复更新 / Restore updates：双击 `Clash Verge 一键恢复更新.vbs`。/ Double-click `Clash Verge 一键恢复更新.vbs`.
- 如果 Clash Verge 正在运行，请从托盘图标退出后重新打开，让设置立即生效。/ If Clash Verge is running, quit it from the tray icon and reopen it so the change takes effect.
- 需要升级 Clash Verge 时，先运行“一键恢复更新”。/ To upgrade Clash Verge, run the restore entry first.

## 目录结构 / Project structure

```text
.
├── Install First.bat              一键环境检查 / one-click environment check
├── Clash Verge 一键屏蔽更新.vbs    屏蔽入口 / block entry
├── Clash Verge 一键恢复更新.vbs    恢复入口 / restore entry
├── scripts/
│   ├── ClashVergeUpdateBlocker.ps1  主程序 / main script
│   └── Deploy.ps1                   Install First 的检查脚本 / check script used by Install First
└── README.md  LICENSE  DISCLAIMER.md  THIRD_PARTY.md
```

## 免责声明 / Disclaimer

本项目仅供个人学习、研究和个人使用，不得用于商业用途或任何违法用途。

- 本项目按“原样”提供，不提供任何明示或默示的担保，包括但不限于适销性、特定用途适用性和不侵权的担保。
- 本项目会修改系统 hosts 文件、Clash Verge 的配置文件和更新缓存目录的权限。使用者自行承担使用本项目产生的一切后果和风险（包括系统设置异常、软件无法获得更新、账号或服务受限等），作者和贡献者不承担任何责任。
- 屏蔽更新检查后，Clash Verge 将不再收到官方更新（包括安全修复），请自行关注并手动更新。
- 使用者应遵守所在地的法律法规，以及本项目涉及的第三方软件、网站、设备和服务的使用条款。
- 本项目与文中提到的任何公司、产品或服务均无关联，也未获得其认可；相关商标归各自所有者所有。
- 下载、复制、运行或修改本项目，即表示你已阅读并同意本声明。

This project is for personal study, research and personal use only. It must not be used commercially or for any unlawful purpose.

- The project is provided "AS IS", without warranty of any kind, express or implied, including but not limited to merchantability, fitness for a particular purpose and non-infringement.
- The project changes the system hosts file, Clash Verge's configuration file and the permissions of its update cache folder. You use it entirely at your own risk (including unexpected system settings, missing software updates, or restrictions on accounts or services). The authors and contributors accept no liability.
- Once the update check is blocked, Clash Verge no longer receives official updates (including security fixes). Keep track of new versions and update manually.
- You must comply with the laws where you live and with the terms of every third-party software, website, device and service this project touches.
- This project is not affiliated with or endorsed by any company, product or service it mentions; all trademarks belong to their owners.
- By downloading, copying, running or modifying this project you confirm that you have read and accept this disclaimer.

完整内容见 / Full text: [DISCLAIMER.md](DISCLAIMER.md)

## 第三方开源声明与致谢 / Third-party notices & acknowledgements

本项目只使用 Windows 自带的组件（Windows PowerShell 5.1、Windows 脚本宿主、icacls、hosts 文件机制），不包含任何第三方源码。感谢 [Clash Verge Rev](https://github.com/clash-verge-rev/clash-verge-rev) 项目及其作者；本项目与其无关联。/ Built only on components that ship with Windows (Windows PowerShell 5.1, Windows Script Host, icacls, the hosts file mechanism); no third-party source code is included. Thanks to the [Clash Verge Rev](https://github.com/clash-verge-rev/clash-verge-rev) project and its authors; this project is not affiliated with it.

详细清单、来源和许可证见 / Details, sources and licenses: [THIRD_PARTY.md](THIRD_PARTY.md)

## 许可证 / License

本项目自有代码以 [MIT License](LICENSE) 发布；第三方组件遵循各自的许可证。
The project's own code is released under the [MIT License](LICENSE); third-party components keep their own licenses.
