#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Downloads and extracts official Microsoft Windows 11 WDK + SDK NuGet packages
# for macOS / Linux -> Windows ARM64 cross-compilation (clang-cl + lld-link).
#
# Downloaded Microsoft binaries stay in a local gitignored cache (.wdk-cache/)
# and are NEVER committed to this repository.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
CACHE_DIR="${1:-${J715_WDK_CACHE:-$REPO_ROOT/.wdk-cache}}"
WDK_PKG_VER="${WDK_NUGET_VERSION:-10.0.26100.6584}"

mkdir -p "$CACHE_DIR"

fetch_nuget() {
    local pkg_id="$1"
    local ver="$2"
    local dest="$3"
    local lower_id
    lower_id="$(printf '%s' "$pkg_id" | tr '[:upper:]' '[:lower:]')"
    local url="https://api.nuget.org/v3-flatcontainer/${lower_id}/${ver}/${lower_id}.${ver}.nupkg"
    local nupkg="$CACHE_DIR/${lower_id}.${ver}.nupkg"

    if [ -d "$dest/c/Include" ] || [ -d "$dest/c/Lib" ]; then
        echo "[OK] Already extracted: $pkg_id ($ver)"
        return 0
    fi
    echo ">>> Downloading $pkg_id ($ver) from NuGet..."
    curl -fsSL "$url" -o "$nupkg"
    mkdir -p "$dest"
    unzip -qo "$nupkg" -d "$dest"
    rm -f "$nupkg"
}

fetch_nuget "Microsoft.Windows.WDK.ARM64" "$WDK_PKG_VER" "$CACHE_DIR/wdk-arm64"
fetch_nuget "Microsoft.Windows.SDK.CPP" "$WDK_PKG_VER" "$CACHE_DIR/windows-sdk-cpp"

echo ""
echo ">>> WDK & SDK ready for macOS/Linux cross-compilation:"
echo "    export WDK_ROOT=\"$CACHE_DIR/wdk-arm64/c\""
echo "    export SDK_ROOT=\"$CACHE_DIR/windows-sdk-cpp/c\""
