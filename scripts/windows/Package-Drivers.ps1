# SPDX-License-Identifier: MIT
<#
.SYNOPSIS
    Packages compiled J715 ARM64 drivers into versioned INF/SYS/CAT bundles with optional safe test-signing.
.DESCRIPTION
    Collects .sys, .inf, and .pdb files from the CMake build output into packages/<Version>/<Driver>/,
    generates .cat catalogs via Inf2Cat (if WDK is present), optionally test-signs .sys and .cat
    files using signtool.exe with a user-provided or ephemeral local test certificate (never committed),
    and writes SHA256SUMS.txt + package-manifest.json.
.PARAMETER BuildDir
    CMake driver build directory (default: build\arm64-clang-cl).
.PARAMETER OutDir
    Output packaging directory (default: packages).
.PARAMETER Version
    Semantic release version tag (default: 0.9.17-j715).
.PARAMETER Driver
    Optional subset of driver names to package.
.PARAMETER TestSign
    Test-sign .sys and .cat files using -CertThumbprint, -CertPfx, or an auto-created local
    ephemeral self-signed certificate in Cert:\CurrentUser\My.
.PARAMETER CertThumbprint
    SHA-1 thumbprint of an existing code-signing certificate in Cert:\CurrentUser\My.
.PARAMETER CertPfx
    Path to a local .pfx file (outside the git repo). Password read from $env:J715_CERT_PASSWORD.
#>
[CmdletBinding()]
param(
    [string]$BuildDir = '',
    [string]$OutDir = '',
    [string]$Version = '0.9.17-j715',
    [string[]]$Driver = @(),
    [switch]$TestSign,
    [string]$CertThumbprint = '',
    [string]$CertPfx = ''
)

$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $BuildDir) { $BuildDir = Join-Path $RepoRoot 'build\arm64-clang-cl' }
if (-not $OutDir)   { $OutDir   = Join-Path $RepoRoot "packages\$Version" }

$driversRoot = Join-Path $BuildDir 'drivers'
if (-not (Test-Path $driversRoot)) {
    throw "Build directory not found: $driversRoot. Run Build-Drivers.ps1 first."
}

function Find-WdkTool([string]$ToolName) {
    $cmd = Get-Command $ToolName -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $kits = if ($env:WDK_ROOT) { $env:WDK_ROOT } else { 'C:\Program Files (x86)\Windows Kits\10' }
    $candidates = Get-ChildItem (Join-Path $kits 'bin') -Recurse -Filter $ToolName -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending
    if ($candidates) { return $candidates[0].FullName }
    return $null
}

$inf2cat  = Find-WdkTool 'Inf2Cat.exe'
$signtool = Find-WdkTool 'signtool.exe'

if ($TestSign -and -not $signtool) {
    throw "TestSign requested, but signtool.exe was not found in PATH or Windows Kits."
}

# Create or locate local ephemeral test certificate if -TestSign was requested without explicit cert
if ($TestSign -and -not $CertThumbprint -and -not $CertPfx) {
    $subject = 'CN=J715 Windows ARM64 Local Test Signing'
    $existing = Get-ChildItem Cert:\CurrentUser\My | Where-Object { $_.Subject -eq $subject } | Select-Object -First 1
    if (-not $existing) {
        Write-Host ">>> Creating local test-signing certificate in Cert:\CurrentUser\My..." -ForegroundColor Yellow
        $existing = New-SelfSignedCertificate `
            -Type CodeSigningCert `
            -Subject $subject `
            -CertStoreLocation 'Cert:\CurrentUser\My' `
            -HashAlgorithm SHA256 `
            -KeyLength 2048 `
            -NotAfter (Get-Date).AddYears(2)
    }
    $CertThumbprint = $existing.Thumbprint
    Write-Host ">>> Using local test cert thumbprint: $CertThumbprint" -ForegroundColor Green
}

function Invoke-SignFile([string]$Path) {
    if (-not $TestSign) { return }
    if ($CertPfx) {
        $signArgs = @('sign', '/v', '/fd', 'SHA256', '/f', $CertPfx)
        if ($env:J715_CERT_PASSWORD) { $signArgs += @('/p', $env:J715_CERT_PASSWORD) }
        $signArgs += $Path
        & $signtool @signArgs
    } else {
        & $signtool sign /v /fd SHA256 /s My /sha1 $CertThumbprint $Path
    }
    if ($LASTEXITCODE -ne 0) { throw "signtool failed for $Path" }
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$driverDirs = Get-ChildItem $driversRoot -Directory
if ($Driver.Count -gt 0) {
    $driverDirs = $driverDirs | Where-Object { $Driver -contains $_.Name }
}

$manifest = @{
    version   = $Version
    arch      = 'ARM64'
    signed    = [bool]$TestSign
    generated = (Get-Date).ToUniversalTime().ToString('o')
    drivers   = @()
}

foreach ($d in $driverDirs) {
    $pkgDir = Join-Path $OutDir $d.Name
    New-Item -ItemType Directory -Force -Path $pkgDir | Out-Null

    $sysFiles = @(Get-ChildItem $d.FullName -Filter '*.sys')
    $infFiles = @(Get-ChildItem $d.FullName -Filter '*.inf')
    $pdbFiles = @(Get-ChildItem $d.FullName -Filter '*.pdb')

    foreach ($f in ($sysFiles + $infFiles)) {
        Copy-Item $f.FullName $pkgDir -Force
    }
    if ($pdbFiles) {
        $symDir = Join-Path $OutDir "_symbols\$($d.Name)"
        New-Item -ItemType Directory -Force -Path $symDir | Out-Null
        foreach ($p in $pdbFiles) { Copy-Item $p.FullName $symDir -Force }
    }

    # Sign .sys before catalog generation
    foreach ($s in (Get-ChildItem $pkgDir -Filter '*.sys')) {
        Invoke-SignFile $s.FullName
    }

    # Generate .cat if Inf2Cat is available and an INF exists
    if ($inf2cat -and $infFiles.Count -gt 0) {
        Write-Host ">>> Generating CAT catalog for $($d.Name)..." -ForegroundColor Cyan
        & $inf2cat "/driver:$pkgDir" /os:10_VB_ARM64 /uselocaltime
        if ($LASTEXITCODE -eq 0) {
            foreach ($c in (Get-ChildItem $pkgDir -Filter '*.cat')) {
                Invoke-SignFile $c.FullName
            }
        } else {
            Write-Warning "Inf2Cat returned $LASTEXITCODE for $($d.Name); continuing without .cat."
        }
    }

    # Write per-driver SHA256SUMS.txt
    $hashes = Get-ChildItem $pkgDir -File | Sort-Object Name | ForEach-Object {
        $h = (Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        "$h  $($_.Name)"
    }
    $hashes | Set-Content (Join-Path $pkgDir 'SHA256SUMS.txt') -Encoding Ascii

    $manifest.drivers += @{
        name  = $d.Name
        files = @(Get-ChildItem $pkgDir -File | ForEach-Object { $_.Name })
    }
}

$manifest | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $OutDir 'package-manifest.json') -Encoding UTF8
Write-Host "`n>>> Driver packages ready at: $OutDir" -ForegroundColor Green
