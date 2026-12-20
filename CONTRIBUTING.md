# Contributing

Contributions from human developers and AI coding agents are welcome! This repository is structured so each Windows ARM64 driver can be built, tested, and packaged independently on Windows 11 ARM64 or Windows x64.

## Non-Negotiable Rules

1. **Preserve Hardware Safety Invariants**:
   - Do **not** disable or bypass SpeakerGuard v2 (`AppleSpeakerSafetyCore.c`, `AppleMcaSgv2Core.c`).
   - Do **not** remove the fanless J715 CPU frequency caps (`MaxState = 14u` P-core / `MaxState = 6u` E-core under `J715_STATIC_T8132_NO_HVC`) or GPU boost cap (`AgxwBoostEffortOverride = 0x8000`).
2. **No Proprietary Blobs or Private Keys**:
   - Never commit Microsoft Windows binaries, WDK files, Apple firmware/calibration blobs (`tpmtfw.bin`, `.ftab`, `.trx`, `.im4p`, `.dat`), or private signing keys (`.pfx`, `.pvk`, `.key`).
3. **Clean-Room & License Hygiene**:
   - Preserve all existing `SPDX-License-Identifier` headers and copyright notices.
   - Do not copy GPL-only Linux or Aura code into MIT-licensed Windows drivers. Document provenance in `patches/manifest.json` and `THIRD_PARTY_LICENSES.md`.
4. **No Hardcoded Local Paths**:
   - All build scripts must work from a clean clone on Windows without macOS-only or user-specific paths.

## Pull Request Checklist

Before opening a pull request, run:

```powershell
# 1. Run safety, secret, license & host unit tests
.\scripts\windows\Test-HostSuite.ps1

# 2. Verify affected driver(s) compile cleanly for ARM64
.\scripts\windows\Build-Drivers.ps1 -Driver <YourDriver>
```

Keep PRs focused on a single subsystem or driver, and note whether changes were compile-tested only or hardware-verified on physical `Mac16,13` (`J715` / `T8132`).
