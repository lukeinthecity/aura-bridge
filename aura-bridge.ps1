# Aura Bridge - ASUS Aura case LEDs reflect agent availability state.
#
# An agent-facing developer utility: poll a small JSON state endpoint and
# drive motherboard / LED-strip lighting from the states it reports, so a
# glance at the case tells the truth about what your agents are doing.
#
# State vocabulary (default colors, all configurable):
#   available = sage green, working = blue, waiting-next-step = amber,
#   limit-until = red, asleep = deep violet, unknown = grey.
# Brightness: a configured "presence" seat can dim the case (asleep = 15%,
# awake = full); with no presence posting, quiet hours dim to 25%.
# The bridge only reflects posted state; it never invents state.
#
# Configuration: aura-bridge.config.json beside this script (see
# aura-bridge.config.example.json). No configuration file = defaults below,
# which point at a state endpoint on localhost.

$ErrorActionPreference = 'Continue'

# --- Defaults (overridden by aura-bridge.config.json) -----------------------
$Config = @{
    stateUrl            = 'http://127.0.0.1:8110/state.json'
    auraBase            = 'http://127.0.0.1:27339/AuraSDK'
    pollSeconds         = 20
    refreshSeconds      = 60   # sole-writer re-assert; see README Lessons
    stripSeat           = 'agent-1'        # seat shown on LED strip / fans
    motherboardSeat     = 'agent-2'        # seat shown on motherboard LEDs
    stripDevicePattern  = 'Strip'          # device-name regex for the strip
    presenceSeat        = 'human'          # optional; '' disables presence dimming
    quietHoursStart     = '22:30'
    quietHoursEnd       = '07:30'
    quietScale          = 0.25
    asleepScale         = 0.15
    colors              = @{
        'available'         = '#84A98C'
        'working'           = '#2E6FDB'
        'waiting-next-step' = '#E8A33D'
        'limit-until'       = '#C0392B'
        'asleep'            = '#3B2E5A'
        'unknown'           = '#666666'
    }
}

$ConfigPath = Join-Path $PSScriptRoot 'aura-bridge.config.json'
if (Test-Path $ConfigPath) {
    try {
        $fileConfig = Get-Content $ConfigPath -Raw | ConvertFrom-Json
        foreach ($prop in $fileConfig.PSObject.Properties) {
            if ($prop.Name -eq 'colors') {
                foreach ($c in $prop.Value.PSObject.Properties) {
                    $Config.colors[$c.Name] = $c.Value
                }
            } else {
                $Config[$prop.Name] = $prop.Value
            }
        }
    } catch {
        Write-Warning "could not parse $ConfigPath ($($_.Exception.Message)); using defaults"
    }
}

$LogPath   = Join-Path $PSScriptRoot 'aura-bridge.log'
$StatePath = Join-Path $PSScriptRoot 'last-applied.json'

function Write-Log([string]$msg) {
    $line = "{0} {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
    try {
        if ((Test-Path $LogPath) -and (Get-Item $LogPath).Length -gt 1MB) {
            Get-Content $LogPath -Tail 200 | Set-Content "$LogPath.tmp"
            Move-Item "$LogPath.tmp" $LogPath -Force
        }
        Add-Content -Path $LogPath -Value $line -Encoding utf8
    } catch { }
}

function ConvertTo-Minutes([string]$hhmm) {
    $parts = $hhmm -split ':'
    return ([int]$parts[0] * 60) + [int]$parts[1]
}

function Get-QuietScale {
    $now = Get-Date
    $mins = $now.Hour * 60 + $now.Minute
    $start = ConvertTo-Minutes $Config.quietHoursStart
    $end   = ConvertTo-Minutes $Config.quietHoursEnd
    $inQuiet = if ($start -gt $end) {
        ($mins -ge $start -or $mins -lt $end)
    } else {
        ($mins -ge $start -and $mins -lt $end)
    }
    if ($inQuiet) { return [double]$Config.quietScale }
    return 1.0
}

function Get-Scale([hashtable]$seatStates) {
    # A posted presence state is more specific than the clock: asleep dims
    # deeper than quiet hours; awake restores full brightness.
    if ($Config.presenceSeat) {
        switch ($seatStates[$Config.presenceSeat]) {
            'asleep' { return [double]$Config.asleepScale }
            { $_ -in @('available','working','waiting-next-step') } { return 1.0 }
        }
    }
    return Get-QuietScale
}

function ConvertTo-AuraColor([string]$state, [double]$scale) {
    $hex = $Config.colors[$state]
    if (-not $hex) { $hex = $Config.colors['unknown'] }
    $hex = $hex.TrimStart('#')
    $r = [int][Math]::Round([Convert]::ToInt32($hex.Substring(0,2),16) * $scale)
    $g = [int][Math]::Round([Convert]::ToInt32($hex.Substring(2,2),16) * $scale)
    $b = [int][Math]::Round([Convert]::ToInt32($hex.Substring(4,2),16) * $scale)
    return ($r -shl 16) -bor ($g -shl 8) -bor $b
}

# Single instance
$mutex = New-Object System.Threading.Mutex($false, 'Global\AuraBridge')
if (-not $mutex.WaitOne(0)) {
    Write-Log 'another instance already running; exiting'
    exit 0
}

$acquired = $false
$deviceNames = @()
$lastSignature = ''
$lastApply = [DateTime]::MinValue
$failStreak = 0

function Invoke-Acquire {
    $script:acquired = $false
    $acq = Invoke-RestMethod -Uri $Config.auraBase -Method Post -ContentType 'application/json' `
        -Body '{"category":"SDK"}' -TimeoutSec 10
    if ("$($acq.result)" -eq '13') {
        # Stale hold from a previous instance that never released.
        # Release and re-acquire once.
        Write-Log 'acquire result 13 (stale hold); releasing and retrying'
        try { Invoke-RestMethod -Uri $Config.auraBase -Method Delete -TimeoutSec 10 | Out-Null } catch { }
        Start-Sleep -Seconds 2
        $acq = Invoke-RestMethod -Uri $Config.auraBase -Method Post -ContentType 'application/json' `
            -Body '{"category":"SDK"}' -TimeoutSec 10
    }
    if ("$($acq.result)" -ne '0') { throw "acquire result $($acq.result)" }
    $script:acquired = $true
    $devices = Invoke-RestMethod -Uri "$($Config.auraBase)/AuraDevice" -Method Get -TimeoutSec 10
    $script:deviceNames = @($devices.PSObject.Properties.Name | Where-Object { $_ -ne 'result' })
    if ($script:deviceNames.Count -eq 0) { throw 'no Aura devices returned' }
    Write-Log "acquired; devices: $($script:deviceNames -join ', ')"
}

function Invoke-Apply([hashtable]$seatStates, [double]$scale) {
    $data = @($deviceNames | ForEach-Object {
        $seat = if ($_ -match $Config.stripDevicePattern) { $Config.stripSeat } else { $Config.motherboardSeat }
        $state = $seatStates[$seat]
        if (-not $state) { $state = 'unknown' }
        @{ device = $_; range = 'all'; color = "$(ConvertTo-AuraColor $state $scale)"; apply = 'true' }
    })
    $body = @{ data = $data } | ConvertTo-Json -Depth 5
    $put = Invoke-RestMethod -Uri "$($Config.auraBase)/AuraDevice" -Method Put `
        -ContentType 'application/json' -Body $body -TimeoutSec 10
    if ("$($put.result)" -ne '0') { throw "PUT result $($put.result)" }
    $script:lastApply = Get-Date
    $record = @{
        at = (Get-Date -Format 'yyyy-MM-ddTHH:mm:ss')
        scale = $scale
        seats = $seatStates
        devices = $data
    }
    $record | ConvertTo-Json -Depth 5 | Set-Content $StatePath -Encoding utf8
    Write-Log "applied scale=$scale strip[$($Config.stripSeat)]=$($seatStates[$Config.stripSeat]) motherboard[$($Config.motherboardSeat)]=$($seatStates[$Config.motherboardSeat]) presence[$($Config.presenceSeat)]=$($seatStates[$Config.presenceSeat])"
}

Write-Log 'aura bridge starting'
try {
    while ($true) {
        try {
            if (-not $acquired) { Invoke-Acquire; $lastSignature = '' }

            $party = Invoke-RestMethod -Uri $Config.stateUrl -Method Get -TimeoutSec 8
            $seatStates = @{}
            foreach ($s in $party.seats) { $seatStates[$s.id] = $s.state }
            $scale = Get-Scale $seatStates
            $signature = "$($seatStates[$Config.stripSeat])|$($seatStates[$Config.motherboardSeat])|$($seatStates[$Config.presenceSeat])|$scale"
            $stale = ((Get-Date) - $lastApply).TotalSeconds -ge $Config.refreshSeconds

            if ($signature -ne $lastSignature -or $stale) {
                Invoke-Apply $seatStates $scale
                $lastSignature = $signature
            }
            if ($failStreak -gt 0) { Write-Log "recovered after $failStreak failed polls" }
            $failStreak = 0
        } catch {
            $failStreak++
            # Log first failure and every 30th (~10 min at 20 s polls);
            # keep last color meanwhile.
            if ($failStreak -eq 1 -or ($failStreak % 30) -eq 0) {
                Write-Log "poll/apply failed (streak $failStreak): $($_.Exception.Message)"
            }
            # Aura-side failure: force re-acquire next loop.
            if ($_.Exception.Message -match 'acquire|PUT|no Aura') { $acquired = $false }
        }
        Start-Sleep -Seconds $Config.pollSeconds
    }
} finally {
    if ($acquired) {
        try {
            $rel = Invoke-RestMethod -Uri $Config.auraBase -Method Delete -TimeoutSec 10
            Write-Log "released on exit: result $($rel.result)"
        } catch {
            Write-Log "release on exit failed: $($_.Exception.Message)"
        }
    }
    $mutex.ReleaseMutex()
}
