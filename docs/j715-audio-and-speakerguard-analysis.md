# J715 (`T8132`) Audio & SpeakerGuard v2 Engineering Analysis

This document summarizes the hardware findings, TDM channel mapping, diagnostic ABI, and offline failure-mode verification checklist for the **15-inch MacBook Air M4 (`J715` / `T8132`, audio `ext_board_id = 0x2E`)** audio stack (`AppleAopAudio.sys` + Aura `hv_audio_j715.c`).

---

## 1. J715 Speaker Array & TDM Architecture

- **Board ID**: `J715_AUDIO_BOARD_ID = 0x2E` (`J715_T8132_AUDIO=1`).
- **Setup Port Quirk**: `T8132` (`J715`) has **no** setup port (`HW_CFG_T8132.setup_port = false`); touching setup-port registers on J715 must be avoided.
- **6-Speaker TDM Layout** (`48 kHz` Stereo input → 6-slot TDM output, 12-slot V/I sense return):
  - Slot 0: `LW1` (Left Woofer 1)
  - Slot 1: `RW1` (Right Woofer 1)
  - Slot 2: `LT` (Left Tweeter)
  - Slot 3: `RT` (Right Tweeter)
  - Slot 4: `LW2` (Left Woofer 2)
  - Slot 5: `RW2` (Right Woofer 2)
- **In-Kernel SpeakerGuard v2 (`NTASI_SPKSAFE_OUTPUT_AUTHORISED=1`)**:
  - `AppleSpeakerSafetyCore.c` and `AppleMcaSgv2Core.c` are compiled directly into `AppleAopAudio.sys` (alongside `AppleTas2764Core.c` and `AppleCs42l84Core.c`).
  - Reference differential parity specification: `aurora-silicon/speakerguardd` (`spp3` protection unit for V/I-sense MacBooks, including 15" Air M4).

---

## 2. Offline Verification & Failure-Mode Checklist

Before modifying DSP, crossover, or TDM routing in `AppleAopT8152Hw.c` / `AppleAopT8152Core.c`, verify **all** of the following offline (never test unverified DSP changes on live speakers):

1. **Channel & Crossover Integrity**:
   - Stereo handedness (`L` vs `R`), zero unintended channel bleed, correct mapping of second woofer pair (`LW2`/`RW2`), proper `S24` sample alignment.
   - Never apply a tweeter high-pass filter to a woofer lane, and never accidentally bypass the tweeter high-pass crossover.
2. **Filter & Numerical Stability**:
   - Zero filter state leakage across stream stop/restart.
   - IIR stability under full-scale signals (no overflow/wrap at signed extrema), independence from sample format and packet size.
3. **V/I Sense Feedback Integrity**:
   - Sense pairs must not be inverted; slot alignment, enable flags, and readback must match physical amp addresses.
   - Keep synthetic sense inputs strictly separate from physical hardware measurements.
4. **Spectral Diagnostics (`J715SpeakerSpectrumV1`) Constraints**:
   - Must **not** use floating-point arithmetic in kernel context (`J715_BIN_FRAMES = 480u` fixed-point DFT bins at `500 / 2000 / 4000 / 8000 Hz`).
   - Must **not** block DMA, alter existing registry ABIs, or persist raw PCM audio.
   - Guard against spectral bin aliasing, stale previous-window reporting during silence, or lane mixing.
5. **Safety Floor & Opt-In Policy**:
   - Keep candidate crossover/DSP changes opt-in; always preserve the gain floor, hardware high-pass protection, and SpeakerGuard supervisor.
   - Diagnostic tools must never trigger automatic hardware playback.

---

## 3. Passive Live Telemetry Capture (Windows)

Use the read-only PowerShell reader [`tools/diagnostics/Read-J715Spectrum.ps1`](../tools/diagnostics/Read-J715Spectrum.ps1) while playing known test audio manually:

```powershell
.\tools\diagnostics\Read-J715Spectrum.ps1 -Seconds 15
```

It samples the 384-byte `J715SpeakerSpectrumV1` value from `HKLM:\SYSTEM\CurrentControlSet\Enum\ACPI\AURA8157\0\Device Parameters` without modifying the registry or starting playback, and writes per-slot (`LW1`–`RW2`) TX + V/I sense peaks to CSV.
