<#
.SYNOPSIS
    Clash Verge 一键屏蔽 / 恢复更新工具（支持分离调用与静默运行）
.DESCRIPTION
    用于一键屏蔽或恢复 Clash Verge Rev 的自动更新与更新弹窗：
      1. verge.yaml 中切换 auto_check_update (false / true)
      2. update_cache 目录清理 pending_update.* 并锁定/解除写入权限 (icacls)
      3. Windows hosts 添加/移除 0.0.0.0 update.hwdns.net 并刷新 DNS 缓存
#>
param(
    [ValidateSet('Block', 'Restore', 'Status')]
    [string]$Action = 'Block',
    [switch]$Silent,
    [switch]$NoElevate,
    [string]$TargetUser,
    [string]$TargetAppData
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($TargetUser)) {
    $TargetUser = "$env:USERDOMAIN\$env:USERNAME"
}
if ([string]::IsNullOrWhiteSpace($TargetAppData)) {
    $TargetAppData = $env:APPDATA
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$hostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
$hostTag   = '# Block Clash Verge update check'
$hostLine  = '0.0.0.0 update.hwdns.net'
$dirNames  = @(
    'io.github.clash-verge-rev.clash-verge-rev',
    'io.github.clash-verge-rev.clash-verge-rev.dev',
    'clash-verge'
)

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = New-Object Security.Principal.WindowsPrincipal($id)
    return $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Show-Dialog {
    param(
        [string]$Message,
        [string]$Title = 'Clash Verge 一键屏蔽更新',
        [ValidateSet('Information', 'Warning', 'Error')]
        [string]$Icon = 'Information'
    )
    if ($Silent) { return }
    Add-Type -AssemblyName System.Windows.Forms
    $mbIcon = [System.Windows.Forms.MessageBoxIcon]::$Icon
    $owner = New-Object System.Windows.Forms.Form
    $owner.TopMost = $true
    $owner.ShowInTaskbar = $false
    $owner.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    $owner.Opacity = 0
    $owner.Size = New-Object System.Drawing.Size(1, 1)
    try {
        $owner.Show()
        $owner.Activate()
        [System.Windows.Forms.MessageBox]::Show(
            $owner,
            $Message,
            $Title,
            [System.Windows.Forms.MessageBoxButtons]::OK,
            $mbIcon
        ) | Out-Null
    } finally {
        $owner.Close()
        $owner.Dispose()
    }
}

function Get-ClashVergeDirs {
    $found = @()
    foreach ($name in $dirNames) {
        $dir = Join-Path $TargetAppData $name
        if ((Test-Path -LiteralPath (Join-Path $dir 'verge.yaml')) -or
            (Test-Path -LiteralPath (Join-Path $dir 'profiles'))) {
            $found += $dir
        }
    }
    return $found
}

function Test-CacheWriteLocked {
    param([string]$CachePath)
    if (-not (Test-Path -LiteralPath $CachePath)) { return $false }
    try {
        $acl = Get-Acl -LiteralPath $CachePath
        foreach ($rule in $acl.Access) {
            if ($rule.AccessControlType -eq [System.Security.AccessControl.AccessControlType]::Deny -and
                -not $rule.IsInherited) {
                return $true
            }
        }
    } catch {}
    return $false
}

function Unlock-CacheDir {
    param([string]$CachePath)
    if (-not (Test-Path -LiteralPath $CachePath)) { return }

    $identities = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    [void]$identities.Add($TargetUser)
    [void]$identities.Add("$env:USERDOMAIN\$env:USERNAME")

    try {
        $acl = Get-Acl -LiteralPath $CachePath
        foreach ($rule in $acl.Access) {
            if ($rule.AccessControlType -eq [System.Security.AccessControl.AccessControlType]::Deny -and
                -not $rule.IsInherited) {
                [void]$identities.Add($rule.IdentityReference.Value)
            }
        }
    } catch {}

    foreach ($id in $identities) {
        & icacls.exe $CachePath /remove:d $id 2>&1 | Out-Null
    }
}

function Set-AutoCheckUpdate {
    param(
        [string]$VergeFile,
        [bool]$Enabled
    )
    if (-not (Test-Path -LiteralPath $VergeFile)) { return $false }
    $val = if ($Enabled) { 'true' } else { 'false' }
    $raw = [System.IO.File]::ReadAllText($VergeFile, [System.Text.Encoding]::UTF8)
    $nl  = if ($raw.Contains("`r`n")) { "`r`n" } else { "`n" }

    if ($raw -match '(?m)^auto_check_update:\s*\S+') {
        $updated = [regex]::Replace($raw, '(?m)^auto_check_update:\s*\S+', "auto_check_update: $val")
    } else {
        $updated = $raw.TrimEnd("`r", "`n") + $nl + "auto_check_update: $val" + $nl
    }
    [System.IO.File]::WriteAllText($VergeFile, $updated, $utf8NoBom)
    return $true
}

function Get-AutoCheckUpdateValue {
    param([string]$VergeFile)
    if (-not (Test-Path -LiteralPath $VergeFile)) { return '（未找到 verge.yaml）' }
    $raw = [System.IO.File]::ReadAllText($VergeFile, [System.Text.Encoding]::UTF8)
    $m = [regex]::Match($raw, '(?m)^auto_check_update:\s*(\S+)')
    if ($m.Success) { return $m.Groups[1].Value }
    return '（未显式设置，默认开启）'
}

function Test-HostsBlocked {
    if (-not (Test-Path -LiteralPath $hostsPath)) { return $false }
    $raw = [System.IO.File]::ReadAllText($hostsPath, [System.Text.Encoding]::UTF8)
    return ($raw -match '(?mi)^\s*0\.0\.0\.0\s+update\.hwdns\.net(\s|#|$)')
}

function Set-HostsBlock {
    param([bool]$Block)
    if (-not (Test-Path -LiteralPath $hostsPath)) {
        if (-not $Block) { return '未找到 hosts 文件，无需处理' }
        [System.IO.File]::WriteAllText($hostsPath, "$hostTag`r`n$hostLine`r`n", $utf8NoBom)
        & ipconfig.exe /flushdns 2>&1 | Out-Null
        return '已屏蔽 update.hwdns.net'
    }

    $raw = [System.IO.File]::ReadAllText($hostsPath, [System.Text.Encoding]::UTF8)

    if ($Block) {
        if ($raw -match '(?mi)^\s*0\.0\.0\.0\s+update\.hwdns\.net(\s|#|$)') {
            return '已屏蔽 update.hwdns.net（原本已存在）'
        }
        $trimmed = $raw.TrimEnd("`r", "`n")
        $updated = if ([string]::IsNullOrEmpty($trimmed)) {
            "$hostTag`r`n$hostLine`r`n"
        } else {
            "$trimmed`r`n`r`n$hostTag`r`n$hostLine`r`n"
        }
        [System.IO.File]::WriteAllText($hostsPath, $updated, $utf8NoBom)
        & ipconfig.exe /flushdns 2>&1 | Out-Null
        return '已屏蔽 update.hwdns.net'
    } else {
        $lines = $raw -split "`r?`n"
        $kept = New-Object System.Collections.Generic.List[string]
        $removed = $false
        foreach ($line in $lines) {
            $t = $line.Trim()
            if ($t -eq $hostTag -or $t -match '(?i)^0\.0\.0\.0\s+update\.hwdns\.net$') {
                $removed = $true
                continue
            }
            $kept.Add($line)
        }
        if (-not $removed) {
            return '无需移除（hosts 中原本无此项）'
        }
        $updated = (($kept -join "`r`n").TrimEnd("`r", "`n")) + "`r`n"
        [System.IO.File]::WriteAllText($hostsPath, $updated, $utf8NoBom)
        & ipconfig.exe /flushdns 2>&1 | Out-Null
        return '已移除 update.hwdns.net 屏蔽'
    }
}

function Test-ClashVergeRunning {
    $procs = Get-Process -Name 'clash-verge' -ErrorAction SilentlyContinue
    return ($null -ne $procs -and @($procs).Count -gt 0)
}

# 需要改写 hosts 时，若未提升权限则自动请求 UAC 隐藏重跑
$isAdmin = Test-IsAdmin
if ($Action -in @('Block', 'Restore') -and -not $isAdmin -and -not $NoElevate) {
    $argList = @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-WindowStyle', 'Hidden',
        '-File', ('"' + $PSCommandPath + '"'),
        '-Action', $Action,
        '-TargetUser', ('"' + $TargetUser + '"'),
        '-TargetAppData', ('"' + $TargetAppData + '"')
    )
    if ($Silent) { $argList += '-Silent' }
    try {
        $proc = Start-Process -FilePath 'powershell.exe' -ArgumentList $argList -Verb RunAs -WindowStyle Hidden -PassThru
        $proc.WaitForExit()
        exit $proc.ExitCode
    } catch {
        $msg = '已取消管理员授权，未对 Clash Verge 更新设置做任何更改。'
        Write-Warning $msg
        Show-Dialog -Message $msg -Title 'Clash Verge 一键屏蔽更新' -Icon 'Warning'
        exit 1223
    }
}

try {
    $dirs = @(Get-ClashVergeDirs)

    if ($Action -eq 'Status') {
        $lines = New-Object System.Collections.Generic.List[string]
        $lines.Add('Clash Verge 更新屏蔽状态：')
        $lines.Add('')
        if ($dirs.Count -eq 0) {
            $lines.Add('• 配置目录：未找到 Clash Verge 配置目录')
        } else {
            foreach ($root in $dirs) {
                $name   = Split-Path $root -Leaf
                $verge  = Join-Path $root 'verge.yaml'
                $cache  = Join-Path $root 'update_cache'
                $auto   = Get-AutoCheckUpdateValue -VergeFile $verge
                $locked = Test-CacheWriteLocked -CachePath $cache
                $lockText = if ($locked) { '已锁定写入' } else { '未锁定' }
                $lines.Add("[$name]")
                $lines.Add("  • 自动检查更新 (auto_check_update)：$auto")
                $lines.Add("  • 更新缓存目录 (update_cache)：$lockText")
            }
        }
        $hostsText = if (Test-HostsBlocked) { '已屏蔽 update.hwdns.net' } else { '未屏蔽' }
        $lines.Add("• Hosts 屏蔽：$hostsText")
        $runText = if (Test-ClashVergeRunning) { '运行中' } else { '未运行' }
        $lines.Add("• Clash Verge 进程：$runText")

        $report = $lines -join "`r`n"
        Write-Output $report
        Show-Dialog -Message $report -Title 'Clash Verge 更新状态' -Icon 'Information'
        exit 0
    }

    if ($Action -eq 'Block') {
        if ($dirs.Count -eq 0) {
            $msg = "未找到 Clash Verge 配置目录。`r`n请先安装并打开一次 Clash Verge（Rev 版），再运行本工具。"
            Write-Output $msg
            Show-Dialog -Message $msg -Title 'Clash Verge 一键屏蔽更新' -Icon 'Warning'
            exit 1
        }

        $vergeUpdated = $false
        $deletedCount = 0

        foreach ($root in $dirs) {
            $vergeFile = Join-Path $root 'verge.yaml'
            $cacheDir  = Join-Path $root 'update_cache'

            if (Set-AutoCheckUpdate -VergeFile $vergeFile -Enabled $false) {
                $vergeUpdated = $true
            }

            if (-not (Test-Path -LiteralPath $cacheDir)) {
                New-Item -ItemType Directory -Path $cacheDir -Force | Out-Null
            }
            Unlock-CacheDir -CachePath $cacheDir
            foreach ($fileName in @('pending_update.bin', 'pending_update.json')) {
                $pending = Join-Path $cacheDir $fileName
                if (Test-Path -LiteralPath $pending) {
                    Remove-Item -LiteralPath $pending -Force
                    $deletedCount++
                }
            }
            & icacls.exe $cacheDir /deny "${TargetUser}:(OI)(CI)(W,AD,WD)" 2>&1 | Out-Null
            if ($LASTEXITCODE -ne 0) {
                throw "锁定更新缓存目录失败：$cacheDir"
            }
        }

        $hostsStatus = if ($isAdmin) {
            Set-HostsBlock -Block $true
        } else {
            '未以管理员运行，已跳过（不影响关闭更新提示）'
        }

        $vergeStatus = if ($vergeUpdated) { '已关闭 (auto_check_update: false)' } else { '未找到 verge.yaml，已跳过' }
        $cacheStatus = if ($deletedCount -gt 0) {
            "已清理 $deletedCount 个残留更新文件并锁定写入"
        } else {
            '已锁定写入（无残留更新文件）'
        }
        $tip = if (Test-ClashVergeRunning) {
            '提示：检测到 Clash Verge 正在运行，请从托盘图标退出并重新打开，让配置立即生效。'
        } else {
            '提示：下次打开 Clash Verge 即生效；以后需要升级时可运行「一键恢复更新」或手动覆盖安装。'
        }

        $summary = @(
            '已完成 Clash Verge 一键屏蔽更新：',
            '',
            "• 自动检查更新：$vergeStatus",
            "• 更新缓存目录：$cacheStatus",
            "• Hosts 屏蔽：$hostsStatus",
            '',
            $tip
        ) -join "`r`n"

        Write-Output $summary
        Show-Dialog -Message $summary -Title 'Clash Verge 一键屏蔽更新' -Icon 'Information'
        exit 0
    }

    if ($Action -eq 'Restore') {
        $vergeUpdated = $false
        $unlockedAny  = $false

        foreach ($root in $dirs) {
            $vergeFile = Join-Path $root 'verge.yaml'
            $cacheDir  = Join-Path $root 'update_cache'

            if (Set-AutoCheckUpdate -VergeFile $vergeFile -Enabled $true) {
                $vergeUpdated = $true
            }
            if (Test-Path -LiteralPath $cacheDir) {
                Unlock-CacheDir -CachePath $cacheDir
                $unlockedAny = $true
            }
        }

        $hostsStatus = if ($isAdmin) {
            Set-HostsBlock -Block $false
        } else {
            '未以管理员运行，已跳过 hosts 清理'
        }

        $vergeStatus = if ($dirs.Count -eq 0) {
            '未找到配置目录，已跳过'
        } elseif ($vergeUpdated) {
            '已开启 (auto_check_update: true)'
        } else {
            '未找到 verge.yaml，已跳过'
        }

        $cacheStatus = if ($dirs.Count -eq 0) {
            '未找到配置目录，已跳过'
        } elseif ($unlockedAny) {
            '已解除写入锁定'
        } else {
            '更新缓存目录不存在，无需解除'
        }

        $tip = if (Test-ClashVergeRunning) {
            '提示：检测到 Clash Verge 正在运行，请从托盘图标退出并重新打开，让配置立即生效。'
        } else {
            '提示：下次打开 Clash Verge 即恢复正常检查与安装更新。'
        }

        $summary = @(
            '已完成 Clash Verge 一键恢复更新：',
            '',
            "• 自动检查更新：$vergeStatus",
            "• 更新缓存目录：$cacheStatus",
            "• Hosts 屏蔽：$hostsStatus",
            '',
            $tip
        ) -join "`r`n"

        Write-Output $summary
        Show-Dialog -Message $summary -Title 'Clash Verge 一键恢复更新' -Icon 'Information'
        exit 0
    }
} catch {
    $errMsg = "执行失败：$($_.Exception.Message)"
    Write-Error $errMsg
    Show-Dialog -Message $errMsg -Title 'Clash Verge 一键屏蔽更新' -Icon 'Error'
    exit 1
}
