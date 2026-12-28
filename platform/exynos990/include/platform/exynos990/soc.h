/*
 * Generic Samsung Exynos 990 (S5E9830) SoC identifiers and constants.
 *
 * Source: Linux mainline arch/arm64/boot/dts/exynos/exynos990.dtsi and
 * Samsung downstream arch/arm64/boot/dts/exynos/exynos9830.dts.
 *
 * Data and pure lookup helpers only.  No MMIO access, driver code or runtime
 * validation is implied.  See docs/hardware/exynos990.md for evidence levels.
 */
#ifndef PLATFORM_EXYNOS990_SOC_H
#define PLATFORM_EXYNOS990_SOC_H

#include <stdint.h>

#define EXYNOS990_SOC_NAME "Samsung Exynos 990 (S5E9830)"

/* CPU topology: 4x Cortex-A55, 2x Cortex-A76, 2x Samsung Mongoose M5. */
#define EXYNOS990_CPU_COUNT 8U
#define EXYNOS990_CLUSTER_COUNT 3U

#define EXYNOS990_CLUSTER_SMALL 0U
#define EXYNOS990_CLUSTER_MID 1U
#define EXYNOS990_CLUSTER_BIG 2U

#define EXYNOS990_CPU_SMALL_FIRST 0U
#define EXYNOS990_CPU_SMALL_COUNT 4U
#define EXYNOS990_CPU_MID_FIRST 4U
#define EXYNOS990_CPU_MID_COUNT 2U
#define EXYNOS990_CPU_BIG_FIRST 6U
#define EXYNOS990_CPU_BIG_COUNT 2U

/* Mainline exynos990.dtsi describes the fixed oscillator as 26 MHz. */
#define EXYNOS990_OSC_HZ 26000000ULL

/* Generic SoC blocks confirmed in upstream/downstream Exynos 990 DT. */
#define EXYNOS990_CHIPID_BASE 0x10000000ULL
#define EXYNOS990_CHIPID_SIZE 0x100ULL
#define EXYNOS990_PMU_BASE 0x15860000ULL
#define EXYNOS990_PMU_SIZE 0x10000ULL
#define EXYNOS990_MCT_BASE 0x10040000ULL
#define EXYNOS990_MCT_SIZE 0x800ULL
#define EXYNOS990_WDT_CL0_BASE 0x10050000ULL
#define EXYNOS990_WDT_CL0_SIZE 0x100ULL
#define EXYNOS990_WDT_CL2_BASE 0x10060000ULL
#define EXYNOS990_WDT_CL2_SIZE 0x100ULL

/*
 * ARM GIC-400 (GICv2): no redistributors and no ITS on this SoC.  The GICC
 * window is 0x1000 bytes as declared in the Exynos 990 DT.  GIC-400 places
 * GICC_DIR (the EOImode=1 deactivate register) at GICC+0x1000, outside that
 * window.  The planned EOImode=0 flow does not list it; any EOImode=1 design
 * must first verify that 0x10103000 is mapped and accessible.  GICH/GICV are
 * hypervisor/virtualization aliases and are not normal-world driver blocks.
 */
#define EXYNOS990_GIC_DIST_BASE 0x10101000ULL
#define EXYNOS990_GIC_DIST_SIZE 0x1000ULL
#define EXYNOS990_GIC_CPU_BASE 0x10102000ULL
#define EXYNOS990_GIC_CPU_SIZE 0x1000ULL
#define EXYNOS990_GIC_HYP_BASE 0x10104000ULL
#define EXYNOS990_GIC_HYP_SIZE 0x2000ULL
#define EXYNOS990_GIC_VIRT_BASE 0x10106000ULL
#define EXYNOS990_GIC_VIRT_SIZE 0x2000ULL
#define EXYNOS990_GIC_NUM_CPUS 8U

/*
 * GIC-400 supports up to 480 SPIs.  The Exynos 990 MCT uses SPI 477, so the
 * full GIC-400 range is relevant even though many IDs are unused.
 */
#define EXYNOS990_GIC_SPI_COUNT_MAX 480U
#define EXYNOS990_GIC_SGI_COUNT 16U
#define EXYNOS990_GIC_PPI_COUNT 16U

/* GIC INTID = 16 + PPI number or 32 + SPI number; SGI IDs are 0-15 as-is.
 * These helpers do not validate their argument.  Callers must pass PPI < 16
 * or SPI < 480 (GIC-400 maximum); the highest used INTID is 509. */
static inline uint32_t
exynos990_gic_ppi_intid(uint32_t ppi)
{
	return 16U + ppi;
}

static inline uint32_t
exynos990_gic_spi_intid(uint32_t spi)
{
	return 32U + spi;
}

const char *exynos990_cpu_name(unsigned int cpu);
int exynos990_cpu_cluster(unsigned int cpu);

#endif /* PLATFORM_EXYNOS990_SOC_H */
