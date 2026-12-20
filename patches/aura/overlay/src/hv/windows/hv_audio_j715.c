/* SPDX-License-Identifier: GPL-2.0-only */

/*
 * J715 (MacBook Air 15" M4, T8132, board_id 0x2e) AOP Audio EL2 Stage-2
 * arena mapping, dart-aop (0x390F00000, dart,t8110) SID 0/1/8/11 translation,
 * and RO handoff page at IPA 0xF70008000.
 */

#include "hv_audio_j715.h"
#include "adt.h"
#include "cpu_regs.h"
#include "dapf.h"
#include "exception.h"
#include "hv.h"
#include "hv_audio_j804.h"
#include "malloc.h"
#include "memory.h"
#include "soc.h"
#include "string.h"
#include "utils.h"
#include "xnuboot.h"

#include <stddef.h>

_Static_assert(offsetof(struct j804_audio_handoff, ext_magic) == 1008,
               "j804_audio_handoff ext_magic offset must match AppleAopT8152Core.h");

#define J715_BOARD_ID 0x2EU

#define J715_DART_AOP_BASE     0x390F00000UL
#define J715_DART_TLB_CMD      0x80UL
#define J715_DART_TLB_BUSY     BIT(31)
#define J715_DART_TLB_OP_SID   (1U << 8)
#define J715_DART_PROTECT      0x200UL
#define J715_DART_EN_STREAMS   0xC00UL
#define J715_DART_TCR_OFF      0x1000UL
#define J715_DART_TTBR_OFF     0x1400UL
#define J715_DART_TTBR_VALID   BIT(0)
#define J715_DART_TTBR_ADDR    GENMASK(29, 2)
#define J715_DART_TCR_XLATE    BIT(0)
#define J715_DART_TCR_4LEVEL   BIT(3)
#define J715_DART_TCR_4L_EN    (J715_DART_TCR_4LEVEL | J715_DART_TCR_XLATE)
#define J715_DART_PAGE         SZ_16K

#define J715_AUDIO_DVA_SID0    0x11000000000ULL /* root slot 17 */
#define J715_AUDIO_DVA_SID1    0x20000000000ULL /* root slot 32 */
#define J715_AUDIO_SLOT_0      17U
#define J715_AUDIO_SLOT_1      32U

#define J715_GPIO0_PAGE        0x39A000000UL
#define J715_GPIO_SPK_ID0      4U
#define J715_GPIO_SPK_ID1      13U

static bool j715_audio_prepared;
static struct j804_audio_handoff j715_audio_handoff;

bool hv_audio_j715_ready(void)
{
    return j715_audio_prepared;
}

static bool safe_read32(u64 pa, u32 *out)
{
    enum exc_guard_t saved = exc_guard;
    int before = exc_count;
    exc_guard = GUARD_MARK | GUARD_SILENT;
    u32 v = read32(pa);
    sysop("dsb sy");
    sysop("isb");
    exc_guard = saved;
    if (exc_count != before)
        return false;
    *out = v;
    return true;
}

static inline u64 t8110_table_pte(u64 pa)
{
    return (((pa >> 14) << 10) & 0x000000fffffffc00ULL) | 1ULL;
}

static inline u64 t8110_leaf_pte(u64 pa)
{
    return (((pa >> 14) << 10) & 0x000000fffffffc00ULL) | (0xfffULL << 40) | 1ULL;
}

static void t8110_tlbi_sid(u32 sid)
{
    write32(J715_DART_AOP_BASE + J715_DART_TLB_CMD, J715_DART_TLB_OP_SID | (sid & 0xffU));
    for (int i = 0; i < 10000; i++) {
        if (!(read32(J715_DART_AOP_BASE + J715_DART_TLB_CMD) & J715_DART_TLB_BUSY))
            break;
        udelay(1);
    }
}

static int j715_t8110_map_range(u64 *root, u64 iova, u64 pa, u64 size)
{
    u64 start_iova = ALIGN_DOWN(iova, J715_DART_PAGE);
    u64 start_pa = ALIGN_DOWN(pa, J715_DART_PAGE);
    u64 end_iova = ALIGN_UP(iova + size, J715_DART_PAGE);

    for (u64 va = start_iova, p = start_pa; va < end_iova; va += J715_DART_PAGE, p += J715_DART_PAGE) {
        u32 top = (u32)((va >> 36) & 0x3FU);
        u32 l1_idx = (u32)((va >> 25) & 0x7FFU);
        u32 l2_idx = (u32)((va >> 14) & 0x7FFU);

        u64 *l1 = NULL;
        if (root[top] & 1ULL) {
            l1 = (u64 *)(((root[top] & 0x000000fffffffc00ULL) >> 10) << 14);
        } else {
            l1 = memalign(J715_DART_PAGE, J715_DART_PAGE);
            if (!l1)
                return -1;
            memset(l1, 0, J715_DART_PAGE);
            dc_cvac_range(l1, J715_DART_PAGE);
            root[top] = t8110_table_pte((u64)l1);
            dc_cvac_range(&root[top], 8);
        }

        u64 *l2 = NULL;
        if (l1[l1_idx] & 1ULL) {
            l2 = (u64 *)(((l1[l1_idx] & 0x000000fffffffc00ULL) >> 10) << 14);
        } else {
            l2 = memalign(J715_DART_PAGE, J715_DART_PAGE);
            if (!l2)
                return -1;
            memset(l2, 0, J715_DART_PAGE);
            dc_cvac_range(l2, J715_DART_PAGE);
            l1[l1_idx] = t8110_table_pte((u64)l2);
            dc_cvac_range(&l1[l1_idx], 8);
        }

        l2[l2_idx] = t8110_leaf_pte(p);
        dc_cvac_range(&l2[l2_idx], 8);
    }
    sysop("dsb sy");
    return 0;
}

#define J715_AOP_SRAM_BASE        0x390C00000UL
#define J715_AOP_SRAM_SIZE        0x1E0000UL
#define J715_AOP_BOOTARGS_OFF     0x22CUL
#define J715_AOP_BOOTARGS_SZ      0x230UL

static u32 le32_unaligned(const u8 *p);

static void j715_aop_patch_bootargs(u64 ec0p, u64 ed0p)
{
    u32 offset = 0, size = 0;
    if (!safe_read32(J715_AOP_SRAM_BASE + J715_AOP_BOOTARGS_OFF, &offset) ||
        !safe_read32(J715_AOP_SRAM_BASE + J715_AOP_BOOTARGS_SZ, &size)) {
        printf("J715 Audio: AOP SRAM bootargs header read faulted\n");
        return;
    }
    if (size == 0U || offset >= J715_AOP_SRAM_SIZE || size > J715_AOP_SRAM_SIZE - offset ||
        size > 4096U) {
        printf("J715 Audio: AOP SRAM bootargs invalid (off=0x%x sz=0x%x)\n", offset, size);
        return;
    }

    u32 start = offset & ~3U;
    u32 end = (offset + size + 3U) & ~3U;
    if (end > J715_AOP_SRAM_SIZE || (end - start) > 4104U)
        return;

    u8 buf[4104];
    u32 words = (end - start) / 4U;
    for (u32 i = 0; i < words; i++) {
        u32 w = read32(J715_AOP_SRAM_BASE + start + i * 4U);
        buf[i * 4U + 0] = (u8)(w & 0xFFU);
        buf[i * 4U + 1] = (u8)((w >> 8) & 0xFFU);
        buf[i * 4U + 2] = (u8)((w >> 16) & 0xFFU);
        buf[i * 4U + 3] = (u8)((w >> 24) & 0xFFU);
    }

    static const u32 keys[5] = {
        0x45433070U, /* "EC0p" */
        0x45443070U, /* "ED0p" */
        0x6E43616CU, /* "nCal" */
        0x616C6967U, /* "alig" */
        0x414F5074U, /* "AOPt" */
    };
    u64 vals[5] = { ec0p, ed0p, 1ULL, 64ULL, 0ULL };
    bool have[5] = { ec0p != 0ULL, ed0p != 0ULL, true, true, true };

    u8 *arg = buf + (offset - start);
    u32 idx = 0, patched = 0;
    while (idx + 8U <= size) {
        u32 key = le32_unaligned(arg + idx);
        u32 len = le32_unaligned(arg + idx + 4U);
        idx += 8U;
        if (len > size - idx)
            break;
        for (u32 k = 0; k < 5U; k++) {
            if (key == keys[k] && have[k] && len <= 8U) {
                u64 v = vals[k];
                for (u32 b = 0; b < len; b++)
                    arg[idx + b] = (u8)((v >> (8U * b)) & 0xFFU);
                patched++;
                break;
            }
        }
        idx += len;
    }

    for (u32 i = 0; i < words; i++) {
        u32 w = le32_unaligned(buf + i * 4U);
        u64 addr = J715_AOP_SRAM_BASE + start + i * 4U;
        if (read32(addr) != w)
            write32(addr, w);
    }
    sysop("dsb sy");
    printf("J715 Audio: patched %u AOP SRAM bootargs (off=0x%x sz=0x%x EC0p=0x%lx ED0p=0x%lx)\n",
           patched, offset, size, ec0p, ed0p);
}

static void j715_aop_map_firmware_segments(u64 *root)
{
    u64 dram_base = 0, dram_size = 0, dram_end = 0;
    int chosen = adt_path_offset(adt, "/chosen");
    if (chosen >= 0 &&
        ADT_GETPROP(adt, chosen, "dram-base", &dram_base) == sizeof(dram_base) &&
        ADT_GETPROP(adt, chosen, "dram-size", &dram_size) == sizeof(dram_size) &&
        dram_size > 0 && dram_base <= UINT64_MAX - dram_size) {
        dram_end = dram_base + dram_size;
    }

    int aop = adt_path_offset(adt, "/arm-io/aop/iop-aop-nub");
    if (aop < 0)
        aop = adt_path_offset(adt, "/arm-io/aop");
    if (aop < 0) {
        printf("J715 Audio: /arm-io/aop/iop-aop-nub not found\n");
        return;
    }
    u32 seg_len = 0;
    const u8 *seg = adt_getprop(adt, aop, "segment-ranges", &seg_len);
    if (!seg || seg_len < 32U) {
        printf("J715 Audio: AOP segment-ranges missing (len=%u)\n", seg_len);
        return;
    }

    u32 mapped = 0;
    u64 ec0p = 0, ed0p = 0;
    for (u32 off = 0; off + 32U <= seg_len; off += 32U) {
        u64 pa = 0, va = 0, remap = 0;
        u32 sz = 0, flags = 0;
        memcpy(&pa, seg + off + 0, sizeof(pa));
        memcpy(&va, seg + off + 8, sizeof(va));
        memcpy(&remap, seg + off + 16, sizeof(remap));
        memcpy(&sz, seg + off + 24, sizeof(sz));
        memcpy(&flags, seg + off + 28, sizeof(flags));
        u64 span = ALIGN_UP((u64)sz, J715_DART_PAGE);
        if (!span)
            continue;
        if (dram_end && (pa < dram_base || pa >= dram_end || span > dram_end - pa))
            continue;
        if (j715_t8110_map_range(root, remap, pa, span) == 0) {
            mapped++;
            if (remap != pa) {
                if (remap == 0x10000000000ULL || !ec0p)
                    ec0p = remap;
                else if (!ed0p && remap != ec0p)
                    ed0p = remap;
            }
            printf("J715 Audio: mapped AOP seg remap=0x%lx pa=0x%lx sz=0x%lx\n", remap, pa, span);
        }
    }

    struct dapf_window windows[DAPF_T8110_MAX_SLICES];
    int win_count = dapf_t8132_windows("/arm-io/dart-aop", 1, windows, ARRAY_SIZE(windows));
    u32 win_mapped = 0;
    if (win_count > 0) {
        for (int w = 0; w < win_count; w++) {
            u64 wsize = windows[w].end - windows[w].start;
            if (wsize && j715_t8110_map_range(root, windows[w].start, windows[w].start, wsize) == 0)
                win_mapped++;
        }
    }
    printf("J715 Audio: mapped %u AOP DRAM segs + %u/%d DAPF windows into dart-aop SID 0\n",
           mapped, win_mapped, win_count);
    j715_aop_patch_bootargs(ec0p ? ec0p : 0x10000000000ULL, ed0p);
}

static u32 le32_unaligned(const u8 *p)
{
    return (u32)p[0] | ((u32)p[1] << 8) | ((u32)p[2] << 16) | ((u32)p[3] << 24);
}

static bool extract_aop_loc0_cal(int node, const char *prop_name, struct j804_aop_cal_slot *out)
{
    u32 prop_len = 0;
    const u8 *prop = adt_getprop(adt, node, prop_name, &prop_len);
    if (!prop || prop_len < 4 || prop[3] != 1U)
        return false;

    u32 count = prop[2];
    u32 at = 4U;
    for (u32 i = 0; i < count; i++) {
        if (at + 8U > prop_len)
            return false;
        u32 loc = le32_unaligned(prop + at);
        u32 len = le32_unaligned(prop + at + 4U);
        if (len > prop_len - (at + 8U))
            return false;
        if (loc == 0U) {
            if (len == 0U || len > J804_AOP_CAL_MAX_BYTES)
                return false;
            memcpy(out->data, prop + at + 8U, len);
            out->len = len;
            return true;
        }
        at += 8U + len;
    }
    return false;
}

static void j715_audio_populate_adt_metadata(void)
{
    int spk = adt_path_offset(adt, "/arm-io/i2c3/audio-speaker");
    if (spk >= 0) {
        u32 len = 0;
        const u8 *bop = adt_getprop(adt, spk, "bop-config", &len);
        if (bop && len == sizeof(j715_audio_handoff.bop_config)) {
            memcpy(j715_audio_handoff.bop_config, bop, len);
            j715_audio_handoff.flags |= J804_AUDIO_FLAG_BOP_VALID;
        }
        const u8 *zd = adt_getprop(adt, spk, "amp-tx-zd-config", &len);
        if (zd && len == sizeof(j715_audio_handoff.amp_tx_zd))
            memcpy(j715_audio_handoff.amp_tx_zd, zd, len);
        const u8 *sc = adt_getprop(adt, spk, "speaker-config", &len);
        if (sc && len > 0 && len <= sizeof(j715_audio_handoff.speaker_config)) {
            memcpy(j715_audio_handoff.speaker_config, sc, len);
            j715_audio_handoff.speaker_config_len = len;
        }
        const u8 *dcblk = adt_getprop(adt, spk, "amp-dcblocker-config", &len);
        if (dcblk && len >= 2 && len <= sizeof(j715_audio_handoff.ext_amp_dcblk)) {
            memcpy(j715_audio_handoff.ext_amp_dcblk, dcblk, len);
            j715_audio_handoff.flags |= J813_AUDIO_FLAG_DCBLK_VALID;
        }
    }

    static const char *const accel_props[3] = {
        "accel-range-intr-cal",
        "accel-nominal-extr-cal",
        "accel-range-extr-cal",
    };
    static const char *const gyro_props[3] = {
        "gyro-range-intr-cal",
        "gyro-nominal-extr-cal",
        "gyro-range-extr-cal",
    };
    int accel_node = adt_path_offset(adt, "/arm-io/aop/iop-aop-nub/accel");
    if (accel_node >= 0) {
        for (u32 i = 0; i < 3U; i++) {
            if (extract_aop_loc0_cal(accel_node, accel_props[i],
                                     &j715_audio_handoff.accel_cal[i]))
                j715_audio_handoff.sensor_cal_mask |= (1U << i);
        }
    }
    int gyro_node = adt_path_offset(adt, "/arm-io/aop/iop-aop-nub/gyro");
    if (gyro_node >= 0) {
        for (u32 i = 0; i < 3U; i++) {
            if (extract_aop_loc0_cal(gyro_node, gyro_props[i],
                                     &j715_audio_handoff.gyro_cal[i]))
                j715_audio_handoff.sensor_cal_mask |= (1U << (3U + i));
        }
    }
    if (j715_audio_handoff.sensor_cal_mask != 0U)
        j715_audio_handoff.flags |= J804_AUDIO_FLAG_SENSOR_CAL_VALID;

    u32 g0 = 0, g1 = 0;
    if (safe_read32(J715_GPIO0_PAGE + J715_GPIO_SPK_ID0 * 4U, &g0) &&
        safe_read32(J715_GPIO0_PAGE + J715_GPIO_SPK_ID1 * 4U, &g1)) {
        j715_audio_handoff.speaker_id = (g0 & 1U) | ((g1 & 1U) << 1);
    } else {
        j715_audio_handoff.speaker_id = 0xFFFFFFFFU;
    }
}

static int j715_audio_map_dart_aop(u64 arena_pa, u64 arena_size)
{
    if (arena_size != HV_AUDIO_ARENA_SIZE || (arena_pa & (J715_DART_PAGE - 1)))
        return -1;

    u64 *l2 = memalign(J715_DART_PAGE, J715_DART_PAGE);
    u64 *l3 = memalign(J715_DART_PAGE, J715_DART_PAGE);
    if (!l2 || !l3) {
        printf("J715 Audio: cannot allocate dart-aop L2/L3 tables\n");
        return -1;
    }
    memset(l2, 0, J715_DART_PAGE);
    memset(l3, 0, J715_DART_PAGE);

    u32 pages = (u32)(arena_size / J715_DART_PAGE); /* 1024 pages = 16 MiB */
    for (u32 i = 0; i < pages; i++)
        l3[i] = t8110_leaf_pte(arena_pa + (u64)i * J715_DART_PAGE);
    l2[0] = t8110_table_pte((u64)l3);

    dc_cvac_range(l3, J715_DART_PAGE);
    dc_cvac_range(l2, J715_DART_PAGE);
    sysop("dsb sy");

    int dapf_ret = dapf_init_t8132_halted("/arm-io/dart-aop", 1);
    printf("J715 Audio: dapf_init_t8132_halted(/arm-io/dart-aop, 1) -> %d\n", dapf_ret);

    u32 protect = 0;
    if (!safe_read32(J715_DART_AOP_BASE + J715_DART_PROTECT, &protect)) {
        printf("J715 Audio: dart-aop PROTECT read faulted\n");
        return -1;
    }
    j715_audio_handoff.ext_dart_protect = protect;

    static const struct {
        u32 sid;
        u32 slot;
    } streams[4] = {
        {0, J715_AUDIO_SLOT_0},  /* mapper-aop (RTKit / AFK / EPIC) */
        {1, J715_AUDIO_SLOT_1},  /* mapper-exclave-aop (Setup port) */
        {8, J715_AUDIO_SLOT_0},  /* mapper-admac-base-ns (Jack + Speakers) */
        {10, J715_AUDIO_SLOT_0}, /* mapper-admac-leap-ns (Internal Mic on T8132) */
    };

    u64 l2_pte = t8110_table_pte((u64)l2);
    u32 mapped_mask = 0;

    for (u32 i = 0; i < 4U; i++) {
        u32 sid = streams[i].sid;
        u32 slot = streams[i].slot;
        u32 tcr = 0, ttbr = 0;

        if (!safe_read32(J715_DART_AOP_BASE + J715_DART_TCR_OFF + 4U * sid, &tcr) ||
            !safe_read32(J715_DART_AOP_BASE + J715_DART_TTBR_OFF + 4U * sid, &ttbr)) {
            printf("J715 Audio: dart-aop SID %u reg read faulted\n", sid);
            continue;
        }
        j715_audio_handoff.ext_dart_tcr[i] = tcr;
        j715_audio_handoff.ext_dart_ttbr[i] = ttbr;

        if ((ttbr & J715_DART_TTBR_VALID) && (tcr & J715_DART_TCR_4L_EN) == J715_DART_TCR_4L_EN) {
            u64 root = (u64)(ttbr & J715_DART_TTBR_ADDR) << 12;
            if (!root || (root & (J715_DART_PAGE - 1))) {
                printf("J715 Audio: dart-aop SID %u invalid root 0x%lx\n", sid, root);
                continue;
            }
            u64 entry_pa = root + 8ULL * slot;
            dc_civac_range((void *)entry_pa, 8);
            u64 cur = *(volatile u64 *)entry_pa;
            if (cur & 1ULL) {
                printf("J715 Audio: dart-aop SID %u slot %u already populated (0x%lx)\n", sid, slot,
                       cur);
                continue;
            }
            *(volatile u64 *)entry_pa = l2_pte;
            dc_cvac_range((void *)entry_pa, 8);
            sysop("dsb sy");
            t8110_tlbi_sid(sid);
            mapped_mask |= (1U << i);
        } else if (!(ttbr & J715_DART_TTBR_VALID) && !(protect & 1U)) {
            u64 *root = memalign(J715_DART_PAGE, J715_DART_PAGE);
            if (!root)
                continue;
            memset(root, 0, J715_DART_PAGE);
            if (sid == 0U)
                j715_aop_map_firmware_segments(root);
            root[slot] = l2_pte;
            dc_cvac_range(root, J715_DART_PAGE);
            sysop("dsb sy");

            u32 new_ttbr = (u32)((((u64)root >> 14) << 2) | J715_DART_TTBR_VALID);
            write32(J715_DART_AOP_BASE + J715_DART_TTBR_OFF + 4U * sid, new_ttbr);
            write32(J715_DART_AOP_BASE + J715_DART_TCR_OFF + 4U * sid, J715_DART_TCR_4L_EN);
            write32(J715_DART_AOP_BASE + J715_DART_EN_STREAMS + 4U * (sid >> 5),
                    1U << (sid & 31U));
            sysop("dsb sy");
            t8110_tlbi_sid(sid);

            safe_read32(J715_DART_AOP_BASE + J715_DART_TCR_OFF + 4U * sid,
                        &j715_audio_handoff.ext_dart_tcr[i]);
            safe_read32(J715_DART_AOP_BASE + J715_DART_TTBR_OFF + 4U * sid,
                        &j715_audio_handoff.ext_dart_ttbr[i]);
            mapped_mask |= (1U << i);
        } else {
            printf("J715 Audio: dart-aop SID %u skipped (protect=0x%x tcr=0x%x ttbr=0x%x)\n", sid,
                   protect, tcr, ttbr);
        }
    }

    j715_audio_handoff.ext_dart_mapped_mask = mapped_mask;
    printf("J715 Audio: dart-aop mapped_mask=0x%x protect=0x%x arena PA 0x%lx\n", mapped_mask,
           protect, arena_pa);
    return (mapped_mask & 0x3U) == 0x3U ? 0 : -1;
}

int hv_audio_j715_prepare(void)
{
    if (chip_id != T8132 || board_id != J715_BOARD_ID)
        return 0;
    if (j715_audio_prepared)
        return 0;

    void *arena = memalign(J715_DART_PAGE, HV_AUDIO_ARENA_SIZE);
    if (!arena) {
        printf("J715 Audio: cannot allocate 16 MiB DMA arena; skipping audio\n");
        return 0;
    }
    memset(arena, 0, HV_AUDIO_ARENA_SIZE);
    dc_civac_range(arena, HV_AUDIO_ARENA_SIZE);
    sysop("dsb sy");

    memset(&j715_audio_handoff, 0, sizeof(j715_audio_handoff));
    j715_audio_handoff.magic = J804_AUDIO_HANDOFF_MAGIC;
    j715_audio_handoff.version = J804_AUDIO_HANDOFF_VERSION;
    j715_audio_handoff.flags =
        J804_AUDIO_FLAG_MIC_READY | J804_AUDIO_FLAG_JACK_READY | J804_AUDIO_FLAG_SPKR_READY;
    j715_audio_handoff.arena_ipa = HV_AUDIO_ARENA_IPA;
    j715_audio_handoff.arena_pa = (u64)arena;
    j715_audio_handoff.arena_size = HV_AUDIO_ARENA_SIZE;
    j715_audio_handoff.dva_sid0_base = J715_AUDIO_DVA_SID0;
    j715_audio_handoff.dva_sid1_base = J715_AUDIO_DVA_SID1;
    j715_audio_handoff.amp_gain_max = 15U; /* +18.5 dBV */
    j715_audio_handoff.dvc_floor = 40U;    /* -20.0 dB hard cap */
    j715_audio_handoff.ext_magic = J813_AUDIO_EXT_MAGIC;
    j715_audio_handoff.ext_board_id = J715_AUDIO_BOARD_ID;
    j715_audio_handoff.ext_dva_leap_base = J715_AUDIO_DVA_SID0;
    j715_audio_handoff.ext_amp_count = 6U;

    j715_audio_populate_adt_metadata();

    if (j715_audio_map_dart_aop((u64)arena, HV_AUDIO_ARENA_SIZE) < 0) {
        printf("J715 Audio: dart-aop SID 0/1 mapping incomplete (mask=0x%x); still exposing handoff for telemetry\n",
               j715_audio_handoff.ext_dart_mapped_mask);
    }

    if (hv_map_hw(HV_AUDIO_ARENA_IPA, (u64)arena, HV_AUDIO_ARENA_SIZE) < 0) {
        printf("J715 Audio: failed to map 16 MiB arena into stage 2\n");
        return -1;
    }

    void *handoff_page = memalign(J715_DART_PAGE, HV_AUDIO_HANDOFF_SIZE);
    if (!handoff_page) {
        printf("J715 Audio: cannot allocate handoff page\n");
        return -1;
    }
    memset(handoff_page, 0, HV_AUDIO_HANDOFF_SIZE);
    memcpy(handoff_page, &j715_audio_handoff, sizeof(j715_audio_handoff));
    dc_civac_range(handoff_page, HV_AUDIO_HANDOFF_SIZE);
    sysop("dsb sy");

    if (hv_map_hw_ro(HV_AUDIO_HANDOFF_BASE, (u64)handoff_page, HV_AUDIO_HANDOFF_SIZE) < 0) {
        printf("J715 Audio: handoff RO mapping failed at 0x%lx\n", HV_AUDIO_HANDOFF_BASE);
        return -1;
    }

    /* Map the live iBoot ADT at ADT_EL2_42_BIT (0x5300000000, 1 MiB zero-padded RO)
     * so Glass drivers (AppleAopAudio T8152ReadAdtIdentity, etc.) never hit
     * unpopulated fabric SError when probing AppleAdtAuraEl2PaFromMmfr0(). */
    {
        const u64 adt_map_sz = 0x100000ULL; /* 1 MiB >= APPLE_ADT_MAP_BYTES_LARGE (0x98000) */
        u64 copy_sz = cur_boot_args.devtree_size;
        if (copy_sz > adt_map_sz)
            copy_sz = adt_map_sz;
        void *adt_copy = memalign(J715_DART_PAGE, adt_map_sz);
        if (adt_copy && adt && copy_sz > 0) {
            memset(adt_copy, 0, adt_map_sz);
            memcpy(adt_copy, adt, copy_sz);
            dc_civac_range(adt_copy, adt_map_sz);
            sysop("dsb sy");
            if (hv_map_hw_ro(0x5300000000ULL, (u64)adt_copy, adt_map_sz) == 0) {
                printf("J715 Audio: mapped RO ADT alias 0x5300000000 -> PA 0x%lx (%lu B)\n",
                       (u64)adt_copy, copy_sz);
            }
        }
    }

    j715_audio_prepared = true;
    printf("J715 Audio: ready (handoff 0x%lx, arena 0x%lx -> PA 0x%lx, mask=0x%x, spk_id=%u, bop=%s)\n",
           HV_AUDIO_HANDOFF_BASE, HV_AUDIO_ARENA_IPA, (u64)arena,
           j715_audio_handoff.ext_dart_mapped_mask, j715_audio_handoff.speaker_id,
           (j715_audio_handoff.flags & J804_AUDIO_FLAG_BOP_VALID) ? "valid" : "absent");
    return 0;
}
