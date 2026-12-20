# Security & Hardware Safety Policy

## Hardware Safety Invariants (Non-Negotiable)

The 15-inch MacBook Air M4 (`J715` / `T8132`) is a **fanless** laptop with micro-speakers that can be physically damaged by unguarded high-power output and a PMU overcurrent protection (OCP) envelope that will hard-power-off the machine if all CPU and GPU cores boost simultaneously without caps.

The following safety controls are enforced in code and verified automatically in CI (`tools/check_invariants.py`):

1. **SpeakerGuard v2 (`AppleAopAudio`)**: `AppleSpeakerSafetyCore.c` and `AppleMcaSgv2Core.c` must remain compiled and active in `AppleAopAudio.sys`. Never bypass speaker excursion/thermal protection.
2. **Fanless CPU Frequency / PMU OCP Caps (`AppleCpuFreqPep`)**: `J715_STATIC_T8132_NO_HVC` caps P-cores at state 14 (`3876 MHz`) and E-cores at state 6 (`2496 MHz`) to prevent PMU overcurrent trips under combined CPU+GPU load.
3. **Fanless GPU Boost Cap (`AppleAgxWddm`)**: `AppleAgxWddmJ715Unified.inx` enforces `AgxwBoostEffortOverride = 0x8000` (`1056 MHz` cap) by default.

## Signing & Key Hygiene

- **Never commit** private keys (`.pfx`, `.p12`, `.pvk`, `.key`) or test-signing certificates to this repository.
- Local builds default to unsigned `.sys` binaries. When `-TestSign` is passed to `scripts/windows/Package-Drivers.ps1`, an ephemeral local self-signed certificate is created in `Cert:\CurrentUser\My` on the developer's machine.

## Reporting Vulnerabilities

If you discover a kernel privilege escalation, memory safety bug, or hardware safety hazard (e.g., thermal/OCP or speaker protection bypass), please open a private security advisory via GitHub Security Advisories rather than a public issue.
