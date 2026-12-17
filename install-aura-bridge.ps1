# Install/refresh the Aura Bridge scheduled task. Idempotent.
# Run from the folder containing aura-bridge.ps1 (and, optionally,
# aura-bridge.config.json); the task runs from that same folder.
# Requires an elevated PowerShell (the task runs at Highest run level so
# the Aura SDK service accepts the acquire).
$ErrorActionPreference = 'Stop'
$dir = $PSScriptRoot
if (-not (Test-Path (Join-Path $dir 'aura-bridge.ps1'))) {
    throw "aura-bridge.ps1 not found beside this installer ($dir)"
}

$taskName = 'Aura Bridge'
$existing = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($existing) {
    Stop-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
    # Release any SDK hold left by the previous instance.
    try { Invoke-RestMethod -Uri 'http://127.0.0.1:27339/AuraSDK' -Method Delete -TimeoutSec 10 | Out-Null } catch { }
}

$action = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$dir\aura-bridge.ps1`"" `
    -WorkingDirectory $dir
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Highest
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -StartWhenAvailable -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1) `
    -ExecutionTimeLimit (New-TimeSpan -Seconds 0) -MultipleInstances IgnoreNew

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger `
    -Principal $principal -Settings $settings `
    -Description 'Case LEDs reflect agent availability state from a JSON endpoint (Aura Bridge).' | Out-Null

Start-ScheduledTask -TaskName $taskName
Start-Sleep -Seconds 8
$task = Get-ScheduledTask -TaskName $taskName
$info = Get-ScheduledTaskInfo -TaskName $taskName
Write-Output "task state: $($task.State)"
Write-Output "last run: $($info.LastRunTime) result: $($info.LastTaskResult)"
Write-Output '--- log tail ---'
Get-Content "$dir\aura-bridge.log" -Tail 10 -ErrorAction SilentlyContinue
Write-Output '--- last applied ---'
Get-Content "$dir\last-applied.json" -ErrorAction SilentlyContinue
