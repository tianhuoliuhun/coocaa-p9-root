<#
.SYNOPSIS
  酷开 P9 投影仪一键 root 命令（经 rootdaemon / JDWP 断点注入）。

.DESCRIPTION
  用法：
    .\p9-root.ps1 id
    .\p9-root.ps1 "getprop ro.build.display.id; ls /data | head"
    .\p9-root.ps1 -Serial <投影仪IP>:5555 "whoami"

  原理：
    adb -> JDWP 断点注入到 uid=1000 的 DEBUGGABLE 系统应用 com.cvte.tv.api.impl
        -> 经 /data/local/tmp/rootsock 连接 /dev/socket/rootdaemon
        -> rootdaemon 以 uid=0 执行命令并回传 stdout。

  注意：这是临时 root（不写系统分区）。每次执行都要先 adb 连上设备。
        设备 IP 变了可以传 -Serial。
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true, HelpMessage = "要以 root 身份执行的命令，默认 id")]
    [string[]]$Cmd,
    [string]$Serial = "",
    [switch]$VerboseBridge
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$adbCmd = Get-Command adb -ErrorAction SilentlyContinue
if (-not $adbCmd) { throw "找不到 adb，请确认 Android platform-tools 在 PATH 里。" }
$adb = $adbCmd.Source
$pyCmd = Get-Command python -ErrorAction SilentlyContinue
if (-not $pyCmd) { throw "找不到 python，请确认 python 在 PATH 里（需要 pip install capstone）。" }
$python = $pyCmd.Source

if (-not $Cmd -or $Cmd.Count -eq 0) { $Cmd = @('id') }
$cmdText = ($Cmd -join ' ').Trim()
if ([string]::IsNullOrWhiteSpace($cmdText)) { throw "命令不能为空。" }

# ---- 1. 自动探测投影仪（未指定 -Serial 时） ----
if (-not $Serial) { $Serial = $env:P9_ROOT_SERIAL }
if (-not $Serial) {
    $lines = (& $adb devices) -split "`r?`n" | Where-Object { $_ -match '\sdevice(\s|$)' }
    foreach ($line in $lines) {
        $cand = ($line -split '\s+')[0]
        $model = (& $adb -s $cand shell getprop ro.product.model 2>$null) -join ''
        if ($model -match 'Projector') { $Serial = $cand; break }
    }
}
if (-not $Serial) {
    $svc = (& $adb mdns services 2>$null) | Select-String '_adb._tcp' | Select-Object -First 1
    if ($svc -and ($svc.Line -match '(\d+\.\d+\.\d+\.\d+):(\d+)')) {
        $trySerial = "$($Matches[1]):$($Matches[2])"
        & $adb connect $trySerial | Out-Null
        Start-Sleep -Milliseconds 600
        $model = (& $adb -s $trySerial shell getprop ro.product.model 2>$null) -join ''
        if ($model -match 'Projector') { $Serial = $trySerial }
    }
}
if (-not $Serial) {
    throw "找不到酷开 P9 投影仪。请确认投影仪已唤醒、ADB 调试已开启，或用 -Serial <ip>:5555 指定。"
}

# ---- 1b. 确保 adb 连上设备 ----
$devRe = [regex]::Escape($Serial) + '\s+device'
$devices = (& $adb devices) -join "`n"
if ($devices -notmatch $devRe) {
    & $adb connect $Serial | Out-Null
    Start-Sleep -Milliseconds 800
    $devices = (& $adb devices) -join "`n"
    if ($devices -notmatch $devRe) {
        throw "无法连接投影仪 $Serial。请确认投影仪已唤醒且 ADB 调试开启（或用 -Serial 指定新 IP）。"
    }
}

# ---- 2. 生成两条设备侧脚本并推送 ----
# inner：真正以 root 身份跑的脚本（shell 语法，可多行）
$innerText = "#!/system/bin/sh`n" + $cmdText + "`n"
$outerText = "#!/system/bin/sh`n/data/local/tmp/rootsock 'sh /data/local/tmp/p9root_run.sh' > /sdcard/p9root_out.txt 2>/dev/null`necho `"rc=`$?`" >> /sdcard/p9root_err.txt`n"
$innerLocal = Join-Path $env:TEMP "p9root_run.sh"
$outerLocal = Join-Path $env:TEMP "p9root_outer.sh"
$enc = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($innerLocal, $innerText, $enc)
[System.IO.File]::WriteAllText($outerLocal, $outerText, $enc)

# Windows PowerShell 5.1 下，合并 adb 的 stderr 需要临时放宽 ErrorActionPreference
$oldEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
try {
    & $adb -s $Serial push (Join-Path $here 'rootsock') /data/local/tmp/rootsock 2>&1 | Out-Null
    & $adb -s $Serial push $outerLocal /data/local/tmp/p9root_outer.sh 2>&1 | Out-Null
    & $adb -s $Serial push $innerLocal /data/local/tmp/p9root_run.sh 2>&1 | Out-Null
    & $adb -s $Serial shell "chmod 755 /data/local/tmp/rootsock /data/local/tmp/p9root_outer.sh /data/local/tmp/p9root_run.sh; rm -f /sdcard/p9root_out.txt /sdcard/p9root_err.txt" 2>&1 | Out-Null
} finally {
    $ErrorActionPreference = $oldEap
}

# ---- 3. JDWP 断点注入：让 system 进程执行 outer ----
$bridge = Join-Path $here 'p9-root-bridge.py'
$pyArgs = @($bridge, '--serial', $Serial)
if ($VerboseBridge) { $pyArgs += '-v' }
$env:PYTHONIOENCODING = 'utf-8'
& $python @pyArgs
$bridgeRc = $LASTEXITCODE
if ($bridgeRc -ne 0) {
    Write-Error "JDWP 桥失败（exit $bridgeRc）。先试 .\p9-root.ps1 id，或加 -VerboseBridge 看细节。"
    exit $bridgeRc
}

# ---- 4. 读回 stdout / stderr（JDWP 执行是异步的：等 rc 标记出现，最多 15 秒） ----
$deadline = (Get-Date).AddSeconds(15)
$errText = ''
while ((Get-Date) -lt $deadline) {
    $errText = ((@(& $adb -s $Serial shell "cat /sdcard/p9root_err.txt 2>/dev/null")) -join "`n") -replace "`r", ''
    if ($errText -match 'rc=\d+') { break }
    Start-Sleep -Milliseconds 200
}
$outLines = @(& $adb -s $Serial shell "cat /sdcard/p9root_out.txt 2>/dev/null")
$outText = ($outLines -join "`n") -replace "`r", ''

# 去掉 rootdaemon 自己的结束标记 "result <x> <y>"
$outText = $outText -replace '(?m)^result \d+ \d+\s*$', ''
$outText = $outText.TrimEnd("`n")

if ($outText.Length -gt 0) { Write-Output $outText }

# 过滤掉正常的 rc=0，其余 stderr 也显示出来
$errShow = @($errText -split "`n" | Where-Object { $_ -and $_ -notmatch '^rc=0$' })
if ($errShow.Count -gt 0) {
    Write-Output ("[stderr]`n" + ($errShow -join "`n"))
}
if ($outText.Length -eq 0 -and $errShow.Count -eq 0) {
    Write-Output "[p9-root] 命令没有输出（可能失败或命令无 stdout）。"
}
