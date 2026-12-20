#!/bin/bash
# SPDX-License-Identifier: MIT
# Safe Stage-1 (AuraMuChainloader) enrollment preflight and installer for macOS Recovery.
# Requires machine-specific APFS UUIDs via environment variables so it never targets
# the wrong volume on another Mac.
set -eu
export LC_ALL=C
export PATH=/usr/bin:/bin:/usr/sbin:/sbin

system_volume="${AURA_LAB_VOLUME:-/Volumes/Aura Lab}"
lab_group="${AURA_LAB_GROUP_UUID:-}"
lab_system_uuid="${AURA_LAB_VOLUME_UUID:-}"
main_system_uuid="${MAIN_SYSTEM_UUID:-}"
image_md5="${STAGE1_IMAGE_MD5:-}"

stop() {
    printf 'STOP: %s\n' "$1" >&2
    exit 1
}

[ -n "$lab_group" ] || stop 'Set AURA_LAB_GROUP_UUID (from `diskutil info "/Volumes/Aura Lab"`).'
[ -n "$lab_system_uuid" ] || stop 'Set AURA_LAB_VOLUME_UUID (from `diskutil info "/Volumes/Aura Lab"`).'
[ -n "$main_system_uuid" ] || stop 'Set MAIN_SYSTEM_UUID (from `diskutil info "/Volumes/Macintosh HD"`).'

case "$#:${1-}" in
    0:) install=0 ;;
    1:--install) install=1 ;;
    *) stop 'Run with no arguments for read-only preflight or with --install to enroll Aura Lab.' ;;
esac
case "$0" in
    */*) packet_dir=${0%/*} ;;
    *) packet_dir=. ;;
esac
image_path="${STAGE1_IMAGE_PATH:-$packet_dir/j715-mu-chainloader.macho}"

volume_info=$(diskutil info "$system_volume" 2>/dev/null) ||
    stop "Mount the target System volume ($system_volume) in Disk Utility."
group=$(printf '%s\n' "$volume_info" | sed -n 's/^ *APFS Volume Group: *//p')
uuid=$(printf '%s\n' "$volume_info" | sed -n 's/^ *Volume UUID: *//p')
[ "$group" = "$lab_group" ] && [ "$uuid" = "$lab_system_uuid" ] ||
    stop 'The mounted System volume does not match AURA_LAB_GROUP_UUID / AURA_LAB_VOLUME_UUID.'
printf 'OK: Target System volume and APFS group match.\n'

[ -f "$image_path" ] || stop "Boot object not found: $image_path"
if [ -n "$image_md5" ]; then
    [ "$(md5 -q "$image_path")" = "$image_md5" ] ||
        stop 'Boot object MD5 checksum differs from STAGE1_IMAGE_MD5.'
fi
properties=$(kmutil inspect -z -B "$image_path" --show-mach-boot-properties 2>&1) ||
    stop 'kmutil could not inspect the boot object.'
kcbz=$(printf '%s\n' "$properties" | sed -n 's/^.*kcbz *: *//p')
[ "$kcbz" = 0 ] || stop 'kmutil did not report kcbz 0.'
printf 'OK: Boot object verified (kcbz 0).\n'

policy_field() {
    printf '%s\n' "$policy" |
        sed -En "s/^[[:blank:]]*$1[[:blank:]]*:[[:blank:]]*(.*[^[:blank:]])[[:blank:]]*$/\1/p"
}

check_policy() {
    policy=$(bputil -d -v "$lab_group" 2>&1) ||
        stop 'bputil could not read target policy. Run this in the paired Recovery terminal.'
    os_type=$(policy_field 'OS Type')
    pairing=$(policy_field 'OS Pairing Status')
    integrity=$(policy_field 'Pairing Integrity')
    ctr_status=$(policy_field 'Kernel CTRR Status')
    printf 'OS Type: %s\nOS Pairing Status: %s\nPairing Integrity: %s\nKernel CTRR: %s\n' \
        "${os_type:-unavailable}" "${pairing:-unavailable}" "${integrity:-unavailable}" \
        "${ctr_status:-unavailable}"
    [ "$os_type" = "one true recoveryOS" ] || stop 'This session is not One True Recovery.'
    [ "$pairing" = "Paired" ] || stop 'The running Recovery is not paired with the target volume.'
    [ "$integrity" = "Valid" ] || stop 'bputil did not confirm valid pairing integrity.'
}

check_policy
if [ "$install" -eq 0 ]; then
    printf 'PASS: read-only preflight completed.\n'
    exit 0
fi

main_info=$(diskutil info "$main_system_uuid" 2>/dev/null) ||
    stop 'The separate fallback macOS system volume could not be verified.'
printf 'OK: Verified fallback macOS volume (%s).\n' "$main_system_uuid"

printf '\nThis step enrolls the J715 Stage-1 chainloader on %s.\n' "$system_volume"
printf 'Type AURA LAB to continue: '
read -r answer || stop 'No confirmation received.'
[ "$answer" = "AURA LAB" ] || stop 'No confirmation received.'

case "$ctr_status" in
    Enabled|Enabled[[:blank:]]*'(sip2): absent')
        bputil -nc -v "$lab_group" ||
            stop 'bputil did not finish successfully.'
        check_policy
        ;;
esac
case "$ctr_status" in
    Disabled|Disabled[[:blank:]]*'(sip2): 1') ;;
    *) stop 'Kernel CTRR is still enabled. Aborting.' ;;
esac

kmutil configure-boot -c "$image_path" -v "$system_volume" ||
    stop 'kmutil configure-boot failed.'
check_policy
printf '\nDONE: Stage-1 chainloader enrolled on %s.\n' "$system_volume"
