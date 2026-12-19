# Apple M4 (`G16G B1` / `T8132`) GPU Acceleration & Direct DCP Bring-up on J715

Hardware-verified on physical **MacBook Air 15" M4 (`Mac16,13`, board `J715`, SoC `T8132`, 10-core G16G B1 GPU, macOS 27.2 RTKit `3514.41.1.release`)** running native **Windows 11 Pro ARM64 (`26300.9457`)**.

## Hardware-Verified Results (`0.9.17.0`)

- **WDDM / Direct3D 12 + Direct3D 11.1 (`dxdiag`)**:
  - Device: `Apple M4 G16G` (`ACPI\AURA8132\0`), Driver Version `0.9.17.0`
  - Driver Model: `WDDM 2.4`, **`DDI Version: 12`** (`AuroraD3D12.dll` loaded in 4th UMD slot)
  - Adapter Attributes: `HARDWARE_TYPE_GPU, D3D11_GRAPHICS, D3D12_GRAPHICS, D3D12_CORE_COMPUTE, D3D12_GENERIC_ML, D3D12_GENERIC_MEDIA`
  - Direct3D Acceleration: **Enabled** (`No problems found`)
  - Shared GPU Memory: `4900 MB` (DXGI) / `9801 MiB` (`DEVICE_LOCAL` in Vulkan)
- **Vulkan `1.4.370` (Honeykrisp / `vulkan_asahi.dll`)**:
  - Physical device: `Apple M4 (G16G B1)` (`vendorID=0x10005`, `deviceID=0x8132`)
  - 3 queue families: Graphics/Compute/Transfer (`8`), Compute/Transfer (`8`), Transfer (`8`)
- **DXVK D3D11 Hardware Smoke Test (`d3d11probe-arm64.exe`)**:
  - Compute (`cs_5_0`): `VERIFIED Out[i] == 3i for all 64 elements`
  - 3D Graphics (`vs_5_0` + `ps_5_0`): `VERIFIED all 8 sampled texels exact` → **`J414S_D3D11_SMOKE_PASS`**
- **CPU Frequency Scaling (`AppleCpuFreqPep` T8132 v3)**:
  - `dxdiag`: `Apple M4 (10 CPUs), ~3.9GHz` (P-core capped at state 14 `3876 MHz`, E-core at state 6 `2496 MHz`, zero EL2 `hvc #0` instructions)
- **Live GPU Telemetry (`0.9.17.0`)**:
  - `AgxwBoostEffortOverride = 0x8000` → `AgxwActualPstate = 5`, `AgxwFreqMhz = 1056 MHz`
  - **43,799 hardware 3D renders** (`0xab17`) and **13,577 hardware computes** (`0x3509`) executed
  - **`0` Context Faults**, **`0` Recoveries/TDR**, **`0` Refusals**, `ISR = 37,056 / 37,056` (`0` unclaimed)

## Key Fixes Added in `0.9.14.0` → `0.9.17.0`

1. **Native Direct3D 12 UMD (`AuroraD3D12.dll`)**:
   - Cross-compiled `AuroraD3D12.dll` (ARM64 PE32+, statically linked `dxil-spirv`, `libc++`, `libunwind`, `libwinpthread`, zero non-Windows DLL imports, exports `OpenAdapter12`) and registered in the 4th `InstalledDisplayDrivers` / `UserModeDriverName` slot.
2. **Honeykrisp D3DKMT Stability & Performance Backports (Mesa `cae93c244`)**:
   - `AGX_BO_NO_CPU_MAP` for private `DEVICE_LOCAL` allocations (`agx_bo.c`, `hk_device_memory.c`) — eliminated unnecessary CPU shadow pages.
   - `hk_gpu_waits` completion tracking enabled (`HK_WIN32_COMPLETION_TRACKING=1`, `hk_physical_device.c`, `hk_queue.c`).
   - Excluded USC-window BOs and `AGX_BO_LOW_VA` from `cached_writable_cpu` (`agx_device_d3dkmt.c`).
   - Fixed `agx_d3dkmt_bridge_enabled()` (`agx_d3dkmt_bridge.c`) to verify `GetModuleHandleA(AURORA_GPU_BRIDGE_MODULE) != NULL`, fixing `0 physical devices` for standalone Vulkan/DXVK apps launched from `explorer.exe`.
3. **Triton DirectComposition & Blt Fixes (`AuroraD3D11Triton.dll`)**:
   - Tracked shared-surface RTV renders (`sharedRtvDirty` in `tritonView.c`) and added `tritonDeviceFlushAndWait` on cross-process shared-texture copies/updates/blits (`tritonResource.c`, `tritonDxgi.c`), fixing the missing/blank address bar and toolbar in Windows 11 File Explorer.
   - Allowed `flags.Convert` within the 32-bit BGRA/BGRX family in `tritonDxgiBltCommon` and flushed before blocking `Map(READ)`.
4. **Safe Fanless GPU Frequency Cap (`1056 MHz`)**:
   - Set `AgxwBoostEffortOverride = 0x8000` (P5 = `1056 MHz`) in `AppleAgxWddm.inf` for fanless MacBook Air M4 (`J715`).

## Known Remaining Issues (WIP)

- **Screenshots (`Snipping Tool` / `PrintScreen` / Desktop Duplication)**: still capture black frames and need further `Present1` / Desktop Duplication investigation.
- **Thermal throttling on fanless MacBook Air M4 (`J715`)**: `AppleCpuFreqPep` T8132 v3 does not yet implement dynamic thermal throttling; sustained combined all-core CPU + 3D game load (e.g., Windows Update + Hearthstone) can push SoC die temperature to ~97.5–100 °C and trigger Apple PMU/SMC thermal power-off.
- **Direct3D 12**: `AuroraD3D12.dll` is recognized and loaded (`DDI 12`, `D3D12_GRAPHICS` in `dxdiag`), but full D3D12 rendering/game testing is still pending.
