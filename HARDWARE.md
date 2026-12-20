# Hardware Reference — MacBook Air 15" M4 (`J715` / `T8132`)

| Property | Value |
|---|---|
| **Product** | MacBook Air 15-inch (M4, 2025) |
| **Model Identifier** | `Mac16,13` |
| **Board ID / Config** | `J715` (Audio ext board ID `0x2E`) |
| **SoC** | Apple M4 (`T8132`), 10-core CPU (6 E-cores + 4 P-cores, BSP = CPU 6 in MADT) |
| **GPU** | Apple M4 `G16G` B1 (10-core, `HAL200`, `ACPI\AURA8132`) |
| **Display** | 15.3" Liquid Retina `2880×1864 @ 60 Hz`, Direct DCP (`ASI_DCP_BOARD_J715`, DART `scanout-sid0`, `piodma-sid16`, `dcp-sid23`) |
| **RAM** | 16 GiB LPDDR5X; carveout-free Windows guest window `[0x10140000000, 0x103c0000000)` (`10 GiB`, 450 MiB below `region-id-4` @ `0x103dc168000`) |
| **Wireless** | Broadcom `BCM4388` (`PCI\VEN_14E4&DEV_4434`) behind Apple PCIe + DART |
| **Thermal Architecture** | **Fanless** passive cooling — hardware safety caps strictly enforced |

---

## ACPI Device & MMIO Map

| ACPI Device | Hardware ID | Subsystem | Key Physical Addresses / IRQs |
|---|---|---|---|
| `MTP0` | `ACPI\NTAS0050` | Built-in Keyboard & Force Touch Trackpad | DockChannel MMIO + DART SID0 @ `0x10120000000` (outside iBoot `region-id-45`); AIC IRQ `1093` → GIC SPI `991` |
| `AHC0` | `ACPI\NTAS2010` | Hardware-fenced NVMe AHCI proxy (`hv_ahci_nvme`) | GIC SPI `990` |
| `KBL0` | `ACPI\NTAS0051` | Keyboard Backlight (`FPWM1`) | `FPWM1` @ `0x3AD044000`, `PS_FPWM1` @ `0x380700278` |
| `SMCG` | `ACPI\NTAS0052` | SMC GPIO & Mailbox | `SMC` @ `0x38C600000`, 1 MiB SRAM @ `0x38DE00000` |
| `BAT0` | `ACPI\NTAS0053` | Battery (`AppleSmcBattery`) | Backed by `AppleSmc` |
| `GPU0` | `ACPI\AURA8132` | Apple M4 `G16G` GPU + Direct DCP | Unified WDDM 2.4 (`AppleAgxWddm.sys`), `9801 MiB` `DEVICE_LOCAL` |

---

## Hardware Safety & Protection Limits

### 1. Fanless CPU Frequency & PMU OCP Caps (`AppleCpuFreqPep`)
- Compiled with `J715_STATIC_T8132_NO_HVC=1` (static `0x8132` DVFS profile, zero EL2 `hvc #0` instructions).
- **P-cores (`PCPU0`)**: Capped at state `14` (`3876 MHz`; thermal states `{14, 12, 10, 8}`). States 19–20 (`4416–4464 MHz`) are 1–2 core boosts that trip PMU OCP when combined with 10-core GPU load.
- **E-cores (`ECPU0`)**: Capped at state `6` (`2496 MHz`; thermal states `{6, 6, 5, 4}`).

### 2. Fanless GPU Boost Cap (`AppleAgxWddm`)
- `AppleAgxWddmJ715Unified.inx` sets `AgxwBoostEffortOverride = 0x8000` (`1056 MHz` default cap), keeping sustained rendering within the fanless thermal envelope with zero TDRs or context faults.
- `AGXW_G17_FEATURE_VM_STATUS` is cleared for `T8132` (`G16G`) because Escape op 3 is not required on G16G.

### 3. SpeakerGuard v2 (`AppleAopAudio`)
- Compiled with `J715_T8132_AUDIO=1` and `NTASI_SPKSAFE_OUTPUT_AUTHORISED=1`.
- Embeds `AppleSpeakerSafetyCore.c` and `AppleMcaSgv2Core.c` directly in kernel space to enforce real-time coil/magnet thermal and excursion protection for J715's 6-slot TDM speaker array (`ext_board_id = 0x2E`).
