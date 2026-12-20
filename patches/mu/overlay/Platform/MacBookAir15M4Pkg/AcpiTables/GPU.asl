// SPDX-License-Identifier: MIT
// J715 (Mac16,13, T8132, Apple M4 G16G) render-only GPU ACPI device (AURA8132).
//
// Admitted by AuraJ715GpuDevice.c when chip_id == 0x8132, board_id == 0x2e,
// /arm-io/sgx and /arm-io/gfx-asc exist, and all seven iBoot GPU DRAM carveouts
// validate 16-KiB aligned, pairwise disjoint, inside 42-bit DRAM, and wholly
// outside UEFI System Memory.
//
// _CRS contract (9 QWordMemory descriptors + 1 Interrupt):
//   0  SGX MMIO (RGX + Fender + PMGR_GFX): 0x300000000 + 0x2000000
//   1  GFX-ASC MMIO (iop,ascwrap-v6 + agx_mbox): 0x302600000 + 0x88000
//   2  gfx-handoff          (patched from /arm-io/sgx)
//   3  gpu-region (TTBAT)   (patched from /arm-io/sgx)
//   4  gfx-shared-region    (patched from /arm-io/sgx)
//   5  gfx-shared-l2-region (patched from /arm-io/sgx)
//   6  gfx-text (__TEXT)    (patched from /arm-io/gfx-asc segment-ranges[0])
//   7  gfx-data (__DATA)    (patched from /arm-io/sgx)
//   8  gfx-data-shared-ro   (patched from /arm-io/sgx)
//   IRQ 992 -> AIC 996 (gfx-asc recv-not-empty)
DefinitionBlock ("GPU.aml", "SSDT", 2, "AURORA", "AURA813G", 1)
{
    Scope (\_SB)
    {
        Device (GPU0)
        {
            Name (_HID, "AURA8132")
            Name (_UID, Zero)
            Name (_CCA, One)
            Name (_STA, 0x0F)
            Name (_CRS, ResourceTemplate ()
            {
                // 0: SGX (strictly below gfx-asc at 0x302600000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite, 0, 0x300000000, 0x301FFFFFF, 0, 0x2000000)
                // 1: GFX-ASC (iop,ascwrap-v6 + agx_mbox)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite, 0, 0x302600000, 0x302687FFF, 0, 0x88000)
                // 2..8: iBoot preloaded GPU DRAM carveouts (patched by AuraJ715GpuDevice.c)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    Cacheable, ReadWrite, 0, 0xA813000000000000, 0xA813000000003FFF, 0, 0x4000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    Cacheable, ReadWrite, 0, 0xA813001000000000, 0xA813001000003FFF, 0, 0x4000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    Cacheable, ReadWrite, 0, 0xA813002000000000, 0xA813002000003FFF, 0, 0x4000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    Cacheable, ReadWrite, 0, 0xA813003000000000, 0xA813003000003FFF, 0, 0x4000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    Cacheable, ReadWrite, 0, 0xA813004000000000, 0xA813004000003FFF, 0, 0x4000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    Cacheable, ReadWrite, 0, 0xA813005000000000, 0xA813005000003FFF, 0, 0x4000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    Cacheable, ReadWrite, 0, 0xA813006000000000, 0xA813006000003FFF, 0, 0x4000)
                // 9..15: J715 Direct DCP / disp0 / DART MMIO windows (exact live ADT)
                // 9: DISP_0 (0x308000000 + 0xc20000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite, 0, 0x308000000, 0x308C1FFFF, 0, 0xC20000)
                // 10: DISP_1 (0x30a240000 + 0x10000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite, 0, 0x30A240000, 0x30A24FFFF, 0, 0x10000)
                // 11: DISP0_DART (0x30a300000 + 0xc000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite, 0, 0x30A300000, 0x30A30BFFF, 0, 0xC000)
                // 12: DCP_DART (0x30a340000 + 0x20000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite, 0, 0x30A340000, 0x30A35FFFF, 0, 0x20000)
                // 13: DISP_2 (0x30a3a8000 + 0x4000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite, 0, 0x30A3A8000, 0x30A3ABFFF, 0, 0x4000)
                // 14: DISP_3 (0x30a800000 + 0x800000, includes DCP ASC @ +0x600000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite, 0, 0x30A800000, 0x30AFFFFFF, 0, 0x800000)
                // 15: DISP_4 (0x382800000 + 0xbc000)
                QWordMemory (ResourceConsumer, PosDecode, MinFixed, MaxFixed,
                    NonCacheable, ReadWrite, 0, 0x382800000, 0x3828BBFFF, 0, 0xBC000)
                // Aliased recv-not-empty IRQ (Aura hv_aic_aliases_t8132):
                //   992 -> AIC 996 (gfx-asc recv-not-empty)
                Interrupt (ResourceConsumer, Level, ActiveHigh, Exclusive)
                {
                    992
                }
            })
        }
    }
}
