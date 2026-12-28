# Exynos 990 platform layer

This directory holds the reusable Samsung Exynos 990 (S5E9830) platform data and
the Galaxy S20 Ultra 5G (SM-G988B, `z3s`) board layer.

It is **research-stage platform data only**. It has no kernel drivers, no MMIO
access functions, no interrupt or timer implementations and no boot code. None
of it has run on a phone. See:

- [Exynos 990 hardware reference](../../docs/hardware/exynos990.md)
- [z3s target notes](../../docs/hardware/z3s.md)
- [XNU audit](../../docs/porting/exynos990-xnu-audit.md)
- [Platform architecture](../../docs/porting/z3s-platform-design.md)
- [Boot architecture](../../docs/porting/z3s-boot-architecture.md)
- [Pointer authentication](../../docs/porting/z3s-pointer-authentication.md)
- [Minimal read-only EL1 probe plan](../../docs/porting/z3s-el1-probe-plan.md)
- [M2 platform audit](../../docs/audits/m2-platform-audit.md)

## Layout

| Path | Scope | Purpose |
|---|---|---|
| `include/platform/exynos990/` | Generic Exynos 990 SoC | CPU topology, GIC-400/GICv2 bases and offsets, architected timer and MCT constants, Exynos UART/USI constants |
| `src/exynos990_platform.c` | Generic Exynos 990 SoC | Pure CPU/cluster lookup helpers |
| `z3s/` | SM-G988B board only | Device profile, verified/observed memory map, boot-image constants, framebuffer geometry |
| `z3s/include/platform/` | SM-G988B board only | Public board headers |
| `z3s/src/z3s_platform.c` | SM-G988B board only | Read-only memory descriptors and reservation-table range helper |

Generic SoC values belong in `platform/exynos990/`. Board-specific values — RAM
banks, firmware reservations, framebuffer and boot-image addresses — belong in
`platform/exynos990/z3s/`.

## What is not implemented

- GICv2 distributor/CPU-interface driver, IRQ routing and IPIs
- Architected timer or MCT clockevent code
- PSCI/HVC/SMC CPU bring-up
- MMU/page-table setup for the z3s memory map
- Exynos UART/USI or framebuffer early console
- UFS, USB, PCIe, PMIC/ACPM, display, GPU or other peripheral drivers
- XNU machine configuration, kernel patches or a bootable z3s kernel
- Read-only EL1 probe payload (plan only; see the probe plan)

`platform/exynos990/z3s/platform.conf` records these as incomplete. A build
success or host test of this directory does not show that any hardware interface
works.
