#!/bin/bash
set -eu
export LC_ALL=C
export PATH=/usr/bin:/bin:/usr/sbin:/sbin

system_volume="/Volumes/Aura Lab"
lab_group="A552F5F8-E457-4C9E-9E60-6236E40310A9"
lab_system_uuid="CDF25388-528E-47D1-9159-3FB5E326E4B2"
main_system_uuid="5DC6CE16-C50E-4159-98D3-0EA2F7601C18"
image_md5="09f322a2bfd211f09d89a3ea284130e3"

stop() {
    printf 'STOP: %s\n' "$1" >&2
    exit 1
}

case "$#:${1-}" in
    0:) install=0 ;;
    1:--install) install=1 ;;
    *) stop 'Run with no arguments to check or with --install to enroll Aura Lab.' ;;
esac
case "$0" in
    */*) packet_dir=${0%/*} ;;
    *) packet_dir=. ;;
esac
image_path="$packet_dir/j715-mu-chainloader.macho"

volume_info=$(diskutil info "$system_volume" 2>/dev/null) ||
    stop 'Mount the Aura Lab System volume in Disk Utility.'
name=$(printf '%s\n' "$volume_info" | sed -n 's/^ *Volume Name: *//p')
group=$(printf '%s\n' "$volume_info" | sed -n 's/^ *APFS Volume Group: *//p')
uuid=$(printf '%s\n' "$volume_info" | sed -n 's/^ *Volume UUID: *//p')
[ "$name" = "Aura Lab" ] && [ "$group" = "$lab_group" ] && [ "$uuid" = "$lab_system_uuid" ] ||
    stop 'The mounted System volume does not match the recorded Aura Lab installation.'
printf 'OK: Aura Lab System volume and group match.\n'

[ -f "$image_path" ] && [ "$(md5 -q "$image_path")" = "$image_md5" ] ||
    stop 'The boot object is missing or its checksum differs.'
properties=$(kmutil inspect -z -B "$image_path" --show-mach-boot-properties 2>&1) ||
    stop 'kmutil could not inspect the boot object.'
kcbz=$(printf '%s\n' "$properties" | sed -n 's/^.*kcbz *: *//p')
[ "$kcbz" = 0 ] || stop 'kmutil did not report kcbz 0.'
printf 'OK: boot object checksum and kcbz 0.\n'

policy_field() {
    printf '%s\n' "$policy" |
        sed -En "s/^[[:blank:]]*$1[[:blank:]]*:[[:blank:]]*(.*[^[:blank:]])[[:blank:]]*$/\1/p"
}

check_policy() {
    policy=$(bputil -d -v "$lab_group" 2>&1) ||
        stop 'bputil could not read Aura Lab policy. Run this in the paired Recovery terminal.'
    os_type=$(policy_field 'OS Type')
    pairing=$(policy_field 'OS Pairing Status')
    integrity=$(policy_field 'Pairing Integrity')
    ctr_status=$(policy_field 'Kernel CTRR Status')
    printf 'OS Type: %s\nOS Pairing Status: %s\nPairing Integrity: %s\nKernel CTRR: %s\n' \
        "${os_type:-unavailable}" "${pairing:-unavailable}" "${integrity:-unavailable}" \
        "${ctr_status:-unavailable}"
    [ "$os_type" = "one true recoveryOS" ] || stop 'This session is not One True Recovery.'
    [ "$pairing" = "Paired" ] || stop 'The running Recovery is not paired with Aura Lab.'
    [ "$integrity" = "Valid" ] || stop 'bputil did not confirm valid pairing integrity.'
}

check_policy
if [ "$install" -eq 0 ]; then
    printf 'PASS: read-only preflight completed.\n'
    exit 0
fi

main_info=$(diskutil info "$main_system_uuid" 2>/dev/null) ||
    stop 'The separate Macintosh HD system volume could not be verified.'
main_name=$(printf '%s\n' "$main_info" | sed -n 's/^ *Volume Name: *//p')
[ "$main_name" = "Macintosh HD" ] || stop 'The separate Macintosh HD system volume could not be verified.'
case "$ctr_status" in
    Enabled|Enabled[[:blank:]]*'(sip2): absent'|Disabled|Disabled[[:blank:]]*'(sip2): 1') ;;
    *) stop 'bputil reported an unexpected Kernel CTRR status.' ;;
esac

printf '\nThe next step installs the J715 Windows 11 ARM64 WinPE boot with WinSxS/Users/ProgramData + 0xEF proc name on Aura Lab.\n'
printf 'Fallback system: Macintosh HD. Type AURA LAB to continue: '
read -r answer || stop 'No confirmation received.'
[ "$answer" = "AURA LAB" ] || stop 'No confirmation received.'

case "$ctr_status" in
    Enabled|Enabled[[:blank:]]*'(sip2): absent')
        bputil -nc -v "$lab_group" ||
            stop 'bputil did not finish successfully. Aura Lab policy may need inspection.'
        check_policy
        ;;
esac
case "$ctr_status" in
    Disabled|Disabled[[:blank:]]*'(sip2): 1') ;;
    *) stop 'Kernel CTRR is still enabled. The boot object has not been installed.' ;;
esac

current_uuid=$(diskutil info "$system_volume" | sed -n 's/^ *Volume UUID: *//p')
[ "$current_uuid" = "$lab_system_uuid" ] || stop 'The mounted Aura Lab target changed.'
[ "$(md5 -q "$image_path")" = "$image_md5" ] || stop 'The boot object changed.'
printf '\nEnrolling only %s. If macOS asks for a volume, choose Aura Lab.\n' "$system_volume"
kmutil configure-boot -c "$image_path" -v "$system_volume" ||
    stop 'kmutil failed. Aura Lab policy may already have changed.'
check_policy
case "$ctr_status" in
    Disabled|Disabled[[:blank:]]*'(sip2): 1') ;;
    *) stop 'The boot object was installed, but Kernel CTRR is no longer confirmed disabled. Do not start Aura Lab.' ;;
esac
printf '\nDONE: Aura + Mu Windows 11 ARM64 WinPE boot with WinSxS/Users/ProgramData + 0xEF proc name is enrolled on Aura Lab.\n'
printf 'From the Recovery Apple menu, select Startup Disk, choose Macintosh HD and restart.\n'
printf 'Verify Macintosh HD boots by default, then hold Touch ID at startup to pick Aura Lab once.\n'
