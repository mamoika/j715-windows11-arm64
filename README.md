# Windows 11 ARM64 on Apple Silicon M4 (`J715` / `T8132`)

An open-source, Windows-buildable driver suite, patchset, and CI/packaging framework for running **native Windows 11 Pro ARM64** on the **15-inch MacBook Air M4 (`Mac16,13`, board `J715`, SoC `T8132`, 10-core CPU, 10-core Apple M4 `G16G` GPU)**.

This repository is engineered so that developers and AI coding agents can **build, test, and package every Windows ARM64 kernel driver directly on Windows 11 ARM64 or Windows x64** using CMake, Ninja, Clang (`clang-cl` + `lld-link`) or Visual Studio MSVC, and the official Windows 11 WDK — without requiring macOS or hardcoded local paths.

> **New here? Want to install Windows 11 ARM64 on your MacBook Air 15" M4?**
> Follow the step-by-step [**Beginner's Installation Guide (`INSTALL.md`)**](INSTALL.md) using the prebuilt open-source files from [**Releases (`v2.0.0-j715-drivers`)**](https://github.com/mamoika/j715-windows11-arm64/releases/tag/v2.0.0-j715-drivers).

> **Hardware-Verified Baseline**: Full hardware-accelerated Windows 11 Pro ARM64 Desktop (`26300`) on physical `Mac16,13` (`J715` / `T8132`) — 10-core SMP (`~3.9 GHz`), `Apple M4 G16G` WDDM 2.4 (`Direct3D 12`, `Direct3D 11.1`, `Vulkan 1.4.370`), Direct DCP `2880×1864 @ 60 Hz` with backlight control, built-in keyboard + Force Touch trackpad, BCM4388 Wi-Fi, battery/SMC/backlight drivers, and in-kernel SpeakerGuard v2 audio bring-up.

---

## Subsystem Status Matrix

| Subsystem | Component / Driver | Build on Windows (ARM64 & x64→ARM64) | Status on Physical J715 (M4) |
|---|---|---|---|
| **Bootloader / EL2 Hypervisor** | Aura (`patches/aura/`) | Via WSL2 / Linux / macOS (see [`BUILD.md`](BUILD.md#components-not-natively-buildable-on-windows)) | Hardware-Verified (Zero-Recovery Stage-1/Stage-2, 10 GiB RAM) |
| **UEFI & ACPI** | Project Mu (`patches/mu/`) | Partial (Stuart/EDK2; packaging via WSL2) | Hardware-Verified (`MACBOOKAIR15M4_EFI.fd`, MADT, `MTP0`, `AHC0`, `KBL0`, `SMCG`, `BAT0`) |
| **AGX GPU & WDDM Display** | `AppleAgxWddm` (`drivers/AppleAgxWddm/`, `AppleDisplay/`, `AppleDcp/`) | **Native CMake + PS1** | Hardware-Verified (`0.9.17.0`, WDDM 2.4, Direct DCP `2880×1864@60Hz`, safe `1056 MHz` fanless cap) |
| **Direct3D 11 / 12, Vulkan, DXVK** | `umd/` (`AuroraD3D11Triton`), `patches/mesa/` (`AuroraD3D12`, `vulkan_asahi`), `gpu/` (`dxvk-port`, `vkd3d-port`, `vulkan-loader-port`) | **Supported** (`Build-GpuStack.ps1` + Meson/llvm-mingw) | Hardware-Verified (DDI 12, D3D11.1, Vulkan `1.4.370`, 0 TDRs) |
| **Audio & SpeakerGuard v2** | `AppleAopAudio` + `AppleSpeakerSafetyCore` + `AppleMcaSgv2Core` | **Native CMake + PS1** | Active bring-up (`J715_T8132_AUDIO=1`, board `0x2E`, in-kernel SpeakerGuard v2 enforced) |
| **Keyboard & Trackpad** | `AppleMtpHid` (`ACPI\NTAS0050`) | **Native CMake + PS1** | Hardware-Verified (`KeQueryInterruptTimePrecise`, Force Touch cursor + typing) |
| **Wi-Fi (`BCM4388`)** | `AppleBcmWifi` + `ApplePcie` + `AppleDart` | **Native CMake + PS1** | Hardware-Verified (WiFiCx 1.2 / NetAdapterCx 2.5, scanning & connecting) |
| **Bluetooth (`BCM4388`)** | `AppleBcmBluetooth` | **Native CMake + PS1** | Compiles cleanly; runtime bring-up in progress |
| **CPU Frequency & Thermal/OCP** | `AppleCpuFreqPep` (`J715_STATIC_T8132_NO_HVC=1`) | **Native CMake + PS1** | Hardware-Verified (10-core DVFS, safe fanless caps: `3876 MHz` P-core / `2496 MHz` E-core) |
| **Battery, SMC, Sensors & Sleep** | `AppleSmc`, `AppleSmcGpio`, `AppleSmcBattery`, `AppleSmcSensors`, `AppleSmcButtons`, `AppleLidAngle`, `AuroraPlatformPower` | **Native CMake + PS1** | Compiled & packaged (`SMCG`, `BAT0`, lid/clamshell & Modern Standby S0ix policy) |
| **Keyboard Backlight** | `AppleKbdBacklight` (`FPWM1` / `KBL0`) | **Native CMake + PS1** | Compiled & packaged (HID LampArray) |
| **Diagnostics & Tests** | `tools/diagnostics/`, `tools/check_invariants.py`, CTest host suite | **Native Windows / Linux / macOS** | Automated in GitHub Actions |

---

## Quick Start (Windows 11 ARM64 or Windows x64)

```powershell
# 1. Install/verify toolchain (CMake, Ninja, LLVM clang-cl, Python 3, Windows 11 SDK + WDK)
.\scripts\windows\Setup-Toolchain.ps1

# 2. Build ALL 15 ARM64 kernel drivers
.\scripts\windows\Build-Drivers.ps1

# 3. Or build any single driver independently (fast iteration)
.\scripts\windows\Build-Drivers.ps1 -Driver AppleAopAudio
.\scripts\windows\Build-Drivers.ps1 -Driver AppleAgxWddm

# 4. Run portable host unit tests + hardware-safety & license audit
.\scripts\windows\Test-HostSuite.ps1

# 5. Package versioned INF/SYS/CAT bundles (add -TestSign for local ephemeral test-signing)
.\scripts\windows\Package-Drivers.ps1 -Version 0.9.17-j715
```

---

## Repository Structure

```text
├── CMakeLists.txt              # Unified CMake build for all 15 ARM64 drivers + host C tests
├── CMakePresets.json           # Presets: win-arm64-clang-cl, win-arm64-msvc, host-tests
├── cmake/                      # WDK auto-discovery, driver build macros, ARM64 toolchains
├── drivers/                    # Self-contained J715 Windows ARM64 kernel driver sources
├── umd/                        # AuroraD3D11Triton D3D11 user-mode display driver
├── gpu/                        # Borealis/Honeykrisp Vulkan, DXVK, vkd3d-proton, Vulkan-Loader recipes
├── speakerguard/               # SpeakerGuard v2 upstream reference & safety documentation
├── patches/                    # Complete J715 patchsets for Aura, Project Mu, Mesa, and Glass
├── scripts/
│   ├── windows/                # PowerShell setup, build, package, GPU stack, test & install scripts
│   └── macos/                  # Parameterized Stage-1 / Stage-2 macOS deployment helpers
├── tools/                      # Cross-platform INF generator, invariant auditor, telemetry decoders
├── .github/workflows/          # GitHub Actions CI for ARM64 builds, host tests, and audits
└── LICENSES/                   # Full license texts (MIT, GPL-2.0-only, Apache-2.0)
```

---

## Documentation

- [`BUILD.md`](BUILD.md) — Building on Windows 11 ARM64, Windows x64 cross-compile, single-driver builds, GPU stack, and non-Windows components (Aura/Mu).
- [`INSTALL.md`](INSTALL.md) — Safe installation, Stage-1/Stage-2 boot chain, test-signing, and runtime firmware staging.
- [`HARDWARE.md`](HARDWARE.md) — J715 / `T8132` hardware map, memory carveouts, ACPI table layout, and thermal/speaker safety limits.
- [`ROADMAP.md`](ROADMAP.md) — Current milestones, known gaps, and upcoming development targets.
- [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md) — Debugging build failures, driver load errors, GPU/Wi-Fi/audio issues, and telemetry decoding.
- [`CONTRIBUTING.md`](CONTRIBUTING.md) — Contribution guidelines, safety gates, and clean-room licensing rules.
- [`SECURITY.md`](SECURITY.md) — Hardware protection invariants and vulnerability reporting.
- [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md) — Complete upstream license and provenance matrix.

---

## Licensing & Proprietary Files Notice

Original build scripts, documentation, and J715 driver adaptations are licensed under the **MIT License** (see [`LICENSE`](LICENSE)). Per-file `SPDX-License-Identifier` headers and upstream licenses (`GPL-2.0-only` for Aura, `BSD-2-Clause-Patent` for Project Mu, `MIT`/`Zlib`/`LGPL-2.1`/`Apache-2.0` for GPU components) always apply; see [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md).

**No copyrighted Microsoft Windows files, no proprietary Apple firmware blobs, and no private signing keys are included in this repository.**
