# Windows 11 Pro ARM64 on MacBook Air 15" M4 (`J715` / `T8132`)

Native **Windows 11 Pro ARM64 (`26300`) Desktop** running on a physical **15-inch MacBook Air M4 (`Mac16,13`, board `J715`, SoC `T8132`, 10-core CPU, 16 GiB RAM)** using a custom EL2 hypervisor (**Aura**), **Project Mu** UEFI firmware, and open-source **Glass** ARM64 drivers.

> **Hardware-verified on physical `Mac16,13` (`J715`, `T8132`)** — full hardware-accelerated Windows 11 Pro Desktop (`Apple M4 G16G`, WDDM 2.4, **Direct3D 12 (`AuroraD3D12.dll`)**, Direct3D 11.1, Vulkan `1.4.370`, Direct DCP `2880×1864 @ 60 Hz` with brightness control) on all 10 CPU cores (`~3.9 GHz` via `AppleCpuFreqPep` T8132 v3) with working Wi-Fi, built-in keyboard, trackpad cursor, and dedicated 50 GB NVMe partition.

---

## Status on Physical M4 (`Mac16,13` / `J715` / `T8132`)

| Subsystem | Status | Notes |
|---|---|---|
| **Full Windows 11 Pro ARM64 Desktop** | **Hardware-Verified** | Boots directly from dedicated 50 GB NVMe partition (`Disk 0 (C:) SSD (SATA)` via hardware-fenced `hv_ahci_nvme`) to live Windows 11 Pro (`26300.9457`) Desktop, Task Manager, and Explorer. |
| **10-Core SMP (`cpu0`–`cpu9`) + CPU Frequency Scaling** | **Hardware-Verified** | All 10 cores (`Apple M4`, 10 logical processors) running with 0 BugChecks (`J715WbmIsBootFile` arms PMU/VBAR emulation for both `BOOTAA64.EFI` and `BOOTMGFW.EFI`). `AppleCpuFreqPep.sys` **T8132 v3** (static `0x8132` profile, zero EL2 `hvc #0` calls, safe fanless Air cap at P-core `3876 MHz` / E-core `2496 MHz`) scales CPU live (`dxdiag`: `Apple M4 (10 CPUs), ~3.9GHz`). |
| **Built-in Keyboard + Trackpad Cursor** | **Hardware-Verified** | `AppleMtpHid.sys` **`0.2.13.1`** (`KeQueryInterruptTimePrecise` timing precision) on `ACPI\NTAS0050` (`MTP0`), DockChannel MMIO + DART staging at `0x10120000000` (outside iBoot `region-id-45`), AIC IRQ `1093` → GIC SPI `991`. Both keyboard typing and Force Touch trackpad cursor work smoothly on Desktop. |
| **Display (`2880×1864 @ 60 Hz`, Direct DCP)** | **Hardware-Verified** | Unified Direct DCP (`AppleDisplayDirectCore`, `ASI_DCP_BOARD_J715`) driving native `2880×1864 @ 60 Hz` scanout + hardware backlight brightness control (`290 nits` / slider working) via DART (`scanout-sid0`, `piodma-sid16`, `dcp-sid23`). |
| **GPU Acceleration (`Apple M4 G16G B1`, 10-core)** | **Hardware-Verified (D3D12 + D3D11 + Vulkan)** | `AppleAgxWddm.sys` **`0.9.17.0`** (`ACPI\AURA8132`, HAL200, WDDM 2.4, **DDI 12 / `AuroraD3D12.dll`**, Direct3D 11.1 / `AuroraD3D11Triton.dll`, Vulkan `1.4.370`, `9801 MiB` `DEVICE_LOCAL`). `dxdiag`: `DDI Version: 12`, `D3D12_GRAPHICS`, `D3D12_CORE_COMPUTE`, `No problems found`; `d3d11probe-arm64` compute (64/64) + 3D graphics (8/8 texels) **`J414S_D3D11_SMOKE_PASS`**; 43,799+ renders & 13,577+ computes with **0 Context Faults** and **0 TDRs**. Includes `AGX_BO_NO_CPU_MAP`, `hk_gpu_waits`, USC W^X fix, bridge inheritance fix, Triton DirectComposition shared-surface sync + BGRA/BGRX `Blt` fix, and safe fanless `1056 MHz` (`AgxwBoostEffortOverride=0x8000`) default cap. |
| **Zero-Recovery Chainloader** | **Hardware-Verified** | 4.6 MiB Stage-1 (`AuraMuChainloader`) enrolled once on `Aura Lab`; Stage-2 (`j715-mu-stage2.bin`) updated from macOS in **0.02 s** via `scripts/update-stage2.sh` without ever entering Recovery again. |
| **10 GiB Guest RAM** | **Built in `v1.0`** | Expanded carveout-free guest window `[0x10140000000, 0x103c0000000)` (`0x280000000`, 10 GiB, with 450 MiB margin below `region-id-4` at `0x103dc168000`) + automatic 3 GiB fallback. |
| **Keyboard Backlight (`KBL0`) & Battery (`BAT0` + `SMCG`)** | **Built in `v1.0`** | J715-exact `KBL.asl` (`FPWM1` @ `0x3AD044000`, `PS_FPWM1` @ `0x380700278`), `SMCG.asl` (`SMC` @ `0x38C600000`, 1 MiB SRAM @ `0x38DE00000`), and `BAT0` (`NTAS0053`), plus compiled `AppleKbdBacklight`, `AppleSmcGpio`, `AppleSmcBattery`. |
| **Wi-Fi (`BCM4388` / `PCI\VEN_14E4&DEV_4434`)** | **Hardware-Verified** | `AppleBcmWifi.sys` **`0.149.4.0`** (`WiFiCx 1.2` / `NetAdapterCx 2.5` / `KMDF 1.33`) running live on physical J715 Windows 11 Pro ARM64 (`Started`, scanning & connecting to networks). Includes idle `DOT11_RESET` fix, `WDI_INDICATION_RADIO_STATUS` payload fix, M3-before-submit `WDI_TASK_SCAN` ordering, `escan` diagnostics, and clean PE `0x4160` ARM64 driver linking. |

---

## Architecture

```
iBoot (Aura Lab, 4.6 MiB Stage-1 Mach-O — enrolled once in Recovery)
  └─ Reads Stage-2 (j715-mu-stage2.bin) from /dev/disk0s4 @ +2.0 GiB (header "J715STG2")
  └─ Passes nvme.sart= handoff and chainloads Stage-2 in RAM
       └─ Aura EL2 Hypervisor (J715_MU_DXE_SMOKE=1, J715_MTP=1)
            ├─ 10 GiB carveout-free guest RAM [0x10140000000, 0x103c0000000)
            ├─ Boots MTP RTKit + DART SID0 @ 0x10120000000 (AIC 1093 -> GIC SPI 991)
            ├─ Hardware-fenced NVMe AHCI proxy (hv_ahci_nvme, SPI 990) -> 50 GB Windows 11 partition
            └─ Launches Project Mu UEFI (MACBOOKAIR15M4_EFI.fd)
                 ├─ CarrierAhciDxe + AtaBusDxe -> boots \EFI\Microsoft\Boot\bootmgfw.efi
                 ├─ ACPI: MTP0 (NTAS0050), AHC0 (NTAS2010), KBL0 (NTAS0051), SMCG (NTAS0052), BAT0 (NTAS0053)
                 └─ Full Windows 11 Pro ARM64 Desktop (10 cores, keyboard + trackpad + NVMe SSD)
```

---

## Repository Contents

- [`patches/aura-j715-m4.patch`](patches/aura-j715-m4.patch) — All J715 (M4/T8132) patches on top of Aura (`3d1cf5ed`, branch [`mamoika/aura@j715-winpe-bringup`](https://github.com/mamoika/aura/tree/j715-winpe-bringup)).
- [`patches/mu-j715-m4.patch`](patches/mu-j715-m4.patch) — All J715 (M4/T8132) patches on top of Project Mu (`343a605`, branch [`mamoika/mu@j715-winpe-bringup`](https://github.com/mamoika/mu/tree/j715-winpe-bringup)).
- [`patches/glass-j715-applemtphid-0.2.13.1.patch`](patches/glass-j715-applemtphid-0.2.13.1.patch) — `AppleMtpHid 0.2.13.1` high-precision interrupt timing (`KeQueryInterruptTimePrecise`) patch on top of Glass (`b6b0cecc`, hardware-verified on J715).
- [`patches/glass-j715-applebcmwifi-0.149.4.0.patch`](patches/glass-j715-applebcmwifi-0.149.4.0.patch) — `AppleBcmWifi 0.149.4.0` Wi-Fi (`BCM4388`, `PCI\VEN_14E4&DEV_4434`) reset, radio-status, scan M3/M4 ordering, and `escan` telemetry patch on top of Glass (`b6b0cecc`, hardware-verified on J715).
- [`patches/glass-j715-appleagxwddm-0.9.17.0.patch`](patches/glass-j715-appleagxwddm-0.9.17.0.patch) — `AppleAgxWddm 0.9.17.0` (`Apple M4 G16G` / `T8132` HAL200 + Unified Direct DCP + Triton DirectComposition shared-surface sync + BGRA/BGRX `Blt` fix + `Map(READ)` flush).
- [`patches/glass-j715-applecpufreqpep-t8132-v3.patch`](patches/glass-j715-applecpufreqpep-t8132-v3.patch) — `AppleCpuFreqPep` T8132 v3 (`J715_STATIC_T8132_NO_HVC`: static `0x8132` DVFS profile, zero EL2 `hvc #0` instructions, safe fanless cap at `3876 MHz` P-core / `2496 MHz` E-core).
- [`patches/AppleAgxWddmJ715Unified.inx`](patches/AppleAgxWddmJ715Unified.inx) — Reference J715 (`ACPI\AURA8132`) Unified Direct DCP + G16G + `AuroraD3D12.dll` + `1056 MHz` cap INF (`0.9.17.0`).
- [`patches/mesa-j715-honeykrisp-0.9.17.0.patch`](patches/mesa-j715-honeykrisp-0.9.17.0.patch) — Mesa Honeykrisp + `AuroraD3D12.dll` (`-O3`, `HK_WIN32_COMPLETION_TRACKING=1`, `AGX_BO_NO_CPU_MAP`, `hk_gpu_waits`, USC W^X exclusion, D3DKMT bridge inheritance fix) on top of Mesa `cae93c244`.
- [`docs/j715-gpu-g16g-dcp-bringup.md`](docs/j715-gpu-g16g-dcp-bringup.md) — Hardware-verified M4 G16G GPU + Direct DCP bring-up notes, root-cause fixes, benchmarks/telemetry, and remaining known issues.
- [`scripts/preflight-aura-lab.sh`](scripts/preflight-aura-lab.sh) — One-time Stage-1 (`AuraMuChainloader`) installation helper for `Aura Lab`.
- [`scripts/update-stage2.sh`](scripts/update-stage2.sh) — 0.02 s zero-Recovery Stage-2 flasher from macOS to the lab partition (`+2.0 GiB` offset, without touching macOS, Preboot, or Recovery).
- [`docs/j715-hardware-and-bringup.md`](docs/j715-hardware-and-bringup.md) — Hardware register map, iBoot carveout notes, partition layout, and build instructions.

Prebuilt open-source binaries (`j715-mu-chainloader.macho`, `j715-mu-stage2.bin`, `MACBOOKAIR15M4_EFI.fd`, and unsigned/open-source Glass ARM64 `.sys`/`.inf` drivers) are published under [**Releases**](https://github.com/mamoika/j715-windows11-arm64/releases).

> **Note:** No copyrighted Microsoft Windows files (ISO/WIM/BCD), no proprietary Apple firmware blobs (`tpmtfw.bin`, Wi-Fi firmware), and no private signing keys are included in this repository or its releases.

---

## Credits & Upstream Projects

Built on top of the open-source Apple Silicon Windows ecosystem:
- [aurora-silicon/aura](https://github.com/aurora-silicon/aura) (MIT)
- [aurora-silicon/mu](https://github.com/aurora-silicon/mu) (BSD-2-Clause-Patent)
- [aurora-silicon/Glass](https://github.com/aurora-silicon/Glass) (GPL-2.0-only OR MIT)
