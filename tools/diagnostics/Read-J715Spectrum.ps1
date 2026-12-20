# SPDX-License-Identifier: MIT
<#
.SYNOPSIS
    Passive telemetry reader for J715SpeakerSpectrumV1 (6-speaker TDM + V/I sense).
.DESCRIPTION
    Read-only diagnostic helper: performs NO audio playback and NO registry writes.
    Samples the 384-byte J715SpeakerSpectrumV1 binary telemetry block published by
    AppleAopAudio.sys for J715 (LW1, RW1, LT, RT, LW2, RW2) at 500/2000/4000/8000 Hz
    and exports timestamped TX and V/I sense peaks to CSV.
.PARAMETER Seconds
    Capture duration in seconds (1..120, default: 15).
.PARAMETER Path
    Output CSV file path (default: Desktop\J715-<timestamp>.csv).
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 120)]
    [int]$Seconds = 15,
    [string]$Path = (Join-Path ([Environment]::GetFolderPath('Desktop')) ("J715-{0}.csv" -f (Get-Date -Format 'yyyyMMdd-HHmmss')))
)

$ErrorActionPreference = 'Stop'
$key = 'HKLM:\SYSTEM\CurrentControlSet\Enum\ACPI\AURA8157\0\Device Parameters'

function Read-Spectrum {
    $b = Get-ItemPropertyValue -LiteralPath $key -Name J715SpeakerSpectrumV1
    if ($b.Length -ne 384 -or [BitConverter]::ToUInt32($b, 0) -ne 1 -or [BitConverter]::ToUInt32($b, 4) -ne 384) {
        throw 'Unknown J715SpeakerSpectrumV1 binary format.'
    }
    return ,$b
}

function U32([int]$offset) { [BitConverter]::ToUInt32($b, $offset) }

$names  = 'LW1', 'RW1', 'LT', 'RT', 'LW2', 'RW2'
$hz     = 500, 2000, 4000, 8000
$b      = Read-Spectrum
$last   = U32 8
$prevTX = [BitConverter]::ToUInt64($b, 32)
$prevRX = [BitConverter]::ToUInt64($b, 40)
$rows   = [Collections.Generic.List[object]]::new()
$paired = 0
$timer  = [Diagnostics.Stopwatch]::StartNew()

while ($timer.Elapsed.TotalSeconds -lt $Seconds) {
    Start-Sleep -Milliseconds 150
    $b   = Read-Spectrum
    $seq = U32 8
    if ($seq -eq $last) { continue }
    $last   = $seq
    $tx     = [BitConverter]::ToUInt64($b, 32)
    $rx     = [BitConverter]::ToUInt64($b, 40)
    $active = ((U32 24) -eq 1 -and (U32 28) -eq 1 -and (U32 20) -eq 63)
    $haveTX = $active -and $tx -gt 0 -and $tx -ne $prevTX
    $haveRX = $active -and $rx -gt 0 -and $rx -ne $prevRX
    if ($haveTX -and $haveRX) { $paired++ }
    $prevTX = $tx
    $prevRX = $rx

    for ($i = 0; $i -lt 6; $i++) {
        $r  = 48 + 8 * $i
        $ok = ((U32 20) -band (1 -shl $i)) -ne 0
        for ($j = 0; $j -lt 4; $j++) {
            $rows.Add([pscustomobject]@{
                seq          = $seq
                profile      = (U32 12)
                speakerID    = (U32 16)
                slot         = $i
                speaker      = $names[$i]
                verified     = $ok
                active       = $active
                address      = ('0x{0:X2}' -f $b[$r])
                gainRaw      = (($b[$r + 1] -band 62) -shr 1)
                cfg2         = $b[$r + 2]
                cfg3         = $b[$r + 3]
                cfg5         = $b[$r + 4]
                cfg6         = $b[$r + 5]
                dc0          = $b[$r + 6]
                dc1          = $b[$r + 7]
                hz           = $hz[$j]
                txStamp100ns = $tx
                rxStamp100ns = $rx
                txPeak       = if ($haveTX) { U32 (96 + 16 * $i + 4 * $j) }
                vPeak        = if ($haveRX) { U32 (192 + 32 * $i + 4 * $j) }
                iPeak        = if ($haveRX) { U32 (208 + 32 * $i + 4 * $j) }
            })
        }
    }
}

if ($rows.Count -eq 0) {
    throw 'No new J715SpeakerSpectrumV1 reports captured. Check driver version and device state.'
}

$rows | Export-Csv -NoTypeInformation -Encoding UTF8 -LiteralPath $Path -NoClobber
Write-Host "Captured paired TX+RX windows: $paired. Saved CSV: $Path"
if (-not $paired) {
    Write-Warning 'No paired TX+RX playback window captured. Do not evaluate frequency response from idle data.'
}
