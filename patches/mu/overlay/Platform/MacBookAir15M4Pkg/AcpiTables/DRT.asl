/** @file
  J715 (Mac16,13 / T8132 / M4) Wireless DART (dart-apcie0) ACPI device (DRT0 / NTAS0011).

  Publishes the Wireless DART ABI v2 coarse discovery methods (DRTB/DRTH/DRTL
  and RSVB/RSVH/RSVS) matching Aura's j715_wifi_dart_prepare() reservation at
  0x10122000000 (+0x10000) and dart-apcie0 at 0x490000000 (+0x4000).

  No _CRS is published by design (see AppleDart DART_HANDOFF.md).

  SPDX-License-Identifier: MIT
**/

DefinitionBlock ("DRT.aml", "SSDT", 2, "NTASI ", "J715DRT ", 0x00000001)
{
    Scope (\_SB)
    {
        Device (DRT0)
        {
            Name (_HID, "NTAS0011")
            Name (_UID, Zero)
            Name (_CCA, Zero)

            Method (_STA, 0, NotSerialized)
            {
                Return (0x0F)
            }

            Method (DRTB, 0, NotSerialized)
            {
                Return (0x0000000490000000)
            }

            Method (DRTH, 0, NotSerialized)
            {
                Return (0x00000004)
            }

            Method (DRTL, 0, NotSerialized)
            {
                Return (0x00004000)
            }

            Method (RSVB, 0, NotSerialized)
            {
                Return (0x0000010122000000)
            }

            Method (RSVH, 0, NotSerialized)
            {
                Return (0x00000101)
            }

            Method (RSVS, 0, NotSerialized)
            {
                Return (0x00010000)
            }
        }
    }
}
