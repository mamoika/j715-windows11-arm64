# SPDX-License-Identifier: MIT
<#
.SYNOPSIS
    Installs and verifies the Windows 11 ARM64 / x64-to-ARM64 build toolchain for J715 (Apple M4 / T8132).
.DESCRIPTION
    Supports both native Windows 11 ARM64 and Windows 11 x64 cross-compiling to ARM64.
    Uses winget to install missing components (CMake, Ninja, LLVM/clang-cl, Python 3, Git,
    Visual Studio 2022 Build Tools with ARM64 components, Windows 11 SDK, and WDK).
.PARAMETER CheckOnly
    Verify installed tools without installing anything.
.PARAMETER InstallGpuTools
    Also install Meson, Rust (for speakerguardd reference), and llvm-mingw guidance for GPU user-mode builds.
#>
[CmdletBinding()]
param(
    [switch]$CheckOnly,
    [switch]$InstallGpuTools
)

$ErrorActionPreference = 'Stop'

function Write-Section([string]$Title) {
    Write-Host "`n=== $Title ===" -ForegroundColor Cyan
}

function Test-Command([string]$Name) {
    $null -ne (Get-Command $Name -ErrorAction SilentlyContinue)
}

Write-Section "Host Architecture Detection"
$hostArch = $env:PROCESSOR_ARCHITECTURE
Write-Host "Host OS:           $([System.Environment]::OSVersion.VersionString)"
Write-Host "Host Architecture: $hostArch"
if ($hostArch -eq 'ARM64') {
    Write-Host "Build Mode:        Native Windows 11 ARM64" -ForegroundColor Green
} elseif ($hostArch -eq 'AMD64') {
    Write-Host "Build Mode:        Windows x64 -> ARM64 cross-compilation" -ForegroundColor Green
} else {
    Write-Warning "Unsupported host architecture: $hostArch. Expected ARM64 or AMD64."
}

$packages = @(
    @{ Name = 'Git';       Cmd = 'git';      WingetId = 'Git.Git' },
    @{ Name = 'CMake';     Cmd = 'cmake';    WingetId = 'Kitware.CMake' },
    @{ Name = 'Ninja';     Cmd = 'ninja';    WingetId = 'Ninja-build.Ninja' },
    @{ Name = 'LLVM';      Cmd = 'clang-cl'; WingetId = 'LLVM.LLVM' },
    @{ Name = 'Python 3';  Cmd = 'python';   WingetId = 'Python.Python.3.12' }
)

Write-Section "Checking Core Build Tools"
$missing = @()
foreach ($pkg in $packages) {
    if (Test-Command $pkg.Cmd) {
        $loc = (Get-Command $pkg.Cmd).Source
        Write-Host ("[OK]      {0,-12} -> {1}" -f $pkg.Name, $loc) -ForegroundColor Green
    } else {
        Write-Host ("[MISSING] {0,-12} ({1})" -f $pkg.Name, $pkg.WingetId) -ForegroundColor Yellow
        $missing += $pkg
    }
}

Write-Section "Checking Windows SDK & WDK (10.0.26100.0+)"
$kitsRoot = if ($env:WDK_ROOT) { $env:WDK_ROOT } else { 'C:\Program Files (x86)\Windows Kits\10' }
$wdkOk = $false
if (Test-Path "$kitsRoot\Include") {
    $kmDirs = Get-ChildItem "$kitsRoot\Include\10.0.*" -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path (Join-Path $_.FullName 'km\wdm.h') } |
        Sort-Object Name -Descending
    if ($kmDirs) {
        $ver = $kmDirs[0].Name
        $arm64Lib = Join-Path $kitsRoot "Lib\$ver\km\arm64\ntoskrnl.lib"
        $kmdfLib  = Join-Path $kitsRoot "Lib\wdf\kmdf\arm64\1.33\wdfdriverentry.lib"
        if ((Test-Path $arm64Lib) -and (Test-Path $kmdfLib)) {
            Write-Host "[OK]      Windows WDK $ver (ARM64 km + KMDF 1.33) at $kitsRoot" -ForegroundColor Green
            $wdkOk = $true
        } else {
            Write-Host "[PARTIAL] WDK headers found ($ver), but ARM64 km/KMDF libs missing." -ForegroundColor Yellow
        }
    }
}
if (-not $wdkOk) {
    Write-Host "[MISSING] Windows 11 WDK (10.0.26100.0 ARM64) not found under $kitsRoot" -ForegroundColor Yellow
}

if ($CheckOnly) {
    if ($missing.Count -eq 0 -and $wdkOk) {
        Write-Host "`nAll required driver build dependencies are installed." -ForegroundColor Green
        exit 0
    }
    Write-Host "`nSome dependencies are missing. Re-run without -CheckOnly to install." -ForegroundColor Yellow
    exit 1
}

if (-not (Test-Command 'winget')) {
    throw "winget is not available. Please install App Installer from Microsoft Store or install tools manually (see BUILD.md)."
}

foreach ($pkg in $missing) {
    Write-Section "Installing $($pkg.Name) ($($pkg.WingetId))"
    winget install --id $pkg.WingetId --exact --silent --accept-package-agreements --accept-source-agreements
}

if (-not $wdkOk) {
    Write-Section "Installing Windows 11 SDK & WDK (10.0.26100)"
    winget install --id Microsoft.WindowsSDK.10.0.26100 --exact --silent --accept-package-agreements --accept-source-agreements
    winget install --id Microsoft.WindowsWDK.10.0.26100 --exact --silent --accept-package-agreements --accept-source-agreements
}

if ($InstallGpuTools) {
    Write-Section "Installing Optional GPU / SpeakerGuard Tools"
    if (Test-Command 'python') {
        python -m pip install --upgrade meson mako pyyaml
    }
    if (-not (Test-Command 'cargo')) {
        winget install --id Rustlang.Rustup --exact --silent --accept-package-agreements --accept-source-agreements
    }
}

Write-Host "`nToolchain setup finished. Open a new terminal so updated PATH entries take effect." -ForegroundColor Green
