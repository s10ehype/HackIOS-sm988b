# Galaxy S20 Ultra 5G (SM-G988B, z3s)

Target device for HackIOS. It uses the Samsung Exynos 990 SoC with a Mali-G77
MP11 GPU. The platform configuration is split into:

- generic Exynos 990 data: [`platform/exynos990/`](../../platform/exynos990/)
- SM-G988B board data: [`platform/exynos990/z3s/`](../../platform/exynos990/z3s/)
- full hardware reference: [exynos990.md](exynos990.md)

Evidence labels used here: **confirmed (source)** means present in upstream/vendor
source or Arm documentation; **observed** means reported from a live z3s or
community boot work; **unconfirmed** means not verified.

## Target profile

Values in [`device.conf`](../../platform/exynos990/z3s/device.conf) come from the
preserved legacy reference profile (`reference/jesvi-ios/devices/exynos990/z3s/`).
They describe the intended retail target, not hardware that HackIOS has driven.

| Item | Value | Evidence |
|---|---|---|
| Device | Samsung Galaxy S20 Ultra 5G | Confirmed (Samsung) |
| Model | SM-G988B | Confirmed; target only |
| Codename | z3s | Confirmed (bootloader/community) |
| SoC | Samsung Exynos 990 (downstream name Exynos 9830) | Confirmed (DT/source) |
| CPU | 4x Cortex-A55, 2x Cortex-A76, 2x Mongoose M5 | Confirmed (downstream DT/Arm) |
| GPU | Arm Mali-G77 MP11 | Confirmed (DT/source) |
| Architecture | ARM64 | Confirmed |
| RAM | 12 GB variant tested by community; 16 GB variant not covered | Observed (12 GB) / unconfirmed (16 GB) |
| Storage | 128 GB base profile | Profile value; not verified |
| Display | 1440x3200 panel, s6e3hab family; 120 Hz reported only at 1080x2400 | Confirmed panel/DT; 120 Hz limit observed |
| Modem | 5G | Profile value |
| Fingerprint | Ultrasonic | Profile value |
| Bootloader profile | G988BXXSNHYB1 | Legacy profile reference string, not verified by HackIOS |

## 12 GB memory map

The community z3s port reports these System RAM banks in `/proc/iomem`:

| Bank | Base | Size | End |
|---|---|---:|---:|
| 0 | `0x8000_0000` | `0x3AB0_0000` (939 MiB) | `0xBAB0_0000` |
| 1 | `0xC120_0000` | `0x1EE0_0000` (494 MiB) | `0xE000_0000` |
| 2 | `0xE190_0000` | `0x1E70_0000` (487 MiB) | `0x1_0000_0000` |
| 3 | `0x8_8000_0000` | `0x2_8000_0000` (10 GiB) | `0xB_0000_0000` |

Total System RAM is `0x2_F800_0000` = 11.875 GiB. The memory is **not
contiguous**. The mainline/community z3s DTS snapshot truncates bank 3 to
`0x1_7EC0_0000` (~5.98 GiB); the live `/proc/iomem` bank above is the 12 GB
evidence. Resolve this from the live FDT/memory map at boot, never from a
hard-coded guess.

Reserved ranges that must not be used as normal RAM on the 12 GB target are
listed in the platform descriptors and in
[exynos990.md](exynos990.md#reserved-ranges-and-holes). The 23 fixed/tracked
ranges include the EL3 monitor reservation (outside the declared banks), EL2
code/S2MPU windows, EL2 top-of-DRAM window, modem CP windows, ABOX, Wi-Fi MSI,
boot framebuffer, Samsung RAM console, DSS/camera/seclog buffers, secure camera
heap and TEEGRIS window. The live FDT is authoritative. Downstream rmem also
has dynamic `size`/`alloc-ranges` nodes (ION, audio, VTS, camera heap and
others) that a fixed table cannot resolve. Most TEEGRIS/TZSW private secure
memory is not enumerable from normal-world DT, although some fixed secure
windows are.

## Boot and security state

- Retail z3s boots through S-LK with H-Arx at EL2 and TEEGRIS/TZSW in the secure
  world. Normal-world code is EL1 non-secure.
- Stock boot images use Android boot image v2, 2048-byte pages, and a Samsung
  DT table with magic `0xD7B7AB1E`. Observed stock load addresses are kernel
  `0x1000_8000`, ramdisk `0x1100_0000`, DTB `0x1000_0000`.
- The community `lk3rd` loader can load a standard arm64 Linux Image and FDT on
  a legitimately unlocked device and enters with the FDT physical address in
  `x0`, MMU/D-cache off and interrupts masked. XNU instead expects `x0` to point
  to a `boot_args` structure containing an Apple-format device tree. A boot
  shim or XNU boot-protocol change is required.
- PSCI conduit differs by source tree: mainline DT says PSCI 0.2 `hvc`,
  downstream DT says PSCI 1.0 `smc`. Read the live FDT and verify H-Arx behavior.
- A locked retail SM-G988B rejects an unsigned native kernel. This project does
  not bypass Secure Boot, KVB, AVB or Knox, and does not flash or boot devices
  during M2.

## Display and GPU

- Panel: s6e3hab family (`hubble3_a3_s0` in community reports), 1440x3200
  command mode with DSC; DECON_F/S/T and DSIM0 are the display blocks.
- Bootloader framebuffer: `0xF100_0000`, 1440x3200, 32 bpp, stride 5760 bytes,
  `0x0119_4000` bytes. It is an early-console candidate only; no framebuffer
  console code exists.
- GPU: Mali-G77 MP11 at `0x1850_0000`, SPIs 300–302, GPU ID `0x9080_0011`
  reported by the community. Upstream Panfrost lacked a G77 entry at research
  time; z3s GPU support is out-of-tree work. There is no XNU/Metal driver.

## Legacy z3s profile disclaimer

The preserved [`reference/jesvi-ios/`](../../reference/jesvi-ios/) tree contains
older Exynos 990/z3s code for XNU 8796.121.2. Its z3s configuration is largely
derived from the S20+ (y2s) work and is unmaintained and unmeasured on z3s. It
uses an Apple-format device tree built by its UEFI loader, SMC PSCI,
`MAX_CPU_CLUSTERS 1`, empty PPL/monitor/SART stand-ins and unverified memory
values. It is preserved for hypotheses only and is not evidence that any value
works on SM-G988B.

## Status

The HackIOS root has **not** booted any code on SM-G988B. M2 currently provides
only platform research, configuration, read-only C descriptors/helpers and host
tests. The planned first on-device step is a read-only EL1 probe
([z3s-el1-probe-plan.md](../porting/z3s-el1-probe-plan.md)); no probe code,
image or flash step exists yet. See
[z3s-platform-design.md](../porting/z3s-platform-design.md) for the planned
layer split and remaining blockers, and the
[M2 platform audit](../audits/m2-platform-audit.md) for the evidence review,
incorrect claims and probe/test gaps.
