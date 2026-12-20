# Roadmap

## Completed & Hardware-Verified on J715 (`Mac16,13` / `T8132`)

- [x] Zero-Recovery Stage-1/Stage-2 Aura hypervisor chainloader & 10 GiB carveout-free guest RAM window
- [x] Project Mu UEFI (`MACBOOKAIR15M4_EFI.fd`) with 10-core MADT BSP ordering & ACPI devices (`MTP0`, `AHC0`, `KBL0`, `SMCG`, `BAT0`, `AURA8132`)
- [x] Full Windows 11 Pro ARM64 Desktop (`26300`) booting from dedicated NVMe partition
- [x] `AppleAgxWddm` `0.9.17.0` (`G16G` HAL200, WDDM 2.4, Direct DCP `2880×1864 @ 60 Hz` + brightness, `AuroraD3D12.dll`, `AuroraD3D11Triton.dll`, Vulkan `1.4.370`)
- [x] `AppleCpuFreqPep` T8132 v3 (10-core DVFS with safe fanless thermal/OCP caps)
- [x] `AppleMtpHid` (built-in keyboard + Force Touch trackpad with `KeQueryInterruptTimePrecise`)
- [x] `AppleBcmWifi` (`BCM4388` WiFiCx 1.2 / NetAdapterCx 2.5)
- [x] Unified Windows-native CMake + PowerShell build system for all 15 ARM64 drivers + GitHub Actions CI

## In Progress

- [ ] **J715 Audio (`AppleAopAudio` + Aura `hv_audio_j715`)**: Complete runtime verification of 6-slot TDM speaker output with in-kernel SpeakerGuard v2 (`spp3` parity) and headphone jack (`CS42L84`).
- [ ] **Bluetooth (`AppleBcmBluetooth`)**: Complete runtime HCI bring-up on `BCM4388` alongside Wi-Fi.
- [ ] **Battery, Sensors & Backlight Runtime Verification**: Hardware-verify live `BAT0` charge reporting, `AppleSmcSensors` thermal telemetry, and `KBL0` LampArray control on J715.
- [ ] **Modern Standby (`S0ix` / DRIPS) & Sleep**: Integrate `AuroraPlatformPower` + `AppleLidAngle` clamshell wake/sleep transitions with Aura standby hypercalls.

## Future Goals

- [ ] **Windows-native UMD & Mesa CI**: Add automated `llvm-mingw` GitHub Actions job building `AuroraD3D11Triton.dll`, `vulkan_asahi.dll`, `AuroraD3D12.dll`, and DXVK.
- [ ] **Windows-native Project Mu UEFI build**: Port J715 Mu packaging scripts to pure Python + Windows Stuart (`CLANGPDB` + `iasl.exe`).
- [ ] **Upstream PRs**: Continuously upstream J715 (`T8132`) fixes into `aurora-silicon/Glass`, `aurora-silicon/aura`, `aurora-silicon/mu`, and `aurora-silicon/mesa`.
