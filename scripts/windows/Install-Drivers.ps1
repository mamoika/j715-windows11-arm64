# SPDX-License-Identifier: MIT
<#
.SYNOPSIS
    Safely installs packaged J715 ARM64 drivers on Windows 11 ARM64 using pnputil.
.DESCRIPTION
    Does NOT overwrite the bootloader, does NOT disable SpeakerGuard or thermal protection,
    and does NOT modify BCD unless -EnableTestSigning is explicitly passed by the user.
.PARAMETER PackageDir
    Directory containing packaged driver folders (e.g. packages\0.9.17-j715).
.PARAMETER Driver
    Optional list of specific driver names to install. If omitted, installs all INF packages in PackageDir.
.PARAMETER EnableTestSigning
    Explicitly opt in to running `bcdedit /set testsigning on` (reboot required).
.PARAMETER DryRun
    Show which INF packages would be installed without invoking pnputil.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$PackageDir,
    [string[]]$Driver = @(),
    [switch]$EnableTestSigning,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path $PackageDir)) {
    throw "Package directory not found: $PackageDir"
}

if ($EnableTestSigning -and -not $DryRun) {
    Write-Host ">>> Enabling Windows Test Signing (bcdedit /set testsigning on)..." -ForegroundColor Yellow
    bcdedit /set testsigning on
    Write-Host ">>> Reboot required for Test Signing to take effect before unsigned/test-signed drivers load." -ForegroundColor Yellow
}

$infs = Get-ChildItem $PackageDir -Recurse -Filter '*.inf'
if ($Driver.Count -gt 0) {
    $infs = $infs | Where-Object { $Driver -contains $_.Directory.Name }
}

if ($infs.Count -eq 0) {
    throw "No .inf files found under $PackageDir"
}

foreach ($inf in $infs) {
    if ($DryRun) {
        Write-Host "[DRY-RUN] pnputil /add-driver `"$($inf.FullName)`" /install"
    } else {
        Write-Host ">>> Installing $($inf.Directory.Name)\$($inf.Name)..." -ForegroundColor Cyan
        pnputil /add-driver $inf.FullName /install
        if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne 259 -and $LASTEXITCODE -ne 3010) {
            Write-Warning "pnputil exited with code $LASTEXITCODE for $($inf.Name)"
        }
    }
}

Write-Host "`n>>> Driver installation complete. Reboot if prompted (exit code 3010)." -ForegroundColor Green
