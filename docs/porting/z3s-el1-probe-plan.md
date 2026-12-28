# z3s minimal read-only EL1 probe plan

Plan date: 2026-12-28. Target: a legitimately bootloader-unlocked Galaxy S20
Ultra 5G (SM-G988B, `z3s`, 12 GB, Exynos 990). Status: **plan only**. No probe
code, binary, build command, boot image or flash step exists. This plan does not
build or flash anything.

See the [boot architecture](z3s-boot-architecture.md),
[pointer authentication analysis](z3s-pointer-authentication.md),
[Exynos 990 hardware reference](../hardware/exynos990.md) and
[z3s board notes](../hardware/z3s.md). The M2 platform audit that corrected
this plan is [m2-platform-audit.md](../audits/m2-platform-audit.md).

## 1. Goal

Capture the minimum EL1 facts that block the boot handoff and XNU platform
design:

- the real boot-core identity and feature registers, including page granules,
  physical address range and PAuth fields;
- the entry state left by a legitimate unlocked loader (exception level, MMU,
  cache, interrupt masks, exception vectors, stack selects and pointers);
- whether the architected timer registers are readable at EL1 under H-Arx;
- the live FDT contents for memory, CPUs, PSCI, GIC, timer and framebuffer;
- whether read-only GIC MMIO reads reach the GIC-400.

The probe is not XNU, not a driver and not a boot shim. It does not collect
per-cluster values from Cortex-A76 or Mongoose M5 cores, because starting a
secondary core needs a PSCI `CPU_ON` call, which changes state and is not
read-only. Those values stay unconfirmed until a later, separate stage.

## 2. Legitimacy and safety boundary

- Use only a device that the owner has legitimately unlocked. Unlocking wipes
  user data and trips Knox. This project does not bypass Secure Boot, KVB, AVB
  or Knox and does not modify signed firmware or the boot chain.
- Load the probe only through the existing unlocked boot path (for example the
  `lk3rd`/`uniLoader` payload path) as a plain arm64 payload. Do not replace or
  patch EL2 (H-Arx), EL3, TEEGRIS/TZSW, S2MPU tables or secure memory.
- The probe runs on the boot CPU at EL1. It does not enable the MMU, change
  translation tables, change cache control, start secondary CPUs, call PSCI,
  or program the GIC, timer, PMU, clock or display controllers.
- The 16 GB variant is not covered. Verify the device is the 12 GB SM-G988B
  before running anything.
- Assume the loader hands off as a standard arm64 payload: EL1, `x0` = physical
  FDT address, `x1`-`x3` = 0, MMU and D-cache off, interrupts masked. The probe
  reads and records the real state instead of trusting this assumption. Do not
  assume the boot CPU is core index 0: read `MPIDR_EL1` and compare it with the
  FDT, because the observed M5 MPIDR values differ from one mainline DT.
- The probe must not trust the loader's stack pointer or `SPSel` value. Save
  the loader values, then use its own reserved stack in its own loaded RAM.

## 3. What "read-only" means

The probe only reads system registers, memory and (at the end) GIC MMIO
registers. It makes no state change except these documented local exceptions:

| Allowed write | Why | Effect on platform state |
|---|---|---|
| Its own stack, variables and report buffer in its own loaded RAM | Normal C execution and trap logging | None; memory is loader-owned payload memory |
| `DAIFSet` to mask all interrupts | The loader is assumed to mask interrupts, but this is not guaranteed | EL1-local interrupt mask only; no firmware or memory protection change |
| `SPSel` = 1 and `SP_EL1`/`SP_EL0` = probe-owned stacks | Do not depend on the loader stack or stack-select state | EL1-local stack pointer state only |
| `VBAR_EL1` = its own vector table, followed by `ISB` | Turn a trapped optional read into a logged result instead of a hang | EL1-local register only; no firmware or memory protection change |
| `CSSELR_EL1` selector, followed by `ISB`, before `CCSIDR_EL1` | Select the cache level and type for cache geometry reads | EL1-local selector only |
| Pixels in the bootloader-lit framebuffer window after the live FDT identifies a validated framebuffer node | Show the captured report on the screen | Writes only inside the validated framebuffer reservation; no controller, clock or panel setup |

Interrupts stay masked for the whole run. The probe leaves `SCTLR_EL1`,
`TCR_EL1`, `TTBR0_EL1`, `TTBR1_EL1` and `MAIR_EL1` unchanged. It does not write
to any GIC, timer, PSCI, PMU, clock, pin, UART or display control register. It
does not initialize or use UART0 in this stage: UART0 sits behind USI v2 and
needs pin, clock and protocol-selection writes plus a verified debug path, so
it belongs to a later stage.

`CurrentEL` is checked before any other EL1-only register read or write. If the
probe is not at EL1, it must not install vectors, change `SPSel`, touch EL1
timer/GIC state, or dereference the FDT as an EL1 payload result; it prints a
fixed `NOT-EL1` marker if the loader-provided output path is already safe and
otherwise stops. It must not claim non-secure state from `CurrentEL`; that
register only reports the exception level.

## 4. Probe order

The results are first stored in the probe-owned report buffer. They can only be
drawn after the live FDT validates a usable framebuffer node (section 6), so
the screen must not be written before that validation. A run with an invalid
FDT or no validated framebuffer may end without any screen output; absence of
output is not a pass.

1. **Entry check and local setup.** Read `CurrentEL` first. If it is not EL1,
   print/stop as in section 3 without touching EL1-only registers. At EL1,
   save the entry GPRs (`x0`-`x3`; `x0` is the only FDT candidate), `SPSel`,
   `SP_EL0`, `SP_EL1` and the entry `DAIF` value in the report buffer. Mask all
   interrupts with `DAIFSet`, set `SPSel` = 1, set `SP_EL1` to the top of the
   probe exception stack and `SP_EL0` to the top of a separate probe stack.
   Do not restore the loader stack after this point.
2. **Vectors.** Install the 2 KiB-aligned 16-entry vector table before most
   optional register reads: read the old `VBAR_EL1`, write the new table,
   execute `ISB`, and record the old and new values. The old-`VBAR_EL1` read or
   the `VBAR_EL1` write can trap under H-Arx (`HCR_EL2.TVM`) before any vector
   exists; that case has no safe recovery and is a residual hang risk.
3. **Entry registers.** With vectors active, guarded-read `SCTLR_EL1`,
   `TCR_EL1`, `TTBR0_EL1`, `TTBR1_EL1`, `MAIR_EL1`, `CPACR_EL1`,
   `VBAR_EL1` and `DAIF`. Check `SCTLR_EL1.M == 0`, `SCTLR_EL1.EE == 0` and
   `SCTLR_EL1.C == 0`. If `M == 1`, stop before any FDT, framebuffer or GIC
   memory access because the loader's stage-1 map is not described. If
   `C == 1`, do not claim that framebuffer output is visible: the probe is not
   allowed to run cache-maintenance instructions, so writes may remain in
   cache. Record this condition and do not write the framebuffer.
   Do not try to clear `M` or `C`.
4. **Boot CPU identity.** Read `MIDR_EL1`, `MPIDR_EL1`, `ID_AA64PFR0_EL1`,
   `ID_AA64PFR1_EL1`, `ID_AA64ISAR0_EL1`, `ID_AA64ISAR1_EL1`,
   `ID_AA64ISAR2_EL1`, `ID_AA64MMFR0_EL1`, `ID_AA64MMFR1_EL1` and
   `ID_AA64MMFR2_EL1`. Guard each optional register separately; a trap on
   `ID_AA64ISAR2_EL1` (possible on older cores) does not imply absence.
5. **Caches.** Read `CTR_EL0`, `DCZID_EL0` and `CLIDR_EL1`. For each cache
   level with a nonzero `CLIDR_EL1.Ctype` field, write `CSSELR_EL1` for the
   data cache, execute `ISB`, then guarded-read `CCSIDR_EL1`; repeat for the
   instruction cache only if that level reports an instruction cache. Do not
   select levels that `CLIDR_EL1` reports as absent. Record a trap on the
   selector write and on the `CCSIDR_EL1` read independently.
6. **Timer reads.** Guarded-read `CNTFRQ_EL0`, `CNTVCT_EL0`, `CNTPCT_EL0`,
   `CNTV_CTL_EL0`, `CNTV_CVAL_EL0`, `CNTP_CTL_EL0` and `CNTP_CVAL_EL0`.
   Read `CNTVCT_EL0` several times (for example up to 32 volatile reads with
   `ISB` between them) until two reads differ, and record the first value, the
   last value, the delta and the read count. Two immediate reads can be equal;
   a single equal pair is not evidence of a stalled counter. Do not write any
   timer register and do not unmask IRQ.
7. **Live FDT.** Validate and parse the FDT passed in `x0` (section 6). Store
   every result and mismatch in the report buffer. If validation fails, skip
   the GIC step and finish without a GIC access.
8. **Framebuffer selection and render.** Only if the FDT validates a
   `simple-framebuffer` node that matches the tracked framebuffer reservation
   and has a supported format, draw the report captured so far, including
   `PROBE-DONE` only at the end. See section 7.
9. **GIC MMIO reads (last).** Only after the FDT validates the GIC node and the
   report is rendered. Read `GICD_TYPER` first. Then read `GICD_CTLR`,
   `GICD_IIDR`, `GICC_CTLR`, `GICC_PMR` and `GICC_HPPIR`. Read `GICC_RPR` only
   if `GICD_TYPER.SecurityExtn` reports the security extensions. Use aligned
   32-bit volatile loads. Stop at the first trap or hang indication. Never
   read `GICC_IAR`: it acknowledges an interrupt and has a side effect.
10. Append the trap count and only then render `PROBE-DONE traps=N`.

## 5. Registers to read and why

| Register(s) | Purpose | Notes |
|---|---|---|
| `CurrentEL` | Confirm EL1 entry | Expect `(value & 0xC) == 0x4`. Check this before any EL1-only access. EL1 cannot read the non-secure state bit; do not claim non-secure from this register. |
| `MIDR_EL1`, `MPIDR_EL1` | Boot-core identity and cluster | Do not assume core 0. Compare with the FDT CPU `reg` values. M5 MPIDR is `0x100`/`0x101` downstream but `reg 6/7` in a mainline snapshot. |
| `ID_AA64PFR0_EL1`, `ID_AA64PFR1_EL1` | EL0/EL1 architecture and features | Confirms AArch64 EL1 and feature presence. |
| `ID_AA64ISAR0_EL1`, `ID_AA64ISAR1_EL1`, `ID_AA64ISAR2_EL1` | Instruction features, PAuth fields | Read `APA`, `API` and `APA3` fields. A55/A76 should show no PAuth. A trap on `ID_AA64ISAR2_EL1` is possible on older cores; record the trap and do not infer absence from it alone. |
| `ID_AA64MMFR0_EL1` | Physical address range and granules | Read `PARange` and `TGran4`/`TGran16`/`TGran64`. 4 KiB must be supported on the boot core. |
| `ID_AA64MMFR1_EL1`, `ID_AA64MMFR2_EL1` | MMU/TLB/VA features | Input for the pmap plan. |
| `CTR_EL0`, `DCZID_EL0`, `CLIDR_EL1`, `CCSIDR_EL1` | Cache line sizes, levels and geometry | Compare with the downstream DT table (A55/A76 64 B lines; M5 128 B L1I reported). `CSSELR_EL1` writes need an `ISB`; select only levels present in `CLIDR_EL1`. |
| `SCTLR_EL1`, `TCR_EL1`, `TTBR0_EL1`, `TTBR1_EL1`, `MAIR_EL1`, `CPACR_EL1`, `VBAR_EL1`, `DAIF`, `SPSel`, `SP_EL0`, `SP_EL1` | Loader entry state | Read only; do not modify `SCTLR_EL1`/`TCR_EL1`. Record `SCTLR_EL1.M`, `.C` and `.EE` before any memory-dependent step. |
| `CNTFRQ_EL0`, `CNTVCT_EL0`, `CNTPCT_EL0`, `CNTV_CTL_EL0`, `CNTV_CVAL_EL0`, `CNTP_CTL_EL0`, `CNTP_CVAL_EL0` | Architected timer visibility under H-Arx | `CNTFRQ_EL0` may read 0 (mainline DT says the stock bootloader does not configure it) or 26 MHz; read it and record the value. A trap, emulated read or non-moving counter is recorded, not worked around. Read each register with independent trap recovery. |
| `GICD_CTLR`, `GICD_TYPER`, `GICD_IIDR`, `GICC_CTLR`, `GICC_PMR`, `GICC_HPPIR` and conditionally `GICC_RPR` | GICv2 reachability and shape | Read-only MMIO after FDT validation. Read `GICD_TYPER` first; it gives CPU count, SPI line count and the `SecurityExtn` bit. Read `GICC_RPR` only when `SecurityExtn` is set. No interrupt acknowledge. |
| `ESR_EL1`, `ELR_EL1`, `FAR_EL1` | Trap diagnosis | Saved by the synchronous exception handler into RAM; printed only by the outer loop. |

Do not read registers outside this list: no EL2/EL3-only registers, no
Apple-only registers such as `OSLAR_EL1`, no GICv3 `ICC_*_EL1` system
registers, and no PAuth or cache-maintenance instructions.

## 6. Live FDT reads

`x0` is only a candidate pointer until validated. Perform only guarded,
byte-wise big-endian reads: with stage 1 off and the MMU off, data accesses are
Device-nGnRnE unless stage-2 changes them, and unaligned loads can fault.
Check, with overflow-safe arithmetic:

- `x0` is nonzero and 8-byte aligned for the blob start; magic is `0xd00dfeed`;
- `totalsize` is at least the header size for the reported version (40 bytes
  for v17, 36 bytes for v16), is within a sane cap, and is 4-byte aligned;
- `version` is supported (16 or 17, with `last_comp_version <= version`) and
  the header fields `off_mem_rsvmap`, `off_dt_struct`, `off_dt_strings`,
  `size_dt_struct` and `size_dt_strings` are in bounds with no overflow or
  overlap; `off_mem_rsvmap` is 8-byte aligned;
- the whole `[x0, x0 + totalsize)` blob lies inside one declared RAM bank and
  does not overlap any tracked fixed reservation.

If any of these checks fails, record the raw pointer and header words and stop
the FDT step. Do not continue to the GIC step: a GIC address from an invalid
FDT is not trusted. Parsing uses bounds checks and never writes to the FDT.
Walk the structure block with token, length, NUL-string and nesting-depth
checks; validate each property's string-table offset and length. Print:

- header: magic, totalsize, version, last_comp_version, boot_cpuid_phys;
- `/memreserve` pairs from `off_mem_rsvmap` until the `{0, 0}` terminator, with
  every pair checked inside the blob;
- root `compatible` (expect `samsung,z3s` and `samsung,exynos990`);
- `/memory` `reg` base/size pairs, using the parent `#address-cells` and
  `#size-cells` (do not assume 64-bit pairs), and compare them with the
  observed 12 GB table (bank 3 size and total);
- `/reserved-memory` child `reg` ranges, plus `size`, `alloc-ranges` and
  `no-map` properties for dynamic-size nodes. The downstream rmem source has
  `size`/`alloc-ranges`-only nodes such as `ion_video_stream`, `ion_crypto`,
  `ion_npu_fw`, `abox_dbg`, `abox_slog`, `vts_rmem`, `dp_ado_rmem`,
  `camera_heap` and `ion-hpa-heap` children; print them and do not invent a
  fixed address. Bootloader-chosen nodes such as `kaslr`, `el2_earlymem` and
  `el2_code` must be printed too;
- `/cpus` child `reg` (using the `/cpus` parent cell counts), `compatible`
  values and `enable-method`;
- `/psci` `compatible` and `method` (`hvc` or `smc`); do not call PSCI;
- GIC node `compatible`, `reg` (four base/size pairs using the parent cell
  counts; with 2 address cells and 1 size cell this is 12 cells, not four
  64-bit pairs), `#interrupt-cells`, and its PPI 9 interrupts entry decoded
  with that cell count;
- timer node `interrupts` and `clock-frequency` (expect 26 MHz);
- `/chosen` `bootargs` and `stdout-path`;
- top-level `simple-framebuffer` and any `simple-framebuffer` under `/chosen`:
  `reg`, `width`, `height`, `stride` and `format`.

Compare values against constants embedded in the probe from
[`platform.conf`](../../platform/exynos990/z3s/platform.conf) and
[`z3s.h`](../../platform/exynos990/z3s/include/platform/z3s.h); the probe must
not read a host file. Print `MATCH` or `MISMATCH` next to each comparison. A
FDT mismatch is recorded, not silently corrected.

## 7. Output and capture

- Do not write the observed framebuffer address before FDT validation. The
  `0xF1000000` base, 1440x3200 geometry, stride 5760 and 32 bpp value are
  observed community/source data, not a hardware measurement. A write before
  validation could corrupt reserved or unrelated memory.
- Draw only if the validated FDT contains a `simple-framebuffer` node whose
  `reg` range exactly matches the tracked framebuffer reservation
  (`0xF1000000`, `0x01194000` bytes), whose geometry/stride match the recorded
  values, and whose `format` is a recognized 32-bpp layout. Compute an opaque
  white pixel value for that format; do not assume XRGB ordering. If the range,
  geometry, stride or format is missing, unrecognized or mismatched, record the
  mismatch and do not write any framebuffer pixel.
- If `SCTLR_EL1.C` is set, or stage-2/S2MPU blocks the framebuffer, visibility
  is not guaranteed; record that condition and do not claim the screen output
  is valid. The probe does not run cache maintenance to force visibility.
- Use 8x16 monospace glyphs. Keep each line at 60 characters or fewer so a
  phone photo stays readable. Render the captured report after FDT validation,
  and render the `GIC-BEGIN` state before the first GIC read so an early hang
  still leaves the earlier results on screen. Use a `DSB` before relying on
  the final captured report.
- Print one `NAME=VALUE` per line and show 64-bit values as `0x` plus 16 hex
  digits. Print traps as `TRAP[name] ESR=... ELR=... FAR=...` and end with
  `PROBE-DONE traps=N`.
- Do not use UART0, USB or storage in this probe.
- Capture the whole screen with photos or exact transcription. A run without
  `PROBE-DONE` is not a pass; do not loop it without checking why.

## 8. Traps and failure behavior

- Install a 2 KiB-aligned vector table with all 16 entries populated: current
  EL with SP0, current EL with SPx, lower EL AArch64 and lower EL AArch32
  groups, each with synchronous, IRQ, FIQ and SError entries. The synchronous
  handler for an exception from the current EL saves `ESR_EL1`, `ELR_EL1`,
  `FAR_EL1` and a trap flag into the probe report buffer. It must not print,
  access MMIO, use the framebuffer or call complicated C code from the
  exception context: those actions can fault again and loop.
- The handler advances `ELR_EL1` by 4 only when the monitored access is a
  single guarded A64 instruction and the instruction is known to be 4 bytes.
  For any other fault it records the state and halts. Use a trap counter and a
  loop guard so repeated faults cannot spin forever.
- SError, IRQ and FIQ stay masked. If an SError occurs, record it if possible
  and halt; do not attempt to resume an asynchronous fault.
- A trap on an optional register can mean the register is not implemented, or
  that EL2 traps it. Record the trap; do not conclude "feature absent" from a
  trap alone. Keep separate trap status bits for a `CSSELR_EL1` write and the
  following `CCSIDR_EL1` read, and for every timer register.
- Before installing vectors, a `VBAR_EL1` write trap (for example under
  `HCR_EL2.TVM`) has no recovery path and can hang. A read of the FDT, an
  unaligned Device access, a framebuffer write or a GIC MMIO read can also
  abort or hang under stage-2/S2MPU, even when it lies inside declared RAM or a
  documented reserved window. Every optional access needs guarded recovery;
  no retry loop is allowed.
- A read can still reset the phone or stop the CPU if the vector table, stack
  or stage-2 mapping is not usable. Whatever has already been rendered stays on
  screen; if output was never validated, preserve the report buffer for a
  later debugging path. Record the failure and do not retry blindly.

## 9. Recording results and decision rules

After a complete run, record the raw values and the device details (model, 12 GB,
unlock state, loader and version, date) in
[`docs/hardware/z3s.md`](../hardware/z3s.md) and the matching
[`platform.conf`](../../platform/exynos990/z3s/platform.conf) keys. Use the
evidence label "measured on z3s" so it is distinct from source and community
reports. Keep A76/M5 per-cluster values unconfirmed until a later stage runs
code on those cores. Keep `PAC_M5` unconfirmed unless M5 ISAR values are
captured on an M5 core; even then, do not enable Apple PAC or claim `arm64e`
compatibility. Do not change TODO checkboxes or the progress badge.

Decision rules:

- Entry is not EL1: stop; do not treat the run as an EL1 probe or read EL1-only
  state. Reassess the loader handoff at the actual exception level.
- `SCTLR_EL1.M` is set: stop before memory-dependent steps; the loader's
  translation map is unknown. `SCTLR_EL1.C` is set: record that framebuffer
  visibility is not guaranteed and do not claim visual output.
- 4 KiB not supported on the boot core (unexpected for A55/A76): stop the
  4 KiB memory plan and reassess.
- `CNTFRQ_EL0` reads 0: confirms the DT 26 MHz requirement; keep reading the
  frequency from the FDT. A `CNTVCT_EL0` trap, emulated read or counter that
  does not move across the bounded sequence means CNTV cannot be used directly;
  investigate EL2 timer policy and the MCT fallback before the XNU timer
  design.
- Live FDT invalid, or its memory map differs from the observed 12 GB table:
  skip the GIC step and update the board table/probe assumptions before any
  memory or loader design.
- `/psci` method is `smc` or `hvc`: record it; do not call PSCI in this stage.
- GIC MMIO read traps or hangs: check S2MPU/stage-2 mapping before writing the
  GICv2 driver. Do not assume an invalid FDT permits a fallback GIC probe.

## 10. Not in this probe, and next stages

This probe does not program the GIC or timer, route PPI 11 (INTID 27), run
cache-maintenance instructions, start secondary CPUs, call PSCI, test UART0 or
enter XNU.

A later, separate stage can perform those state-changing tests after the
read-only capture: GICv2 setup for the boot CPU and a CNTV tick, cache
maintenance and DMA checks, early console writes, and PSCI `CPU_ON` to collect
A76 and M5 register values. Only after those results should the boot handoff
contract, loader/shim and XNU platform patches be written.

This document adds no code, build target, image or command.
