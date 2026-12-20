# Third-Party Licenses & Provenance

This project builds on top of the open-source Apple Silicon Windows and Linux ecosystems. Per-file `SPDX-License-Identifier` headers and upstream `NOTICE` / `LICENSE` files are authoritative. Full license texts are included under [`LICENSES/`](LICENSES/).

## Upstream Components & License Matrix

| Component | Upstream Repository | Pinned Base | License | Distribution / Usage Notes |
|---|---|---|---|---|
| **Glass Windows Drivers & UMD** | `aurora-silicon/Glass` | `a1bc901f` | MIT (per-file SPDX; some files `GPL-2.0-only OR MIT`) | Included under `drivers/`, `umd/`, `common/`, `include/`, `gpu/`, `tools/diagnostics/`. Original copyrights and SPDX headers preserved. |
| **Aura EL2 Hypervisor (patches)** | `aurora-silicon/aura` | `ceb4f658` | `GPL-2.0-only` (Aurora) AND `MIT` (inherited `m1n1`) | Provided as patches + overlay in `patches/aura/`. Any binary distribution of Aura must comply with **GPL-2.0-only** and retain MIT notices for `m1n1` portions. |
| **Project Mu UEFI & ACPI (patches)** | `aurora-silicon/mu` | `fb96823` | `BSD-2-Clause-Patent` (top-level); specific DXE drivers carry conjunctive GPL-2.0 obligations | Provided as patches in `patches/mu/`. Audit FD composition (`AppleDartIoMmuDxe`, `AppleEmbeddedGpioControllerDxe`, `AppleSiliconPciPlatformDxe`, `AppleUsbTypeCBringupDxe`) when distributing compiled `.fd` images. |
| **Mesa Honeykrisp & AuroraD3D12** | `aurora-silicon/mesa` | `cae93c244` | MIT (with Khronos/Apache-2.0 headers) | Provided as patches in `patches/mesa/` + build recipes in `gpu/honeykrisp-port/`. |
| **DXVK** | `doitsujin/dxvk` | Upstream | Zlib | Build recipes in `gpu/dxvk-port/`. |
| **vkd3d-proton** | `HansKristian-Work/vkd3d-proton` | Upstream | LGPL-2.1-or-later | Build recipes in `gpu/vkd3d-port/`. Observe LGPL-2.1 obligations when distributing binaries. |
| **Khronos Vulkan-Loader** | `KhronosGroup/Vulkan-Loader` | Upstream | Apache-2.0 | Build recipes in `gpu/vulkan-loader-port/`. |
| **SpeakerGuard v2 (`speakerguardd`)** | `aurora-silicon/speakerguardd` | Upstream `main` | MIT | Reference documentation in `speakerguard/`; in-kernel C safety core (`AppleSpeakerSafetyCore.c`, `AppleMcaSgv2Core.c`) compiled into `AppleAopAudio.sys`. |
| **Triton D3D10/11 UMD Frontend** | Turing Software `virtio-win-mesa` | `7432d34c` | MIT | Vendored under `umd/vendor/triton/` with `PROVENANCE.txt`. |
| **Asahi Linux DCP Headers** | Asahi Linux `apple-dcp` | Upstream | MIT | Retained under `drivers/AppleDcp/` (`Copyright 2021 Alyssa Rosenzweig`, `The Asahi Linux Contributors`). |
| **Microsoft HID LampArray Descriptor** | `microsoft/ArduinoHidForWindows` | `deb7e5e2` | MIT | 292-byte descriptor in `drivers/AppleKbdBacklight/AppleKbdBacklightLampArray.c`. |

## Excluded Proprietary Materials (Never Committed)

This repository **does not** contain and **must never** contain:
- Microsoft Windows ISO/WIM/BCD files, Windows SDK/WDK binaries, or redistributables.
- Proprietary Apple firmware or per-machine calibration blobs (`tpmtfw.bin`, Broadcom Wi-Fi/BT `.trx`/`.clm_blob`/`.txcap_blob`, `.ftab`, `.im4p`, `.img4`, `firmware.tar`, `aop-als-cal.bin`, ISP `.dat`).
- Private code-signing keys or certificates (`.pfx`, `.p12`, `.pvk`, `.key`, `.pem`).

Users must obtain Windows 11 ARM64 media and WDK/SDK directly from Microsoft and extract per-machine Apple firmware from their own Mac's macOS installation at runtime (see [`INSTALL.md`](INSTALL.md)).
