# Samsung Exynos 990 hardware reference (z3s bring-up)

Research date: 2026-12-28. Scope: generic Samsung Exynos 990 (S5E9830) facts
used by HackIOS, with z3s (SM-G988B) differences called out. This is a source
and documentation study, not a measurement of a phone. No hardware interface in
this repository has been tested on z3s.

## Evidence labels

| Label | Meaning |
|---|---|
| **Confirmed (source)** | Stated by an upstream Linux file, Samsung downstream kernel source/device tree, Arm architecture/TRM documentation or a vendor certification report. This means the fact is present in the named source, not that HackIOS measured it. |
| **Observed (z3s)** | Reported by the community z3s mainline port from a live SM-G988B or its boot image. Useful, but not vendor-verified by HackIOS. |
| **Unconfirmed** | Reported or inferred without a primary source or a z3s measurement. Must not drive runtime code. |

The [M2 platform audit](../audits/m2-platform-audit.md) uses the four required
classes: Verified, Strongly supported, Unverified and Incorrect. Here
**Confirmed** corresponds to Verified when directly sourced; **Observed** is
community/live-device evidence (Strongly supported at best, not measured by
HackIOS); **Unconfirmed** is Unverified. Contradicted claims are corrected
below and listed as Incorrect in the audit.

Primary sources used throughout:

- Linux mainline: [`arch/arm64/boot/dts/exynos/exynos990.dtsi`](https://github.com/torvalds/linux/blob/master/arch/arm64/boot/dts/exynos/exynos990.dtsi)
- Samsung downstream kernel (LineageOS `android_kernel_samsung_universal9830`): `arch/arm64/boot/dts/exynos/exynos9830.dts`, `exynos9830-rmem.dtsi`, `exynos9830-usi.dtsi`, `arch/arm64/configs/stock_defconfig`, `drivers/tty/serial/samsung.c`
- Community z3s Linux port: [`Bentlybro/z3s-mainline-linux`](https://github.com/Bentlybro/z3s-mainline-linux), especially `kernel/dts/exynos990-z3s.dts`, `docs/DEVLOG.md` and `docs/PORT.md`
- Community bootloader work: [`exynos990-mainline/lk3rd`](https://github.com/exynos990-mainline/lk3rd)
- Arm documentation: Cortex-A55 and Cortex-A76 TRMs/processor pages, GIC-400 TRM (Arm IHI 0048B), GICv2 architecture specification, Armv8-A architecture reference manual
- Linux arm64 boot requirements: [`Documentation/arch/arm64/booting.rst`](https://docs.kernel.org/arch/arm64/booting.html)
- AOSP boot image header, DTBO and verified boot documentation
- GlobalPlatform TEE certification report GP-TEE-2020/01 for Samsung TEEGRIS 4.1
- Local pinned XNU 12377.121.6 source under `xnu/source/xnu-12377.121.6/` (unchanged)

## 1. SoC and CPU architecture

- **Confirmed:** Exynos 990 is Samsung's 8-core tri-cluster mobile SoC with two
  Samsung Mongoose M5 cores, two Cortex-A76 cores and four Cortex-A55 cores. The
  downstream kernel names the SoC `exynos9830`; the mainline device tree is
  `exynos990.dtsi`; the marketing name is Exynos 990. Board files also use the
  compatible strings `samsung,exynos990` and `samsung,z3s`.
- **Confirmed (Arm architecture):** Cortex-A55 implements Armv8.2-A with the
  Armv8.3 `LDAPR`/RCpc load-acquire extension. Cortex-A76 implements Armv8.2-A
  with `LDAPR`/RCpc, selected Armv8.4 dot-product instructions and Armv8.5
  SSBS. Neither implements `FEAT_PAuth`. Both have a 40-bit physical address
  range and support 4 KiB, 16 KiB and 64 KiB translation granules. Optional
  crypto-extension presence on this Exynos 990 implementation is **unverified**
  until `ID_AA64ISAR0_EL1` is read.
- **Unconfirmed:** Mongoose M5's exact `ID_AA64*` feature set. Public sources
  place it at Armv8.2-A, but there is no public M5 TRM or z3s register dump in
  this study. Its physical address width, supported page granules, cache line
  details and pointer-authentication bits must be read from the core at
  runtime.
- **Confirmed (downstream config):** Samsung `stock_defconfig` builds with
  `CONFIG_ARM64_4K_PAGES=y`, `CONFIG_ARM64_VA_BITS=39` and a 48-bit PA build
  option. The 48-bit option is a kernel compile-time maximum, not proof that
  every core has 48-bit PA: A55/A76 are limited to 40 bits.
- **Decision for XNU:** use a 4 KiB granule with 39-bit VA and a 40-bit IPS
  candidate, matching T8101's 40-bit IPA/PA maximum and the A55/A76 limit. The
  highest z3s DRAM byte is below 0xB_0000_0000 (36 bits), so 40-bit PA covers
  the full 12 GB map. Do not inherit T8101's 16 KiB granule until M5 is read.
  The XNU tree already has a 4 KiB/39-bit VA geometry in
  `osfmk/arm64/proc_reg.h`; this does not make it a z3s port.

### Cache geometry

Values below are from the downstream Exynos 9830 device tree cache nodes and
the core documentation; runtime discovery uses `CTR_EL0`, `CLIDR_EL1` and
`CCSIDR_EL1`.

| Cluster / core | Cores | L1I | L1D | L2 | Shared L3 |
|---|---:|---|---|---|---|
| cluster0 Cortex-A55 | 4 | 32 KiB, 4-way, 64 B line | 32 KiB, 4-way, 64 B line | 64 KiB, 4-way per core | `L3_DSU` 1 MiB, 16-way shared with A76 cluster |
| cluster1 Cortex-A76 | 2 | 64 KiB, 4-way, 64 B line | 64 KiB, 4-way, 64 B line | 256 KiB, 8-way per core | `L3_DSU` 1 MiB, 16-way shared with A55 cluster |
| cluster2 Mongoose M5 | 2 | 64 KiB, 4-way, **128 B line** | 64 KiB, 4-way, 64 B line | 2 MiB, 8-way shared by the pair | `L3_LION` 3 MiB, 12-way shared by the pair |

**Confirmed (source)** for the table above from downstream cache nodes.
**Unconfirmed:** exact M5 L1I line size behavior and whether it matches the DT
entry in all shipping firmware revisions; read `CTR_EL0` before using
cache-size-specific code. The mixed 64 B and 128 B instruction-cache lines
matter: XNU code must use `CTR_EL0` or a conservative line-size maximum, not a
T8101 constant.

**Confirmed (architecture):** all cores are cache-coherent within the CPU
complex through the DSU/Lion interconnect. **Unconfirmed:** whether DMA from
UFS, USB, PCIe and display is fully I/O-coherent on z3s. Until firmware and
runtime tests prove coherency, device DMA buffers need explicit clean/invalidate
maintenance.

## 2. CPU topology and multiprocessing (SMP)

- **Confirmed (downstream DT):** CPU nodes `cpu0`–`cpu3` are Cortex-A55 in
  cluster 0, `cpu4`–`cpu5` are Cortex-A76 in cluster 1, and `cpu6`–`cpu7` are
  Mongoose M5 in cluster 2. Downstream MPIDR values are reported as
  `{0, 1, 2, 3, 4, 5, 0x100, 0x101}` for the eight cores.
- **Discrepancy to verify:** mainline `exynos990.dtsi` names the M5 nodes
  `cpu@200` and `cpu@201` but gives their `reg` as `<0x6>` and `<0x7>`.
  Downstream DT uses MPIDR values `0x100`/`0x101`. The boot CPU must be
  identified by reading `MPIDR_EL1`, not by assuming core 0 or trusting one DT.
- **Confirmed (mainline DT):** the mainline PSCI node is PSCI 0.2 using `hvc`.
- **Confirmed (downstream DT):** Samsung's downstream PSCI node is PSCI 1.0
  using `smc`.
- **Observed (community/lk3rd):** with the retail signed S-LK/H-Arx EL2
  firmware still resident, normal-world code uses HVC for PSCI-like services;
  lk3rd expects the H-Arx HVC conduit. The actual conduit and PSCI version must
  be read from the live FDT and validated at runtime. Hard-coding either
  `smc` or `hvc` is unsafe.
- **Required for XNU:** the T8101 configuration uses `USE_APPLEARMSMP` and
  Apple IPI mechanisms. z3s needs a real PSCI `CPU_ON`/`CPU_OFF` path, an
  appropriate secondary-core entry trampoline, per-cluster topology discovery
  from MPIDR/DT, and GIC SGI-based IPIs. `MAX_CPUS` can stay 8 only if the
  topology code supports all 3 clusters; `MAX_CPU_CLUSTERS` must not remain 2.
- **Limit:** no secondary-core startup code has been written or run.

## 3. Memory layout and physical address space

The SM-G988B has a 12 GB variant (the target) and a 16 GB variant (not covered
here). For 12 GB, the community z3s port's `/proc/iomem` reports four System RAM
banks:

| Bank | Base | Size | End | Notes |
|---|---|---:|---:|---|
| 0 | `0x8000_0000` | `0x3AB0_0000` (939 MiB) | `0xBAB0_0000` | Low DRAM; immediately followed by EL3 monitor hole |
| 1 | `0xC120_0000` | `0x1EE0_0000` (494 MiB) | `0xE000_0000` | Contains CP packet window and S2MPU table |
| 2 | `0xE190_0000` | `0x1E70_0000` (487 MiB) | `0x1_0000_0000` | Contains CP IPC/MSI and boot framebuffer windows |
| 3 | `0x8_8000_0000` | `0x2_8000_0000` (10 GiB) | `0xB_0000_0000` | Observed 12 GB high bank |

Total public System RAM: `0x2_F800_0000` bytes = 12,750,684,160 bytes =
11.875 GiB. The difference from the advertised 12 GiB is consistent with
firmware/secure reservations not listed as System RAM. Two visible holes break
the low DRAM: `0xBAB0_0000`–`0xC120_0000` (87 MiB, containing the 85 MiB EL3
reservation) and `0xE000_0000`–`0xE190_0000` (25 MiB). The high bank starts at
34 GiB, leaving a large non-DRAM gap above 4 GiB. **Evidence:** bank 3 and
the 11.875 GiB total are **observed (z3s)** in the community port; the lower
layout is also described by the downstream z3s DT.

**Discrepancy:** the mainline/community z3s DTS and a separate community DTS
snapshot truncate the high bank to `0x8_8000_0000 + 0x1_7EC0_0000` (about
5.98 GiB, an 8 GB-style layout) instead of `+0x2_8000_0000`. The live-device
`/proc/iomem` bank above is the 12 GB evidence. Both must be documented and the
live FDT/memory map must be validated at boot; do not silently assume a bank
size. No 16 GB map is verified.

### Reserved ranges and holes

| Range | Size | Purpose | Evidence |
|---|---:|---|---|
| `0x8000_0000`–`0x8000_1000` | `0x1000` | `sec_debug_magic` | Vendor source (downstream debug snapshot) |
| `0x83C8_0000`–`0x83E8_0000` | `0x0020_0000` (2 MiB) | EL2 code window A | Observed (legacy/community memory map) |
| `0x9120_0000`–`0x9220_0000` | `0x0100_0000` (16 MiB) | Samsung RAM console (`sec_debug_next=0x1000000@0x91200000` in boot arguments) | Observed |
| `0x9600_0000`–`0x9920_0000` | `0x0320_0000` (50 MiB) | Secure camera ION heap | Vendor source (`exynos9830-rmem.dtsi`) |
| `0xBAB0_0000`–`0xC000_0000` | `0x0550_0000` (85 MiB) | EL3 secure-monitor reservation from `exynos9830-rmem.dtsi` | Vendor source; not in System RAM (only tracked range outside a bank) |
| `0xC140_0000`–`0xC340_0000` | `0x0020_0000` (2 MiB) | EL2 code window B | Observed |
| `0xC180_0000`–`0xC480_0000` | `0x0030_0000` (3 MiB) | S2MPU table, owned by EL2 | Vendor source/community; do not map or modify |
| `0xC300_0000`–`0xC308_0000` | `0x0008_0000` (512 KiB) | Samsung seclog buffer (`SECLOG_LOG_BUF_BASE`, 8 x 64 KiB) | Vendor source (`exynos9830-seclog.h`) |
| `0xD000_0000`–`0xE000_0000` | `0x0400_0000` (64 MiB) | Modem CP packet window | Vendor source (downstream rmem) |
| `0xEB30_8000`–`0xEB31_0000` | `0x0000_8000` (32 KiB) | DSS pstore log | Vendor source (`debug-snapshot-def.h`; bootloader can override) |
| `0xEB31_0000`–`0xEC81_0000` | `0x0150_0000` (21 MiB) | DSS S2D log | Vendor source (bootloader can override) |
| `0xEC81_0000`–`0xED21_0000` | `0x00A0_0000` (10 MiB) | DSS array-dump panic log | Vendor source (bootloader can override) |
| `0xED21_0000`–`0xED31_0000` | `0x0010_0000` (1 MiB) | Samsung camera log (`CAMERA_LOG_BUF_BASE`) | Vendor source (`exynos_is_dt.h`) |
| `0xED31_0000`–`0xED31_2000` | `0x0000_2000` (8 KiB) | TEEGRIS reserved memory (`teegris_rmem`) | Vendor source (downstream rmem) |
| `0xF000_0000`–`0xF080_0000` | `0x0080_0000` (8 MiB) | Modem CP IPC window | Vendor source (downstream rmem) |
| `0xF100_0000`–`0xF219_4000` | `0x0119_4000` (18,432,000 B) | Bootloader-lit framebuffer, 1440x3200x4 | Observed (boot args/simple-framebuffer) |
| `0xF420_0000`–`0xF4A0_0000` | `0x0080_0000` (8 MiB) | `abox_pci_rmem` | Vendor source (downstream rmem) |
| `0xF620_0000`–`0xF620_1000` | `0x0000_1000` | Modem CP MSI window | Vendor source (downstream rmem) |
| `0xF720_0000`–`0xF720_1000` | `0x0000_1000` | Wi-Fi PCIe MSI window | Vendor source (downstream rmem) |
| `0xF7FB_0000`–`0xFAA0_0000` | `0x02A5_0000` | ABOX audio reserved memory (merged compr + rmem) | Vendor source, merged in community z3s DTS |
| `0xFD90_0000`–`0x1_0000_0000` | `0x0270_0000` | DSS log block at top of 4 GiB bank | Vendor source (header + default logs; bootloader can override) |
| `0x8_8000_0000`–`0x8_8AD0_0000` | `0x0AD0_0000` | `sec_rdx_bootdev` reservation | Vendor source (downstream `no-ship`; conservative) |
| `0xA_FE80_0000`–`0xB_0000_0000` | `0x0180_0000` (24 MiB) | EL2 early/top-of-DRAM memory at 12 GB top | Observed (legacy loader/community) |

These 23 fixed/tracked ranges are recorded in `z3s_reserved_regions[]` and are
sorted by base. All are inside a declared RAM bank except the EL3 monitor
reservation. **The live FDT is authoritative.** Downstream rmem also contains
dynamic nodes with only `size`/`alloc-ranges` (no fixed `reg`):
`ion_video_stream`, `ion_crypto`, `ion_npu_fw`, `abox_dbg`, `abox_slog`,
`vts_rmem`, `dp_ado_rmem`, `camera_heap` and the `ion-hpa-heap` children. They
must be resolved from the live FDT. A community z3s DTS places `ramoops` at
`0xF000_0000` (1 MiB), which overlaps `cp_rmem`; do not add it as a fixed range
unless the live FDT proves it. The DSS macros say bootloader settings can
override the default log addresses.

Other notes:

- `0x0000_0000`–`0x8000_0000` is peripheral/device address space, not normal
  DRAM. Examples: CHIPID `0x1000_0000`, MCT `0x1004_0000`, GIC
  `0x1010_0000`, UART `0x1054_0000`, PMU `0x1586_0000`, UFS `0x1310_0000`,
  GPU `0x1850_0000`, display `0x1905_0000`.
- Most TEEGRIS/TZSW private DRAM is not present in the normal-world DT.
  GlobalPlatform report GP-TEE-2020/01 lists about 75 MiB of secure DRAM for
  TEEGRIS 4.1; some fixed secure heaps/shared windows (for example the secure
  camera heap, seclog and `teegris_rmem`) do appear in downstream rmem. The
  complete z3s secure layout and TZASC configuration are **unconfirmed**; use
  the live FDT and firmware memory map as authoritative. Never touch addresses
  outside the normal-world RAM map.
- **Unconfirmed:** whether any additional holes exist in the high 10 GiB bank
  on some firmware or 16 GB units; whether `0x1000_0000`–`0x8000_0000` device
  windows need identity mappings in any particular phase.
- **XNU impact:** XNU's `boot_args` exposes one contiguous `physBase`/`memSize`
  window. z3s has four discontiguous banks and protected holes. Either the
  loader must select a single safe contiguous window for initial bring-up, or
  XNU's arm64 memory/pamp initialization must be extended to register all banks
  and reservations from the FDT/boot info. Treating the whole 0x8000_0000 to
  0xB_0000_0000 span as contiguous RAM is wrong.

## 4. Interrupt controller and interrupt routing

- **Confirmed:** ARM GIC-400 implementing GICv2. No GICv3 redistributors, no
  ITS and no LPIs. Register blocks in Exynos 990 DT:

| Block | Base | Size |
|---|---|---:|
| GIC distributor (GICD) | `0x1010_1000` | `0x1000` |
| CPU interface (GICC) | `0x1010_2000` | `0x1000` |
| Hypervisor interface (GICH) | `0x1010_4000` | `0x2000` |
| Virtual CPU interface (GICV) | `0x1010_6000` | `0x2000` |

The upstream DT declares the GICC window as `0x1000` bytes. In GIC-400,
`GICC_DIR` is the GICv2 deactivate register at `GICC + 0x1000`, used when
`EOImode=1`; it is not a guest/hypervisor-only register. The DT does not
declare the `0x1010_3000` page. The planned z3s flow uses `EOImode=0`, so
`gic.h` does not list `GICC_DIR`; any `EOImode=1` design must first verify that
`0x1010_3000` is mapped and accessible. GICH/GICV are virtualization aliases,
not normal-world driver blocks.

- **Confirmed (GIC-400):** supports up to 8 CPUs and up to 480 SPIs (SPI
  numbers 0–479, INTID 32–511); the Exynos 990 uses SPIs through 477 (INTID
  509). Software must read `GICD_TYPER` for the implemented SPI count and CPU
  count rather than assuming 8. SGI IDs are 0–15, PPIs 16–31 (banked per CPU),
  SPIs start at INTID 32. GICC is memory-mapped (not system-register access).
  There is no `ICC_*_EL1` GICv3 interface.
- **Observed:** the 8-core Exynos 990 uses GIC maintenance interrupt PPI 9
  (INTID 25), level-high. The community port's DT comment describes the GIC
  mask as four CPUs in one snapshot while the SoC has eight; check
  `GICD_TYPER.CPUNumber` and the live DT.
- **Confirmed (DT):** key PPI numbers and SPI assignments:

| Source | PPI | INTID |
|---|---:|---:|
| Architected timer, EL2 physical | 10 | 26 |
| Architected timer, EL1 virtual | 11 | 27 |
| Architected timer, EL2 virtual | 12 | 28 |
| Architected timer, EL3 physical (secure) | 13 | 29 |
| Architected timer, EL1 physical | 14 | 30 |
| GIC maintenance | 9 | 25 |

| Device / function | SPI number(s) | INTID(s) |
|---|---|---|
| PMU Cortex-A55 cores | 163–166 | 195–198 |
| PMU Cortex-A76 cores | 167–168 | 199–200 |
| PMU Mongoose M5 cores | 180–181 | 212–213 |
| DWC3 USB | 310 | 342 |
| PCIe Wi-Fi | 314 | 346 |
| Pinctrl / GPIO wake blocks | 312, 322, 392, 417 | 344, 354, 424, 449 |
| External GPIO pin interrupts | 0–33 | 32–65 |
| Cluster watchdogs | 464, 465 | 496, 497 |
| MCT global timers G0–G3 | 466–469 | 498–501 |
| MCT local timers L0–L7 | 470–477 | 502–509 |

- **Routing model:** GICv2 SPIs have an 8-bit target mask in `GICD_ITARGETSR`;
  PPIs/SGIs are per-CPU. Multi-core interrupt affinity uses the target mask, not
  GICv3 `IROUTER`. The PCIe Wi-Fi and other PCIe endpoints are described with
  legacy INTx wiring in the community DT; do not expect MSI/MSI-X via an ITS.
- **XNU impact:** XNU 12377 has no open GICv2 driver; its only open interrupt
  controller path is GICv3 for VMAPPLE (`HAS_GIC_V3`, `pe_fiq.c`). A real GICv2
  driver must implement distributor/CPU-interface setup, per-CPU SGI/PPI
  routing, SPI target selection, ack/EOI, priority masking, timer PPI routing
  and IPIs. None of this exists yet.

## 5. Generic timers and clock sources

- **Strongly supported (source), not measured:** the Arm generic architected
  timer is present with PPIs listed in section 4. The timer frequency is
  26 MHz from the fixed oscillator. Mainline DT supplies
  `clock-frequency = <26000000>` explicitly and comments that the stock
  Samsung bootloader does not configure `CNTFRQ_EL0`; `lk3rd` passes a 26 MHz
  override to littlekernel's `arm_generic_timer_init()`, which does not read or
  write `CNTFRQ_EL0` when an override is given. Do not read a zero
  `CNTFRQ_EL0` and conclude the timer is absent, but the EL1 probe must still
  read the real value.
- **Confirmed (downstream DT):** the downstream timer node carries
  `use-clocksource-only`, and the MCT node is at `0x1004_0000`, size
  `0x800`, with `use-clockevent-only` and 26 MHz oscillator clock.
- **Confirmed:** MCT implements four global timers (G0–G3, SPIs 466–469) and
  eight local timers (L0–L7, SPIs 470–477), level-high. Legacy cpuidle code
  uses local MCT offsets `0x300 + 0x100 * n`; this is **observed/unverified**
  for XNU use.
- **Unconfirmed:** exact H-Arx EL2 trap behavior for `CNTFRQ_EL0`,
  `CNTVOFF_EL2`, `CNTHCTL_EL2`, and whether `CNTV` (EL1 virtual timer) can be
  used directly as XNU's tick without an H-Arx service call. The virtual timer
  offset must be consistent with the resident hypervisor, and 26 MHz must be
  visible to EL1.
- **XNU impact:** XNU 12377 uses the EL1 virtual timer with a virtual FIQ
  interrupt path. z3s must route PPI 11 (INTID 27) through the GICv2 IRQ path,
  program `CNTV_TVAL`/`CNTV_CTL` at 26 MHz, and handle `CNTVCT` as the
  timebase. If EL2 blocks that, the documented fallback is the MCT, but the
  MCT register-level programming and interrupt routing have not been verified.
  Physical EL1 timer PPI 14 must not be assumed usable under EL2.

## 6. MMU and page-table requirements

- **Confirmed (A55/A76):** 4 KiB, 16 KiB and 64 KiB stage-1 granules; 40-bit
  physical address input; stage-2 translation is controlled by the hypervisor
  (H-Arx EL2) and must not be reprogrammed by the normal-world kernel.
- **Planned z3s profile:** 4 KiB granule, 39-bit VA (`T0SZ = 25` with a full
  page L1, 3-level walk), 40-bit IPS (TCR.IPS = 2, their 40-bit encoding), inner
  write-back cacheable normal memory, device memory `nGnRnE`. These match the
  T8101 `TCR_IPS_VALUE` default and Samsung's downstream 4 KiB/39-bit choice.
  **Unconfirmed:** M5 granule/PA capabilities until `ID_AA64MMFR0_EL1` is read;
  if M5 is more restrictive than A55/A76, the boot CPU and SMP design must
  accommodate the common minimum. If all cores support 4 KiB (A55/A76 do), the
  kernel can run on all currently known cores.
- **XNU geometry:** `proc_reg.h` already defines 4 KiB/39-bit boot values
  (`T0SZ_BOOT 25`) alongside 16 KiB/47-bit T8101 values. This is a useful
  starting point, but `arm_vm_init`, `pmap_bootstrap`, the pmap configuration
  and `boot_args` memory handling are all built around Apple memory layout and
  boot protocol.
- **TLB and barriers:** TLB invalidations must be broadcast inner-shareable
  (`tlbi ...ish` / `dsb ish` / `isb`); page-table walks and updates need
  inner-shareable barriers. Stage-2/TLB behavior under H-Arx is **unconfirmed**
  and must be tested before relying on on-demand paging or page-table changes.
- **Memory attributes:** normal DRAM is write-back cacheable; MMIO must be
  device memory (`nGnRnE` recommended) and must not be accessed speculatively.
  Do not reuse Apple AMCC, APRR, CTRR, xPRR, PPL or SPTM permission schemas:
  those hardware blocks do not exist on Exynos 990. A normal EL1 stage-1
  permission model (AP, PXN/UXN, AF, shareability) is required instead.
- **Memory map requirement:** stage-1 page tables must not map EL2 code/S2MPU
  windows, the EL3 monitor reservation, TEEGRIS secure memory, or device
  windows not owned by the kernel. The initial implementation has no page-table
  builder; this is a blocker for any boot.

## 7. Cache architecture and maintenance requirements

- Cache geometry is in section 1. **Required:** discover `CTR_EL0`
  (`IDC`, `DIC`, `CWG`, `ERG`, line sizes), `CLIDR_EL1` and `CCSIDR_EL1` on the
  running core; do not hard-code T8101 cache sizes or line sizes. In
  particular, M5's 128 B L1I line differs from its 64 B L1D line and from the
  A55/A76 64 B lines.
- **Required maintenance operations:**
  - clean D-cache to point of coherency/unification by MVA (`DC CVAC`/`CVAP`)
    before non-coherent DMA or before handing memory to another agent;
  - clean+invalidate (`DC CIVAC`) and invalidate (`DC IVAC`/`CIVAC`) around DMA
    buffer ownership changes;
  - invalidate I-cache to point of unification (`IC IVAU`) after writing or
    relocating executable code, followed by `DSB ISH` and `ISB`;
  - clean/invalidate the loaded kernel image, boot arguments and FDT before
    entering XNU with the MMU and D-cache off.
- **Unconfirmed:** whether all z3s DMA masters are coherent; whether H-Arx
  traps or proxies any cache-maintenance instruction from EL1; whether the
  bootloader leaves any dirty cache lines over the XNU load area.
- **XNU impact:** XNU has compile-time cache-line assumptions and Apple-specific
  cache hooks (`CleanPoC_DcacheRegion_Force_*`, `disable/enable_dc_mva_ops`
  are replaced by build-only stubs in M1). z3s needs a real cache module using
  `CTR_EL0` and the Exynos cache maintenance path. The M1 stubs must not be
  mistaken for a working implementation.

## 8. Boot firmware and bootloader handoff

Observed z3s boot chain (community research; Samsung's boot ROM and signed
firmware are not documented in public TRMs):

1. BootROM/PBL → BL1/EPBL → BL2.
2. EL3 secure firmware: TZSW/LDFW, TEEGRIS (reported version 4.1.0.0) and
   Samsung's secure monitor services.
3. H-Arx remains resident at EL2 in the normal world. It owns S2MPU tables,
   PMU/power services, some memory reservations and a vendor HVC interface
   (reported HVC base `0xC600_0000`, `SET_S2MPU = 0xC600_0100`,
   `SET_S2MPU_FOR_WIFI = 0xC600_0101`).
4. Samsung S-LK runs in normal-world EL1 and loads the payload. On the stock
   z3s boot image the headers are Android boot image v2 with 2048-byte pages;
   the DTB section carries a Samsung DT table with magic `0xD7B7AB1E`. Observed
   stock load addresses are: kernel `0x1000_8000`, ramdisk `0x1100_0000`, tags
   field `0x1000_0100`, DTB `0x1000_0000`. Observed stock partition sizes:
   boot 61,865,984 B, recovery 69,009,408 B, dtbo 8,388,608 B, vbmeta 65,536 B.
   The sampled device's board revision was `23` (`0x17`) with an S-LK window of
   `0x16`–`0x17`; base DTB includes `__symbols__`.
5. An unlocked-bootloader community path replaces the boot payload with
   `lk3rd`/`uniLoader`, which can load a standard arm64 Linux Image and FDT.
   `lk3rd` reports `KERNEL_BASE = 0x8008_0000`, `RAMDISK_BASE = 0x8400_0000`,
   `DT_BASE = 0x8A00_0000`, then jumps with `x0 = DT_BASE`, `x1 = x2 = x3 = 0`,
   MMU and D-cache off, interrupts masked.

**Important:** the firmware/security details above are community-reported
unless backed by a vendor source. They are not a license to bypass Secure Boot.
A locked retail SM-G988B rejects an unsigned kernel through Secure Boot, KVB
and AVB; only a legitimately unlocked device is a valid target for native
experiments. Do not touch EL2, TEE/S2MPU or secure-world memory.

## 9. Device tree and hardware description

- **Confirmed:** mainline Linux uses a standard FDT (`exynos990.dtsi`, board
  DTS files) with PSCI 0.2 `hvc`. Samsung downstream uses `exynos9830.dts` and
  related `exynos9830-*.dtsi` with PSCI 1.0 `smc`, Samsung-specific rmem, USI,
  PMU and power nodes.
- **Observed:** the z3s FDT describes 4 RAM banks, memory reservations, CPU
  nodes, GIC-400, architected timer, MCT, UART/USI, UFS, USB, PCIe/Wi-Fi,
  display and GPU blocks, with many nodes marked `status = "disabled"` in
  downstream sources.
- **Key discrepancy:** CPU MPIDR values for M5 (`0x100`/`0x101` downstream vs
  `<0x6>`/`<0x7>` reg in a mainline snapshot) and PSCI conduit/version differ
  between source trees. `lk3rd`/H-Arx may also patch the DT before handoff.
  Always parse the actual DT passed to the kernel and validate against
  hardware registers.
- **XNU mismatch:** `SecureDTInit` in `pexpert/gen/device_tree.c` does not
  check an FDT magic or parse standard FDT tokens; it only stores the base and
  size (with an overflow panic) and assumes Apple's `DeviceTreeNode` layout.
  `pe_identify_machine` in `pexpert/arm/pe_identify_machine.c` expects Apple
  `/cpus` nodes with `state = "running"` and frequency properties, and
  `pe_arm_get_soc_base_phys()` looks for an `arm-io` node; serial selection uses
  a `serial-device` phandle (or boot argument) in `pexpert/arm/pe_serial.c`.
  A boot loader/shim must either translate the FDT into Apple's format plus
  `boot_args`, or XNU needs a new FDT parser and platform description layer.
  The current platform headers are constants only; neither path is implemented.

## 10. UART and early console possibilities

- **Confirmed (downstream DT/source):** UART0 at `0x1054_0000`, size `0x100`,
  compatible `samsung,exynos-uart`, is the debug UART candidate behind USI v2.
  Downstream `include/linux/serial_s3c.h` places `USI_CON` at UART `+0xC4` and
  `USI_OPTION` at `+0xC8`, and `drivers/tty/serial/samsung.c`
  `exynos_usi_init()` writes both; the USI sub-block starts at `+0xC0`.
  `USI_SIZE` `0x20` follows the mainline USIv2 convention, not a vendor DT
  size. The downstream node is disabled by default, is configured for
  115200 8N1, and reports a 256-byte FIFO. UART1 at `0x1084_0000` is the
  Bluetooth UART. A community choice of `0x108C_0000` for the debug UART is an
  **unverified guess**; UART2/UART9 USI muxing varies, and pinmux, clock and
  USI protocol selection (separate sysreg at `0x1042_1004`) are **unverified**
  at boot.
- **Confirmed:** the UART is an S3C/Exynos-style UART (`samsung_tty.c`), not
  PL011 or 8250. There is no upstream Exynos 990 UART node or `earlycon`
  support in the mainline tree used for this study.
- **Observed:** UART0 requires USI pin/clock configuration; it may not be
  routed or powered at boot. A physical debug connection has not been verified
  by this project.
- **Early console options, in order of practicality:**
  1. **Framebuffer:** `0xF100_0000`, 1440x3200, stride 5760 B (32 bpp),
     `0x0119_4000` bytes. It is bootloader-lit and reserved in the observed
     memory map, so a minimal framebuffer console is possible if H-Arx/S-LK
     leaves it mapped. **Observed**, not implemented.
  2. **UART0 polling:** requires USI child setup, pinmux/clock ownership and a
     verified physical debug path. No driver exists; polling would be a
     bring-up aid only.
  3. **USB DWC3:** `0x10E0_0000`, PHY `0x10C0_0000`, SPI 310; not an early
     console without substantial USB and gadget work.
- **XNU impact:** `pe_serial.c` supports only `uart-1,samsung`,
  `aapl,dock-channels` and `arm,pl011`. An Exynos UART console or framebuffer
  console must be added, and no early-console code exists yet.

## 11. Storage and peripheral architecture

| Block | Address / IRQ | Facts and status |
|---|---|---|
| UFS 3.x host controller | `0x1310_0000` HCI window `0x200`; vendor `0x1310_1100`; UNIPRO `0x1318_0000` + `0x8000`; PHY `0x1310_4000` + `0x3000`; cport `0x1310_8000` + `0x804`; protector `0x132A_0000` + `0x100` | **Confirmed (downstream DT/source):** Samsung UFS driver with FMP inline crypto/protector block. No XNU UFS driver. Mainline support is incomplete. |
| USB DWC3 + PHY | DWC3 `0x10E0_0000`, PHY `0x10C0_0000`, SPI 310 | **Confirmed (DT):** DWC3 controller; upstream DT node disabled. No XNU driver. |
| PCIe Wi-Fi | PCIe `0x133B_0000` window, SPI 314; BCM4375 | **Observed (community):** Wi-Fi working in community Linux after S2MPU grant via H-Arx `SET_S2MPU_FOR_WIFI` (`0xC600_0101`). BT uses UART1 `0x1084_0000`. No XNU driver. |
| PMIC / power | ACPM mailbox `0x1590_0000`, SPI 41; SRAM `0x0203_9000`; S2MPS19 main PMIC, S2MPS22 sub-PMIC | **Confirmed (downstream):** power/resource management goes through ACPM and PMIC nodes. Display, touch and storage rails likely depend on it. No XNU driver. |
| Audio ABOX | Reserved window at `0xF7FB_0000` (merged `0x02A5_0000`) | **Observed (community z3s DTS):** reserved audio memory. No XNU driver. |

## 12. GPU and display subsystem

- **GPU (confirmed DT/source):** Arm Mali-G77 MP11 (Valhall), register window
  `0x1850_0000` size `0x5000`, SPIs 300, 301, 302. Community reports
  `GPU_ID = 0x9080_0011`. At research time the upstream Panfrost driver did not
  contain a G77 device entry; the community z3s port carries out-of-tree
  bring-up patches. No XNU GPU/Metal driver exists. The GPU requires additional
  firmware, power and SMMU/IOMMU investigation.
- **Display (confirmed DT, community display docs):** Exynos 990 display
  controller blocks DECON_F `0x1905_0000`, DECON_S `0x1906_0000`, DECON_T
  `0x1907_0000` and DSIM0 `0x190C_0000`. z3s panel is from the `s6e3hab`
  family (`hubble3_a3_s0` in community reports), 1440x3200 command mode with
  DSC. The bootloader-lit simple framebuffer is at `0xF100_0000` (1440x3200x4,
  stride 5760). Community physical testing reports 120 Hz only at 1080x2400;
  the panel's 60 Hz native mode is 1440x3200. **Unconfirmed:** whether this
  refresh limit is a panel/firmware or driver limitation and whether H-Arx
  exposes the display controllers to normal-world EL1.
- **Status:** there is no mainline Exynos 990 DRM driver and no XNU display,
  touch or GPU implementation. The framebuffer constants are only enough for a
  future simple early console.

## 13. Security features relevant to kernel startup

- **Normal-world execution state:** under the retail chain the kernel runs at
  EL1 non-secure with H-Arx resident at EL2 and TEEGRIS/TZSW in the secure
  world. EL2 controls stage-2 translation and S2MPU configuration; the
  normal-world kernel cannot freely access all RAM, peripherals or EL2 state.
- **S2MPU:** a system MMU / memory-protection unit configured by EL2. Its table
  is reserved at `0xC180_0000` (3 MiB). The reported H-Arx HVC interface
  (`0xC600_0000` base, `SET_S2MPU = 0xC600_0100`,
  `SET_S2MPU_FOR_WIFI = 0xC600_0101`) is community-reverse-engineered, not a
  documented public ABI. Do not read or write the S2MPU table directly.
- **Secure DRAM / TEEGRIS:** TEEGRIS 4.1 (GlobalPlatform GP-TEE-2020/01
  certified) and TZSW own protected memory. Normal-world RAM listings exclude
  most of it; exact z3s carve-outs are **unconfirmed**. Kernel memory setup must
  trust the firmware-provided memory map and never map outside it.
- **Verified boot:** retail SM-G988B enforces Secure Boot, Samsung KVB and AVB
  on the boot/recovery chain. A locked device rejects an unsigned native kernel.
  Unlocking the bootloader wipes user data and trips Knox; this project does not
  bypass security, exploit bootloaders or modify secure firmware.
- **Pointer authentication:** A55/A76 have no `FEAT_PAuth`; both have Armv8.3
  LDAPR/RCpc, and A76 also has selected Armv8.4 dot-product and Armv8.5 SSBS.
  M5 PAuth capability is **unconfirmed**. Samsung ATF is reported as v1.5,
  which predates upstream Arm PAuth support. Apple's arm64e PAC, PPL, APRR and
  CTRR are not present and must not be claimed compatible. See
  [z3s-pointer-authentication.md](../porting/z3s-pointer-authentication.md).
- **Trust cache / code signing:** XNU's Apple code-signing, PPL and trust-cache
  paths depend on hardware and secure services absent from z3s. A z3s kernel
  needs a deliberate replacement/removal policy, not the M1 stand-ins.

## 14. Confirmed versus unconfirmed summary

**Confirmed from primary/source documentation:**

- 4x Cortex-A55 + 2x Cortex-A76 + 2x Mongoose M5 CPU topology (with MPIDR
  discrepancy noted)
- A55/A76 Armv8.2-A with LDAPR/RCpc, 40-bit PA, 4/16/64 KiB granules, no
  `FEAT_PAuth` (A76 also dot-product and SSBS; Exynos crypto presence
  unverified)
- Cache geometry from downstream DT (including M5's 128 B L1I line), subject
  to runtime `CTR_EL0` verification
- GIC-400/GICv2 at `0x1010_1000`–`0x1010_8000`, PPI numbers and listed SPI
  assignments
- 26 MHz architected timer (strongly supported by mainline DT and lk3rd, not
  measured; the probe must read `CNTFRQ_EL0`), MCT at `0x1004_0000` with SPIs
  466–477
- UART0 at `0x1054_0000` behind USI v2, 115200 8N1, 256-byte FIFO; downstream
  node disabled by default, pin/clock/USI routing unverified
- Peripherals, memory-mapped blocks and reservations listed as confirmed above
- Samsung UFS/FMP, DWC3, PCIe BCM4375, PMIC/ACPM, Mali-G77 MP11 and display
  controller addresses from DT/source
- Retail normal-world kernel is EL1 non-secure under an EL2 hypervisor and
  secure world; locked bootloader requires signed images

**Observed on z3s by the community port (not independently measured here):**

- 12 GB `/proc/iomem` banks, 11.875 GiB System RAM, high bank
  `0x8_8000_0000 + 0x2_8000_0000`
- EL2 code windows, EL2 top-of-DRAM window, S-LK framebuffer, RAM console
- H-Arx HVC/S2MPU service numbers and HVC usage
- z3s S-LK boot image layout, load addresses, DT table magic and partition sizes
- `lk3rd` load addresses and handoff registers
- Framebuffer geometry, panel modes and 120 Hz limitation
- GPU ID and out-of-tree Mali bring-up

**Unconfirmed or needing device verification:**

- Mongoose M5 exact feature registers, PA width, page granules, cache line
  behavior and PAuth bits
- Optional crypto-extension presence on the A55/A76 implementation until
  `ID_AA64ISAR0_EL1` is read
- Actual boot CPU and M5 MPIDR values in the live DT
- PSCI conduit/version and CPU_ON behavior under S-LK/H-Arx
- Timer traps/offset and whether CNTV works directly at EL1
- Complete reserved-memory map, including dynamic `size`/`alloc-ranges` FDT
  nodes and bootloader overrides; most TEEGRIS/TZSW secure DRAM addresses; S2MPU
  access policy
- 16 GB variant memory layout and any 12 GB bank-size variation
- DMA coherency and cache-maintenance traps
- UART0 pin/clock/power state and physical debug access
- Display/GPU access under H-Arx, panel refresh behavior
- Whether any boot path can enter XNU with a clean EL1 state without changing
  firmware or bypassing boot security (not attempted)

## 15. Minimum verification checklist before any z3s runtime code

The planned read-only first probe for items 1-3 is in
[z3s-el1-probe-plan.md](../porting/z3s-el1-probe-plan.md). It is a plan only;
no probe code exists.

1. Read `MIDR_EL1`, `MPIDR_EL1`, `ID_AA64MMFR0_EL1`, `ID_AA64ISAR0/1_EL1`,
   `CTR_EL0`, `CLIDR_EL1`, `CNTFRQ_EL0` on the actual boot core; record raw
   values from all three clusters where possible.
2. Dump and compare the live FDT passed by S-LK/lk3rd: memory, rmem, CPUs,
   PSCI, GIC, timer, UART and chosen node.
3. Confirm H-Arx EL2 state, timer/cache traps and S2MPU rules with a logged
   minimal EL1 payload before building XNU-dependent assumptions.
4. Verify the secure boot/unlock state legitimately; never bypass it.
