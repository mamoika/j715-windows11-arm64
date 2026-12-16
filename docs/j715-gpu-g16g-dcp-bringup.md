# Apple M4 (`G16G B1` / `T8132`) GPU Acceleration & Direct DCP Bring-up on J715

Hardware-verified on physical **MacBook Air 15" M4 (`Mac16,13`, board `J715`, SoC `T8132`, 10-core G16G B1 GPU, macOS 27.2 RTKit `3514.41.1.release`)** running native **Windows 11 Pro ARM64 (`26300.9457`)**.

## Hardware-Verified Results (`0.9.8.0` → `0.9.10.0`)

- **WDDM / Direct3D 11.1 (`dxdiag`)**:
  - Device: `Apple M4 G16G` (`ACPI\AURA8132\0`)
  - Driver Model: `WDDM 2.4`, Feature Levels `11_1, 11_0, 10_1, 10_0, 9_3, 9_2, 9_1`
  - Direct3D Acceleration: **Enabled** (`No problems found`)
  - Shared GPU Memory: `4900 MB` (DXGI) / `9801 MiB` (`DEVICE_LOCAL` in Vulkan)
- **Vulkan `1.4.370` (Honeykrisp / `vulkan_asahi.dll`)**:
  - Physical device: `Apple M4 (G16G B1)` (`vendorID=0x10005`, `deviceID=0x8132`)
  - 3 queue families: Graphics/Compute/Transfer (`8`), Compute/Transfer (`8`), Transfer (`8`)
- **DXVK D3D11 Hardware Smoke Test (`d3d11probe-arm64.exe`)**:
  - Compute (`cs_5_0`): `VERIFIED Out[i] == 3i for all 64 elements`
  - 3D Graphics (`vs_5_0` + `ps_5_0`): `VERIFIED all 8 sampled texels exact` → **`J414S_D3D11_SMOKE_PASS`**
- **Direct DCP (`ASI_DCP_BOARD_J715`)**:
  - Native `2880×1864 @ 60 Hz` scanout, `DART` streams (`scanout-sid0`, `piodma-sid16`, `dcp-sid23`) with 0 invalidation failures
  - Hardware backlight brightness control working
- **Live GPU Telemetry**:
  - `AgxwFreqMhz = 1470 MHz`, `AgxwGpuTempDeciC = 48.5–49.4 °C`
  - 50,000+ hardware 3D renders and 10,000+ hardware computes executed, `ISR` 100% claimed (`0` unclaimed)

## Key Fixes Included in `0.9.10.0`

1. **T8132 `AGXW_G17_FEATURE_VM_STATUS` Fix (`agxw_agx3_params.c`)**:
   - `T8132` (M4 G16G) shared a feature-mask block with `T8122` (M3 G15G) and advertised `AGXW_G17_FEATURE_VM_STATUS` (`1 << 1`), even though Escape op 3 (`VM_STATUS`) is not implemented in `AppleAgxWddmEscape.c` / `agxw_bridge_escape.c`.
   - On the first completed `vkWaitSemaphores` / `ID3D11Fence` wait, `hk_device_check_status()` received `STATUS_NOT_IMPLEMENTED (0xC0000002)` and killed every Vulkan/DXVK/DWM device (`0x887a0005`), causing a permanent black screen.
   - Clearing `AGXW_G17_FEATURE_VM_STATUS` for `AGXW_PROFILE_T8132` immediately unlocked full hardware-accelerated Windows 11 Desktop, DWM, Edge, Vulkan, and D3D11.
2. **Performance & Stability (`Glass PR #149` + `Mesa PR #2876`)**:
   - Enabled V6 submit-sync O(1) fast-paths and 512-entry `DirectReadRangeCache` in KMD.
   - Rebuilt `vulkan_asahi.dll` with `-O3`, `HK_WIN32_COMPLETION_TRACKING=1`, WC Local VRAM command memory (instead of 4 KiB WB shadow slabs), compute submit packing, and async residency.
   - Removed `AgxwFirstDrawLog` synchronous disk I/O from the INF.
   - Observed telemetry improvement: `AgxwShadowSyncExplicitHits` dropped `2235 → 0`, `AgxwGroupsShadowWb` dropped `6990 → 1148`, `AgxwSubmitMaxUs` dropped `13.0 ms → 8.4 ms`, browser video playback smoothed out significantly.
3. **Partial-Rect Discard Fix (`tritonQuery.c` / `AuroraD3D11Triton.dll`)**:
   - `tritonDiscard()` ignored `pRects` and `NumRects` and forwarded whole-view `DiscardView()` to DXVK, bypassing DXVK's partial-rect guard (`d3d11_context.cpp`) and clearing retained UI regions in WinUI 3 / Direct2D / File Explorer.
   - Skipping `Discard` when `NumRects != 0 && pRects != NULL` (valid per D3D11.1 spec, as Discard is an optional hint) preserves retained window regions and improves recovery from transient black screens.

## Known Remaining Issues (WIP)

- Some Windows 11 UI rendering artifacts remain and are under active investigation.
- Occasional GPU Context Fault under heavy load can still trigger a TDR; in-place context fault recovery for `T8132` (`G16G`) needs to be wired to match `G15C`.
- `AuroraD3D12.dll` is not yet packaged in the J715 INF (DirectX 12 shows disabled in `dxdiag`).
