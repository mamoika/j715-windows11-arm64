# Troubleshooting Guide

## Build Issues on Windows

### `Windows WDK not found` or `km/wdm.h not found`
- Run `.\scripts\windows\Setup-Toolchain.ps1 -CheckOnly` to inspect detected WDK paths.
- Ensure **both** Windows 11 SDK (`10.0.26100.0`) and Windows 11 WDK (`10.0.26100.0`) are installed, including ARM64 kernel libraries (`Lib\10.0.26100.0\km\arm64\ntoskrnl.lib`) and KMDF 1.33 (`Lib\wdf\kmdf\arm64\1.33\wdfdriverentry.lib`).
- If installed to a custom directory, pass `-WdkRoot <path> -SdkRoot <path>` to `Build-Drivers.ps1`.

### `clang-cl` token-paste error in `wdm.h` (`&##_variable`)
- `cmake/WdkDiscovery.cmake` automatically generates a patched shim `${CMAKE_BINARY_DIR}/wdk-clang-shim/wdm.h` and prepends it to the include path. If you see this error, do a clean configure (`Build-Drivers.ps1 -Clean`).

### `Inf2Cat.exe` not found during `Package-Drivers.ps1`
- `Inf2Cat.exe` ships with the Windows WDK under `C:\Program Files (x86)\Windows Kits\10\bin\<ver>\x86\inf2cat.exe`. `Package-Drivers.ps1` will still produce `.sys`, `.inf`, and `SHA256SUMS.txt` if `Inf2Cat.exe` is absent, and warn that `.cat` was skipped.

---

## Runtime & Driver Diagnostics on J715

### Driver Fails to Load (`Code 52` — Unsigned Driver)
- Ensure Windows Test Signing is enabled (`bcdedit /set testsigning on` + reboot) and your local test-signing public certificate (`.cer`) is installed in both `LocalMachine\Root` and `LocalMachine\TrustedPublisher`.

### GPU / WDDM (`AppleAgxWddm`)
- Verify `AppleAgxWddmJ715Unified.inf` is bound to `ACPI\AURA8132` and `AgxwBoostEffortOverride` is set to `0x8000` (`1056 MHz` fanless cap).
- Decode GPU start/display telemetry using:
  ```bash
  python3 tools/diagnostics/decode-apple-agx-start-telemetry.py <telemetry.bin>
  python3 tools/diagnostics/decode-apple-display-start-telemetry.py <telemetry.bin>
  ```

### Audio (`AppleAopAudio` + SpeakerGuard v2)
- Decode AOP audio start telemetry using:
  ```bash
  python3 tools/diagnostics/decode-apple-aop-audio-start-telemetry.py <telemetry.bin>
  ```
- Never strip `AppleSpeakerSafetyCore.c` or `AppleMcaSgv2Core.c` to debug silence; inspect telemetry and I2C/TDM handoff states instead.

### Wi-Fi (`AppleBcmWifi`)
- Verify user-extracted Broadcom firmware is present under `C:\NTASI\wireless\` and validated with:
  ```bash
  python3 tools/diagnostics/validate-apple-bcm-wireless-firmware.py <firmware-dir>
  ```
- Decode Wi-Fi start telemetry with `tools/diagnostics/decode-apple-bcm-wifi-start-telemetry.py`.

### Hard Power-Off Under Heavy Load
- Confirm `AppleCpuFreqPep.sys` was built with `J715_STATIC_T8132_NO_HVC=1` (P-core max state 14 / `3876 MHz`, E-core max state 6 / `2496 MHz`) and GPU boost cap `AgxwBoostEffortOverride=0x8000` is active.
