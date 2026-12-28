# M2 platform audit — Exynos 990 / Galaxy S20 Ultra 5G (z3s)

Audit date: 2026-12-28. Scope: the Exynos 990 and SM-G988B (`z3s`) platform
layer, hardware/porting documentation, read-only EL1 probe plan, platform tests,
build integration and the Apple build stand-ins relevant to a future z3s
bring-up.

Status of this audit: **audit complete; small data, documentation, probe-plan
and test corrections applied.** No EL1 probe was implemented. No hardware
initialization code was added. No device was flashed or booted. The pinned XNU
12377.121.6 source and `reference/jesvi-ios/` were not modified. The M1 build
path and artifacts were preserved. Nothing was committed or pushed.

## 1. Audited scope and method

Files and areas reviewed:

- `platform/exynos990/`: `README.md`, `include/platform/exynos990/{soc,gic,timer,uart}.h`,
  `src/exynos990_platform.c`, and `z3s/{README.md,platform.conf,device.conf,
  include/platform/{z3s.h,z3s_boot.h},src/z3s_platform.c}`.
- `docs/hardware/{exynos990,z3s}.md`, `docs/porting/{exynos990-xnu-audit,
  z3s-platform-design,z3s-boot-architecture,z3s-pointer-authentication,
  z3s-el1-probe-plan}.md`, `docs/architecture/overview.md`,
  `docs/development/build.md`, `docs/development/toolchain.md` and the
  relevant root README/TODO statements.
- `tests/test_z3s_platform.sh`, `tests/test_layout.sh`, `Makefile`, `build.sh`
  and the platform-check hooks.
- Pinned `xnu/source/xnu-12377.121.6/` startup, `boot_args`, device-tree,
  machine-identification, serial, interrupt-controller, timer, pmap and cache
  paths, plus `xnu/host/` build support and stand-ins.

Source priority and evidence rules:

1. Samsung downstream device trees and headers (`exynos9830.dts`,
   `exynos9830-rmem.dtsi`, `exynos9830-usi.dtsi`, `include/linux/serial_s3c.h`,
   `drivers/tty/serial/samsung.c`, debug-snapshot/seclog/camera headers).
2. Upstream Linux mainline `arch/arm64/boot/dts/exynos/exynos990.dtsi` and
   `Documentation/arch/arm64/booting.rst`.
3. Arm documentation and TRMs (Cortex-A55/A76 documentation, GIC-400 TRM
   IHI 0048B, GICv2 architecture specification, Armv8-A architecture reference
   manual).
4. Existing Exynos 990 implementations: community z3s mainline/DTS reports,
   `lk3rd` (`platform/exynos9830/platform.c`), littlekernel
   `arm_generic_timer.c`.
5. Pinned XNU 12377.121.6 source (`ac9718fb1af618d5ce8678d0dc6e8a58f252216f`).

Evidence classes used below:

- **Verified**: directly supported by reliable source or architecture
  documentation.
- **Strongly supported**: multiple sources agree, or a community live-device
  observation is consistent with source evidence, but HackIOS has not measured
  it on a device.
- **Unverified**: plausible but lacking sufficient evidence, including all
  runtime behavior that requires a live probe.
- **Incorrect**: contradicted by the evidence or an invalid assumption.

Linux driver or `lk3rd` behavior is evidence of what that source does only. It
is not proof that an equivalent XNU implementation or the same register access
will work under H-Arx/stage-2/S2MPU. No live SM-G988B was available to this
audit. The 16 GB variant was not covered.

## 2. Hardware claims

### 2.1 Verified claims

| Claim | Classification | Evidence and notes |
|---|---|---|
| SoC is Samsung Exynos 990 (S5E9830); downstream name `exynos9830`; board codename/target `z3s`, SM-G988B; compatible strings `samsung,exynos990` / `samsung,z3s`. | Verified | Downstream DT/board files, mainline `exynos990.dtsi`, target profile. Compatible string use in XNU is a future contract, not a runtime fact. |
| CPU topology is 4x Cortex-A55 (cluster 0), 2x Cortex-A76 (cluster 1), 2x Mongoose M5 (cluster 2); 8 cores, 3 clusters. | Verified | Downstream `exynos9830.dts` CPU nodes and mainline DT agree on the core/cluster split. |
| Downstream DT CPU `reg` values are A55 `0x0`–`0x3`, A76 `0x4`/`0x5`, M5 `0x100`/`0x101`; mainline nodes A55 `cpu@0`–`3`, A76 `cpu@100`/`101` with `reg 4/5`, M5 `cpu@200`/`201` with `reg 6/7`. | Verified | Direct DT comparison. The live boot CPU and live FDT MPIDR values remain Unverified; the probe must read `MPIDR_EL1` and compare. |
| A55 is Armv8.2-A with Armv8.3 LDAPR/RCpc; A76 is Armv8.2-A with LDAPR/RCpc, selected Armv8.4 dot-product instructions and Armv8.5 SSBS. | Verified | Arm Cortex-A55/A76 documentation and TRMs. Optional extension presence on the Samsung implementation is separate and Unverified. |
| A55/A76 do not implement `FEAT_PAuth`; both support 40-bit physical addresses and 4/16/64 KiB granules. | Verified | Arm core documentation/TRMs. This does not prove the M5 feature set. |
| Downstream DT cache geometry: A55 L1I/L1D 32 KiB 64 B lines, L2 64 KiB; A76 L1 64 KiB 64 B lines, L2 256 KiB; M5 L1I 64 KiB with 128 B lines, L1D 64 KiB with 64 B lines, pair-shared 2 MiB L2; DSU/L3 1 MiB 16-way and M5 L3 3 MiB 12-way. | Verified (source table); runtime Unverified | Downstream cache nodes. Actual `CTR_EL0`/`CLIDR_EL1` behavior, especially M5 128 B L1I, requires the probe. |
| GIC is ARM GIC-400 (GICv2), no redistributors or ITS. GICD `0x10101000` (`0x1000`), GICC `0x10102000` (`0x1000`), GICH `0x10104000` (`0x2000`), GICV `0x10106000` (`0x2000`). | Verified | Mainline/downstream DT and GIC-400 TRM. GICH/GICV are virtualization aliases, not normal-world driver blocks. |
| GICC window from DT is only `0x1000` bytes; `GICC_DIR` is at `GICC+0x1000` (`0x10103000`), is the GICv2 deactivate register used for `EOImode=1`, and is not declared in the DT. | Verified | GIC-400 TRM/GICv2 specification plus upstream DT. The planned flow uses `EOImode=0`; `EOImode=1` requires verifying `0x10103000` mapping. |
| GIC-400 supports up to 8 CPUs and 480 SPIs (SPI 0–479, INTID 32–511); Exynos 990 uses SPIs through 477 (INTID 509). | Verified | GIC-400 TRM limits plus Exynos DT interrupt assignments. Software must read `GICD_TYPER` for implemented counts. |
| PPI assignments: maintenance 9 (INTID 25), EL2 physical timer 10 (26), EL1 virtual timer 11 (27), EL2 virtual timer 12 (28), EL3 physical timer 13 (29), EL1 physical timer 14 (30). | Verified | Mainline/downstream timer DT interrupt lists. Runtime accessibility under H-Arx is Unverified. |
| MCT at `0x10040000`, size `0x800`; four global timers on SPIs 466–469 and eight local timers on SPIs 470–477, level-high. | Verified | Mainline/downstream MCT nodes and interrupt properties. The legacy cpuidle register offsets are Unverified for XNU use. |
| Cluster watchdogs at `0x10050000` (CL0) and `0x10060000` (CL2), size `0x100`, SPIs 464/465. | Verified | Mainline DT `watchdog_cl0`/`watchdog_cl2`. |
| UART0 at `0x10540000`, size `0x100`, downstream node is a S3C/Exynos-style UART candidate behind USI v2, disabled by default, 115200 8N1, 256-byte FIFO; UART1/BT at `0x10840000`; USI `CON` at UART `+0xC4`, `OPTION` at `+0xC8` (USI base `+0xC0`). | Verified | Downstream `exynos9830-usi.dtsi`, `serial_s3c.h` (`USI_CON 0xC4`, `USI_OPTION 0xC8`), `samsung.c` `exynos_usi_init()`. `USI_SIZE 0x20` is a mainline USIv2 convention, not a vendor DT declaration. Pinmux, clock, USI protocol routing (`usi@10421004`) and debug path are Unverified. |
| EL3 secure-monitor reservation `0xBAB00000` + `0x05500000` (85 MiB) leaves a hole outside the declared RAM banks. | Verified (source) | Downstream `exynos9830-rmem.dtsi` and community memory map; live FDT still authoritative. |
| Fixed/tracked reservations added to the board table: `sec_debug_magic` `0x80000000+0x1000`; EL2 windows A `0x83C80000+0x200000` and B `0xC1400000+0x200000`; RAM console `0x91200000+0x1000000`; secure camera ION heap `0x96000000+0x3200000`; seclog `0xC3000000+0x80000`; CP packet `0xD0000000+0x4000000`; DSS pstore `0xEB308000+0x8000`, S2D `0xEB310000+0x1500000`, array-dump panic `0xEC810000+0xA00000`, top DSS log block `0xFD900000+0x2700000`; camera log `0xED210000+0x100000`; TEEGRIS window `0xED310000+0x2000`; CP IPC `0xF0000000+0x800000`; framebuffer `0xF1000000+0x1194000`; ABOX PCI `0xF4200000+0x800000`; CP MSI `0xF6200000+0x1000`; Wi-Fi MSI `0xF7200000+0x1000`; ABOX `0xF7FB0000+0x2A50000`; `sec_rdx_bootdev` `0x880000000+0xAD00000`; EL2 early top `0xAFE800000+0x1800000`; S2MPU table `0xC1800000+0x300000`. | Verified where the named downstream source defines the range; observed for EL2/community/framebuffer entries | Downstream rmem/debug-snapshot/seclog/camera headers and community z3s reports. The table is sorted and non-overlapping in the 12 GB banks except for the EL3 hole. Bootloader overrides and dynamic rmem nodes make the live FDT authoritative; see section 2.4. |
| XNU source behavior: `start_first_cpu` expects a physical `boot_args *` in `x0`, masks DAIF, uses `OSLAR_EL1`, sets VBAR, reads `BA_VIRT_BASE/PHYS_BASE/MEM_SIZE/BOOT_FLAGS`, sets stacks and builds bootstrap mappings. | Verified | `osfmk/arm64/start.s`. This is XNU source behavior, not z3s behavior. |
| `boot_args` fields (`Revision=2`, `Version=2`, `virtBase`, `physBase`, `memSize`, `topOfKernelData`, `Boot_Video`, `machineType`, `deviceTreeP/Length`, `CommandLine`, `bootFlags`, `memSizeActual`). | Verified | `pexpert/pexpert/arm64/boot.h`. No multi-bank or arbitrary-reservation field exists. |
| `SecureDTInit` stores base/size (with an overflow panic) and assumes Apple `DeviceTreeNode` layout; it does not check FDT magic. `pe_identify_machine` expects `/cpus`, `state = "running"` and frequency properties; `pe_arm_get_soc_base_phys()` looks for `arm-io`; `pe_serial.c` supports `uart-1,samsung`, `aapl,dock-channels` and `arm,pl011` and selects via `serial-device`. | Verified | Pinned XNU `pexpert/gen/device_tree.c`, `pexpert/arm/pe_identify_machine.c`, `pexpert/arm/pe_serial.c`. |
| XNU has no open GICv2 driver; open GICv3 path is under `VMAPPLE`/`HAS_GIC_V3`; T8101 config uses `MAX_CPUS 8`, `MAX_CPU_CLUSTERS 2`, `USE_APPLEARMSMP`, `H13.h` flags (`HAS_CTRR`, `HAS_IPI`, `CPU_HAS_APPLE_PAC`, `__ARM_16K_PG__`). | Verified | `pexpert/arm/pe_fiq.c`, `pexpert/pexpert/arm64/board_config.h`, `pexpert/pexpert/arm64/H13.h`. |
| `start.s` bootstrap table sizing: fixed `BOOTSTRAP_TABLE_SIZE` is 8 pages in the non-SPTM build and 34 with SPTM; comment describes four pages common case; `arm_vm_init.c` checks `pages_used`. 4 KiB/no-subpage L1 gives `T0SZ_BOOT 25`; default `TCR_IPS_VALUE` is 40 bits unless `__ARM_42BIT_PA_SPACE__`. | Verified | `osfmk/arm64/start.s`, `osfmk/arm/pmap/pmap.h`, `osfmk/arm64/arm_vm_init.c`, `osfmk/arm64/proc_reg.h`. |
| Downstream Linux builds 4 KiB pages, 39-bit VA, 48-bit PA config option; A55/A76 are limited to 40-bit PA. | Verified | Samsung `stock_defconfig` plus Arm documentation. A 48-bit build option is not proof of 48-bit hardware. |
| GPU Mali-G77 MP11 base `0x18500000`, SPIs 300–302; display controller bases `0x19050000` (DECON_F), `0x19060000` (DECON_S), `0x19070000` (DECON_T), `0x190C0000` (DSIM0). | Verified (DT) | Downstream/mainline DT sources. Access under H-Arx and panel refresh behavior are Unverified. |

### 2.2 Strongly supported claims

| Claim | Classification | Evidence and limits |
|---|---|---|
| Architected timer frequency is 26 MHz from the fixed oscillator. | Strongly supported, not measured | Mainline `exynos990.dtsi` gives `clock-frequency = <26000000>` and comments that the "broken stock Samsung bootloader does not configure `CNTFRQ_EL0`"; `lk3rd` calls `arm_generic_timer_init(30, 26000000)`, and littlekernel's `arm_generic_timer_init` with a nonzero override does not read or write `CNTFRQ_EL0`. The EL1 probe must read the real `CNTFRQ_EL0`. |
| 12 GB `/proc/iomem` has four System RAM banks totaling `0x2F8000000` (11.875 GiB): `0x80000000+0x3AB00000`, `0xC1200000+0x1EE00000`, `0xE1900000+0x1E700000`, `0x880000000+0x280000000`. | Strongly supported (community live observation plus lower-bank DT sources), not independently measured | Community z3s port reports and downstream z3s DT for lower banks. A mainline/community DTS snapshot truncates bank 3 to `0x17EC00000` (8 GB-style map). The live 12 GB device map is not available to this audit; read the live FDT before memory setup. |
| Bootloader-lit framebuffer at `0xF1000000`, 1440x3200, 32 bpp, stride 5760, size `0x1194000`, matching panel resolution; panel is `s6e3hab` family. | Strongly supported (community/source), not measured | Community boot args/simple-framebuffer reports and panel DT. Base, geometry, stride and pixel format must be validated from the live FDT before any write. |
| Retail normal-world chain runs at EL1 non-secure with H-Arx resident at EL2 and TEEGRIS/TZSW in the secure world. | Strongly supported | Firmware/community research and boot chain analysis. The actual entry exception level, stage-2 state and S2MPU access are not measured; `CurrentEL` cannot prove non-secure by itself. |
| GIC maintenance interrupt uses PPI 9 (INTID 25). | Strongly supported | Downstream/mainline DT and community GIC configuration; live `GICD_TYPER`/routing still must be probed. |
| H-Arx owns EL2/stage-2/S2MPU and exposes HVC services; reported HVC base `0xC6000000`, `SET_S2MPU=0xC6000100`, `SET_S2MPU_FOR_WIFI=0xC6000101`; `lk3rd` expects HVC. | Strongly supported for H-Arx residency/HVC; Unverified for exact service ABI | Community reverse engineering, not a documented public ABI. Do not rely on service numbers before probing. |
| S-LK/lk3rd handoff registers and layout: `x0 = DT_BASE` for lk3rd, `KERNEL_BASE=0x80080000`, `RAMDISK_BASE=0x84000000`, `DT_BASE=0x8A000000`; stock Android boot image v2 with 2048-byte pages and Samsung DT table magic `0xD7B7AB1E` in community reports. | Strongly supported (community) for lk3rd/stock observation; actual live FDT and loader version Unverified | Community bootloader work and sampled boot image. These are not vendor-guaranteed constants for every S-LK/lk3rd build and are not used by the probe except as comparison constants. |

### 2.3 Incorrect claims found and corrected

| Incorrect claim or unsafe assumption | Why it is incorrect | Correction applied |
|---|---|---|
| `GICC_DIR` at `GICC+0x1000` is "guest/hypervisor-only" (old `gic.h` and `exynos990.md` wording). | In GIC-400, `GICC_DIR` is the GICv2 deactivate register used with `EOImode=1`; it is not restricted to guests/hypervisors. The Exynos DT simply omits the `0x10103000` page because its GICC window is `0x1000`. | `soc.h`, `gic.h` and `exynos990.md` now describe it correctly: planned `EOImode=0` does not list it; any `EOImode=1` design must verify the `0x10103000` mapping. |
| GIC-400/Exynos SPI range stated as "SPIs 0–477" in the XNU audit. | GIC-400 supports up to 480 SPIs, SPI 0–479, INTID 32–511. Exynos 990 uses SPIs through 477 (INTID 509); 478/479 are not the controller limit. | XNU audit now states SPIs 0–477 in use, GIC-400 up to SPI 479, INTID 32–511; test asserts check MCT SPIs stay within 480 and max INTID 511. |
| "Both" A55 and A76 support hardware crypto extensions, stated as a confirmed property of the Exynos 990 implementation. | Cortex-A55/A76 support an optional crypto extension, but its presence on the Exynos 990 implementation is not established by the cited sources; it requires `ID_AA64ISAR0_EL1`. | Changed to architecture-only wording, added A76 dot-product/SSBS details, and marked Exynos crypto presence Unverified. `PAC_A55_A76` was also corrected from "LDAPR only" to "absent (no FEAT_PAuth; LDAPR/RCpc; A76 also dot-product and SSBS)". |
| UART USI constants were attributed to a mainline Exynos USI driver, and UART0 was called the debug UART without enough qualification. | Downstream `serial_s3c.h` and `samsung.c` verify `USI_CON` at `+0xC4` and `USI_OPTION` at `+0xC8`; `USI_SIZE 0x20` is a mainline USIv2 convention, not a vendor DT size. The downstream UART0 node is disabled by default, and pinmux/clock/USI protocol routing is unknown. A community `0x108C0000` debug choice is a guess. | `uart.h`, `platform.conf`, `exynos990.md` and the XNU audit now use the correct provenance and qualify UART0 as a disabled-by-default candidate; `0x108C0000` is marked Unverified. |
| Stock bootloader "leaves `CNTFRQ_EL0` unset" was stated as a confirmed hardware fact. | Mainline DT comments that the stock Samsung bootloader does not configure `CNTFRQ_EL0`, and `lk3rd` uses an override path that does not read/write it. This is strong source evidence, not a device measurement, and H-Arx could trap/emulate timer registers. | Reclassified as Strongly supported in `timer.h`, `platform.conf`, `exynos990.md` and the XNU audit; the probe must read `CNTFRQ_EL0` and cannot assume 26 MHz if it reads 0. |
| XNU `start.s` "creates four bootstrap page-table pages." | Four pages are the common one-L1/one-L2-per-map comment case. `BOOTSTRAP_TABLE_SIZE` is a fixed allocation (8 pages non-SPTM, 34 with SPTM); worst-case 2 GB/4 KiB mapping needs up to 8 pages for V=P and KVA, and `arm_vm_init.c` enforces the limit. | Corrected in `exynos990-xnu-audit.md`, `z3s-boot-architecture.md` and this audit. |
| `SecureDTInit` was described as checking/expecting Apple format/magic; `pe_identify_machine` paths were imprecise. | `SecureDTInit` only stores base/size with an overflow panic and assumes Apple `DeviceTreeNode` layout; it does not check magic. The actual paths are `pexpert/pexpert/arm64/board_config.h` and `pexpert/pexpert/arm64/H13.h`, and `/cpus` entries require `state="running"` plus frequency properties. | Corrected in `hardware/exynos990.md`, `exynos990-xnu-audit.md`, `z3s-pointer-authentication.md` and `docs/development/build.md`. |
| Pointer-authentication paths `pexpert/arm64/H13.h` and `pexpert/arm64/apple_arm64_common.h`. | Frozen source paths in this tree are `pexpert/pexpert/arm64/H13.h` and `pexpert/pexpert/arm64/apple_arm64_common.h` (included with `<pexpert/arm64/...>`). | Corrected in `z3s-pointer-authentication.md` and audit. |
| The platform reserved table covered "TEEGRIS/TZSW is not visible in the normal-world DT" and listed only 12 fixed ranges, with ABOX marked observed. | Most TEEGRIS/TZSW private DRAM is hidden, but some fixed secure heaps/shared windows appear in downstream rmem. The old table missed 11 source-backed fixed ranges, and ABOX is a merge of vendor nodes (not purely observed). | Expanded `z3s_reserved_regions[]` to 23 sorted ranges, changed ABOX evidence to vendor, added dynamic-rmem caveats, corrected the TEEGRIS wording, and updated tests. |
| Old C test expected `0x80000000+0x1000` to be `NOT_RESERVED`. | After adding the downstream `sec_debug_magic` reservation at `0x80000000+0x1000`, that expectation is wrong. | Test now expects RESERVED at `0x80000000` and NOT_RESERVED at `0x80001000`/`0x80100000`; new fixed-range and boundary checks were added. |
| EL1 probe plan allowed writes to the observed framebuffer before FDT validation, tried to print before a safe output path existed, proceeded to GIC after an invalid FDT, and did not require entry-order/vector/trap safeguards listed in section 3. | The observed framebuffer base/format is not verified; writing `0xF1000000` before FDT validation can corrupt reserved or unrelated memory. An invalid FDT cannot authorize GIC addresses. Unchecked entry stack/SPSel, `CurrentEL` order, VBAR trap, CSSELR `ISB`, repeated `CNTVCT`, unaligned FDT reads and unconditional `GICC_RPR` are real hazards. | `z3s-el1-probe-plan.md` was corrected in full while remaining a plan only; details are in section 3. |

### 2.4 Unverified claims and gaps

These items are not established by the audit and must not drive runtime code
until measured or validated from the live FDT:

- **Live boot state:** actual boot CPU ordinal/MIDR/MPIDR, exception level and
  non-secure state, `SCTLR_EL1`/`TCR_EL1`/`VBAR_EL1`/stack/`SPSel`, DAIF state
  at handoff, and whether `x0` is a valid FDT for the chosen loader.
- **Core features:** M5 exact `ID_AA64*` feature registers, PA width, page
  granules, cache line behavior, PAuth capability and errata; A55/A76 optional
  crypto-extension presence on the Exynos implementation.
- **PSCI:** live `/psci` method (`hvc` or `smc`), version, conduit behavior,
  `CPU_ON`/`CPU_OFF` semantics and H-Arx interception. Mainline says PSCI 0.2
  HVC; downstream says PSCI 1.0 SMC; `lk3rd`/community reports HVC. All are
  source/report evidence, not a live test.
- **Memory map:** actual live `/memory` bank 3 size (12 GB `0x280000000` vs DTS
  snapshot `0x17EC00000`), 16 GB variant layout, any firmware-specific holes,
  and the exact `/reserved-memory` set. Downstream rmem has dynamic nodes with
  only `size`/`alloc-ranges` (no fixed `reg`): `ion_video_stream`, `ion_crypto`,
  `ion_npu_fw`, `abox_dbg`, `abox_slog`, `vts_rmem`, `dp_ado_rmem`,
  `camera_heap` and `ion-hpa-heap` children. Bootloader overrides affect DSS log
  addresses; a community DTS places `ramoops@f0000000` (1 MiB) overlapping
  `cp_rmem`. `sec_rdx_bootdev` is a downstream `no-ship`/conservative entry.
- **Secure memory:** most TEEGRIS/TZSW private DRAM, TZASC configuration, S2MPU
  policy and any H-Arx service ABI beyond community description.
- **Timer/EL2:** whether H-Arx traps `CNTFRQ_EL0`, `CNTVCT_EL0`, `CNTPCT_EL0`,
  `CNTV_*`/`CNTP_*`, `CNTVOFF_EL2`/`CNTHCTL_EL2` handling, and whether CNTV can
  be used directly or the MCT fallback is required.
- **Memory/cache access:** stage-2/S2MPU permissions for FDT, framebuffer and
  GIC MMIO; whether a guarded EL1 read can abort or hang; whether EL1 cache
  maintenance traps; DMA coherency for UFS/USB/PCIe/display.
- **Exception vectors:** whether a `VBAR_EL1` write (or read before vectors)
  traps under H-Arx `HCR_EL2.TVM`, and whether an exception can be taken and
  logged reliably with the probe's stack.
- **Console/display:** UART0 pinmux/clock/USI protocol state and physical debug
  path; community `0x108C0000` debug UART guess; framebuffer mapping, actual FDT
  format and pixel ordering, and whether output is visible with caches/stage-2
  as left by the loader; 120 Hz-only-at-1080x2400 cause; H-Arx display/GPU access.
- **Boot image/loader:** stock partition sizes, S-LK load addresses, exact
  Android boot header/DT table details and lk3rd constants are community
  observations, not reproduced or vendor-verified here. S-LK vs lk3rd vs
  downstream fixed-rmem FDT differences are unresolved without a live FDT.
- **GPU/security claims:** community GPU ID `0x90800011`, H-Arx HVC service
  numbers, Samsung ATF version 1.5, TEEGRIS 4.1.0.0 certification scope versus
  the exact z3s firmware, and any feature present only on one cluster.
- **Runtime XNU behavior:** no z3s kernel exists; all XNU boot, pmap, interrupt,
  timer, cache and console behavior on z3s is Unverified.

## 3. EL1 probe audit

The probe remains a plan only. No probe code, image, build target or hardware
test exists. The audit checked whether each proposed read is valid in the
expected boot state and corrected unsafe ordering/assumptions in
[`docs/porting/z3s-el1-probe-plan.md`](../porting/z3s-el1-probe-plan.md).

### 3.1 Risk-area audit

| Area | Finding | Probe-plan requirement after audit | Residual blocker |
|---|---|---|---|
| Boot CPU assumptions | A core-index-0 or fixed MPIDR assumption is wrong: downstream M5 MPIDR `0x100/0x101` differs from a mainline snapshot `reg 6/7`; boot CPU may not be core 0. Loader SP/`SPSel` is not guaranteed. | Read `MPIDR_EL1`/`MIDR_EL1` and compare with FDT; save entry GPRs/SP/SPSel, mask DAIF, use probe-owned stacks and `SPSel=1`; do not restore loader stack. | Actual boot CPU and live MPIDR remain Unverified until run. |
| EL1 execution assumptions | `CurrentEL` must be read first. EL1-only writes/reads before this check can trap if the loader enters at another level. `CurrentEL` cannot show non-secure state. | First instruction path checks `CurrentEL`; if not EL1, do not install vectors or touch EL1-only registers and stop/print only via an already-safe path. Never claim non-secure from `CurrentEL`. | Actual entry EL and non-secure state are Unverified. A non-EL1 stop may have no safe output. |
| Register accessibility | Now that `CurrentEL` is EL1, optional ID/timer/GIC/MMIO reads can still trap under H-Arx or stage-2/S2MPU. Reading `ID_AA64ISAR2_EL1` on older cores can trap, and a timer trap may be EL2 policy rather than absence. | Mask DAIF, install 16-entry vectors early, guard each optional read separately, record ESR/ELR/FAR, and do not infer feature absence from a trap alone. Only listed EL1 registers; no EL2/EL3/Apple/GICv3 system registers, PAuth or cache-maintenance instructions. | Do not assume entry-register reads before vector installation are trap-free; `VBAR_EL1` old-value read/write itself is unguarded before vectors exist. |
| Exception vectors | A handler that prints or touches MMIO can fault recursively and loop. An exception from EL1 with SP0 versus SPx uses different vector entries. | 2 KiB-aligned 16-entry table covering current-EL SP0/SPx and lower-EL AArch64/AArch32 groups (sync/IRQ/FIQ/SError). Sync handler saves `ESR_EL1`/`ELR_EL1`/`FAR_EL1` and trap flag to RAM only; advances ELR by 4 only for a guarded single 4-byte A64 instruction; bounded trap counter; SError halts. No printing/MMIO in handler. | A `VBAR_EL1` trap before vectors exist has no recovery path and can hang. A corrupted/unusable probe stack or stage-2 abort can still stop logging. |
| CSSELR/cache discovery | Writing `CSSELR_EL1` needs `ISB` before `CCSIDR_EL1`; selecting nonexistent levels is unnecessary and selector/read can fail independently. | Iterate only levels with nonzero `CLIDR_EL1.Ctype`, select data/instruction cache per level, execute `ISB`, guard the selector write and `CCSIDR_EL1` read separately. | Actual cache geometry and H-Arx traps are Unverified; mixed M5 128 B L1I remains a sensitivity. |
| Timer reads | Two immediate `CNTVCT_EL0` reads may be equal. `CNTP*`/timer registers may be trapped by EL2; reading `CNTFRQ_EL0` must occur even if expected 0. | Read `CNTFRQ_EL0` and each timer register with independent trap recovery. Read `CNTVCT_EL0` in a bounded sequence (up to 32 volatile reads with `ISB`) until values differ; record first/last/delta/count. No timer writes, no IRQ unmask. | `CNTFRQ_EL0` value, CNTV/CNTP trap behavior, CNTVCT movement and timer viability under H-Arx are Unverified. |
| FDT validation and parsing | `x0` is only a candidate pointer. With stage 1 off, data accesses are Device-nGnRnE unless stage 2 changes them; unaligned loads can fault. A malformed/large/overlapping FDT can cause out-of-bounds reads. Old plan used four 64-bit GIC reg pairs and looked only under `/chosen` for the framebuffer. | Validate 8-byte blob alignment, magic, version/header size, totalsize cap/alignment, all offsets/sizes within blob with overflow and no overlap, `mem_rsvmap` alignment/termination, whole blob inside one RAM bank and clear of fixed reservations. Parse big-endian byte-wise, bounds-check tokens/strings/depth, use parent `#address-cells`/`#size-cells` (GIC `reg` is 12 cells for 2/1, not four pairs), decode GIC interrupts using `#interrupt-cells`, print top-level and `/chosen` `simple-framebuffer`, dynamic `/reserved-memory` `size`/`alloc-ranges`, bootloader nodes (`kaslr`, `el2_earlymem`, `el2_code`) and `/chosen` properties. Compare with probe-embedded constants, never host files. | A trap on the initial FDT header read can abort/hang even inside a RAM bank if stage-2/S2MPU blocks it. If validation fails, there is no GIC step and possibly no validated screen output. |
| Framebuffer output | Observed `0xF1000000`, 1440x3200, stride 5760, 32 bpp is not measured. Writing it before FDT validation can corrupt reserved/unrelated memory. Pixel format is unknown; `C==1` or stage-2/S2MPU can make writes invisible. | Do not write any framebuffer byte before FDT validation. Write only when FDT has a `simple-framebuffer` node matching the tracked reservation (`0xF1000000+0x1194000`), geometry/stride, and a recognized 32-bpp format; compute opaque white from that format. No write on mismatch/unknown format; record `SCTLR_EL1.C==1` as unverified visibility. Render after FDT validation and before GIC reads; `GIC-BEGIN` visible before first GIC access. | There may be no framebuffer node, a mismatch, or blocked mapping; then the probe has no safe screen output. The old plan's "print as soon as captured" was not implementable safely. |
| Cache and memory access | `M==0`/`EE==0` are required before FDT/framebuffer dereference; `M==1` means the loader's stage-1 map is unknown. `C==1` invalidates guaranteed framebuffer visibility because the probe cannot run cache maintenance. FDT structures can be unaligned; GIC must use aligned 32-bit volatile accesses. | Check `SCTLR_EL1.M`, `.EE`, `.C` after vector installation and before memory-dependent steps. If `M==1`, stop before FDT/framebuffer/GIC access. If `C==1`, do not write/claim framebuffer output. Byte-wise FDT reads; aligned volatile GIC reads; no `SCTLR`/`TCR`/`TTBR`/`MAIR` writes or cache maintenance. Use `DSB` before relying on captured reports. | Stage-2 can override attributes and block reads; H-Arx may trap cache operations; actual `M/C/EE` state is unknown until run. |
| Optional GIC MMIO | Old plan proceeded to GIC after invalid FDT. It read `GICC_RPR` unconditionally; RPR requires the GIC security extensions. `GICC_IAR` has an acknowledge side effect. | Only after validated FDT. Verify GIC node/reg against constants; read `GICD_TYPER` first, then `GICD_CTLR`/`GICD_IIDR`/`GICC_CTLR`/`GICC_PMR`/`GICC_HPPIR`; read `GICC_RPR` only if `GICD_TYPER.SecurityExtn` is set. Aligned 32-bit volatile loads; never `GICC_IAR`; stop at first trap/fault. | An unpowered/S2MPU-blocked GIC block can abort or hang the core; no fallback is allowed without a valid FDT. GIC TYPER and reachability remain Unverified. |
| Other hang risks | The probe can still reset or hang on `VBAR_EL1` trap, bad stack/stage-2, SError, unaligned Device access, or blocked FDT/GIC reads. | All optional accesses guarded; bounded trap count; no retry loops; capture/render earlier results (when framebuffer is validated) before the first GIC read; `PROBE-DONE traps=N` only at end; no loop without diagnosis. | No probe-specific reset/hang recovery exists. A run without `PROBE-DONE` is not a pass. |

### 3.2 Overall EL1 probe conclusion

Not every proposed read is unconditionally valid in the expected boot state. The
revised plan gates them as follows:

- `CurrentEL` is checked before any EL1-only access; non-EL1 entry stops.
- The loader stack/SPSel is replaced by probe-owned stacks and DAIF is masked.
- The vector table covers all 16 entries, and the handler logs only to RAM.
- `SCTLR_EL1.M/EE/C` gate memory/framebuffer access.
- FDT validation strictly precedes trust of any FDT address and all GIC access.
- Framebuffer writes happen only after FDT validation and format/geometry/window
  checks.
- `CSSELR` writes get `ISB`; cache levels come from `CLIDR_EL1`.
- `CNTVCT` uses a bounded multi-read sequence rather than one equal pair.
- GIC reads are 32-bit aligned, `GICD_TYPER`-first, conditional `GICC_RPR`,
  and never include `GICC_IAR`.

Residual unverified prerequisites that cannot be removed by documentation:
whether the loader enters at EL1 with `M=0,C=0,EE=0`; whether the old-`VBAR_EL1`
read/write traps before vectors exist; whether S2MPU/stage-2 permits the FDT,
framebuffer and GIC reads; and whether a live `simple-framebuffer` exists and is
visible. A probe implementation must treat these as explicit on-device risks.

## 4. Platform test audit

Existing tests compile the tracked C data/helpers with host `cc` and check shell
config/document invariants. They cannot prove hardware values or runtime
behavior; they only prevent internal contradictions and stale data.

| Required test area | Existing coverage before this audit | Real gap found | Test change applied |
|---|---|---|---|
| Invalid register windows | Static asserts for GICD SGIR, priority, target, ICFGR and GICC HPPIR windows; GICH→GICV adjacency; USI within UART; MCT layout. | GICD/GICC window adjacency and GICC→GICH non-overlap were not asserted; GICD enable/disable/pending banks for max INTID 511 were not checked. | Added static asserts for GICD end == GICC base, GICC end ≤ GICH, INTID layout total 512, and ISENABLER/ICENABLER/ISPENDR/ICPENDR max window within `0x1000`. Existing priority/target/ICFGR/HPPIR asserts kept without duplication. |
| Out-of-range interrupt IDs | MCT global+local contiguous/count and MCT end checks; helper checks for examples 466/477; config/header asserts for timer/PPI/INTID values. | Maximum PPI/SPI helper boundaries and MCT SPIs within GIC-400's 480-SPI limit were not explicit. | Added `ppi(15)==31`, `spi(479)==511`, runtime MCT last INTID 509, and static assert MCT SPI end ≤ 480. Documented that `exynos990_gic_ppi/spi_intid()` do not validate caller input; callers must enforce limits. |
| Incorrect PPI assignments | Existing static asserts tie maintenance/timer PPIs and INTIDs to config/headers; runtime checks for PPI 11/12 plus all timer PPIs. | No new PPI oddities found; no duplicate assertions added. | Kept existing checks. Live FDT/DT verification remains a probe concern, not a host-test concern. |
| Invalid CPU cluster ranges | Existing contiguous range static asserts, total count, helper checks for CPUs 0–7 and invalid 8/1000, and cluster ID returns. | Explicit first/count values and cluster ID `< CLUSTER_COUNT` were not all asserted. | Added static asserts for small start 0, counts 4/2/2, and all cluster IDs below count. |
| Missing or overlapping RAM banks | Existing bank count, config string exact base/size parse, sorted non-overlap (`prev end ≤ next base`), total size, bank 3 end and 36-bit bound. | No nonzero/overflow/kind/evidence/name validation per bank. | Added per-bank non-null name, nonzero base/size, overflow, usable-RAM kind and observed-evidence assertions. Missing-bank detection remains against expected count/config; live map is still Unverified. |
| Reserved memory outside declared RAM | Sorted/non-overlap and nonzero/size assertions; static test only checked a few ranges. | No containment test that every tracked reservation is inside one RAM bank (or a documented exception). | Added bank containment loop: every reserved range must lie in one bank, except exactly one EL3 reservation at `0xBAB00000+0x5500000` outside all banks and non-overlapping them; asserts outside count == 1. |
| Duplicate configuration keys | Config files sourced by shell; key/value checks but no duplicate-key detection. | Shell sourcing silently lets a later duplicate override an earlier key. | Added `sed` key extraction + `sort | uniq -d` checks for both `device.conf` and `platform.conf`. |
| Header/configuration mismatches | Extensive static asserts for SoC/GIC/timer/MCT/UART/RAM/framebuffer/boot/strings; config RAM bank exact parse; boot identity cross-check. | Boot image version/page size were checked in shell but not tied to `z3s_boot.h`; some A55/A76 values updated. | Passed `CONF_BOOT_IMAGE_VERSION` and `CONF_BOOT_IMAGE_PAGE_SIZE` and added static asserts against `z3s_boot.h`; kept all existing static cross-checks. |
| Invalid reserved-region ordering | `check_reserved_table()` checks `prev->base + prev->size <= a->base` for every adjacent entry, plus overflow/nonzero; valid sorted ordering is required and overlap is rejected. | No gap found; requirement is already covered. | Kept unchanged (no duplicate test). Expanded reserved table is checked by it. |
| Fixed-range helper behavior | Old assertions for a few reserved ranges plus invalid input/hole behavior. | Old `0x80000000` expectation became stale after adding `sec_debug_magic`; new fixed ranges/boundaries lacked checks. | Changed `0x80000000` to RESERVED; added RESERVED/PARTIAL/NOT_RESERVED checks for new ranges and boundaries, including `0x80001000`, `0x99200000`, `0xC3080000`, `0xED312000`, `0xF4A00000`, `0xFD900000`/`0xFD8FF000`, `0x88AD00000`, ABOX full range, and invalid inputs. |

Added test coverage is static/host-side only. It cannot detect wrong source
data, a mismatched live FDT, an incorrect runtime MPIDR, or a register access
that traps under H-Arx. Those are probe blockers (section 6), not test gaps to
paper over with fake checks.

## 5. Apple stand-in audit summary

Full component-by-component analysis with dispositions is in
[`docs/porting/exynos990-xnu-audit.md`](../porting/exynos990-xnu-audit.md#z3s-disposition-for-each-stand-in).
No stand-in is a z3s runtime implementation and no fake implementation was
added.

| Classification | Items |
|---|---|
| **Requires an Exynos-specific implementation** | `xnu/host/extheaders/arm64/tunables/tunables.s` (real MIDR/errata/tunable setup for A55/A76/M5; Linux tables are leads only). |
| **Requires a generic ARM64 replacement** | `amcc_rorgn_common.c` (real stage-1 permission/reservation protection) and `amcc_rorgn_ppl_amcc.c` cache/DC-MVA/stage-2/IOMMU hooks (with Exynos cache/S2MPU follow-up). |
| **Can be removed** | `amcc_rorgn_pv_ctrr.c`, `uat.h`, `sart.h`, and the 48 PMAP/IOMMU/SPTM/DART/SART/UAT export stubs, after their build/call paths are disabled. |
| **Required for compilation only (M1 host)** | CoreEntitlements, TrustCache and CodeSignature headers; DriverKit `IOUserServer.h`; iig test header, iig implementation/generator/wrapper; xnu-clang/xnu-clang++, xnu-migcc, `xnu_clang_compat.h`; other hostinc/av-extend; xcrun/iig/codesign/install/plutil/sw_vers wrappers; `kextsym_lseek.c`; build.sh config overlay. None is an Exynos implementation; `xnu_clang_compat.h` changes kernel code compilation and must not be used for a real z3s build; no-op signing is not acceptable for a device. |
| **Not yet relevant** | `amcc_rorgn_ppl.c` (Apple PPL/code-signing; future z3s security policy and PPL path removal), M1 T8101 artifacts, and the not-yet-existing XNU z3s kernel patches. |

No stand-in affects the proposed standalone EL1 probe. Removing or replacing
them is not part of this audit and was not done; the M1 baseline path is intact.

## 6. Prioritized issue list

### P0 — critical blockers for the EL1 probe

1. **No probe code exists.** The corrected plan is documentation only; a safe
   standalone arm64 payload, vector table, guarded-read helpers, FDT parser and
   framebuffer renderer must still be implemented and reviewed before any
   on-device run.
2. **Entry state is unknown.** Actual EL/NS state, `SCTLR_EL1.M/C/EE`, stack,
   `SPSel`, DAIF, boot CPU MPIDR/MIDR and non-secure status are not measured.
   A loader that leaves `M=1` or a non-EL1 entry invalidates the planned probe
   path; non-EL1 entry has no safe EL1 vector path.
3. **`VBAR_EL1` read/write trap risk under H-Arx.** A trap on the old-`VBAR_EL1`
   read or new write before vectors exist can hang with no recovery. This is a
   residual safety prerequisite, not something documentation can fix.
4. **Stage-2/S2MPU uncertainty.** Reads of the FDT, framebuffer or GIC, and
   even guarded EL1 register/MMIO accesses, can abort or hang if stage-2/S2MPU
   blocks them. There is no recovery if the CPU stops or an SError occurs.
5. **No guaranteed output path.** Framebuffer base/format/mapping is observed
   only; the probe must refuse to write until the live FDT validates a matching
   `simple-framebuffer`. UART0 is not usable without pin/clock/USI setup, and a
   probe run with an invalid FDT/framebuffer may leave no screen report.
6. **Live FDT/memory-map conflict is unresolved.** A 12 GB high bank
   (`0x280000000`) conflicts with a truncated community DTS snapshot
   (`0x17EC00000`); dynamic reserved-memory nodes and bootloader overrides
   require the live FDT. GIC probing must be skipped if the FDT is invalid.
7. **Timer and GIC visibility is unmeasured.** `CNTFRQ_EL0` may read 0; CNTV or
   CNTVCT may trap/stall under H-Arx; GIC MMIO may be blocked. The MCT fallback
   and EOImode/`GICC_DIR` mapping are not validated on device.

### P1 — correctness fixes applied in this audit

- Expanded the fixed reserved table from 12 to 23 sorted ranges and changed
  ABOX to vendor evidence; added dynamic-rmem and live-FDT caveats.
- Corrected `GICC_DIR`/EOImode wording and GIC-400 SPI/INTID limits and added
  caller-validation notes for INTID helpers.
- Corrected A55/A76 feature wording, crypto-extension uncertainty and the
  `PAC_A55_A76` config value.
- Corrected UART/USI provenance, disabled-by-default UART0 status, USI-size
  provenance and the unverified `0x108C0000` debug guess.
- Reclassified the 26 MHz/`CNTFRQ_EL0` claim as Strongly supported and updated
  timer comments/config/docs.
- Fixed XNU source paths, `SecureDTInit`/identification precision, bootstrap
  page-table sizing, SPI range and XNU/stand-in tables.
- Reworked the EL1 probe plan: CurrentEL-first, local stack/SPSel/DAIF, early
  16-entry vectors, trap logging in RAM, guarded reads, `ISR` after CSSELR,
  bounded CNTVCT reads, strict byte-wise FDT validation, FDT-gated GIC and
  framebuffer access, conditional `GICC_RPR`, and updated decision rules.
- Updated platform tests for real coverage gaps and fixed the stale
  `0x80000000` expectation.
- Added audit links to README/platform docs; preserved M1/M2 progress claims.

### P2 — follow-up before any z3s kernel work

- Resolve live FDT memory map, dynamic reserved-memory nodes, PSCI conduit and
  S2MPU/stage-2 permissions with the probe and a later state-changing stage.
- Measure `CNTFRQ_EL0`, CNTV/CNTP access, `CNTVCT` movement and cache-maintenance
  behavior under H-Arx; choose CNTV or verified MCT fallback.
- Verify `0x10103000` mapping before any `EOImode=1` GIC design; otherwise keep
  EOImode=0.
- Implement real GICv2, timer, PSCI/SMP, cache/DMA, multi-bank pmap, console and
  entry patches only after probe data exists; never reuse M1 Apple stand-ins as
  z3s implementations.
- Decide the z3s security/code-integrity policy and remove/rework Apple
  PPL/TrustCache/AMCC/UAT/SART paths deliberately; do not bypass boot security.
- Verify UART0 pin/clock/USI state and physical debug path, display/GPU access,
  M5 per-core features and 16 GB layout only in later stages.

## 7. Readiness decision

**The data/platform layer is internally consistent after the P1 fixes and is
ready to serve as the constant source for a cautious probe implementation.**
**It is not fully ready for an unconditional or low-risk EL1 probe run.** The
probe remains plan-only, and the P0 items above — especially unknown entry/MMU
state, `VBAR_EL1` trap risk, stage-2/S2MPU blocking, the live FDT conflict and
the lack of a validated output path — can only be resolved on a legitimately
unlocked device. A future probe implementation must follow the corrected plan
and treat a hang or missing `PROBE-DONE` as a failed, non-repeatable attempt
until the cause is understood.

The platform layer is **not ready for z3s kernel bring-up**: there is no z3s
machine config, kernel build, loader/shim, driver, probe payload or device
measurement. M2 remains open; progress stays **2 / 15 = 13%** and the M2
checkboxes/badge are unchanged. The pinned XNU tree, reference tree and M1
reproducible artifacts were not modified.

## 8. Files changed and checks

### 8.1 Files changed in this audit

- `platform/exynos990/z3s/src/z3s_platform.c`: 23-entry sorted reserved table;
  ABOX evidence correction.
- `platform/exynos990/include/platform/exynos990/{soc,gic,timer,uart}.h`:
  GICC_DIR/EOImode, INTID caller limits, timer provenance, UART/USI provenance.
- `platform/exynos990/z3s/{platform.conf,include/platform/z3s.h}`: timer/PAC/
  UART/memory comments, framebuffer/reservation live-FDT caveats.
- `docs/audits/m2-platform-audit.md`: this report.
- `docs/porting/{z3s-el1-probe-plan,exynos990-xnu-audit,
  z3s-pointer-authentication,z3s-platform-design,z3s-boot-architecture}.md`:
  probe corrections, source paths, feature/timer/SPI/stand-in classification
  and bootstrap sizing.
- `docs/hardware/{exynos990,z3s}.md`: evidence mapping, corrected GICC_DIR/SPI,
  A55/A76, timer, UART, reserved table/dynamic rmem and XNU paths.
- `docs/development/build.md`, `docs/architecture/overview.md`, `README.md`,
  `platform/exynos990/README.md`, `platform/exynos990/z3s/README.md`: path and
  audit discoverability updates.
- `tests/test_z3s_platform.sh`: audit-file requirement, duplicate config key
  check, boot-constant/CPU/register-window asserts, bank validation, reserved
  containment, updated/new range checks and compile flags.

No files under `xnu/source/`, `xnu/host/` (stand-ins unchanged) or
`reference/jesvi-ios/` were modified. No probe or driver code was added.

### 8.2 Checks

- `./build.sh test`: **PASS** (exit 0). Output: layout checks passed (reference tree/licenses, legacy paths, root independence, platform profile/hooks, shell syntax, diff whitespace, TODO progress 2/15 = 13%); xnu-config checks passed (tag/lock/defaults, baseline config); z3s-platform checks passed (required files including this audit, target identity/config agreement, no duplicate config keys, verified/incomplete config flags, probe-plan links/heading/"plan only", build hooks, host-compiled platform data/helper harness).
- `git diff --check`: **PASS** (exit 0, no whitespace errors).
- `git status --short -- xnu/source reference/jesvi-ios`: no entries reported; no tool edits were made to those trees. M1 reproducible artifacts were preserved and re-hashed: both `xnu/build/out/xnu-12377.121.6-repro-{a,b}/mach.development.t8101` are 19,759,208 bytes with SHA-256 `5b8d7e9dfd1669f0022bad76ab85e67a9adebed332cf9a238ceb654156878ef7`.
- No on-device, emulator, compile-for-target or probe test was possible in this environment; the audit did not build XNU or run hardware.

Planned command coverage: `./build.sh test` runs the layout checks, XNU config
checks and the z3s platform test (shell checks plus host-compiled C harness);
`git diff --check` checks whitespace. The M1 artifacts and pinned source are not
rebuilt or changed by these checks.
