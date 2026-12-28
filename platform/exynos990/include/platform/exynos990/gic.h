/*
 * ARM GIC-400 / GICv2 register offsets used by the Exynos 990.
 *
 * The Exynos 990 has a GIC-400 with GICv2 architecture (distributor, CPU
 * interface, GICH and GICV at the addresses in soc.h).  There are no GICv3
 * redistributors and no ITS.
 *
 * Only the non-virtualized GICv2 registers needed by a normal-world kernel
 * driver are listed.  GICH/GICV and the virtual aliases (AIAR, AEOIR, AHPPIR,
 * APR, ABPR) are hypervisor/virtualization blocks and are not needed here.
 * GICC_DIR is the GICv2 deactivate register at GICC+0x1000 used when
 * EOImode=1; it is outside the 0x1000-byte GICC window declared in the SoC DT.
 * The planned EOImode=0 flow does not list it.  Verify that 0x10103000 is
 * mapped before any EOImode=1 design.
 *
 * These are offset helpers only.  No driver, MMIO accessor or interrupt
 * controller initialization is implemented here.
 */
#ifndef PLATFORM_EXYNOS990_GIC_H
#define PLATFORM_EXYNOS990_GIC_H

#include <stdint.h>

#include "platform/exynos990/soc.h"

/* GICv2 distributor register offsets from EXYNOS990_GIC_DIST_BASE. */
#define EXYNOS990_GICD_CTLR 0x0000U
#define EXYNOS990_GICD_TYPER 0x0004U
#define EXYNOS990_GICD_IIDR 0x0008U
#define EXYNOS990_GICD_ISENABLER 0x0100U
#define EXYNOS990_GICD_ICENABLER 0x0180U
#define EXYNOS990_GICD_ISPENDR 0x0200U
#define EXYNOS990_GICD_ICPENDR 0x0280U
#define EXYNOS990_GICD_IPRIORITYR 0x0400U
#define EXYNOS990_GICD_ITARGETSR 0x0800U
#define EXYNOS990_GICD_ICFGR 0x0C00U
#define EXYNOS990_GICD_SGIR 0x0F00U

/* GICv2 CPU interface register offsets from EXYNOS990_GIC_CPU_BASE. */
#define EXYNOS990_GICC_CTLR 0x0000U
#define EXYNOS990_GICC_PMR 0x0004U
#define EXYNOS990_GICC_BPR 0x0008U
#define EXYNOS990_GICC_IAR 0x000CU
#define EXYNOS990_GICC_EOIR 0x0010U
#define EXYNOS990_GICC_RPR 0x0014U
#define EXYNOS990_GICC_HPPIR 0x0018U

/* Per-INTID offset helpers.  They do not validate intid: callers must pass
 * 0..511 (GIC-400 maximum).  Banked SGIs/PPIs must not be used through the
 * SPI-only target helper. */
static inline uint32_t
exynos990_gicd_isenabler_offset(uint32_t intid)
{
	return EXYNOS990_GICD_ISENABLER + 4U * (intid / 32U);
}

static inline uint32_t
exynos990_gicd_icenabler_offset(uint32_t intid)
{
	return EXYNOS990_GICD_ICENABLER + 4U * (intid / 32U);
}

static inline uint32_t
exynos990_gicd_ispendr_offset(uint32_t intid)
{
	return EXYNOS990_GICD_ISPENDR + 4U * (intid / 32U);
}

static inline uint32_t
exynos990_gicd_icpendr_offset(uint32_t intid)
{
	return EXYNOS990_GICD_ICPENDR + 4U * (intid / 32U);
}

/* One byte per interrupt ID. */
static inline uint32_t
exynos990_gicd_ipriorityr_offset(uint32_t intid)
{
	return EXYNOS990_GICD_IPRIORITYR + intid;
}

/* One byte per interrupt ID for SPIs; SGIs/PPIs are banked per CPU. */
static inline uint32_t
exynos990_gicd_itargetsr_offset(uint32_t intid)
{
	return EXYNOS990_GICD_ITARGETSR + intid;
}

/* Two bits per interrupt ID, 16 IDs per 32-bit register. */
static inline uint32_t
exynos990_gicd_icfgr_offset(uint32_t intid)
{
	return EXYNOS990_GICD_ICFGR + 4U * (intid / 16U);
}

#endif /* PLATFORM_EXYNOS990_GIC_H */
