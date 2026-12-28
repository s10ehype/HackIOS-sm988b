# Exynos 990 / z3s audit of XNU 12377.121.6 and HackIOS stand-ins

Audit date: 2026-12-28. Source: pinned `xnu/source/xnu-12377.121.6/` (commit
`ac9718fb1af618d5ce8678d0dc6e8a58f252216f`, unmodified) and the tracked build
support in `xnu/host/` and `xnu/build/`.

This audit separates **what the M1 host build does** from **what z3s hardware
needs**. A successful host compile or link does not show that any boot, memory,
interrupt, timer, cache or console path works on a phone. M1 builds the Apple
T8101 `arm64e` configuration; it is not a z3s kernel.

## 1. Apple-specific assumptions in ARM64 startup

| Area | XNU 12377.121.6 behavior and path | Conflict with z3s | Required adaptation |
|---|---|---|---|
| Kernel entry ABI | `osfmk/arm64/start.s`: `_start` reaches `start_first_cpu`; `x0` is a physical `boot_args *`. It reads `BA_VIRT_BASE`, `BA_PHYS_BASE`, `BA_MEM_SIZE` and `BA_BOOT_FLAGS` before turning on the MMU, then sets its own stack pointers and calls `arm_init`. | arm64 Linux/bootloader ABI (and `lk3rd`) puts the physical FDT address in `x0`. S-LK/lk3rd cannot pass `boot_args` directly. | A boot shim must build `boot_args` and pass its physical pointer in `x0`, or the entry path must gain a z3s boot protocol. No loader or shim exists yet. |
| Apple-only entry instructions | `start_first_cpu` starts with `msr OSLAR_EL1, xzr` (Apple lock register) and includes Apple tunables/PIO-register setup through `tunables.s`; the M1 stand-in makes the tunable macros empty. | Exynos cores do not implement `OSLAR_EL1`; an EL1 access can trap before any console or exception handler is ready. | Remove or guard Apple-only register writes and add z3s CPU tunables in the z3s kernel patch. |
| `boot_args` contents | `pexpert/pexpert/arm64/boot.h:51-64`: `Revision=2`, `Version=2`, `virtBase`, `physBase`, `memSize`, `topOfKernelData`, `Boot_Video`, `machineType`, `deviceTreeP`, `deviceTreeLength`, `CommandLine`, `bootFlags`, `memSizeActual`. | z3s has four discontiguous RAM banks and firmware holes; its framebuffer, FDT and reserved ranges do not fit Apple's one-window assumption. | Define a z3s loader-to-XNU handoff. At minimum, decide how `physBase`/`memSize` describe multiple banks and keep reserved ranges out of the mapped window. |
| Device tree format | `SecureDTInit` in `pexpert/gen/device_tree.c` does not check an FDT magic and does not parse standard FDT tokens: it only stores base/size (with an overflow panic) and assumes Apple's `DeviceTreeNode` layout. `pexpert/arm/pe_identify_machine.c` looks up `/cpus` nodes with `state = "running"` and frequency properties, and `pe_arm_get_soc_base_phys()` looks for an `arm-io` node; serial selection uses a `serial-device` phandle or boot argument in `pexpert/arm/pe_serial.c`. | S-LK/lk3rd passes a standard Flattened Device Tree (FDT). | Either translate FDT into Apple's format plus `boot_args` in the loader/shim, or add a z3s FDT parser and platform description layer to XNU. Neither exists. |
| Machine configuration | `pexpert/pexpert/arm64/board_config.h` supports only Apple boards and `VMAPPLE`; T8101 includes `<pexpert/arm64/H13.h>` (file `pexpert/pexpert/arm64/H13.h`) and sets `MAX_CPUS 8`, `MAX_CPU_CLUSTERS 2`, `PMAP_CS`/`XNU_MONITOR` unless `CONFIG_SPTM`, `USE_APPLEARMSMP`; `H13.h` adds `HAS_CTRR`, `HAS_IPI`, `CPU_HAS_APPLE_PAC` and `__ARM_16K_PG__`. | z3s has three CPU clusters, four discontiguous RAM banks, 4 KiB pages planned, GIC-400, PSCI and no Apple PAC/CTRR/AMCC. | Add a dedicated z3s machine configuration and platform layer. Do not pass off T8101 as an Exynos build. |
| CPU subtype / pointer authentication | The M1 artifact is Mach-O `arm64e`; Apple board headers set `CPU_HAS_APPLE_PAC` and `HAS_APPLE_PAC` when `__arm64e__` is used. | Cortex-A55/A76 do not implement `FEAT_PAuth`; Mongoose M5 is unconfirmed. Apple `arm64e` PAC is an Apple ABI, not interchangeable with Arm FEAT_PAuth even when the latter exists. | Build z3s as plain `arm64`, not `arm64e`. Remove or rework Apple PAC-dependent code paths. See [z3s-pointer-authentication.md](z3s-pointer-authentication.md). |
| Memory protection | Apple `AMCC`, `CTRR`, `rorgn`, APRR and xPRR permission/protection machinery appears in `pmap.c`, `arm64/ppl/*` and `start.s` includes. M1 replaces withheld parts with stand-ins. | Exynos 990 has no Apple AMCC/CTRR/APRR/xPRR/PPL; hardware memory isolation is H-Arx stage-2 plus S2MPU and TZASC/secure world. | Replace protected-region hooks with normal EL1 stage-1 permissions and respect firmware stage-2/S2MPU rules. Do not map EL2/S2MPU/TEE-reserved memory. |
| SMP and IPIs | T8101 uses `USE_APPLEARMSMP`; XNU has Apple-specific CPU start and IPI paths (`HAS_IPI`, `osfmk/arm64/cpu.c`, `machine_routines.c`). | z3s needs PSCI `CPU_ON`/`CPU_OFF` over the runtime-selected HVC or SMC conduit, MPIDR topology discovery for three clusters, and GICv2 SGI IPIs. | Implement a PSCI CPU start path, secondary trampoline and GICv2 IPI dispatch. `MAX_CPU_CLUSTERS` cannot remain 2. |
| Interrupt controller | The open XNU tree has no GICv2 driver. Its only open GIC path is GICv3 under `VMAPPLE` (`HAS_GIC_V3`, `pexpert/arm/pe_fiq.c`). Apple platforms use a virtual FIQ path. | z3s has memory-mapped GIC-400/GICv2: GICD/GICC/GICH/GICV, PPI 9 maintenance, timer PPIs, SPIs 0–477 in use (GIC-400 supports up to SPI 479; INTID 32–511). There is no GICv3 system-register interface or ITS. | Write a GICv2 driver and hook it into XNU interrupt dispatch. Do not assume FIQ routing or GICv3 registers. No code exists. |
| Timers | XNU uses the EL1 virtual timer and its virtual FIQ/timer interrupt path. T8101 timer setup is Apple-specific. | z3s timer is 26 MHz (strongly supported by mainline DT/lk3rd, not measured), PPI 11 (INTID 27). Mainline DT says the stock bootloader leaves `CNTFRQ_EL0` unset; the probe must read it. H-Arx may trap or emulate timer registers. MCT exists as a fallback. | Validate EL2 timer state, program CNTV at 26 MHz through the GICv2 IRQ path, and have an MCT fallback plan. No timer code exists. |
| Serial console | `pexpert/arm/pe_serial.c` supports only `uart-1,samsung`, `aapl,dock-channels` and `arm,pl011`. | z3s UART0 at `0x1054_0000` is a Samsung S3C-style UART behind USI v2 (115200 8N1, 256-byte FIFO; downstream node disabled by default, pin/clock/USI routing unverified). The bootloader-lit framebuffer is another early-console option. | Add an Exynos UART/USI or framebuffer console. No console code exists. |
| Physical memory | `start.s` builds bootstrap block mappings for the single `physBase`..`physBase+memSize` window from `boot_args`. `arm_vm_init.c` and `pmap_bootstrap` carry Apple pmap, PPL, xPRR, SART, UAT, DART and SPTM dependencies. | Four RAM banks with gaps and protected holes: treating the full span as normal RAM would map EL2/S2MPU/TEE/CP/framebuffer regions. T8101 forces 16 KiB pages; z3s plans 4 KiB/39-bit VA/40-bit PA. | Rework arm64 boot memory setup for multiple banks and reservations, select the 4 KiB/39-bit geometry and remove Apple-only protection assumptions. No code exists. |
| Cache maintenance | XNU carries compile-time cache-line assumptions and Apple-specific cache hooks; M1 replaces `CleanPoC_DcacheRegion_Force_*` and `disable/enable_dc_mva_ops` with zero-return stubs. | Exynos 990 mixes 64 B lines (A55/A76 L1, all L2/L3, M5 L1D) with 128 B M5 L1I lines. Cache geometry and coherency must come from `CTR_EL0`/`CLIDR_EL1` and runtime validation. | Implement a runtime cache module and DMA maintenance path. The M1 stubs are not a cache implementation. |
| Code signing / trust | Apple PPL, CoreEntitlements, TrustCache, AMFI/code-signing and SPTM/DART/UAT paths are woven into open-source pmap and security code. M1 uses compile-only headers and stubs. | z3s uses Secure Boot/KVB/AVB at the bootloader and TEEGRIS in the secure world; there is no Apple PPL/TrustCache/SPTM. H-Arx/S2MPU services are vendor-specific. | Make an explicit z3s security policy. Do not equate Apple code-signing stubs or Apple trust-cache headers with working z3s security. |

## 2. Required machine-dependent interfaces and existing abstractions

XNU already separates much board-specific code behind `pexpert` and machine
hooks. These are useful seams, but the current implementations are Apple-only.

| Interface | Existing XNU location | z3s requirement | Status |
|---|---|---|---|
| Platform identification and early init | `pexpert/arm/pe_init.c`, `pexpert/arm/pe_identify_machine.c`, `pexpert/pexpert/arm64/board_config.h`, `PE_init_platform` | New z3s machine config; identify SoC/board from validated DT or platform info; initialize z3s early state. | Not implemented. |
| Boot info and hardware description | `boot_args` (`pexpert/pexpert/arm64/boot.h`), `SecureDTInit`, `pexpert/gen/device_tree.c` | FDT parsing or FDT-to-Apple-DT translation; boot arguments that describe multiple RAM banks and reserved ranges. | Not implemented; boot protocol gap. |
| CPU initialization and topology | `osfmk/arm/arm_init.c`, `osfmk/arm64/cpu.c`, `ml_parse_cpu_topology` | Read MPIDR/MIDR on the boot core; map A55/A76/M5 clusters; handle the downstream `0x100/0x101` versus mainline `reg 6/7` MPIDR discrepancy from live data. | Not implemented. |
| SMP / IPI | Apple `USE_APPLEARMSMP` and IPI paths in `osfmk/arm64/cpu.c`, `osfmk/arm64/machine_routines.c` | PSCI `CPU_ON` over the runtime conduit; physical entry trampoline; GICv2 SGI IPIs; CPU hotplug/off policy. | Not implemented. |
| Interrupt controller | `pexpert/arm/pe_fiq.c`, VMAPPLE GICv3 path | GICv2 distributor/CPU-interface init, SPI target masks, PPI/SGI per-CPU routing, ack/EOI, priority mask and timer maintenance. | Not implemented; no GICv2 driver exists. |
| Timer / clock | arm64 timer and virtual FIQ path | CNTV at 26 MHz on PPI 11 (INTID 27), timescale and rollover handling; MCT fallback at `0x1004_0000` on SPIs 466/470–477 if needed. | Not implemented. |
| Memory management | `osfmk/arm64/arm_vm_init.c`, `osfmk/arm/pmap/pmap.c`, `pmap_bootstrap`, `osfmk/arm64/proc_reg.h` | 4 KiB granule, 39-bit VA, 40-bit IPS, multi-bank physical memory with holes, stage-1 permissions, device `nGnRnE`, cacheable normal memory, TLB maintenance. | Geometry partially available in XNU; z3s memory layer not implemented. |
| Cache | arm64 cache code and Apple KDK hooks (`CleanPoC_DcacheRegion_Force_*`, `disable/enable_dc_mva_ops`) | Runtime `CTR_EL0`/`CLIDR_EL1` discovery; clean/invalidate by MVA; I-cache maintenance after code writes; verify H-Arx traps and DMA coherency. | Not implemented; M1 stubs are non-functional. |
| Early console | `pexpert/arm/pe_serial.c` | Exynos UART0/USI polling or framebuffer console using the reserved framebuffer at `0xF100_0000`. | Not implemented. |
| Boot integration | `loader/` is a placeholder; legacy `reference/jesvi-ios/xnuloader/` exists for research | z3s boot shim or loader that respects boot security and builds the XNU handoff. | Not implemented. |
| Security policy | Apple PPL, AMFI, CoreEntitlements, TrustCache, SPTM, DART, SART, UAT paths | Explicit z3s policy for code integrity, trust, memory isolation under H-Arx/S2MPU, and what writes are allowed to firmware-owned memory. | Not designed or implemented beyond documentation. |

**Reuse versus replacement:** reuse XNU's stage separation (`start.s` →
`arm_init` → PE/platform → VM → scheduler/threads), its generic scheduler,
IPC, BSD and IOKit layers where they do not depend on missing Apple hardware.
Replace T8101 board configuration, boot format glue, GIC, timer, SMP, cache,
pmap protection and console paths. Keep changes as tracked patches in
`xnu/patches/` applied by a future z3s build profile so the pinned upstream
tree and the M1 baseline remain reproducible.

## 3. Memory-management interfaces in detail

- `osfmk/arm64/start.s` reserves a fixed bootstrap table (`BOOTSTRAP_TABLE_SIZE`:
  8 pages in the non-SPTM build, 34 with SPTM) and maps the `boot_args` physical
  window with L2 block entries for V=P and KVA. The comment describes the
  common four-page case (one L1 and one L2 page per map), but the worst-case
  2 GB/4 KiB mapping needs up to 8 pages for V=P and KVA; `arm_vm_init.c` checks
  `pages_used` against the table size. On z3s, the window must not span EL2
  code, the S2MPU table, the EL3 monitor reservation, TEEGRIS secure DRAM,
  modem windows, other tracked reservations or the framebuffer unless those
  pages are deliberately mapped as reserved/device memory.
- `boot_args` gives one `physBase`, `memSize` and `topOfKernelData`. There is
  no field for a bank list or arbitrary reserved ranges. A z3s boot shim can
  restrict the initial kernel window to one verified contiguous usable range
  for first light, but a full 12 GB port needs an extended memory description
  and changes in `arm_vm_init`/`pmap_bootstrap`.
- `osfmk/arm64/proc_reg.h` already contains a 4 KiB/39-bit boot geometry
  (`T0SZ_BOOT 25` with a full page L1) and defaults `TCR_IPS_VALUE` to 40 bits
  unless a 42-bit PA option is set. This is a start, not a complete 4 KiB pmap:
  T8101 selects 16 KiB pages and Apple pmap layout/protection code by default.
- Apple-specific pmap pieces that must not reach a z3s kernel as functional
  code: PPL/PPL-CS, xPRR/APRR permission encoding, AMCC/CTRR/rorgn protected
  regions, SART, UAT, DART, SPTM export stubs, and Apple AMCC/CTRR/SPTM
  lockdown paths. Some are open-source conditionals; some are withheld and
  replaced by M1 stand-ins. Both categories need a deliberate z3s decision.
- Required pmap work: register usable banks, exclude reservations, build
  bootstrap mappings for the 4 KiB/39-bit layout, define MAIR attributes
  (normal WBWA and device nGnRnE), set up TCR/TTBR/SCTLR, handle ASIDs and
  TLB broadcast, and later support user address spaces and IOMMU/SMMU mappings
  for UFS/PCIe/display/GPU. None of this is implemented for z3s.

## 4. Interrupt, timer and platform-initialization dependencies

The minimum dependency order for a future z3s kernel is:

1. entry with MMU/D-cache off and interrupts masked; validate EL, MIDR/MPIDR,
   live FDT and memory reservations;
2. early boot arguments and a safe contiguous mapping;
3. GICv2 distributor/CPU-interface discovery and PPI setup for the boot core;
4. 26 MHz architected timer access verified under H-Arx (or MCT fallback);
5. early console (framebuffer or UART0/USI) and exception vectors;
6. pmap/VM initialization for usable banks and 4 KiB/39-bit geometry;
7. platform/PE initialization and scheduler startup;
8. PSCI CPU_ON, SGI IPIs and per-CPU GIC/timer setup for secondary cores;
9. storage, userspace and the rest of the peripheral stack.

Current state: steps 1–3 exist only as platform constants and documentation.
The M1 kernel's interrupts and timers target Apple hardware. `pe_fiq.c` is
GICv3-only where open, and Apple's FIQ path is not a GICv2 IRQ driver.

## 5. Pointer-authentication and security dependencies

The full analysis is in
[z3s-pointer-authentication.md](z3s-pointer-authentication.md). In summary:

- Cortex-A55/A76 have no `FEAT_PAuth`; both implement Armv8.3 `LDAPR`/RCpc,
  and A76 also has selected Armv8.4 dot-product and Armv8.5 SSBS.
- Mongoose M5 PAuth capability is unconfirmed.
- Samsung ATF is reported as v1.5, predating upstream Arm PAuth support.
- Apple `arm64e`, PPL, APRR, CTRR and AMCC are absent. Apple PAC key handling
  and signing ABI cannot be reused as if they were standard Arm PAuth.
- A z3s kernel must be plain `arm64` until hardware is probed and a real Arm
  PAuth design exists. iOS userspace `arm64e` support remains a later blocker.

## 6. Build-only stand-ins audit

Every stand-in currently in the M1 build is listed below. Detailed counts and
build-log evidence are in
[docs/development/build.md](../development/build.md#build-only-stand-ins-and-export-stubs-audit).

| Component | Current implementation | Exynos requirement | Status |
|---|---|---|---|
| `xnu/host/standins/amcc_rorgn_common.c` | Compiled into kernel: `rorgn_begin`/`rorgn_end` are 0; stash/lockdown/validate functions are no-ops; `rorgn_contains` returns a default value. No CTRR/AMCC region protection. | No Apple AMCC/CTRR exists on Exynos 990. z3s needs normal stage-1 permissions and respect for EL2/S2MPU memory rules. | Build-only stand-in. Must not be used as z3s protection code. |
| `xnu/host/standins/amcc_rorgn_ppl.c` | Compiled into kernel: 5 zero/NULL PPL/code-signing data symbols, 25 `PPL_STUB` functions returning 0, 3 asm entry points (`_aprr_ppl_enter`, `_return_to_ppl`, `ppl_return_to_kernel_mode`). | No Apple PPL or APRR on z3s. PPL and code-signing paths must be removed, disabled or replaced with a z3s design. | Build-only; silently no-ops. Must be replaced or reworked. |
| `xnu/host/standins/amcc_rorgn_ppl_amcc.c` | Compiled into kernel: 11 `KDK_STUB` functions returning 0 (cache-force, entitlement, DC-MVA enable/disable, UPP, production fuse, monitor enable, preemption, stage-2 and IOMMU hooks), 2 LLVM PGO stubs, a functional `ntohl`, and 48 zero-return export stubs. | No Apple KDK, monitor, fuse, DC-MVA hook set or IOMMU hardware. H-Arx owns EL2/stage-2; cache maintenance must be real. | Build-only; stubs hide missing hardware paths. Must be replaced. |
| `xnu/host/standins/amcc_rorgn_pv_ctrr.c` | Empty file to satisfy the build list. | No Apple PV CTRR on z3s. | Build-only; not applicable to z3s. |
| `xnu/host/extheaders/arm64/ppl/uat.h` | Compile-only xPRR permission enum and helpers, PPL prototypes, CS state externs and handler indices; automatically included in arm64 kernel units by `xnu_clang_compat.h`. Values are stand-ins, not validated Apple ABI. | No xPRR/APRR/UAT; use normal EL1 page permissions and keep UAT out of z3s pmap paths. | Build-only; wrong ABI for z3s. Replace or remove. |
| `xnu/host/extheaders/arm64/ppl/sart.h` | Inline empty `sart_bootstrap()`; no SART init. | No Apple SART. IOMMU/SMMU protection for z3s peripherals is a separate future design. | Build-only; replace or remove. |
| `xnu/host/extheaders/arm64/tunables/tunables.s` | `APPLY_TUNABLES` and `SET_PIO_ONLY_REGISTERS` are empty macros; no early MIDR/errata setup. | Need z3s CPU errata/tunable setup derived from runtime MIDR/ID registers for A55, A76 and M5; Samsung downstream/Linux errata tables are leads only. | Build-only; target tunables not implemented. |
| `xnu/host/extheaders/CoreEntitlements/V2/{API,Kernel}.h` | Opaque `CEContext_t` (`uint64_t[16]`) and stand-in API/type layouts. | No Apple CoreEntitlements runtime on z3s. Security/entitlement policy must be defined separately. | Compile-only; not z3s runtime. |
| `xnu/host/extheaders/TrustCache/*` | Compile-time trust-cache declarations, inline helpers and a config table; no out-of-line implementation. | Apple trust cache is not a z3s boot or runtime mechanism. | Compile-only; must not be presented as z3s code signing. |
| `xnu/host/extheaders/CodeSignature/Entitlements.h` | Four entitlement string constants used by browser-engine gating. | Apple entitlement model does not map directly to z3s. | Compile-time only; verify if used. |
| `xnu/host/extheaders/DriverKit/IOUserServer.h` | Includes the SDK header, then `#undef IOUserServer_Methods` and redefines the entire method macro to add `IOUserServer::Panic`. | Must match real iig/SDK output; unrelated to Exynos hardware. Full redefinition can drift from the SDK's other methods. | Build-only; replace with matching headers or real iig output. |
| `xnu/host/iig-headers/TestDextRematch.h` | Hand-written method-table macros for the test-only `TestDextRematch` class. | Test class only; no z3s hardware dependency. | Build-only; disable or replace with real iig output. |
| `xnu/host/iig-impl/OSObject.iig.cpp`, `gen-iig-stubs.py`, empty `.iig.cpp` fallbacks, `wrappers/iig` | Generates/compiles: 9 DriverKit metaclass definitions, 21 asm forwarders to open-source `*_Impl` methods, 51 RPC/dispatch stubs returning `kIOReturnUnsupported`, 123 export stubs, and 6 zero-valued data stand-ins. Replaces Apple's private `iig` output. | A real z3s kernel only needs functional implementations for paths it uses; DriverKit RPC, IOExtensiblePaniclog and UAT methods here are not functional. | Build-only; can conceal missing iig-generated methods. |
| 48 export stubs in `amcc_rorgn_ppl_amcc.c` (`PMAP`/`IOMMU`, `sptm_gen3dart_*`, `t6000dart_*`, `t8020dart_*`, `t8110dart_*`, `sart_get_desc`, `uat_get_desc`) | Real zero-return function symbols in the kernel image for 19 PMAP/IOMMU/NVMe exports, 19 SPTM gen3 DART exports, 8 DART exports, SART and UAT descriptors. They satisfy export checks only. | Apple DART/SART/SPTM/UAT hardware does not exist on z3s. Any future IOMMU/SMMU work needs its own z3s implementation; these symbols are not IOMMU support. | Build-only; non-functional export stubs. Replace or rework. |
| `xnu/host/wrappers/xnu-clang` (+ `xnu-clang++` symlink) | Maps flags, always adds `-w` and `+predres`, strips `-Werror`/`-Weverything`/sanitizer checks, maps `apple-a14` to `apple-a13`, uses VFS overlays to rewrite `{}`/`static_assert`/`#error "XPRR configuration error"`/`sb`/system-register tokens, and adds path-prefix maps for reproducibility. | z3s needs a compiler setup with warnings enabled and without rewriting withheld PPL code. Clang 11's `+predres` is a T8101 workaround, not an Exynos feature. | Build-only tooling that changes kernel inputs and suppresses diagnostics. |
| `xnu/host/wrappers/xnu-migcc` | Sets `HACKIOS_SKIP_COMPAT=1` and invokes `xnu-clang` so mig preprocessing omits the compile-only compatibility headers. | mig must preprocess against matching real headers for a real build. | Build tooling only. |
| `xnu/host/hostinc/xnu_clang_compat.h` | Force-included into every XNU translation unit: conservative `xnu_type_signature` (`"12"`), `__ARM_ARCH_8_2__`, drops the 4th `__ptrauth` argument, emulates `clzg`/`ctzg`, folds `static_if` to compile-time keys, emulates Apple popcount, and force-includes `<arm64/ppl/uat.h>` on arm64. | z3s is plain arm64; there should be no Apple `__ptrauth` emulation, no forced UAT header, real `static_if` semantics and real type signatures. | Build-only; directly changes kernel code compilation. Must be removed for a real z3s build. |
| Other `xnu/host/hostinc/*` headers (`byte_order.h`, `copyfile.h`, `hostcompat.h`, `libc.h`, `mach-o/*`, `mach/*`), `av-extend.py` | Linux host-tool compatibility headers and AvailabilityVersions extension for tools such as `kextsymboltool`, `ld64` helpers and mig. These headers are not force-included into kernel code. | Host build tooling only; no z3s runtime interface. | Build tooling only. |
| `xnu/host/wrappers/{xcrun,iig,codesign,install,plutil,sw_vers}` | Replaces missing macOS tools: `codesign`/`plutil` are no-ops, `sw_vers` reports 13.4, `install` drops `-S`, `iig` feeds the stub implementation. | Real device boot needs legitimate signing and packaging tools; this project does not bypass Secure Boot/AVB and does not sign a z3s kernel yet. | Build tooling only; no-op signing is not acceptable for a device. |
| `xnu/host/linux/kextsym_lseek.c` (loaded with `LD_PRELOAD`) | Returns the requested offset when Linux `lseek(/dev/null, offset)` returns 0, so `kextsymboltool` behaves like Darwin. Applies broadly to any descriptor returning 0 for a nonzero seek. | No z3s runtime requirement; not used on Darwin. | Build tooling only. Keep for Linux baseline, do not treat as device support. |
| `xnu/build/build.sh` config overlay (`nos_arm_asm nos_arm_pmap`), shadow `SOURCE_DIR` at `$XNU_SRC/BUILD/source-overlay`, AMCC/CTRR stand-in copies | Enables upstream arm64 asm/pmap options and swaps in tracked AMCC/CTRR stand-ins without editing the clean XNU tree. Stable overlay path keeps M1 hashes reproducible. | The z3s build needs its own machine config and real replacements, not an overlay that hides Apple-withheld files. Keep M1 path separate so its reproducibility is preserved. | Build-only baseline; masks a configuration mismatch if reused for z3s. |
| M1 artifacts under `xnu/build/out/` | Reproducible T8101 `arm64e` kernel, 19,759,208 bytes, SHA-256 `5b8d7e9dfd1669f0022bad76ab85e67a9adebed332cf9a238ceb654156878ef7` for `-repro-a/-repro-b`. | Not a z3s kernel, not a z3s machine config and not boot-tested. | Preserved M1 baseline only. |
| XNU z3s kernel patches | None. `xnu/patches/README.md` states no patches exist. | Machine config, boot handoff, GICv2, timer, PSCI/SMP, cache, console, multi-bank memory/pmap and security rework are all still required. | Not implemented. |

### z3s disposition for each stand-in

Each stand-in is classified with the five requested categories. "Required for
compilation only" refers to the M1 host build; none of those items is a z3s
runtime implementation, and no fake replacement was added.

| Stand-in / group | Classification | Reason and z3s action |
|---|---|---|
| `xnu/host/standins/amcc_rorgn_common.c` | Requires a generic ARM64 replacement | Exynos has no Apple AMCC/CTRR, but real stage-1 permission and reservation protection is required. Exynos cache/memory-attribute details are follow-up work. |
| `xnu/host/standins/amcc_rorgn_ppl.c` | Not yet relevant | Apple PPL and code-signing are absent; remove/rework PPL call paths under a future z3s security policy, before probe or early bring-up. |
| `xnu/host/standins/amcc_rorgn_ppl_amcc.c` | Requires a generic ARM64 replacement | Real cache/DC-MVA maintenance, stage-2 reservation and IOMMU hooks are needed; Exynos cache and S2MPU specifics are follow-up. The 48 export stubs in this file are separately classified as removable. |
| `xnu/host/standins/amcc_rorgn_pv_ctrr.c` | Can be removed | No PV CTRR on z3s; remove after its build/call paths are disabled. |
| `xnu/host/extheaders/arm64/ppl/uat.h` | Can be removed | No Apple UAT/xPRR/APRR; remove after PPL/UAT pmap call paths are disabled. |
| `xnu/host/extheaders/arm64/ppl/sart.h` | Can be removed | No Apple SART; remove after SART call paths are disabled. |
| `xnu/host/extheaders/arm64/tunables/tunables.s` | Requires an Exynos-specific implementation | Needs runtime MIDR/errata tunables for A55/A76/M5; downstream/Linux errata tables are leads only, not proof for XNU. |
| `xnu/host/extheaders/CoreEntitlements/V2/{API,Kernel}.h` | Required for compilation only | M1 Apple code-signing compile dependency; not a z3s runtime mechanism. |
| `xnu/host/extheaders/TrustCache/*` | Required for compilation only | Apple trust-cache compile helpers; must not be presented as z3s code signing. |
| `xnu/host/extheaders/CodeSignature/Entitlements.h` | Required for compilation only | Entitlement string constants for M1 compile; Apple entitlement model does not map to z3s. |
| `xnu/host/extheaders/DriverKit/IOUserServer.h` | Required for compilation only | M1 SDK/iig header workaround; unrelated to Exynos hardware. |
| `xnu/host/iig-headers/TestDextRematch.h` | Required for compilation only | M1 test-class method-table stand-in; disable/replace for a device build. |
| `xnu/host/iig-impl/OSObject.iig.cpp`, `gen-iig-stubs.py`, empty `.iig.cpp` fallbacks and `wrappers/iig` | Required for compilation only | Replaces Apple's private iig output for the M1 link; can conceal missing DriverKit/RPC/UAT methods and is not runtime support. |
| 48 export stubs in `amcc_rorgn_ppl_amcc.c` | Can be removed | Remove with the Apple PMAP/IOMMU/SPTM/DART/SART/UAT export decisions; they are not z3s IOMMU or hardware support. |
| `xnu/host/wrappers/xnu-clang` and `xnu-clang++` | Required for compilation only | M1 compiler wrapper that rewrites flags/withheld code; a real z3s build needs a proper compiler setup with warnings enabled. |
| `xnu/host/wrappers/xnu-migcc` | Required for compilation only | M1 mig preprocessing workaround; use matching real headers for a device build. |
| `xnu/host/hostinc/xnu_clang_compat.h` | Required for compilation only | Force-included M1 compatibility macros (PAC/UAT/`static_if` emulation); must be removed for a real z3s build. |
| Other `xnu/host/hostinc/*` headers and `xnu/host/av-extend.py` | Required for compilation only | Host-tool compatibility and AvailabilityVersions extension; not force-included into kernel code and not z3s runtime. |
| `xnu/host/wrappers/{xcrun,iig,codesign,install,plutil,sw_vers}` | Required for compilation only | Missing-macOS tool replacement for the M1 host; no-op signing is not acceptable for a device image. |
| `xnu/host/linux/kextsym_lseek.c` | Required for compilation only | Linux `kextsymboltool` workaround; not used on Darwin and not device support. |
| `xnu/build/build.sh` config overlay and shadow `SOURCE_DIR` | Required for compilation only | Enables and stubs the M1 Apple path; keep for M1 reproducibility and use a separate real z3s configuration. |
| M1 artifacts under `xnu/build/out/` | Not yet relevant | Build-only T8101 baseline, not a z3s kernel and not boot-tested. |
| XNU z3s kernel patches (none) | Not yet relevant | Required later for machine config, handoff, GICv2, timer, PSCI/SMP, cache, console and multi-bank pmap; nothing exists yet. |

No stand-in is a z3s runtime implementation. The only Exynos-specific
replacement required immediately by this set is real CPU tunable/errata code;
the AMCC/CTRR stand-ins need generic ARM64 replacements, while the rest are
compilation-only M1 support, removable Apple paths or not yet relevant. The
standalone EL1 probe must not link or rely on any of them.

**Bottom line:** every hardware-adjacent stand-in is build-only. None proves
runtime behavior. M2 keeps the M1 build intact and adds only verified platform
data and host tests; it does not produce a z3s kernel.
