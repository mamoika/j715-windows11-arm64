#!/bin/bash
# SPDX-License-Identifier: MIT
# Zero-Recovery Stage-2 flasher for J715 (MacBook Air 15" M4 / T8132).
# Writes j715-mu-stage2.bin to the +2.0 GiB offset of the NTASIRDK lab partition
# without touching macOS, Preboot, Recovery, or the Stage-1 chainloader.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "Run with sudo: sudo /bin/bash $0 <path-to-j715-mu-stage2.bin>" >&2
    exit 1
fi

STG2="${1:-${J715_STAGE2_BIN:-}}"
if [ -z "$STG2" ] || [ ! -f "$STG2" ]; then
    echo "Usage: sudo $0 <path-to-j715-mu-stage2.bin> (or set J715_STAGE2_BIN)" >&2
    exit 1
fi

# Locate the Microsoft Basic Data partition starting with the NTASIRDK signature.
PART=""
for p in /dev/rdisk0s*; do
    base="${p#/dev/r}"
    case "$base" in
        disk0s1|disk0s2) continue ;;
    esac
    ptype="$(diskutil info "/dev/$base" 2>/dev/null | sed -n 's/^ *Partition Type: *//p')"
    [ "$ptype" = "Microsoft Basic Data" ] || continue
    magic="$(dd if="$p" bs=4096 count=1 2>/dev/null | head -c 8 || true)"
    if [ "$magic" = "NTASIRDK" ]; then
        PART="$base"
        break
    fi
done

if [ -z "$PART" ]; then
    echo "STOP: No NTASIRDK partition found on disk0." >&2
    diskutil list disk0
    exit 1
fi

SIZE=$(stat -f%z "$STG2")
HDR_TMP="$(mktemp)"
trap 'rm -f "$HDR_TMP"' EXIT
python3 -c '
import struct, sys
sz = int(sys.argv[1])
hdr = b"J715STG2" + struct.pack("<II", sz, 0) + b"\x00" * (4096 - 16)
open(sys.argv[2], "wb").write(hdr)
' "$SIZE" "$HDR_TMP"

diskutil unmount "/dev/$PART" 2>/dev/null || true
echo ">>> Writing Stage-2 ($SIZE bytes) to /dev/r$PART @ +2.0 GiB (macOS & NTASIRDK untouched)..."
cat "$HDR_TMP" "$STG2" | dd of="/dev/r$PART" bs=4096 seek=524288 conv=sync status=progress
sync

CHECK="$(dd if="/dev/r$PART" bs=4096 skip=524288 count=1 2>/dev/null | head -c 8)"
if [ "$CHECK" != "J715STG2" ]; then
    echo "STOP: J715STG2 header verification failed ('$CHECK')." >&2
    exit 1
fi
echo ">>> DONE: Stage-2 updated on /dev/$PART."
