/** @file
  J715 (Mac16,13 / T8132 / M4) AOP Audio (Borealis / AppleAopAudio) ACPI device.

  Verified from live J715 IODeviceTree:
    AOP ASC        = 0x390600000 (len 0x4000)
    AOP RTKit mbox = 0x390608000 (len 0x4000)
    AOP setup mbox = 0x3D067C000 (len 0x4000)
    admac-leap-s   = 0x3D3200000 (len 0x34000)
    admac-base-ns  = 0x393800000 (len 0x34000)
    PMGR AOP       = 0x388284000 (len 0x4000)
    i2c1 (CS42L84) = 0x3AD014000 (len 0x4000)
    i2c3 (6x amp)  = 0x3AD01C000 (len 0x4000)
    PMGR G0 I2C1/3 = 0x380700290 (len 0x14)
    pinctrl_ap     = 0x39A000000 (len 0x400)
    Handoff (RO)   = 0xF70008000 (len 0x4000)
    DMA Arena      = 0xF80000000 (len 0x1000000)
    pinctrl_nub 17 = 0x3881F0044 (len 0x4)

  SPDX-License-Identifier: MIT
**/

DefinitionBlock ("AUDIO.aml", "SSDT", 0x02, "Apple", "J715AUD ", 0x00000001)
{
    Scope (\_SB)
    {
        Device (AOPA)
        {
            Name (_HID, "AURA8157")
            Name (_UID, Zero)
            Name (_CCA, One)

            Name (_CRS, ResourceTemplate ()
            {
                // Window 0: AOP ASC
                QWordMemory (
                    ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite,
                    0x0000000000000000,
                    0x0000000390600000,
                    0x0000000390603FFF,
                    0x0000000000000000,
                    0x0000000000004000
                    )
                // Window 1: AOP RTKit mailbox (ASC + 0x8000)
                QWordMemory (
                    ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite,
                    0x0000000000000000,
                    0x0000000390608000,
                    0x000000039060BFFF,
                    0x0000000000000000,
                    0x0000000000004000
                    )
                // Window 2: AOP setup mailbox (exclave)
                QWordMemory (
                    ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite,
                    0x0000000000000000,
                    0x00000003D067C000,
                    0x00000003D067FFFF,
                    0x0000000000000000,
                    0x0000000000004000
                    )
                // Window 3: admac-leap-ns (internal mic array, T8132 admac0 @ 0x393300000)
                QWordMemory (
                    ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite,
                    0x0000000000000000,
                    0x0000000393300000,
                    0x0000000393333FFF,
                    0x0000000000000000,
                    0x0000000000034000
                    )
                // Window 4: admac-base-ns (3.5mm jack + speakers)
                QWordMemory (
                    ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite,
                    0x0000000000000000,
                    0x0000000393800000,
                    0x0000000393833FFF,
                    0x0000000000000000,
                    0x0000000000034000
                    )
                // Window 5: PMGR AOP
                QWordMemory (
                    ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite,
                    0x0000000000000000,
                    0x0000000388284000,
                    0x0000000388287FFF,
                    0x0000000000000000,
                    0x0000000000004000
                    )
                // Window 6: i2c1 (CS42L84 @ 0x4B)
                QWordMemory (
                    ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite,
                    0x0000000000000000,
                    0x00000003AD014000,
                    0x00000003AD017FFF,
                    0x0000000000000000,
                    0x0000000000004000
                    )
                // Window 7: i2c3 (6x SN012776 @ 0x38..0x3D)
                QWordMemory (
                    ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite,
                    0x0000000000000000,
                    0x00000003AD01C000,
                    0x00000003AD01FFFF,
                    0x0000000000000000,
                    0x0000000000004000
                    )
                // Window 8: PMGR G0 PS_I2C1 (+0x290) and PS_I2C3 (+0x2A0)
                QWordMemory (
                    ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite,
                    0x0000000000000000,
                    0x0000000380700290,
                    0x00000003807002A3,
                    0x0000000000000000,
                    0x0000000000000014
                    )
                // Window 9: pinctrl_ap (pins 0..255)
                QWordMemory (
                    ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite,
                    0x0000000000000000,
                    0x000000039A000000,
                    0x000000039A0003FF,
                    0x0000000000000000,
                    0x0000000000000400
                    )
                // Window 10: RO Audio Handoff page
                QWordMemory (
                    ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    Cacheable, ReadOnly,
                    0x0000000000000000,
                    0x0000000F70008000,
                    0x0000000F7000BFFF,
                    0x0000000000000000,
                    0x0000000000004000
                    )
                // Window 11: 16 MiB Audio DMA Arena
                QWordMemory (
                    ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite,
                    0x0000000000000000,
                    0x0000000F80000000,
                    0x0000000F80FFFFFF,
                    0x0000000000000000,
                    0x0000000001000000
                    )
                // Window 12: pinctrl_nub pin 17 (CS42L84 jack reset)
                QWordMemory (
                    ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite,
                    0x0000000000000000,
                    0x00000003881F0044,
                    0x00000003881F0047,
                    0x0000000000000000,
                    0x0000000000000004
                    )
            })

            Method (_STA, 0, NotSerialized)
            {
                Return (0x0F)
            }
        }
    }
}
