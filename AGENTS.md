# AGENTS.md — Developer & AI Coding Agent Guide

This repository contains the complete open-source Windows 11 ARM64 driver suite, CMake/PowerShell/Unix build system, CI pipelines, and upstream patchsets for **MacBook Air 15" M4 (`Mac16,13`, board `J715`, SoC `T8132`)**.

## Quick Commands

### Windows 11 ARM64 or Windows x64 (cross → ARM64)
```powershell
.\scripts\windows\Setup-Toolchain.ps1 -CheckOnly
.\scripts\windows\Build-Drivers.ps1                       # Build all 15 ARM64 drivers
.\scripts\windows\Build-Drivers.ps1 -Driver AppleAopAudio # Build 1 driver independently
.\scripts\windows\Test-HostSuite.ps1                      # Run CTest + invariant audit
.\scripts\windows\Package-Drivers.ps1 -Version dev        # Package INF/SYS/CAT bundles
```

### macOS or Linux (cross → Windows ARM64)
```bash
./scripts/unix/setup-wdk.sh                               # Fetch Microsoft WDK/SDK NuGets into .wdk-cache/
./scripts/unix/build-drivers.sh                           # Cross-build all 15 drivers + verify PE 0xAA64
./scripts/unix/build-drivers.sh AppleAgxWddm              # Cross-build 1 driver independently
cmake --preset host-tests && cmake --build --preset host-tests && ctest --preset host-tests
```

## Non-Negotiable Hardware Safety Invariants

Never disable, bypass, or weaken any of the following (enforced in CI by `tools/check_invariants.py`):
1. **SpeakerGuard v2 (`drivers/AppleAopAudio/`, `drivers/AppleMcaAudio/`)**: `AppleSpeakerSafetyCore.c`, `AppleMcaSgv2Core.c`, and `NTASI_SPKSAFE_OUTPUT_AUTHORISED=1` must remain compiled and active in `AppleAopAudio.sys`. Never add automatic hardware playback to diagnostics.
2. **Fanless CPU Frequency / PMU OCP Caps (`drivers/AppleCpuFreqPep/AppleCpuFreqCore.c`)**: `J715_STATIC_T8132_NO_HVC` caps P-cores at state `14` (`3876 MHz`) and E-cores at state `6` (`2496 MHz`). Removing these causes PMU OCP hard power-offs under combined CPU+GPU load.
3. **Fanless GPU Boost Cap (`drivers/AppleAgxWddm/AppleAgxWddmJ715Unified.inx`)**: Keep `AgxwBoostEffortOverride = 0x8000` (`1056 MHz` default cap).

## Security & Clean-Room Rules

- **Never commit** private keys (`.pfx`, `.pvk`, `.key`), proprietary Apple firmware (`tpmtfw.bin`, `.ftab`, `.trx`, `.im4p`, `.dat`), Microsoft Windows binaries, or hardcoded personal paths.
- **License boundaries**: Keep `GPL-2.0-only` code (Aura, Linux) strictly out of MIT-licensed Windows drivers (`drivers/`, `umd/`). Preserve all existing `SPDX-License-Identifier` headers.

## Key Directories

- `drivers/` — 15 independently buildable ARM64 kernel drivers (see `CMakeLists.txt`).
- `umd/` — `AuroraD3D11Triton` user-mode D3D11 driver.
- `gpu/` — Borealis/Honeykrisp Vulkan, DXVK, vkd3d-proton, and Vulkan-Loader port recipes.
- `patches/` — Upstream J715 patches for `aura`, `mu`, `mesa`, and `glass` (`patches/manifest.json`).
- `tools/` — `generate_inf.py`, `check_invariants.py`, and `tools/diagnostics/` (telemetry decoders + `Read-J715Spectrum.ps1`).
- `docs/` — Technical bring-up analyses (`j715-gpu-g16g-dcp-bringup.md`, `j715-audio-and-speakerguard-analysis.md`, `j715-m4-winpe-bringup.md`, `j715-hardware-and-bringup.md`).
