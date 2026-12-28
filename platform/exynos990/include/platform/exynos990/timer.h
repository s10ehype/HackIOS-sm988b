/*
 * Exynos 990 generic timer and MCT constants.
 *
 * Source: Linux mainline exynos990.dtsi and Samsung downstream exynos9830.dts.
 * No timer setup or clockevent implementation is present here.
 */
#ifndef PLATFORM_EXYNOS990_TIMER_H
#define PLATFORM_EXYNOS990_TIMER_H

#include "platform/exynos990/soc.h"

/* Architected timer input frequency.  Mainline DT supplies 26 MHz explicitly
 * and comments that the stock Samsung bootloader does not configure
 * CNTFRQ_EL0.  lk3rd passes a 26 MHz override to arm_generic_timer_init(),
 * which does not read or write CNTFRQ_EL0 when an override is given.  This is
 * strongly supported source evidence, not a measurement: the EL1 probe must
 * read CNTFRQ_EL0 and must not assume 26 MHz if it reads 0. */
#define EXYNOS990_ARCH_TIMER_HZ EXYNOS990_OSC_HZ

/*
 * PPI numbers (INTID = 16 + PPI).  The mainline DT lists the timer interrupts
 * in the order secure physical (13), non-secure physical (14), virtual (11),
 * hypervisor physical (10), hypervisor virtual (12); the list below is ordered
 * by PPI number.
 */
#define EXYNOS990_PPI_MAINT 9U          /* INTID 25, GIC maintenance */
#define EXYNOS990_PPI_EL2_PHYS 10U      /* INTID 26, hypervisor physical */
#define EXYNOS990_PPI_EL1_VIRT 11U      /* INTID 27, virtual */
#define EXYNOS990_PPI_EL2_VIRT 12U      /* INTID 28, hypervisor virtual */
#define EXYNOS990_PPI_EL3_PHYS 13U      /* INTID 29, secure physical */
#define EXYNOS990_PPI_EL1_PHYS 14U      /* INTID 30, non-secure physical */

/* MCT: 4 global and 8 local timers, level-high SPIs 466..477. */
#define EXYNOS990_MCT_GLOBAL_SPI_FIRST 466U
#define EXYNOS990_MCT_GLOBAL_SPI_COUNT 4U
#define EXYNOS990_MCT_LOCAL_SPI_FIRST 470U
#define EXYNOS990_MCT_LOCAL_SPI_COUNT 8U
#define EXYNOS990_MCT_SPI_COUNT 12U

#endif /* PLATFORM_EXYNOS990_TIMER_H */
