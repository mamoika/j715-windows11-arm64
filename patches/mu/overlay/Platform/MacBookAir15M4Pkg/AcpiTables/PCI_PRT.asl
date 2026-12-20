/** @file
  J715 (Mac16,13 / T8132 / M4) PCI0 / RP00 _PRT interrupt routing table.

  On Aura's emulated GICv3 carrier (no GICv2m/ITS), Windows pci.sys needs a
  valid _PRT entry on both PCI0 and Root Port 00:00.0 (RP00) to satisfy
  interrupt arbitration for bus-1 endpoints (BCM4388 Wi-Fi 01:00.0 and BT
  01:00.1) without returning Code 12 (0xC0000018). AppleBcmWifi uses its
  built-in completion-ring poll timer on platforms without MSI delivery.

  SPIs 984..987 are unused on J715 (below 1019, clear of 990 AHCI, 991 MTP,
  and 995 XHC1).

  SPDX-License-Identifier: MIT
**/

DefinitionBlock ("PCI_PRT.aml", "SSDT", 2, "NTASI ", "J715PRT ", 0x00000001)
{
    External (\_SB.PCI0, DeviceObj)

    Scope (\_SB.PCI0)
    {
        Name (_PRT, Package ()
        {
            Package () { 0x0000FFFF, 0, 0, 984 },
            Package () { 0x0000FFFF, 1, 0, 985 },
            Package () { 0x0000FFFF, 2, 0, 986 },
            Package () { 0x0000FFFF, 3, 0, 987 }
        })

        Device (RP00)
        {
            Name (_ADR, 0x00000000)
            Name (_PRT, Package ()
            {
                Package () { 0x0000FFFF, 0, 0, 984 },
                Package () { 0x0000FFFF, 1, 0, 985 },
                Package () { 0x0000FFFF, 2, 0, 986 },
                Package () { 0x0000FFFF, 3, 0, 987 }
            })
        }
    }
}
