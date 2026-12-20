#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Cross-platform .inx -> .inf generator with monotonic DriverVer substitution.

Works identically on Windows (PowerShell/CMD), macOS, and Linux without
requiring BSD/GNU sed or date extensions.
"""

import argparse
import datetime
import pathlib
import re
import sys


def compute_monotonic_version(major: int, minor: int) -> str:
    now = datetime.datetime.now(datetime.timezone.utc)
    epoch_2026 = datetime.datetime(2026, 1, 1, tzinfo=datetime.timezone.utc)
    days = max(0, (now - epoch_2026).days)
    minutes = now.hour * 60 + now.minute
    if days > 65535 or minutes > 65535:
        raise ValueError(f"Version components out of Windows 16-bit range: {days}.{minutes}")
    date_str = now.strftime("%m/%d/%Y")
    return f"{date_str},{major}.{minor}.{days}.{minutes}"


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Windows .inf from .inx template")
    parser.add_argument("--input", required=True, type=pathlib.Path, help="Input .inx file")
    parser.add_argument("--output", required=True, type=pathlib.Path, help="Output .inf file")
    parser.add_argument("--arch", default="arm64", help="Target architecture token (default: arm64)")
    parser.add_argument("--version", default="", help="Explicit DriverVer (MM/DD/YYYY,a.b.c.d)")
    parser.add_argument("--major", type=int, default=0, help="Major version for monotonic DriverVer")
    parser.add_argument("--minor", type=int, default=1, help="Minor version for monotonic DriverVer")
    args = parser.parse_args()

    text = args.input.read_text(encoding="utf-8")
    driver_ver = args.version if args.version else compute_monotonic_version(args.major, args.minor)

    out = text.replace("$ARCH$", args.arch)
    out = out.replace("$DRIVERVER$", driver_ver)

    if "$ARCH$" in out or "$DRIVERVER$" in out:
        print(f"error: unsubstituted token remained in {args.output}", file=sys.stderr)
        return 2

    if not re.search(r"(?m)^\s*DriverVer\s*=\s*\d{2}/\d{2}/\d{4}\s*,\s*\d+\.\d+\.\d+\.\d+", out):
        print(f"error: DriverVer missing or malformed in {args.output}", file=sys.stderr)
        return 3

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(out, encoding="utf-8", newline="\r\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
