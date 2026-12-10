<#
.SYNOPSIS
    Clash Verge 一键屏蔽更新 - Install First: checks Windows PowerShell 5.1, the required system components and the program files.
.DESCRIPTION
    Silent, idempotent, no admin, no downloads, no registry writes. Writes install-result.txt into the program folder.
    A failure message box is shown only on failure, unless INSTALL_FIRST_QUIET=1.
#>
param([switch]$Silent)

$ErrorActionPreference = 'Stop'
$Root   = Split-Path -Parent $PSScriptRoot
$Result = Join-Path $Root 'install-result.txt'

function Write-Result([int]$Code, [string]$Text) {
    [IO.File]::WriteAllText($Result, $Text.Trim() + [Environment]::NewLine, (New-Object Text.UTF8Encoding $true))
    Write-Output $Text
    if ($Code -ne 0 -and -not $Silent -and -not $env:INSTALL_FIRST_QUIET) {
        try { Add-Type -AssemblyName System.Windows.Forms; [void][Windows.Forms.MessageBox]::Show($Text, 'Install First') } catch {}
    }
    exit $Code
}

try {
    $psv = $PSVersionTable.PSVersion
    if (-not ($psv.Major -gt 5 -or ($psv.Major -eq 5 -and $psv.Minor -ge 1))) {
        Write-Result 1 "FAIL: 需要 Windows PowerShell 5.1 或更高版本（当前 $psv）。 / Windows PowerShell 5.1 or later is required (found $psv)."
    }
    $system = Join-Path $env:SystemRoot 'System32'
    foreach ($exe in @('wscript.exe', 'icacls.exe', 'ipconfig.exe')) {
        if (-not (Test-Path -LiteralPath (Join-Path $system $exe) -PathType Leaf)) {
            Write-Result 1 "FAIL: 缺少系统组件 / missing system component: $exe"
        }
    }
    foreach ($f in @('Clash Verge 一键屏蔽更新.vbs', 'Clash Verge 一键恢复更新.vbs', 'scripts\ClashVergeUpdateBlocker.ps1')) {
        if (-not (Test-Path -LiteralPath (Join-Path $Root $f) -PathType Leaf)) {
            Write-Result 1 "FAIL: 缺少文件，请重新解压完整压缩包 / missing file, extract the complete package again: $f"
        }
    }
    Get-ChildItem -LiteralPath $Root -Recurse -File -ErrorAction SilentlyContinue |
        ForEach-Object { try { Unblock-File -LiteralPath $_.FullName -ErrorAction Stop } catch {} }

    $names = @('io.github.clash-verge-rev.clash-verge-rev', 'io.github.clash-verge-rev.clash-verge-rev.dev', 'clash-verge')
    $found = @($names | Where-Object { Test-Path -LiteralPath (Join-Path $env:APPDATA $_) })
    if ($found.Count -gt 0) {
        Write-Result 0 'OK: 环境检查通过，可双击「Clash Verge 一键屏蔽更新.vbs」或「Clash Verge 一键恢复更新.vbs」。 / Environment check passed. Double-click "Clash Verge 一键屏蔽更新.vbs" or "Clash Verge 一键恢复更新.vbs".'
    } else {
        Write-Result 0 'OK: 环境检查通过。未找到 Clash Verge 配置目录：请先安装并打开一次 Clash Verge Rev。 / Environment check passed. Clash Verge config folder not found: install and open Clash Verge Rev once.'
    }
} catch { Write-Result 1 ('FAIL: ' + $_.Exception.Message) }