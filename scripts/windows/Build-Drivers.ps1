# SPDX-License-Identifier: MIT
<#
.SYNOPSIS
    Builds all J715 Windows 11 ARM64 kernel drivers or any single driver independently.
.DESCRIPTION
    Works on native Windows 11 ARM64 and Windows x64 (cross-compiling to ARM64).
    Supports both clang-cl + lld-link (recommended) and Visual Studio MSVC (cl + link).
.PARAMETER Driver
    Optional driver target name(s) to build independently (e.g. AppleAopAudio, AppleAgxWddm,
    AppleCpuFreqPep, AppleMtpHid, AppleBcmWifi, AppleBcmBluetooth, AppleSmcBattery, etc.).
    If omitted, builds all 15 J715 ARM64 drivers.
.PARAMETER Toolchain
    Compiler toolchain: 'clang-cl' (default) or 'msvc'.
.PARAMETER WdkRoot
    Optional override for Windows Kits\10 root directory.
.PARAMETER SdkRoot
    Optional override for Windows SDK root directory (defaults to WdkRoot).
.PARAMETER BuildDir
    Output CMake build directory.
.PARAMETER Clean
    Remove BuildDir before configuring.
#>
[CmdletBinding()]
param(
    [string[]]$Driver = @(),
    [ValidateSet('clang-cl', 'msvc')]
    [string]$Toolchain = 'clang-cl',
    [string]$WdkRoot = $env:WDK_ROOT,
    [string]$SdkRoot = $env:SDK_ROOT,
    [string]$BuildDir = '',
    [switch]$Clean
)

$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

if (-not $BuildDir) {
    $BuildDir = Join-Path $RepoRoot "build\arm64-$Toolchain"
}
if ($Clean -and (Test-Path $BuildDir)) {
    Remove-Item -Recurse -Force $BuildDir
}

# Ensure LLVM bin is on PATH when using clang-cl on Windows
if ($Toolchain -eq 'clang-cl') {
    $llvmBin = 'C:\Program Files\LLVM\bin'
    if ((Test-Path $llvmBin) -and ($env:PATH -notlike "*$llvmBin*")) {
        $env:PATH = "$llvmBin;$env:PATH"
    }
}

$toolchainFile = Join-Path $RepoRoot "cmake\toolchains\windows-arm64-$Toolchain.cmake"
$cmakeArgs = @(
    '-S', $RepoRoot,
    '-B', $BuildDir,
    '-G', 'Ninja',
    "-DCMAKE_TOOLCHAIN_FILE=$toolchainFile",
    '-DCMAKE_BUILD_TYPE=Release',
    '-DJ715_BUILD_DRIVERS=ON',
    '-DJ715_BUILD_HOST_TESTS=OFF',
    '-DJ715_STATIC_T8132_NO_HVC=ON',
    '-DJ715_T8132_AUDIO=ON'
)

if ($WdkRoot) { $cmakeArgs += "-DWDK_ROOT=$WdkRoot" }
if ($SdkRoot) { $cmakeArgs += "-DSDK_ROOT=$SdkRoot" }

Write-Host ">>> Configuring J715 ARM64 driver build ($Toolchain)..." -ForegroundColor Cyan
& cmake @cmakeArgs
if ($LASTEXITCODE -ne 0) { throw "CMake configure failed ($LASTEXITCODE)." }

$buildArgs = @('--build', $BuildDir, '--parallel')
if ($Driver.Count -gt 0) {
    $buildArgs += '--target'
    $buildArgs += $Driver
    Write-Host ">>> Building selected driver(s): $($Driver -join ', ')" -ForegroundColor Cyan
} else {
    Write-Host ">>> Building all J715 ARM64 drivers..." -ForegroundColor Cyan
}

& cmake @buildArgs
if ($LASTEXITCODE -ne 0) { throw "CMake build failed ($LASTEXITCODE)." }

Write-Host "`n>>> Built ARM64 driver artifacts:" -ForegroundColor Green
Get-ChildItem (Join-Path $BuildDir 'drivers') -Recurse -Include *.sys, *.inf |
    Sort-Object FullName |
    ForEach-Object {
        Write-Host ("  {0,-60} {1,10:N0} bytes" -f $_.FullName.Substring($BuildDir.Length + 1), $_.Length)
    }
