# z3s — Galaxy S20 Ultra 5G (SM-G988B)

Target profile and board layer for HackIOS. It covers the 12 GB SM-G988B on
Exynos 990 only. The 16 GB variant is not covered.

This directory currently contains **read-only board data and configuration**,
not drivers, boot code or a kernel build. See:

- [Exynos 990 hardware reference](../../../docs/hardware/exynos990.md)
- [z3s target notes](../../../docs/hardware/z3s.md)
- [z3s platform architecture](../../../docs/porting/z3s-platform-design.md)
- [z3s boot architecture](../../../docs/porting/z3s-boot-architecture.md)
- [Pointer authentication result](../../../docs/porting/z3s-pointer-authentication.md)
- [Minimal read-only EL1 probe plan](../../../docs/porting/z3s-el1-probe-plan.md)
- [M2 platform audit](../../../docs/audits/m2-platform-audit.md)

## Files

| Path | Purpose |
|---|---|
| `device.conf` | Existing device profile (model, panel, storage, modem) |
| `platform.conf` | Verified/observed platform configuration and incomplete status |
| `include/platform/z3s.h` | Board identity, RAM banks, reserved regions and framebuffer constants |
| `include/platform/z3s_boot.h` | Observed Samsung S-LK boot-image constants |
| `src/z3s_platform.c` | Read-only memory descriptors and reservation-table range helper (not a RAM-usage check) |

The matching generic SoC definitions live one level up in
`platform/exynos990/include/platform/exynos990/` and
`platform/exynos990/src/`.

## Not implemented

No z3s driver, early console, GIC/timer/PSCI support, XNU machine configuration,
kernel patch, boot shim, loader or EL1 probe payload exists yet. The kernel has
not been built for z3s and has not booted on a phone. The planned read-only EL1
probe is described in the [probe plan](../../../docs/porting/z3s-el1-probe-plan.md).

The legacy z3s profile and drivers in `reference/jesvi-ios/` are preserved for
research only. Its z3s profile inherited most values from the S20+ (y2s) and is
not evidence for this board.
