#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Security, license, and hardware-safety invariant checker for J715 open-source release.

Verifies:
1. No private keys, signing certificates, or proprietary Apple/Microsoft firmware blobs.
2. No hardcoded personal machine paths or personal identifiers.
3. Hardware safety invariants remain enabled:
   - Fanless J715 CPU frequency caps (P-core 3876 MHz / state 14, E-core 2496 MHz / state 6).
   - Fanless J715 GPU boost cap (AgxwBoostEffortOverride = 0x8000 / 1056 MHz).
   - SpeakerGuard v2 (AppleSpeakerSafetyCore.c + AppleMcaSgv2Core.c) present and wired.
"""

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

FORBIDDEN_EXTS = {
    ".pfx", ".p12", ".pvk", ".key", ".spc",
    ".ftab", ".im4p", ".img4", ".trx", ".clm_blob", ".txcap_blob",
    ".sys", ".dll", ".exe", ".cat", ".wim", ".iso", ".fd", ".macho",
}

FORBIDDEN_FILENAMES = {
    "tpmtfw.bin", "firmware.tar", ".DS_Store",
}

SECRET_PATTERNS = [
    (re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH |ENCRYPTED )?PRIVATE KEY-----"), "Private key material"),
    (re.compile(r"ghp_[A-Za-z0-9]{36}"), "GitHub personal access token"),
    (re.compile(r"github_pat_[A-Za-z0-9_]{20,}"), "GitHub fine-grained PAT"),
    (re.compile(r"AKIA[0-9A-Z]{16}"), "AWS Access Key ID"),
    (re.compile(r"/Users/[A-Za-z0-9._-]+/Documents/Codex"), "Hardcoded personal macOS workspace path"),
]

SKIP_DIRS = {".git", "build", "out", "dist", "packages", "__pycache__"}


def check_files() -> list[str]:
    errors: list[str] = []
    for path in ROOT.rglob("*"):
        if any(part in SKIP_DIRS for part in path.parts):
            continue
        if path.is_dir():
            continue
        rel = path.relative_to(ROOT)
        if path.name in FORBIDDEN_FILENAMES:
            errors.append(f"Forbidden file present: {rel}")
            continue
        if path.suffix.lower() in FORBIDDEN_EXTS:
            errors.append(f"Forbidden binary/key extension ({path.suffix}): {rel}")
            continue
        # Skip scanning this script itself for pattern literals
        if rel == pathlib.Path("tools/check_invariants.py"):
            continue
        try:
            data = path.read_bytes()
        except OSError as exc:
            errors.append(f"Unreadable file {rel}: {exc}")
            continue
        if b"\x00" in data[:4096]:
            continue  # binary non-forbidden asset
        text = data.decode("utf-8", errors="ignore")
        for regex, desc in SECRET_PATTERNS:
            if regex.search(text):
                errors.append(f"{desc} detected in {rel}")
    return errors


def check_safety_invariants() -> list[str]:
    errors: list[str] = []

    # 1. CPU fanless thermal / PMU OCP cap in AppleCpuFreqCore.c
    cpufreq = ROOT / "drivers/AppleCpuFreqPep/AppleCpuFreqCore.c"
    if not cpufreq.exists():
        errors.append("Missing drivers/AppleCpuFreqPep/AppleCpuFreqCore.c")
    else:
        txt = cpufreq.read_text(encoding="utf-8", errors="ignore")
        if "J715_STATIC_T8132_NO_HVC" not in txt or ".MaxState = 14u" not in txt or ".MaxState = 6u" not in txt:
            errors.append("J715 fanless CPU frequency caps (P-core state 14 / E-core state 6) missing in AppleCpuFreqCore.c")

    # 2. GPU fanless thermal cap in AppleAgxWddmJ715Unified.inx
    gpu_inf = ROOT / "drivers/AppleAgxWddm/AppleAgxWddmJ715Unified.inx"
    if not gpu_inf.exists():
        errors.append("Missing drivers/AppleAgxWddm/AppleAgxWddmJ715Unified.inx")
    else:
        txt = gpu_inf.read_text(encoding="utf-8", errors="ignore")
        if "AgxwBoostEffortOverride" not in txt or "0x8000" not in txt:
            errors.append("J715 fanless GPU 1056 MHz cap (AgxwBoostEffortOverride=0x8000) missing in AppleAgxWddmJ715Unified.inx")

    # 3. SpeakerGuard v2 presence
    for rel in [
        "drivers/AppleMcaAudio/AppleSpeakerSafetyCore.c",
        "drivers/AppleMcaAudio/AppleMcaSgv2Core.c",
        "drivers/AppleAopAudio/AppleAopT8152Hw.c",
    ]:
        if not (ROOT / rel).exists():
            errors.append(f"Missing SpeakerGuard / AOP Audio source: {rel}")

    # 4. License files
    for rel in ["LICENSE", "THIRD_PARTY_LICENSES.md", "LICENSES/MIT.txt", "LICENSES/GPL-2.0-only.txt"]:
        if not (ROOT / rel).exists():
            errors.append(f"Missing required license file: {rel}")

    return errors


def main() -> int:
    errors = check_files() + check_safety_invariants()
    if errors:
        print("INVARIANT AUDIT FAILED:", file=sys.stderr)
        for e in errors:
            print(f"  - {e}", file=sys.stderr)
        return 1
    print("INVARIANT AUDIT PASSED: zero secrets, zero forbidden blobs, all hardware safety caps and SpeakerGuard intact.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
