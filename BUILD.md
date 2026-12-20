# Build Guide (Windows 11 ARM64 & Windows x64 → ARM64)

This guide explains how to build every J715 (`Mac16,13` / `T8132`) Windows ARM64 kernel driver, user-mode GPU component, and host regression test directly on **Windows 11 ARM64** or **Windows 11 x64 (cross-compiling to ARM64)**, as well as how to build the bootloader/UEFI components that still require POSIX/WSL2 toolchains.

---

## 1. Prerequisites on Windows

Run the automated setup script in an elevated PowerShell window:

```powershell
.\scripts\windows\Setup-Toolchain.ps1
```

Or install manually:
- **Visual Studio 2022** (or Build Tools) with **Desktop development with C++** and **MSVC ARM64 build tools**
- **Windows 11 SDK** (`10.0.26100.0` or newer)
- **Windows 11 WDK** (`10.0.26100.0` or newer, with ARM64 kernel, KMDF 1.33, ACX 1.1, NetAdapterCx 2.5, and WiFiCx 1.2 libraries)
- **LLVM** (`clang-cl` + `lld-link`, recommended default toolchain)
- **CMake** (`>= 3.24`) and **Ninja**
- **Python 3** (`>= 3.10`, used for cross-platform `.inx` → `.inf` generation and safety invariant checks)

To verify your environment without installing anything:

```powershell
.\scripts\windows\Setup-Toolchain.ps1 -CheckOnly
```

---

## 2. Building Kernel Drivers

### Build All 15 ARM64 Drivers

```powershell
.\scripts\windows\Build-Drivers.ps1 -Toolchain clang-cl
```

To build using Visual Studio MSVC (`cl.exe` + `link.exe`) instead of `clang-cl`, open **Developer PowerShell for VS 2022** targeting ARM64 (`-arch=arm64`) and run:

```powershell
.\scripts\windows\Build-Drivers.ps1 -Toolchain msvc
```

### Build Any Single Driver Independently

Every driver is an independent CMake target. Pass `-Driver <TargetName>` (or multiple names) for fast incremental iteration:

```powershell
.\scripts\windows\Build-Drivers.ps1 -Driver AppleAopAudio
.\scripts\windows\Build-Drivers.ps1 -Driver AppleAgxWddm
.\scripts\windows\Build-Drivers.ps1 -Driver AppleCpuFreqPep,AppleMtpHid
```

Available independent driver targets:
- `AppleAgxWddm` (WDDM 2.4 + HAL200 + Direct DCP + J715 Unified INF)
- `AppleAopAudio` (T8132/J715 Audio + ACX 1.1 + in-kernel SpeakerGuard v2)
- `AppleCpuFreqPep` (T8132 v3 static DVFS PEP with fanless 3876/2496 MHz caps)
- `AppleMtpHid` (Keyboard + Force Touch trackpad)
- `AppleBcmWifi` (Broadcom BCM4388 Wi-FiCx 1.2)
- `AppleBcmBluetooth` (Broadcom BCM4388 Bluetooth)
- `AppleSmc`, `AppleSmcGpio`, `AppleSmcBattery`, `AppleSmcSensors`, `AppleSmcButtons`
- `AppleKbdBacklight`, `AppleLidAngle`, `AppleDart`, `ApplePcie`

### Direct CMake Presets

```powershell
cmake --preset win-arm64-clang-cl
cmake --build --preset win-arm64-clang-cl --target AppleAopAudio
```

If your WDK/SDK is extracted to a custom directory (for example, in CI or cross-host environments):

```powershell
cmake --preset win-arm64-clang-cl -DWDK_ROOT=C:\kits\wdk -DSDK_ROOT=C:\kits\sdk
```

---

## 3. Packaging INF / SYS / CAT & Safe Test-Signing

```powershell
# Unsigned release packages (default, safe for CI & public verification)
.\scripts\windows\Package-Drivers.ps1 -Version 0.9.17-j715

# Local test-signed packages (creates an ephemeral cert in Cert:\CurrentUser\My — never committed)
.\scripts\windows\Package-Drivers.ps1 -Version 0.9.17-j715 -TestSign
```

Each packaged driver folder under `packages/<Version>/<Driver>/` contains:
- `<Driver>.sys` (ARM64 PE binary)
- `<Driver>.inf` (with monotonic `DriverVer`)
- `<Driver>.cat` (generated via WDK `Inf2Cat.exe` when available)
- `SHA256SUMS.txt`

Debug symbols (`.pdb`) are separated into `packages/<Version>/_symbols/<Driver>/`.

---

## 4. Building the User-Mode GPU Stack (D3D11, D3D12, Vulkan, DXVK)

Use `Build-GpuStack.ps1` to clone the pinned upstream repositories (`patches/manifest.json`) and apply the J715 Honeykrisp / `AuroraD3D12.dll` patches:

```powershell
.\scripts\windows\Build-GpuStack.ps1 -Component All -PrepareOnly
```

- **AuroraD3D11Triton (`umd/`)**: Compiles with `llvm-mingw` (`aarch64-w64-mingw32-clang`) against staged WDK `d3d10umddi.h` headers (`umd/tools/staticize-wdk-c-constants.py`).
- **Mesa Honeykrisp (`vulkan_asahi.dll`) & `AuroraD3D12.dll`**: Built with Meson + Ninja + `llvm-mingw` using `patches/mesa/` and `gpu/honeykrisp-port/`.
- **DXVK (`dxvk_d3d11.dll`, `dxvk_dxgi.dll`)**: Built with Meson + `llvm-mingw` using `gpu/dxvk-port/`.
- **vkd3d-proton & Vulkan-Loader**: Built via `gpu/vkd3d-port/` and `gpu/vulkan-loader-port/`.

---

## 5. Running Portable Host Unit & Regression Tests

```powershell
.\scripts\windows\Test-HostSuite.ps1
```

This runs:
1. `tools/check_invariants.py` (secret scan, proprietary-blob guard, SpeakerGuard v2 & thermal cap checks).
2. CMake `host-tests` preset + `ctest` (portable C unit tests for `AppleSpeakerSafetyCore`, `AppleAopAudioCore`, `AppleSmcBatteryCore`, and `AgxwAgx3Params`).

---

## 6. Cross-Compiling Windows ARM64 Drivers on macOS and Linux

You can also cross-compile all 15 Windows 11 ARM64 kernel drivers (`.sys` + `.inf`) on **macOS** or **Linux** using LLVM (`clang-cl` >= 22 + `lld-link`), CMake, Ninja, and Microsoft's official WDK/SDK NuGet packages:

```bash
# macOS prerequisites:
brew install llvm lld ninja cmake

# Linux prerequisites (Ubuntu/Debian — use LLVM >= 22 from apt.llvm.org):
# sudo apt-get install ninja-build cmake python3 unzip curl clang-22 lld-22

# 1. Download & extract Microsoft WDK + SDK NuGet packages into gitignored .wdk-cache/
./scripts/unix/setup-wdk.sh

# 2. Cross-compile all 15 ARM64 drivers (or pass a single driver target name)
./scripts/unix/build-drivers.sh
./scripts/unix/build-drivers.sh AppleAopAudio
```

---

## 7. Components Not Natively Buildable on Windows

While **all 15 Windows kernel drivers, host tests, and user-mode GPU components build on Windows**, two low-level pre-OS components cannot currently build natively in PowerShell/MSVC without WSL2, Linux, or macOS:

| Component | Why It Cannot Build Natively on Windows | Workaround on Windows | Required Changes for Native Windows Build |
|---|---|---|---|
| **Aura EL2 Hypervisor (`patches/aura/`)** | Bare-metal AArch64 EL2 hypervisor compiled via GNU Make + `aarch64-elf-gcc` / ELF-to-Mach-O Python packager (`m1n1` build system relies on POSIX `Makefile`, `objcopy`, and `ld` linker scripts). | Build inside **WSL2 (Ubuntu)** on Windows (`make CHAINLOADING=1 J715_MU_DXE_SMOKE=1 J715_MTP=1`) or on macOS/Linux. | Port `Makefile` rules to CMake/Ninja using `clang --target=aarch64-none-elf` + `lld` + Python Mach-O packer (removing POSIX shell/coreutils calls). |
| **Project Mu UEFI (`patches/mu/`)** | Project Mu's core EDK2/Stuart build supports Windows (`stuart_build`), **however** the J715 board packaging scripts (`build_uefi.sh`, `j715-ramdisk-smoke.py`, `iasl` wrappers) invoke POSIX shell pipelines and Linux/macOS cross-compilers. | Build inside **WSL2 (Ubuntu)** with `aarch64-linux-gnu-gcc` / `clang` + `acpica-tools` (`iasl`). | Add a native Windows Stuart `PlatformBuild.py` profile using `CLANGPDB` / `VS2022` ARM64 toolchain + Windows `iasl.exe` and replace shell post-build steps with Python. |
| **macOS Stage-1 / Stage-2 Flashers (`scripts/macos/`)** | `kmutil`, `bputil`, and `diskutil` are macOS-only Apple Silicon boot-policy and APFS tools. | Must be run from macOS / One True Recovery on the target Mac. | Cannot run on Windows by hardware/iBoot design. |
