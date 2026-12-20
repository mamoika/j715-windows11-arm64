#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Cross-compiles all 15 J715 Windows 11 ARM64 kernel drivers (or selected targets)
# on macOS or Linux using CMake, Ninja, clang-cl, and lld-link.
#
# Usage:
#   ./scripts/unix/build-drivers.sh                  # Build all 15 drivers
#   ./scripts/unix/build-drivers.sh AppleAopAudio    # Build one driver independently
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
CACHE_DIR="${J715_WDK_CACHE:-$REPO_ROOT/.wdk-cache}"
BUILD_DIR="${BUILD_DIR:-$REPO_ROOT/build/arm64-clang-cl}"

WDK_ROOT="${WDK_ROOT:-$CACHE_DIR/wdk-arm64/c}"
SDK_ROOT="${SDK_ROOT:-$CACHE_DIR/windows-sdk-cpp/c}"

if [ ! -d "$WDK_ROOT/Include" ] || [ ! -d "$SDK_ROOT/Include" ]; then
    echo "error: WDK_ROOT ($WDK_ROOT) or SDK_ROOT ($SDK_ROOT) not found." >&2
    echo "Run ./scripts/unix/setup-wdk.sh first, or export WDK_ROOT and SDK_ROOT." >&2
    exit 1
fi

# Prefer Homebrew LLVM on macOS if present
if [ -d "/opt/homebrew/opt/llvm/bin" ]; then
    export PATH="/opt/homebrew/opt/llvm/bin:$PATH"
fi

echo ">>> Configuring J715 ARM64 cross-build (clang-cl + Ninja)..."
cmake -S "$REPO_ROOT" -B "$BUILD_DIR" -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE="$REPO_ROOT/cmake/toolchains/windows-arm64-clang-cl.cmake" \
    -DCMAKE_BUILD_TYPE=Release \
    -DWDK_ROOT="$WDK_ROOT" \
    -DSDK_ROOT="$SDK_ROOT" \
    -DJ715_BUILD_DRIVERS=ON \
    -DJ715_BUILD_HOST_TESTS=OFF \
    -DJ715_STATIC_T8132_NO_HVC=ON \
    -DJ715_T8132_AUDIO=ON

if [ "$#" -gt 0 ]; then
    echo ">>> Building selected driver(s): $*"
    cmake --build "$BUILD_DIR" --parallel --target "$@"
else
    echo ">>> Building all 15 J715 ARM64 drivers..."
    cmake --build "$BUILD_DIR" --parallel
fi

echo ""
echo ">>> Verifying ARM64 PE headers (0xAA64):"
python3 - "$BUILD_DIR/drivers" <<'PY'
import pathlib, struct, sys

root = pathlib.Path(sys.argv[1])
sys_files = sorted(root.rglob("*.sys"))
if not sys_files:
    sys.exit("error: no .sys files built")
for p in sys_files:
    data = p.read_bytes()
    pe_off = struct.unpack_from("<I", data, 0x3C)[0]
    machine = struct.unpack_from("<H", data, pe_off + 4)[0]
    if machine != 0xAA64:
        sys.exit(f"error: {p.name} machine 0x{machine:04X} != 0xAA64 (ARM64)")
    print(f"  [PE OK] {p.name:<28} Machine=0x{machine:04X} (ARM64)  {len(data):>8,} bytes")
PY
