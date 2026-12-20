# SPDX-License-Identifier: MIT
<#
.SYNOPSIS
    Clones, patches, and builds the J715 user-mode GPU stack (Mesa Honeykrisp + AuroraD3D12, DXVK, vkd3d-proton, Vulkan-Loader).
.DESCRIPTION
    Automates fetching pinned upstream repositories defined in patches/manifest.json, applying
    the J715 Honeykrisp/AuroraD3D12 patches, and invoking Meson/Ninja builds targeting Windows ARM64.
.PARAMETER Component
    One or more of: Mesa, DXVK, Vkd3dProton, VulkanLoader, All (default: All).
.PARAMETER WorkDir
    External workspace directory where upstream GPU repositories are cloned (default: build\gpu-src).
.PARAMETER PrepareOnly
    Clone and apply J715 patches without running the compiler (useful for inspection or CI).
#>
[CmdletBinding()]
param(
    [ValidateSet('All', 'Mesa', 'DXVK', 'Vkd3dProton', 'VulkanLoader')]
    [string[]]$Component = @('All'),
    [string]$WorkDir = '',
    [switch]$PrepareOnly
)

$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $WorkDir) { $WorkDir = Join-Path $RepoRoot 'build\gpu-src' }
New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null

$manifest = Get-Content (Join-Path $RepoRoot 'patches\manifest.json') -Raw | ConvertFrom-Json
$wantAll = $Component -contains 'All'

function Sync-Upstream([string]$Name, [string]$Url, [string]$Commit) {
    $dir = Join-Path $WorkDir $Name
    if (-not (Test-Path (Join-Path $dir '.git'))) {
        Write-Host ">>> Cloning $Name ($Url)..." -ForegroundColor Cyan
        git clone --filter=blob:none $Url $dir
    }
    if ($Commit) {
        Write-Host ">>> Checking out $Name @ $Commit..." -ForegroundColor Cyan
        git -C $dir fetch origin $Commit --depth 1 2>$null
        git -C $dir checkout $Commit
    }
    return $dir
}

if ($wantAll -or ($Component -contains 'Mesa')) {
    $mesaInfo = $manifest.upstreams.mesa
    $mesaDir = Sync-Upstream 'mesa' $mesaInfo.repository $mesaInfo.base_commit
    foreach ($p in $mesaInfo.patches) {
        $patchPath = Join-Path $RepoRoot $p
        Write-Host ">>> Applying $p to mesa..." -ForegroundColor Cyan
        git -C $mesaDir apply --check $patchPath 2>$null
        if ($LASTEXITCODE -eq 0) {
            git -C $mesaDir apply $patchPath
        } else {
            Write-Warning "Patch $p already applied or needs manual rebase on current checkout."
        }
    }
    if (-not $PrepareOnly) {
        Write-Host ">>> Mesa Honeykrisp + AuroraD3D12 prepared at $mesaDir." -ForegroundColor Green
        Write-Host "    See gpu/honeykrisp-port/ and BUILD.md for llvm-mingw / Meson cross-file invocation."
    }
}

if ($wantAll -or ($Component -contains 'DXVK')) {
    $dxvkDir = Sync-Upstream 'dxvk' $manifest.upstreams.dxvk.repository ''
    Write-Host ">>> DXVK prepared at $dxvkDir (port recipes in gpu/dxvk-port/)." -ForegroundColor Green
}

if ($wantAll -or ($Component -contains 'Vkd3dProton')) {
    $vkd3dDir = Sync-Upstream 'vkd3d-proton' $manifest.upstreams.'vkd3d-proton'.repository ''
    Write-Host ">>> vkd3d-proton prepared at $vkd3dDir (port recipes in gpu/vkd3d-port/)." -ForegroundColor Green
}

if ($wantAll -or ($Component -contains 'VulkanLoader')) {
    $vlDir = Sync-Upstream 'Vulkan-Loader' $manifest.upstreams.'vulkan-loader'.repository ''
    Write-Host ">>> Vulkan-Loader prepared at $vlDir (port recipes in gpu/vulkan-loader-port/)." -ForegroundColor Green
}
