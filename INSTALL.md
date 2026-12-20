# Beginner's Step-by-Step Installation Guide — Windows 11 ARM64 on MacBook Air 15" M4 (`J715` / `T8132`)

This guide walks you through installing **native Windows 11 Pro ARM64** alongside macOS on a **15-inch MacBook Air M4 (`Mac16,13`, board `J715`, SoC `T8132`)** using the prebuilt open-source files from this repository's [**Releases**](https://github.com/mamoika/j715-windows11-arm64/releases).

> **Read Before Starting (Safety & Compatibility)**
> - **Supported hardware**: MacBook Air 15-inch M4 (`Mac16,13` / `J715` / `T8132`). Other Apple Silicon Macs have different board IDs, memory carveouts, and ACPI maps and should not flash J715 images directly.
> - **Dual-boot safety**: This setup uses a **separate** secondary macOS volume (`Aura Lab`) and dedicated disk partitions. Your primary `Macintosh HD` remains untouched as a safe fallback.
> - **Back up your data first**: Always make a Time Machine or external backup before partitioning your internal NVMe SSD.
> - **Hardware protection**: Never disable SpeakerGuard v2 or remove the J715 fanless CPU/GPU thermal caps (`3876 MHz` P-core, `2496 MHz` E-core, `1056 MHz` GPU).

---

## What You Need

1. **MacBook Air 15" M4 (`Mac16,13`)** with at least **80 GB of free internal SSD space** (recommended: 100 GB+).
2. **Official Windows 11 ARM64 ISO** — download directly from Microsoft's official [Windows 11 ARM64 Download page](https://www.microsoft.com/software-download/windows11arm64). *(Microsoft Windows files are never redistributed here.)*
3. **Prebuilt open-source files from this repository's Releases**:
   - From [`v1.0-j715-windows11-desktop`](https://github.com/mamoika/j715-windows11-arm64/releases/tag/v1.0-j715-windows11-desktop):
     - `j715-mu-chainloader.macho` (Stage-1 chainloader — enrolled once in Recovery)
     - `j715-mu-stage2.bin` (Stage-2 Aura hypervisor + Project Mu UEFI)
   - From [`v2.0.0-j715-drivers`](https://github.com/mamoika/j715-windows11-arm64/releases/tag/v2.0.0-j715-drivers):
     - `J715-All-15-Drivers-ARM64-v2.0.0-unsigned.zip` (all 15 ARM64 kernel drivers: GPU, Audio/SpeakerGuard v2, CPU Freq, Keyboard/Trackpad, Wi-Fi, Bluetooth, Battery, SMC, Sensors, Backlight, Lid, PCIe, DART)
   - From [`j715-appleagxwddm-v0.9.17.0`](https://github.com/mamoika/j715-windows11-arm64/releases/tag/j715-appleagxwddm-v0.9.17.0):
     - `J715-AppleAgxWddm-G16G-RenderHAL200-0.9.17.0.zip` (GPU user-mode Direct3D 12 / Direct3D 11 / Vulkan ICD bundle)
4. **USB-C flash drive** (optional, handy for copying driver ZIPs into Windows) or a shared FAT32/exFAT partition.
5. **USB-C keyboard/mouse** (optional fallback during initial Windows Setup before `AppleMtpHid` is installed, though `MTP0` works out of the box once staged).

---

## How the Boot Chain Works

```text
Power On (Hold Touch ID -> select "Aura Lab")
  └─ iBoot loads Stage-1 (j715-mu-chainloader.macho, 4.6 MiB — enrolled ONCE in Recovery)
       └─ Reads Stage-2 (j715-mu-stage2.bin) from your NTASIRDK partition @ +2.0 GiB
            └─ Aura EL2 Hypervisor (10 GiB guest RAM + MTP trackpad/keyboard + NVMe AHCI proxy)
                 └─ Project Mu UEFI (MACBOOKAIR15M4_EFI.fd + J715 ACPI tables)
                      └─ Windows 11 Pro ARM64 (\EFI\Microsoft\Boot\bootmgfw.efi)
```

Because Stage-1 chainloads Stage-2 from disk, **you only ever enter macOS Recovery once**. Future Stage-2 updates take 0.02 seconds from normal macOS.

---

## Step 1: Prepare Disk Layout & `Aura Lab` Volume (in macOS)

1. **Create a dedicated secondary macOS APFS volume named `Aura Lab`**:
   - Open **Disk Utility** → select your APFS Container → click **+** to add a small APFS volume named `Aura Lab`, and install a minimal stub macOS onto it (or use `asahi-installer` / macOS Recovery stub) so Apple's Secure Boot gives it its own independent boot policy without touching `Macintosh HD`.
   - Record the UUIDs of both volumes in Terminal:
     ```bash
     diskutil info "/Volumes/Aura Lab" | grep -E "Volume Name|Volume UUID|APFS Volume Group"
     diskutil info "/Volumes/Macintosh HD" | grep -E "Volume Name|Volume UUID"
     ```
2. **Create two Microsoft Basic Data partitions on `disk0`** (using Disk Utility or `diskutil apfs resizeContainer`):
   - **Partition A (~2.4 GB, `NTASIRDK` lab partition)**: holds the WinPE/Stage-2 boot staging area (Stage-2 is written at offset `+2.0 GiB` with magic `J715STG2`).
   - **Partition B (50 GB+ NTFS)**: your dedicated Windows 11 ARM64 `C:` drive.

---

## Step 2: Enroll Stage-1 Chainloader (One-Time, in One True Recovery)

1. Clone this repository (or download `scripts/macos/preflight-aura-lab.sh` and `j715-mu-chainloader.macho` into the same folder on a USB drive or accessible path).
2. Shut down your Mac, then **press and hold the Touch ID / Power button** until **Loading startup options** appears.
3. Select **Options** → ensure Recovery is paired with **Aura Lab** → open **Utilities → Terminal**.
4. Run the **read-only preflight check** first (replace the UUIDs with your own values from Step 1):
   ```bash
   export AURA_LAB_GROUP_UUID="<your-aura-lab-apfs-group-uuid>"
   export AURA_LAB_VOLUME_UUID="<your-aura-lab-volume-uuid>"
   export MAIN_SYSTEM_UUID="<your-macintosh-hd-volume-uuid>"
   export STAGE1_IMAGE_PATH="/path/to/j715-mu-chainloader.macho"

   ./scripts/macos/preflight-aura-lab.sh
   ```
5. Verify it prints `PASS: read-only preflight completed.`, then enroll Stage-1:
   ```bash
   ./scripts/macos/preflight-aura-lab.sh --install
   ```
   Type `AURA LAB` when prompted.
6. In the Apple menu, open **Startup Disk**, select **Macintosh HD**, and reboot back into your normal macOS.

---

## Step 3: Flash Stage-2 (`j715-mu-stage2.bin`) from Normal macOS

From normal macOS (no Recovery needed), run:

```bash
sudo ./scripts/macos/update-stage2.sh /path/to/j715-mu-stage2.bin
```

The script automatically locates your `NTASIRDK` partition, writes `j715-mu-stage2.bin` at `+2.0 GiB` with the `J715STG2` header, and verifies the header without touching macOS, Preboot, or Recovery.

---

## Step 4: Install Windows 11 ARM64 to the 50 GB+ Partition

1. Apply your official Microsoft **Windows 11 ARM64 ISO** (`sources\install.wim` or `install.esd`) to your dedicated Windows NTFS partition (either via Windows Setup / WinPE booted through Stage-2, or offline using `wimlib-imagex apply` + `bcdboot` to create `\EFI\Microsoft\Boot\bootmgfw.efi`).
2. Copy the downloaded driver ZIPs from `v2.0.0-j715-drivers` and `j715-appleagxwddm-v0.9.17.0` onto `C:\J715Drivers\` (or onto a USB-C drive).
3. Reboot, hold **Touch ID** at startup, and select **Aura Lab** to boot Windows 11 ARM64!

---

## Step 5: Enable Test Signing & Install All 15 J715 Drivers (in Windows 11 ARM64)

All open-source driver binaries in Releases are **unsigned** (for security and license hygiene — no private signing keys are published).

1. Open **PowerShell as Administrator** in Windows 11 ARM64.
2. Enable Windows Test Signing (one-time) and reboot:
   ```powershell
   bcdedit /set testsigning on
   shutdown /r /t 0
   ```
3. After rebooting, clone this repo (or extract `scripts\windows\` and `J715-All-15-Drivers-ARM64-v2.0.0-unsigned.zip` into `C:\J715Drivers\`).
4. **Locally test-sign and package** the drivers using an auto-generated local certificate in your own `Cert:\CurrentUser\My` store:
   - If you built from source with `.\scripts\windows\Build-Drivers.ps1`:
     ```powershell
     .\scripts\windows\Package-Drivers.ps1 -Version 2.0.0 -TestSign
     ```
   - Or if using the prebuilt unsigned ZIP, sign the extracted `.sys` files with `signtool` using a self-signed code-signing cert created with `New-SelfSignedCertificate -Type CodeSigningCert`, and export/trust its `.cer` public cert in `LocalMachine\Root` and `LocalMachine\TrustedPublisher`.
5. Preview driver installation first (`-DryRun`), then install:
   ```powershell
   .\scripts\windows\Install-Drivers.ps1 -PackageDir C:\J715Drivers\packages\2.0.0 -DryRun
   .\scripts\windows\Install-Drivers.ps1 -PackageDir C:\J715Drivers\packages\2.0.0
   ```
   To install just one driver (for example, GPU or Audio):
   ```powershell
   .\scripts\windows\Install-Drivers.ps1 -PackageDir C:\J715Drivers\packages\2.0.0 -Driver AppleAgxWddm
   ```
6. Reboot when prompted.

---

## Step 6: Stage Per-Machine Apple Firmware (Required for Wi-Fi, Bluetooth & Trackpad)

Proprietary Apple firmware files are **never** included in this repository or its Releases. Extract them from your own Mac's macOS installation (for example, via `asahi-fwextract` / `aurora-installer` into `ESP:\vendorfw\`) and stage them on Windows:

- **Vendor Firmware Bundle**:
  ```powershell
  .\tools\diagnostics\stage-aurora-vendorfw.ps1
  ```
  Verifies SHA-256 digests from `ESP:\vendorfw\manifest.txt` and installs files into `C:\Windows\System32\drivers\aurora-firmware\`.
- **Broadcom Wi-Fi & Bluetooth (`AppleBcmWifi`, `AppleBcmBluetooth`)**:
  - Stage user-extracted Broadcom firmware (`manifest.json` + `.trx` / `.clm_blob` / `.txcap_blob`) under `C:\NTASI\wireless\`.
  - Validate with: `python tools\diagnostics\validate-apple-bcm-wireless-firmware.py C:\NTASI\wireless`
- **Built-in Trackpad (`AppleMtpHid`)**:
  - Stage user-extracted `tpmtfw.bin` at the `FirmwarePath` configured in the driver's registry/INF.

---

## Step 7: Post-Install Verification Checklist

Once booted into the Windows 11 Pro ARM64 Desktop:
- **CPU (10 cores + DVFS)**: Open **Task Manager → Performance → CPU** — verify 10 logical processors (`Apple M4`, scaling up to `~3.88 GHz`).
- **GPU & Display**: Run `dxdiag` → **Display** tab — verify `Apple M4 G16G`, `DDI Version: 12`, `No problems found`, native `2880×1864 @ 60 Hz`, and working brightness slider.
- **Keyboard & Trackpad**: Verify typing, Fn keys, and smooth Force Touch cursor movement.
- **Wi-Fi**: Verify `AppleBcmWifi` appears in Device Manager without yellow bangs and scans/connects to Wi-Fi networks.
- **Safety Caps**: Never remove `AgxwBoostEffortOverride = 0x8000` (GPU `1056 MHz` cap) or `J715_STATIC_T8132_NO_HVC` (CPU caps), and never bypass SpeakerGuard v2 in `AppleAopAudio`.

---

## How to Roll Back / Uninstall Safely

- **Boot back into macOS**: Simply restart (your default startup disk remains `Macintosh HD`), or hold **Touch ID** at power-on and pick **Macintosh HD**.
- **Remove Windows completely**: In macOS **Disk Utility**, delete the `Aura Lab` APFS volume and the two Windows/NTASIRDK partitions, then expand your `Macintosh HD` APFS container back to full size.

---

## Need Help?

See [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md) for common build, driver-signing (`Code 52`), GPU, Wi-Fi, audio, and telemetry diagnostics, or [`BUILD.md`](BUILD.md) if you want to compile and modify any driver yourself on Windows, macOS, or Linux.
