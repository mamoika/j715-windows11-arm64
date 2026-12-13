#!/bin/bash
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "Uruchom z sudo: sudo /bin/bash $0 [sciezka_do_stage2.macho]" >&2
    exit 1
fi

ROOT="/Users/ruslanmamoika/Documents/Codex/2026-12-12/https-github-com-aurora-silicon-glass"
STG2="${1:-$ROOT/work/j715-stage2/j715-mu-stage2.bin}"
[ -f "$STG2" ] || { echo "Brak pliku Stage-2: $STG2" >&2; exit 1; }

# Find the disk0 partition containing NTASIRDK (our 2.4 GB J715WINPE partition)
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
    echo "STOP: Nie znaleziono partycji NTASIRDK na disk0!" >&2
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
echo ">>> Zapisuje Stage-2 ($SIZE B) na /dev/r$PART @ +2.0 GiB (bez ruszania NTASIRDK i macOS)..."
cat "$HDR_TMP" "$STG2" | dd of="/dev/r$PART" bs=4096 seek=524288 conv=sync status=progress
sync

CHECK="$(dd if="/dev/r$PART" bs=4096 skip=524288 count=1 2>/dev/null | head -c 8)"
if [ "$CHECK" != "J715STG2" ]; then
    echo "STOP: Weryfikacja naglowka J715STG2 nie powiodla sie ('$CHECK')" >&2
    exit 1
fi
echo ">>> GOTOWE! Stage-2 zaktualizowany na /dev/$PART (bez Recovery!)."
