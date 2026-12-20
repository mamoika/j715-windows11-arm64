# Installation Guide (`J715` / MacBook Air 15" M4)

> **Safety First**: Never overwrite your primary macOS (`Macintosh HD`) volume, never disable SpeakerGuard v2, and never remove the J715 fanless CPU/GPU thermal caps. Always maintain a working macOS fallback volume.

---

## Architecture Overview

```text
iBoot (dedicated "Aura Lab" APFS volume, 4.6 MiB Stage-1 Mach-O — enrolled once in Recovery)
  └─ Reads Stage-2 (j715-mu-stage2.bin) from NTASIRDK partition @ +2.0 GiB (magic "J715STG2")
       └─ Aura EL2 Hypervisor (J715_MU_DXE_SMOKE=1, J715_MTP=1)
            ├─ 10 GiB carveout-free guest RAM [0x10140000000, 0x103c0000000)
            ├─ MTP RTKit + DART SID0 @ 0x10120000000 (AIC 1093 -> GIC SPI 991)
            ├─ Hardware-fenced NVMe AHCI proxy (hv_ahci_nvme, SPI 990) -> Windows 11 NVMe partition
            └─ Project Mu UEFI (MACBOOKAIR15M4_EFI.fd)
                 ├─ ACPI: MTP0, AHC0, KBL0, SMCG, BAT0, AURA8132
                 └─ Windows 11 Pro ARM64 (\EFI\Microsoft\Boot\bootmgfw.efi)
```

---

## 1. Boot Chain Enrollment (macOS — One-Time Stage-1)

1. Create a dedicated secondary macOS APFS volume (e.g., `Aura Lab`) so your main `Macintosh HD` remains untouched.
2. Record the APFS Group UUID and Volume UUIDs via `diskutil info "/Volumes/Aura Lab"` and `diskutil info "/Volumes/Macintosh HD"`.
3. Boot into **One True Recovery** paired with `Aura Lab`, and run read-only preflight first:
   ```bash
   export AURA_LAB_GROUP_UUID="<your-aura-lab-group-uuid>"
   export AURA_LAB_VOLUME_UUID="<your-aura-lab-volume-uuid>"
   export MAIN_SYSTEM_UUID="<your-macintosh-hd-volume-uuid>"
   ./scripts/macos/preflight-aura-lab.sh
   ```
4. Once preflight passes, enroll Stage-1 with `--install`:
   ```bash
   ./scripts/macos/preflight-aura-lab.sh --install
   ```
5. Updating Stage-2 afterwards takes ~0.02 s from normal macOS (no Recovery needed):
   ```bash
   sudo ./scripts/macos/update-stage2.sh /path/to/j715-mu-stage2.bin
   ```

---

## 2. Installing Built ARM64 Drivers on Windows 11 ARM64

1. Build and test-sign your driver packages (see [`BUILD.md`](BUILD.md)):
   ```powershell
   .\scripts\windows\Build-Drivers.ps1
   .\scripts\windows\Package-Drivers.ps1 -Version 0.9.17-j715 -TestSign
   ```
2. If using a local test-signing certificate, trust your local `.cer` public certificate in `LocalMachine\Root` and `LocalMachine\TrustedPublisher` on the target Windows 11 ARM64 installation.
3. Preview installation with `-DryRun`:
   ```powershell
   .\scripts\windows\Install-Drivers.ps1 -PackageDir .\packages\0.9.17-j715 -DryRun
   ```
4. Install all drivers (or a single driver via `-Driver AppleAopAudio`):
   ```powershell
   .\scripts\windows\Install-Drivers.ps1 -PackageDir .\packages\0.9.17-j715 -EnableTestSigning
   ```

---

## 3. Runtime User-Extracted Apple Firmware (Not Included in Repo)

Proprietary Apple firmware and per-machine calibration files are **never** distributed in this repository. Extract them from your own Mac's macOS installation and stage them under Windows:

- **MTP Trackpad/Keyboard (`AppleMtpHid`)**: `tpmtfw.bin` staged at the `FirmwarePath` configured in the driver's INF/registry.
- **Broadcom Wi-Fi & Bluetooth (`AppleBcmWifi`, `AppleBcmBluetooth`)**: staged under `C:\NTASI\wireless\` (`manifest.json` + firmware files).
- **Vendor Firmware Bundle (`tools/diagnostics/stage-aurora-vendorfw.ps1`)**: verifies SHA-256 digests from `ESP:\vendorfw\manifest.txt` into `C:\Windows\System32\drivers\aurora-firmware\`.
