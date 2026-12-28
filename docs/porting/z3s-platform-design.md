# z3s platform architecture (design and M2 initial layer)

Design date: 2026-12-28. Target: Galaxy S20 Ultra 5G, SM-G988B (`z3s`), Samsung
Exynos 990, XNU 12377.121.6. See the [hardware reference](../hardware/exynos990.md),
[XNU audit](exynos990-xnu-audit.md) and
[M2 platform audit](../audits/m2-platform-audit.md) for the evidence behind each
value and the audited corrections.

## Goals and boundaries

- Keep generic Exynos 990 SoC definitions separate from SM-G988B board data.
- Keep platform data outside the pinned XNU tree. XNU integration must be a
  small, reviewable set of tracked patches, not a second fork.
- Use only verified/source-backed data for constants. Mark incomplete hardware
  plainly; do not add fake drivers to make builds or tests look complete.
- Preserve the M1 upstream build and its reproducible artifacts. No z3s XNU
  machine config or kernel build exists in M2.

## Layer split

| Layer | Path | Owns | Must not own |
|---|---|---|---|
| Generic Exynos 990 | `platform/exynos990/` | SoC identity, 8-core tri-cluster topology, GIC-400/GICv2 bases and register offsets, architected timer/MCT constants, Exynos UART/USI constants, pure cluster/INTID helpers | Board RAM banks, framebuffer address, S-LK load addresses, SM-G988B profile values |
| z3s board | `platform/exynos990/z3s/` | SM-G988B identity, 12 GB RAM banks, reserved-memory descriptors, boot-image constants, framebuffer geometry, platform configuration, evidence labels, reservation-table range helper | Generic Exynos register definitions, driver code, XNU headers |
| XNU integration (future) | `xnu/patches/` + future z3s config | Machine config, boot handoff, PE/platform hooks, GICv2, timer, PSCI/SMP, cache, console, multi-bank pmap | Board data duplicated in XNU; changes to the M1 baseline path |
| Boot shim/loader (future) | `loader/` | FDT validation/translation, boot_args construction, reservation-aware load, cache clean, XNU entry | Security bypasses, firmware modification, EL2/TEE memory writes |

### Current platform directory layout

```text
platform/exynos990/
├── README.md
├── include/platform/exynos990/
│   ├── soc.h          # SoC/CPU identity, GIC/SoC block bases, INTID helpers
│   ├── gic.h          # GICv2 register offsets and per-INTID offset helpers
│   ├── timer.h        # 26 MHz architected timer PPIs, MCT SPIs
│   └── uart.h         # UART0/USI constants, S3C/Exynos register offsets
├── src/
│   └── exynos990_platform.c   # CPU cluster/name lookup helpers
└── z3s/
    ├── README.md
    ├── device.conf    # Existing board profile (preserved facts)
    ├── platform.conf  # Verified/observed configuration + incomplete status
    ├── include/platform/
    │   ├── z3s.h      # Identity, RAM/reserved descriptors, framebuffer, reservation helper
    │   └── z3s_boot.h # Observed Samsung S-LK boot-image constants
    └── src/
        └── z3s_platform.c     # Read-only memory tables and reservation-table range helper
```

The headers contain no MMIO reads or writes. The two C files contain only
read-only tables and pure functions. Host tests compile them with the system C
compiler and check values, lookups and config consistency.

## Component design and status

| Component | Design | M2 state | Required before a z3s kernel |
|---|---|---|---|
| Platform identification | Match `samsung,z3s` / `samsung,exynos990` from validated boot info, not only a string. Use `MIDR_EL1`/`MPIDR_EL1` and live FDT checks at runtime. | Constant strings in `z3s.h` and config. No runtime matcher or FDT parser. | Runtime platform identify hook in XNU/loader; board revision/DT validation. |
| Hardware description | Boot shim validates live FDT (memory, reserved-memory, CPUs, PSCI, GIC, timer, UART), then produces `boot_args` + Apple-format DT or a new z3s platform description. | Read-only C descriptors and evidence labels for memory/framebuffer/boot ABI. No DT parser or translator. | Boot shim or XNU FDT layer; decide boot protocol (see boot architecture doc). |
| CPU initialization | Discover cluster/core from MPIDR; read MIDR/ID registers on each core; do not hard-code boot CPU 0. | Generic 8-core/3-cluster table and `exynos990_cpu_cluster()` helper; boot CPU unknown. | Runtime CPU identify, MIDR/ID capture, errata/tunable setup, boot-core handling. |
| Memory initialization | Use four RAM banks with holes; keep EL2/S2MPU/EL3/TEE/CP/display/ABOX/DSS/seclog and other live-FDT reservations out of normal mappings; 4 KiB granule, 39-bit VA, 40-bit IPS candidate. | 12 GB (observed) bank table, 23 tracked fixed reservation ranges and reservation-table range helper; dynamic FDT `size`/`alloc-ranges` nodes are not resolved. No page tables or allocator. | Multi-bank boot memory description, live-FDT reserved-memory exclusion, 4 KiB pmap bootstrap, runtime memory-map validation. |
| Interrupt controller | GIC-400 GICv2: init GICD/GICC for boot CPU, route PPI/SGI per CPU, use target masks for SPIs, ack/EOI, send SGIs for IPIs. | GIC base addresses, register offsets and INTID helpers only. | GICv2 driver, XNU IRQ dispatch integration, GIC maintenance handling, SPI/PPI policy per device. |
| Timer subsystem | EL1 virtual timer CNTV at 26 MHz, PPI 11 (INTID 27); fallback MCT plan if H-Arx traps CNTV. | Timer PPI/SPI constants and MCT base. No programming or IRQ handler. | Verify H-Arx timer state; implement clockevent/clock source, PPI route and MCT fallback if needed. |
| SMP support | PSCI `CPU_ON` with the conduit/version read from live FDT; GICv2 SGI IPIs; MPIDR-based topology for 3 clusters. | CPU topology constants; PSCI status recorded as "verify from FDT". | PSCI driver, secondary trampoline, IPI dispatch, per-CPU GIC/timer startup, 3-cluster XNU config. |
| Early console | First preference: bootloader-lit framebuffer at `0xF100_0000` if it remains mapped; second: UART0/USI polling at `0x1054_0000`. | Framebuffer/UART constants and USI offsets only. | Framebuffer or UART polling driver, reservation mapping, XNU console hook. |
| Boot integration | Loader/shim enters XNU with its documented entry state, `boot_args` and a safe memory window; respect boot security. | Boot constants and architecture document only; no loader changes. | Boot shim/loader implementation and end-to-end handoff test on unlocked hardware. |
| Platform configuration | `platform.conf` records verified facts and incomplete status; `device.conf` preserves the existing target profile. | Present and validated by `tests/test_z3s_platform.sh`. | Generated XNU machine config only after kernel support exists. |

## XNU integration design (future, not implemented)

### Build-time integration

1. Leave the pinned XNU source untouched and keep the M1 T8101 configuration
   intact. Add a separate z3s config (for example `xnu/configs/z3s.conf`) only
   when the patches can actually select a z3s machine configuration.
2. Add patches under `xnu/patches/` in small groups:
   - z3s machine/board config (`MAX_CPUS 8`, `MAX_CPU_CLUSTERS 3`, 4 KiB pages,
     39-bit VA, 40-bit IPS, plain `arm64`, no T8101 PAC/CTRR/AMCC);
   - boot handoff (`boot_args` memory description and/or FDT parsing);
   - platform identification and `pexpert` hooks;
   - GICv2 and interrupt dispatch;
   - architected timer and early console;
   - multi-bank pmap and reservation handling;
   - PSCI/SMP; then storage/peripherals.
3. Apply patches in a shadow build tree the same way the M1 overlay works, but
   with real changes and warnings enabled. Do not reuse M1's withheld-source
   stand-ins for a z3s build.
4. Add a `MACHINE_CONFIG` name only when XNU's makefiles accept it and the
   resulting artifact is built from z3s config. Until then `platform.conf`
   keeps `XNU_MACHINE_SUPPORT=incomplete` and `XNU_BUILD_STATUS=not buildable
   for z3s yet`.

### Runtime layering inside XNU

| Stage | Hook/design | z3s responsibility |
|---|---|---|
| Entry | `_start` → `start_first_cpu` (patched or fed by shim) | Accept z3s boot info or `boot_args`; no Apple DT assumptions; CPU starts with MMU off and interrupts masked. |
| Early PE/platform | `PE_init_platform` / pexpert platform hooks | Identify z3s, set up early console, discover memory/CPU/GIC via validated info, avoid Apple hardware paths. |
| VM init | `arm_vm_init`, pmap bootstrap | Install 4 KiB/39-bit stage-1 tables for usable banks; reserve holes; device mappings; no PPL/AMCC/CTRR/SPTM. |
| Interrupt/timer | XNU machine interrupt and timer interfaces | GICv2 + CNTV at 26 MHz; route PPI 11 to the XNU timer handler; SGI IPIs; MCT fallback only if verified. |
| SMP | XNU CPU start/IPI hooks | PSCI `CPU_ON`, secondary entry, per-CPU GIC/timer/topology init with three clusters. |
| Scheduler/BSD/IOKit | Generic XNU layers | Reuse where independent of Apple hardware; keep security/code-signing policy explicit. |

### Why this limits upstream modifications

XNU already separates startup, PE/platform, VM and machine routines. The z3s
port should add a narrow platform implementation and patch Apple-specific
conditionals instead of editing generic scheduler, IPC or BSD code. Board
constants stay in `platform/exynos990/z3s/`, shared SoC rules stay in
`platform/exynos990/`, and only the glue needed to call them goes into tracked
XNU patches. Any generic XNU changes must be justified by the audit and kept
small enough to reapply to pinned 12377.121.6.

## Build-system integration added in M2

- `tests/test_z3s_platform.sh` sources `device.conf` and `platform.conf`,
  checks identity/values/incomplete flags, compiles the platform C files and a
  generated C test with `-std=c11 -Wall -Wextra -Werror -pedantic`, and runs it.
- `Makefile` and `build.sh` add a `platform-check` command and include the test
  in `check`/`test`. These commands do not invoke XNU, modify the M1 build, or
  require a phone.
- No z3s kernel target, image, signing step or flash step is added. The host
  platform test passing means only that the data and helpers match their
  documented invariants.

## Design decisions and open questions

- **4 KiB / 39-bit VA / 40-bit IPS** is the working memory plan because A55/A76
  are confirmed 40-bit PA and Samsung uses 4 KiB/39-bit. M5's exact limits must
  be checked before the first runtime memory setup. T8101's 16 KiB granule is
  not assumed.
- **No Apple PAC/arm64e** for z3s. Use plain arm64 and handle Arm PAuth only
  if/when hardware support is confirmed.
- **Boot protocol:** a shim that produces `boot_args` + Apple-format DT keeps
  XNU core changes smaller; a native z3s FDT platform layer is architecturally
  cleaner long-term. Choose after a minimal EL1 probe confirms H-Arx timer,
  cache, interrupts and memory access. Do not build either before that probe.
  The planned read-only first step is in
  [z3s-el1-probe-plan.md](z3s-el1-probe-plan.md).
- **Security policy:** decide how a z3s kernel handles code integrity and trust
  without Apple PPL/AMCC/TrustCache. Bootloader AVB/KVB is not bypassed, and
  protected firmware memory is never mapped or modified.

## M2 completion meaning

M2's research, audit, platform structure, configuration and tests are present.
The M2 milestone itself remains open in [TODO.md](../../TODO.md): the ported
kernel does not build for z3s, the pointer-authentication work is analysis
only, and no z3s kernel image exists. Progress stays **2 / 15 = 13%**.
