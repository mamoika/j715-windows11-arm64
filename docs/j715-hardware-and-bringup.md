# J715 (`Mac16,13`, Apple M4 `T8132`) Hardware Map & Bring-Up Guide

## 1. Verified J715 Hardware Registers (`ioreg -p IODeviceTree`)

- **Model / Board / SoC:** `Mac16,13` / `J715AP` (`board-id = 0x2e`) / `T8132` (`chip-id = 0x8132`), 10 CPUs (BSP = CPU 6).
- **`arm-io` base:** `0x200000000`
- **`dockchannel-mtp` (`dockchannel,t8002`):**
  - IRQ regs: `0x394b14000` (`0x1000`)
  - FIFO config: `0x394b30000` (`0x1000`)
  - FIFO data: `0x394b34000` (`0x1000`)
  - AIC IRQ: `1093` (`0x445`) → aliased to GIC SPI **`991`** in `hv_aic_aliases_t8132[]` and `MTP.asl`.
- **`dart-mtp` (`dart,t8110`, `mapper-mtp` SID `0`):** `0x394800000` (`0xc000`), DAPF `0x394810000` (`0x4000`).
- **`mtp` (`iop,ascwrap-v6`):** `0x394600000` (`0x88000`), SRAM `0x394c00000` (`0x100000`).
- **Virtual AHCI (`AHC0`):** `0xF40000000`, GIC SPI **`990`** (`_HID "NTAS2010"`, `_CLS {0x01, 0x06, 0x01}`).

### Memory Map & iBoot Carveouts
- iBoot `region-id-45` occupies `[0x10004000000, 0x10024000000)` — **do not** place MTP staging at `0x10020000000`.
- `[0x10110000000, 0x10140000000)` (768 MiB below `DXE_GUEST_BASE = 0x10140000000`) is carveout-free.
- **`HV_MTP_J715_STAGE_PA = 0x10120000000`** (`0x100000` staging mapped to DART DVA / Stage-2 IPA `0x01800000` + `0x100000` RTKit buffer pool at `0x10120100000`).

---

## 2. Zero-Recovery Lab Partition Layout (`Microsoft Basic Data`, 2.4 GiB)

| Offset | Size | Contents |
|---|---|---|
| `0x00000000` | `4 KiB + WinPE` | `NTASIRDK` v2 header + GPT/FAT32 WinPE RAM disk image |
| `0x80000000` (`+2.0 GiB`) | `4 KiB + ~6 MiB` | `J715STG2` header + raw `j715-mu-stage2.bin` (`aura.bin` + `J715MUD2` + gzipped `MACBOOKAIR15M4_EFI.fd`) |

Stage-1 (`j715-mu-chainloader.macho`, 4.6 MiB) is enrolled once on `Aura Lab` in Recovery (`kmutil configure-boot`). Every subsequent Aura/Mu update is flashed directly from macOS in ~0.03 s:

```bash
sudo /bin/bash scripts/update-stage2.sh
```

---

## 3. Building from Source

### Aura (Stage-2 with MTP + AHCI)
```bash
git clone -b j715-winpe-bringup https://github.com/mamoika/aura.git
cd aura
make -j8 WINDOWS=1 WINDOWS_PROXY_ONLY=1 J715_MU_DXE_SMOKE=1 J715_MTP=1 build/aura.bin
```

### Project Mu (`MACBOOKAIR15M4_EFI.fd` with `MTP0` + `AHC0`)
```bash
git clone -b j715-winpe-bringup https://github.com/mamoika/mu.git
# Build MacBookAir15M4Pkg RELEASE_GCC5
```

### `AppleMtpHid.sys` (Native macOS Cross-Compile)
Built from [aurora-silicon/Glass](https://github.com/aurora-silicon/Glass) (`drivers/AppleMtpHid/build-macos.sh`) against Microsoft WDK/SDK ARM64 (`10.0.26100`), test-signed with a local root/publisher chain, and loaded in WinPE with `testsigning Yes` via `drvload AppleMtpHid.inf`.
