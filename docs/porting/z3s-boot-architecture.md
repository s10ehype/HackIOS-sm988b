# z3s boot architecture: taking an unlocked Samsung boot chain to XNU

Design date: 2026-12-28. This document studies how the existing SM-G988B boot
chain could hand control to a native XNU 12377.121.6 kernel. It describes a
design and a gap analysis only. No loader, boot shim, image or device test is
implemented, and M2 does not flash or boot any device.

## Security boundary

- Retail SM-G988B enforces Secure Boot, Samsung KVB and Android Verified Boot.
  A locked device rejects unsigned native code. This project does not bypass
  boot security, exploit loaders, modify secure firmware, or write EL2/TEE/S2MPU
  memory.
- Any real attempt requires a device that is legitimately bootloader-unlocked.
  Unlocking wipes data and trips Knox; that is a user/device-owner decision and
  is not part of this milestone.
- H-Arx remains resident at EL2 and controls stage-2 translation, S2MPU and
  power services. The normal-world kernel runs at EL1 non-secure and cannot
  replace EL2 firmware.
- No boot image, signing tool or flash command is added in M2. The M1 host
  artifact is T8101 `arm64e`, not a z3s payload.

## Existing chain and observed handoff

Community research describes the normal-world chain as:

```text
BootROM/PBL → BL1/EPBL → BL2
  → EL3 secure firmware (TZSW/LDFW, TEEGRIS 4.1, secure monitor)
  → H-Arx resident at EL2 (normal world)
  → S-LK at EL1 (non-secure)
  → payload (Linux Image/FDT today; XNU is the goal)
```

Observed normal-world facts (community/live-device evidence, not verified by
HackIOS):

- Stock boot image: Android boot image v2, 2048-byte pages, with a Samsung DT
  table in the DTB section (magic `0xD7B7AB1E`). Observed stock load addresses:
  kernel `0x1000_8000`, ramdisk `0x1100_0000`, tags field `0x1000_0100`, DTB
  `0x1000_0000`. Observed partition sizes: boot 61,865,984 B, recovery
  69,009,408 B, dtbo 8,388,608 B, vbmeta 65,536 B. A sampled device reported
  board revision `0x17` (S-LK window `0x16`–`0x17`) and a base DTB containing
  `__symbols__`.
- Unlocked community boot path: `lk3rd`/`uniLoader` can replace the Android
  payload with a standard arm64 Linux Image plus FDT. `lk3rd` reports
  `KERNEL_BASE = 0x8008_0000`, `RAMDISK_BASE = 0x8400_0000`,
  `DT_BASE = 0x8A00_0000`, and jumps with `x0 = DT_BASE`, `x1 = x2 = x3 = 0`,
  MMU and D-cache off, and interrupts masked.
- PSCI differs by source: mainline DT uses PSCI 0.2 `hvc`; downstream DT uses
  PSCI 1.0 `smc`; community H-Arx work reports HVC. The live FDT and runtime
  behavior must decide.
- Legacy UEFI route: the preserved `reference/jesvi-ios/xnuloader/` builds an
  Apple-format tree and `boot_args`, then enters XNU 8796. It is useful as a
  hypothesis for a boot shim, but it targets old XNU, a UEFI environment, SMC
  PSCI and unverified z3s memory values. It is not reused as-is.

## The core protocol gap

S-LK/lk3rd hand an arm64 kernel a standard FDT pointer in `x0`. XNU
`start_first_cpu` expects a physical `boot_args *` in `x0`, and `boot_args`
points to an Apple `DeviceTreeNode` tree, not a standard FDT. XNU also assumes a
single contiguous `physBase`/`memSize` window, while z3s has four RAM banks and
firmware holes.

Two integration directions are possible:

| Option | What it does | Advantages | Costs / risks |
|---|---|---|---|
| A. Boot shim translates | Shim parses and validates the live FDT, builds `boot_args` plus an Apple-format device tree and a z3s memory description, cleans caches, then enters XNU at EL1. | Keeps early XNU core changes smaller; XNU sees its expected entry ABI. | Translating FDT into Apple SecureDT correctly is fragile; reserved-memory/boot args still need a z3s extension for four banks; must keep Apple nodes minimal and honest. |
| B. XNU gains a native z3s description | Loader passes a small z3s boot-info block or raw FDT; modified XNU parses FDT and initializes z3s directly. | Cleaner long-term; no fake Apple tree; direct mapping of z3s memory/GIC/timer/PSCI. | More XNU patches before first light; `SecureDTInit` and PE paths must be bypassed or adapted. |

**Recommended direction after an EL1 hardware probe:** use a small loader-to-XNU
handoff contract (`boot_args`-compatible header plus a z3s boot-info block that
lists RAM banks and reservations), with the loader parsing the FDT once and
validating it against hardware registers. This avoids an early FDT parser and
avoids pretending z3s is an Apple board. It requires a tracked XNU patch and is
not implemented. Whichever option is chosen, the handoff must be documented
before code is written.

## XNU entry conditions

The loader must establish these conditions when it branches to the z3s kernel:

| Item | Loader requirement | XNU/boot-shim patch requirement |
|---|---|---|
| Exception level | EL1 non-secure, normal world, AArch64, little-endian. | Verify with a read-only probe before relying on it. |
| Interrupts | DAIF masked (at least IRQ/FIQ/SError); `start_first_cpu` also masks DAIF. | Keep masked until GICv2 + timer/console are ready. |
| MMU and caches | MMU off; D-cache off or clean to point of coherency; I-cache invalidated for the loaded image; boot_args/FDT/kernel image clean in memory. Use `DSB ISH`/`ISB` before the branch. | No dirty cache line may back the entry path or data. |
| Entry register | `x0` = physical address of the z3s boot handoff (`boot_args` when using option A); `x1`–`x3` = 0 by convention. | `start_first_cpu` only depends on `x0`, but it must be patched for z3s boot info. |
| Other registers | No assumptions. The loader must not rely on its stack after the branch. | XNU sets its own exception/IRQ stacks from `boot_args` (`virtBase`/`physBase`) before calling C code. |
| Kernel placement | Load the kernel Mach-O at a physical address in verified usable RAM, aligned as required by the image, not overlapping firmware, reservations, framebuffer or boot data. | Kernel link/slide values and `virtBase`/`physBase` must agree. XNU's entry does not support being treated as an FDT Linux Image. |
| Apple-only registers | Not applicable to loader. | **Blocker:** `start_first_cpu` starts with `msr OSLAR_EL1, xzr` (Apple lock register). Exynos cores do not implement it; an EL1 access can trap before any console exists. Remove/guard Apple-only register writes (`OSLAR_EL1`, Apple tunables/PIO registers) in the z3s patch. |
| CPU identity | Boot CPU may not be core index 0; pass no fixed assumption. | Read `MPIDR_EL1`/`MIDR_EL1` early and update XNU's boot-CPU ordinal logic. |

**Note on stack/page tables:** XNU does not expect the loader to supply a stack
or page tables. `start_first_cpu` sets SP_EL1/SP_EL0 itself from `boot_args`
and builds bootstrap mappings inside a fixed `BOOTSTRAP_TABLE_SIZE` allocation
(8 pages in the non-SPTM build, 34 with SPTM). The comment in `start.s`
describes the common four-page case (one L1 and one L2 page per V=P/KVA map),
but the worst-case 2 GB/4 KiB mapping needs up to 8 pages for V=P and KVA;
`arm_vm_init.c` checks `pages_used` against the table size. The loader must only
hand off usable memory and a valid entry state. XNU's current bootstrap mapping
assumes one contiguous physical window; multi-bank z3s support is a required
patch.

## Memory-map requirements for the handoff

The loader must validate and reserve at least:

- the kernel image, command line, boot handoff/DT and any ramdisk/root payload;
- the EL3 monitor reservation (`0xBAB0_0000`, 85 MiB from downstream rmem) and
  all firmware/secure ranges not owned by the normal-world kernel;
- EL2 code windows and the S2MPU table (`0xC180_0000`, 3 MiB); never map or
  modify S2MPU/EL2 memory;
- EL2 top-of-DRAM window at `0xA_FE80_0000` (12 GB observed) and any live
  EL2 reservation found in the FDT;
- the other fixed/tracked reservations in `z3s_platform.c` (including
  `sec_debug_magic`, secure camera heap, seclog, DSS/camera/TEEGRIS windows,
  ABOX PCI memory, `sec_rdx_bootdev` and modem CP IPC/packet/MSI windows);
- Wi-Fi MSI, ABOX and boot framebuffer (`0xF100_0000`, `0x0119_4000` bytes)
  if not owned by the kernel;
- Samsung RAM console (`0x9120_0000`, 16 MiB observed) and all
  `reserved-memory`/`memreserve` entries in the live FDT, including dynamic
  `size`/`alloc-ranges` nodes that have no fixed `reg`;
- TEEGRIS/TZSW secure DRAM, which is not enumerable from normal-world DT:
  trust the firmware memory map and never map outside normal-world RAM.

Verified usable RAM for the 12 GB target is four banks totaling 11.875 GiB
(see [exynos990.md](../hardware/exynos990.md#3-memory-layout-and-physical-address-space)).
A first-light shim could use one safe contiguous window (for example a
verified slice of low bank 0) to get an early console and timer running. That
is not a full memory solution and must be labeled a bring-up limit. A real
port must pass all usable banks and reservations to XNU and patch arm64 boot
memory initialization accordingly.

## Required boot arguments

For option A, the shim must fill `boot_args` from
`pexpert/pexpert/arm64/boot.h`:

| Field | z3s source / requirement |
|---|---|
| `Revision`, `Version` | `kBootArgsRevision2` (2), `kBootArgsVersion2` (2). |
| `virtBase`, `physBase`, `memSize` | Must describe the kernel's virtual base and the contiguous physical window XNU is allowed to map early. They must reflect actual placement and must not include reserved holes. |
| `topOfKernelData` | Physical end of kernel static/data area; must match the loaded Mach-O. |
| `Video` | Bootloader framebuffer if used for early console: base `0xF100_0000`, width 1440, height 3200, depth 32, stride 5760; otherwise valid "no video" encoding. |
| `machineType` | z3s-specific value supplied by the shim/XNU patch, not an Apple board ID. |
| `deviceTreeP`, `deviceTreeLength` | Apple-format tree for option A, or a z3s boot-info/FDT pointer for option B after patching XNU. Never leave a dangling Apple-tree pointer. |
| `CommandLine` | Boot flags/arguments for XNU; keep within `BOOT_LINE_LENGTH`. |
| `bootFlags`, `memSizeActual` | `memSizeActual` is total usable RAM (multiple banks); `bootFlags` follows XNU's defined flags. Document how multi-bank memory is communicated in the z3s patch. |

## Device-tree handoff

The live FDT is the authoritative description at run time: memory and
reserved-memory, CPUs/MPIDR, PSCI conduit, GIC, timer, UART and chosen data.
The loader/shim should check it against hardware and reject contradictions
(such as the 12 GB bank versus the truncated DTS snapshot, or `reg 6/7` versus
MPIDR `0x100/0x101`). The shim must not silently "fix" values without logging
them. Whether XNU receives an Apple-format tree or a z3s/FDT description is the
protocol decision above; neither parser exists in this repository yet.

## Early platform initialization sequence (proposed)

1. Bootloader/shim verifies unlock state, EL1, MIDRs/MPIDRs, live FDT and
   reserved memory. It records raw values for the first log.
2. Shim reserves all firmware/TEE/EL2/S2MPU/display/CP windows and chooses a
   safe load region for the z3s XNU image and handoff data.
3. Shim parses memory/CPU/GIC/timer/PSCI/UART information, fills
   `boot_args`/z3s boot info, and ensures the framebuffer or UART is safe to
   touch (if used).
4. Shim cleans D-cache, invalidates I-cache for the image, executes `DSB ISH` +
   `ISB`, clears `x1`–`x3`, sets `x0`, and enters XNU at EL1 with MMU off.
5. Patched XNU entry: remove Apple-only register writes, parse z3s handoff,
   build safe bootstrap mappings, set up exception vectors and stacks.
6. Early platform: establish GICv2 on the boot CPU, verify CNTV at 26 MHz under
   H-Arx (or use MCT), bring up framebuffer/UART console, then initialize
   multi-bank pmap/VM.
7. Machine startup: CPU topology for three clusters, scheduler, then PSCI
   `CPU_ON` + GICv2 SGI IPIs for secondary cores, each with its own GIC/timer.
8. Only after the kernel prints a stable early log should storage, userspace and
   the rest of the peripheral stack be attempted.

Every step after step 4 requires XNU changes that do not exist. Step 1–4
requires a loader/shim that does not exist.

## Minimal hardware probe before building the shim

The first on-device step is a read-only EL1 probe on a legitimately unlocked
z3s. The full plan (register reads, live FDT checks, output, trap handling and
decision rules) is in [z3s-el1-probe-plan.md](z3s-el1-probe-plan.md).

The probe reads boot-CPU ID/cache/timer registers and the live FDT, and makes
read-only GIC MMIO reads as its last step. It does not start secondary cores,
call PSCI, program the GIC or timer, run cache-maintenance instructions or
write firmware. Those state-changing tests are a later stage. The probe must
be loaded only through a legitimate unlocked boot path. No probe code, build or
image exists yet, and M2 does not build, flash or run it.

## Remaining blockers

- No boot shim/loader, z3s boot-info contract, FDT parser/translator or XNU
  machine config.
- Apple-only startup instructions (`OSLAR_EL1`) and `boot_args`/single-window
  memory assumptions in XNU must be patched.
- Actual EL1 state, H-Arx traps, PSCI conduit, timer register visibility and
  cache-maintenance behavior are unverified.
- Bootloader security means a locked retail device cannot be used; no bypass
  exists or will be added.
