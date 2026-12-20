# SPDX-License-Identifier: MIT
<#
.SYNOPSIS
    Compiles and runs portable host-side unit & regression tests and safety/license invariant checks.
#>
[CmdletBinding()]
param(
    [string]$BuildDir = ''
)

$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $BuildDir) { $BuildDir = Join-Path $RepoRoot 'build\host-tests' }

Write-Host ">>> Running safety, secret, and license invariant audit..." -ForegroundColor Cyan
python (Join-Path $RepoRoot 'tools\check_invariants.py')
if ($LASTEXITCODE -ne 0) { throw "Invariant audit failed!" }

Write-Host ">>> Configuring portable host C tests..." -ForegroundColor Cyan
cmake -S $RepoRoot -B $BuildDir -G Ninja -DJ715_BUILD_DRIVERS=OFF -DJ715_BUILD_HOST_TESTS=ON
if ($LASTEXITCODE -ne 0) { throw "CMake configure failed!" }

Write-Host ">>> Building portable host C tests..." -ForegroundColor Cyan
cmake --build $BuildDir --parallel
if ($LASTEXITCODE -ne 0) { throw "CMake build failed!" }

Write-Host ">>> Running CTest suite..." -ForegroundColor Cyan
ctest --test-dir $BuildDir --output-on-failure
if ($LASTEXITCODE -ne 0) { throw "CTest suite failed!" }

Write-Host "`n>>> All host unit & regression tests PASSED." -ForegroundColor Green
