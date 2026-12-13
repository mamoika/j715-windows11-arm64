# Windows 11 ARM64 on MacBook Air 15" M4 (`J715` / `T8132`)

Native **Windows 11 ARM64** bring-up on a physical **15-inch MacBook Air M4 (`Mac16,13`, board `J715`, SoC `T8132`, 10-core CPU, 16 GiB RAM)** using a custom EL2 hypervisor (**Aura**), **Project Mu** UEFI firmware, and the **Glass** `AppleMtpHid.sys` driver.

> **Hardware-verified on physical `Mac16,13` (`J715`, `T8132`)** — not just emulation.

---

## Hardware-Verified Status (`Mac16,13` / `J715` / `T8132`)

| Subsystem | Status on Physical M4 (`J715`) | Notes |
|---|---|---|
| **10-Core SMP (`cpu0`–`cpu9`)** | **Verified** | All 10 cores (`cpus=0x3ff`) running Windows 11 ARM64 (`26100` / `26300`) cleanly with 0 BugChecks (`KiArm64ExceptionBhbSbVectors` PMU emulation fixed). |
| **Display (`2880×1864`)** | **Verified** | Live 8-bit BGRA → 10-bit `X2R10G10B10` shadow framebuffer (`HV_WINDOWS_FB_SHADOW`), full WinPE `cmd.exe` and Windows 11 Installer GUI. |
| **Zero-Recovery Chainloader** | **Verified** | 4.6 MiB Stage-1 (`AuraMuChainloader`) enrolled once on `Aura Lab`; Stage-2 (`j715-mu-stage2.bin`) updated from macOS in **0.03 s** via `scripts/update-stage2.sh` without ever entering Recovery again. |
| **Built-in Keyboard (MTP)** | **Verified** | `AppleMtpHid.sys` loaded on `ACPI\NTAS0050` (`MTP0`), DockChannel MMIO + DART staging at `0x10120000000` (outside iBoot `region-id-45`), AIC IRQ `1093` → GIC SPI `991`. Verified typing `diskpart` and `list disk` live on M4. |
| **Virtual AHCI Storage (`AHC0`)** | **Verified** | Windows `storahci.sys` enumerates `Disk 0 Online 256 MB` (`ahci=15` commands) in `diskpart`. |
| **Built-in Trackpad Cursor** | **In Progress** | Force Touch haptic click works; multitouch cursor requires `SMCG` / `AppleSMC` `afe-reset` + `stm-reset` GPIO pulse for `tpmtfw.bin` firmware upload. |
| **Full Windows 11 NVMe Boot** | **Next** | Dedicated hardware-fenced NVMe partition (`hv_ahci_nvme`) + applying `install.wim` with pre-injected `AppleMtpHid.sys`. |

---

## Architecture

```
iBoot (Aura Lab, 4.6 MiB Stage-1 Mach-O — enrolled once in Recovery)
  └─ Reads Stage-2 (j715-mu-stage2.bin) from /dev/disk0s3 @ +2.0 GiB (header "J715STG2")
  └─ Passes nvme.sart= handoff and chainloads Stage-2 in RAM
       └─ Aura EL2 Hypervisor (J715_MU_DXE_SMOKE=1, J715_MTP=1)
            ├─ Boots MTP RTKit + DART SID0 @ 0x10120000000 (IPA 0x01800000, 1 MiB + 1 MiB pool)
            ├─ Maps AIC 1093 -> GIC SPI 991 (DockChannel MTP) and virtual AHCI (SPI 990)
            ├─ Loads NTASIRDK WinPE RAM disk from /dev/disk0s3 @ offset 0
            └─ Launches Project Mu UEFI (MACBOOKAIR15M4_EFI.fd) -> Windows 11 ARM64
```

---

## Repository Contents

- [`patches/aura-j715-m4.patch`](patches/aura-j715-m4.patch) — All J715 (M4/T8132) patches on top of Aura (`1e029bf9`, branch [`mamoika/aura@j715-winpe-bringup`](https://github.com/mamoika/aura/tree/j715-winpe-bringup)).
- [`patches/mu-j715-m4.patch`](patches/mu-j715-m4.patch) — All J715 (M4/T8132) patches on top of Project Mu (`4fa36ec`, branch [`mamoika/mu@j715-winpe-bringup`](https://github.com/mamoika/mu/tree/j715-winpe-bringup)).
- [`scripts/preflight-aura-lab.sh`](scripts/preflight-aura-lab.sh) — One-time Stage-1 (`AuraMuChainloader`) installation helper for `Aura Lab`.
- [`scripts/update-stage2.sh`](scripts/update-stage2.sh) — 0.03 s zero-Recovery Stage-2 flasher from macOS to the lab partition (`+2.0 GiB` offset, without touching macOS, Preboot, or Recovery).
- [`docs/j715-hardware-and-bringup.md`](docs/j715-hardware-and-bringup.md) — Hardware register map, iBoot carveout notes, partition layout, and build instructions.

Prebuilt open-source binaries (`j715-mu-chainloader.macho`, `j715-mu-stage2.bin`, `MACBOOKAIR15M4_EFI.fd`, `AppleMtpHid.sys`, `AppleMtpHid.inf`) are published under [**Releases**](https://github.com/mamoika/j715-windows11-arm64/releases).

> **Note:** No copyrighted Microsoft Windows files (ISO/WIM/BCD), no proprietary Apple firmware blobs (`tpmtfw.bin`), and no private signing keys are included in this repository or its releases.

---

## Credits & Upstream Projects

Built on top of the open-source Apple Silicon Windows ecosystem:
- [aurora-silicon/aura](https://github.com/aurora-silicon/aura) (MIT)
- [aurora-silicon/mu](https://github.com/aurora-silicon/mu) (BSD-2-Clause-Patent)
- [aurora-silicon/Glass](https://github.com/aurora-silicon/Glass) (`AppleMtpHid`, GPL-2.0-only OR MIT)
