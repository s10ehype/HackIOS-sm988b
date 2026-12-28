#!/bin/bash
# HackIOS z3s platform test: validates platform data, config and host-compiled helpers.
set -euo pipefail
cd "$(dirname "$0")/.."

fail() { echo "z3s-platform: FAIL: $*" >&2; exit 1; }
ok() { echo "z3s-platform: ok: $*"; }

for p in \
    platform/exynos990/README.md \
    platform/exynos990/include/platform/exynos990/soc.h \
    platform/exynos990/include/platform/exynos990/gic.h \
    platform/exynos990/include/platform/exynos990/timer.h \
    platform/exynos990/include/platform/exynos990/uart.h \
    platform/exynos990/src/exynos990_platform.c \
    platform/exynos990/z3s/README.md \
    platform/exynos990/z3s/device.conf \
    platform/exynos990/z3s/platform.conf \
    platform/exynos990/z3s/include/platform/z3s.h \
    platform/exynos990/z3s/include/platform/z3s_boot.h \
    platform/exynos990/z3s/src/z3s_platform.c \
    docs/hardware/exynos990.md \
    docs/hardware/z3s.md \
    docs/porting/exynos990-xnu-audit.md \
    docs/porting/z3s-platform-design.md \
    docs/porting/z3s-boot-architecture.md \
    docs/porting/z3s-pointer-authentication.md \
    docs/porting/z3s-el1-probe-plan.md \
    docs/audits/m2-platform-audit.md; do
    [ -s "$p" ] || fail "missing or empty required file: $p"
done
ok "platform, config, EL1 probe plan and M2 documentation files exist"

# Target profile remains z3s / SM-G988B only.
# shellcheck disable=SC1091
. platform/exynos990/z3s/device.conf
# shellcheck disable=SC1091
. platform/exynos990/z3s/platform.conf
[ "$TARGET_MODEL" = "SM-G988B" ] || fail "device.conf model is $TARGET_MODEL"
[ "$TARGET_CODENAME" = "z3s" ] || fail "device.conf codename is $TARGET_CODENAME"
[ "$TARGET_SOC" = "exynos990" ] || fail "device.conf SoC is $TARGET_SOC"
[ "$PLATFORM_MODEL" = "SM-G988B" ] || fail "platform.conf model is $PLATFORM_MODEL"
[ "$PLATFORM_BOARD" = "z3s" ] || fail "platform.conf board is $PLATFORM_BOARD"
[ "$PLATFORM_SOC" = "exynos990" ] || fail "platform.conf SoC is $PLATFORM_SOC"
[ "$BOARD_COMPATIBLE" = "samsung,z3s" ] || fail "board compatible string"
[ "$SOC_COMPATIBLE" = "samsung,exynos990" ] || fail "SoC compatible string"
[ "$TARGET_NAME" = "$PLATFORM_PRODUCT" ] || fail "device.conf and platform.conf product names differ"
[ "$TARGET_CODENAME" = "$PLATFORM_BOARD" ] || fail "device.conf and platform.conf codenames differ"
[ "$TARGET_SOC" = "$PLATFORM_SOC" ] || fail "device.conf and platform.conf SoCs differ"
[ "$TARGET_DISPLAY_RESOLUTION" = "${FRAMEBUFFER_WIDTH}x${FRAMEBUFFER_HEIGHT}" ] || \
    fail "device.conf resolution differs from platform.conf framebuffer geometry"
ok "target identity is SM-G988B / z3s / Exynos 990 and config files agree"

# No duplicate assignment keys in the shell-compatible config files.
for cfg in platform/exynos990/z3s/device.conf platform/exynos990/z3s/platform.conf; do
    dups=$(sed -n 's/^\([A-Za-z_][A-Za-z0-9_]*\)=.*/\1/p' "$cfg" | sort | uniq -d)
    [ -z "$dups" ] || fail "$cfg has duplicate keys: $dups"
done
ok "configuration files have no duplicate keys"

# Representative configuration values stay consistent with the documented hardware.
[ "$CPU_COUNT" -eq 8 ] || fail "CPU_COUNT"
[ "$CPU_CLUSTER_COUNT" -eq 3 ] || fail "CPU_CLUSTER_COUNT"
(( GICD_BASE == 0x10101000 )) || fail "GICD_BASE"
(( GICC_BASE == 0x10102000 )) || fail "GICC_BASE"
(( GICH_BASE == 0x10104000 )) || fail "GICH_BASE"
(( GICV_BASE == 0x10106000 )) || fail "GICV_BASE"
[ "$GIC_NUM_CPUS" -eq 8 ] || fail "GIC_NUM_CPUS"
[ "$GIC_MAINT_PPI" -eq 9 ] || fail "GIC maintenance PPI"
[ "$GIC_MAINT_INTID" -eq 25 ] || fail "GIC maintenance INTID"
[ "$ARCH_TIMER_HZ" -eq 26000000 ] || fail "ARCH_TIMER_HZ"
[ "$ARCH_TIMER_EL1_VIRT_PPI" -eq 11 ] || fail "EL1 virtual timer PPI"
[ "$ARCH_TIMER_EL1_VIRT_INTID" -eq 27 ] || fail "EL1 virtual timer INTID"
[ "$ARCH_TIMER_EL1_PHYS_PPI" -eq 14 ] || fail "EL1 physical timer PPI"
[ "$ARCH_TIMER_EL1_PHYS_INTID" -eq 30 ] || fail "EL1 physical timer INTID"
[ "$ARCH_TIMER_EL2_PHYS_PPI" -eq 10 ] || fail "EL2 physical timer PPI"
[ "$ARCH_TIMER_EL2_PHYS_INTID" -eq 26 ] || fail "EL2 physical timer INTID"
[ "$ARCH_TIMER_EL2_VIRT_PPI" -eq 12 ] || fail "EL2 virtual timer PPI"
[ "$ARCH_TIMER_EL2_VIRT_INTID" -eq 28 ] || fail "EL2 virtual timer INTID"
[ "$ARCH_TIMER_EL3_PHYS_PPI" -eq 13 ] || fail "EL3 physical timer PPI"
[ "$ARCH_TIMER_EL3_PHYS_INTID" -eq 29 ] || fail "EL3 physical timer INTID"
(( MCT_BASE == 0x10040000 )) || fail "MCT_BASE"
(( MCT_SIZE == 0x800 )) || fail "MCT_SIZE"
[ "$MCT_SPI_FIRST" -eq 466 ] || fail "MCT_SPI_FIRST"
[ "$MCT_SPI_COUNT" -eq 12 ] || fail "MCT_SPI_COUNT"
(( UART_DBG_BASE == 0x10540000 )) || fail "UART_DBG_BASE"
(( UART_DBG_SIZE == 0x100 )) || fail "UART_DBG_SIZE"
(( UART_DBG_USI_BASE == 0x105400c0 )) || fail "UART_DBG_USI_BASE"
[ "$UART_DBG_BAUD" -eq 115200 ] || fail "UART_DBG_BAUD"
(( UART_BT_BASE == 0x10840000 )) || fail "UART_BT_BASE"
(( RAM_TOTAL_BYTES == 0x2f8000000 )) || fail "RAM_TOTAL_BYTES"
(( FRAMEBUFFER_BASE == 0xf1000000 )) || fail "FRAMEBUFFER_BASE"
(( FRAMEBUFFER_BYTES == 0x1194000 )) || fail "FRAMEBUFFER_BYTES"
[ "$FRAMEBUFFER_WIDTH" -eq 1440 ] || fail "FRAMEBUFFER_WIDTH"
[ "$FRAMEBUFFER_HEIGHT" -eq 3200 ] || fail "FRAMEBUFFER_HEIGHT"
[ "$FRAMEBUFFER_STRIDE" -eq 5760 ] || fail "FRAMEBUFFER_STRIDE"
[ "$PAGE_GRANULE_DOWNSTREAM_KB" -eq 4 ] || fail "PAGE_GRANULE_DOWNSTREAM_KB"
[ "$VA_BITS_DOWNSTREAM" -eq 39 ] || fail "VA_BITS_DOWNSTREAM"
[ "$PA_BITS_DOWNSTREAM_CONFIG" -eq 48 ] || fail "PA_BITS_DOWNSTREAM_CONFIG"
[ "$PAGE_GRANULE_XNU_PLAN_KB" -eq 4 ] || fail "PAGE_GRANULE_XNU_PLAN_KB"
[ "$PA_BITS_XNU_PLAN" -eq 40 ] || fail "PA_BITS_XNU_PLAN"
[ "$BOOT_IMAGE_VERSION" -eq 2 ] || fail "BOOT_IMAGE_VERSION"
[ "$BOOT_IMAGE_PAGE_SIZE" -eq 2048 ] || fail "BOOT_IMAGE_PAGE_SIZE"
[ "$XNU_BUILD_STATUS" = "not buildable for z3s yet" ] || fail "XNU_BUILD_STATUS overclaims support"
case "$PAC_A55_A76" in *absent*) ;; *) fail "PAC_A55_A76 must record absence" ;; esac
case "$PAC_M5" in *unconfirmed*) ;; *) fail "PAC_M5 must record that it is unconfirmed" ;; esac
case "$XNU_MACHINE_SUPPORT" in incomplete*) ;; *) fail "XNU_MACHINE_SUPPORT must record that it is incomplete" ;; esac
case "$HARDWARE_RUNTIME_STATUS" in *untested*) ;; *) fail "HARDWARE_RUNTIME_STATUS must record that it is untested" ;; esac
ok "platform.conf records verified values and incomplete status"

# Docs point to the single read-only EL1 probe plan and flag it as a plan only.
for d in \
    docs/porting/z3s-boot-architecture.md \
    docs/porting/z3s-pointer-authentication.md \
    docs/porting/z3s-platform-design.md \
    docs/hardware/exynos990.md \
    docs/hardware/z3s.md; do
    grep -q 'z3s-el1-probe-plan.md' "$d" || fail "$d does not link the EL1 probe plan"
done
grep -q '^# z3s minimal read-only EL1 probe plan' docs/porting/z3s-el1-probe-plan.md || \
    fail "probe plan heading changed"
grep -q 'plan only' docs/porting/z3s-el1-probe-plan.md || fail "probe plan must state it is a plan only"
ok "docs link the read-only EL1 probe plan"

# Build-system hooks invoke this test and do not claim a z3s kernel build.
grep -q '^platform-check:' Makefile || fail "Makefile lacks platform-check target"
grep -q 'platform-check)' build.sh || fail "build.sh lacks platform-check command"
grep -q 'tests/test_z3s_platform.sh' Makefile || fail "Makefile check does not call platform test"
grep -q 'tests/test_z3s_platform.sh' build.sh || fail "build.sh check does not call platform test"
ok "build-system hooks call the platform test"

# Compile and run host tests against the tracked platform C sources.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/test_z3s_platform.c" <<'EOF'
#include <assert.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "platform/exynos990/soc.h"
#include "platform/exynos990/gic.h"
#include "platform/exynos990/timer.h"
#include "platform/exynos990/uart.h"
#include "platform/z3s.h"
#include "platform/z3s_boot.h"

/* platform.conf numeric values must equal the tracked headers. */
_Static_assert(CONF_BOOT_IMAGE_VERSION == Z3S_BOOT_IMAGE_HEADER_VERSION, "boot image version mismatch");
_Static_assert(CONF_BOOT_IMAGE_PAGE_SIZE == Z3S_BOOT_IMAGE_PAGE_SIZE, "boot image page size mismatch");
_Static_assert(CONF_CPU_COUNT == 8 && CONF_CPU_COUNT == EXYNOS990_CPU_COUNT, "CPU count mismatch");
_Static_assert(CONF_CPU_CLUSTER_COUNT == EXYNOS990_CLUSTER_COUNT, "cluster count mismatch");
_Static_assert(CONF_GICD_BASE == EXYNOS990_GIC_DIST_BASE, "GICD base mismatch");
_Static_assert(CONF_GICC_BASE == EXYNOS990_GIC_CPU_BASE, "GICC base mismatch");
_Static_assert(CONF_GICH_BASE == EXYNOS990_GIC_HYP_BASE, "GICH base mismatch");
_Static_assert(CONF_GICV_BASE == EXYNOS990_GIC_VIRT_BASE, "GICV base mismatch");
_Static_assert(CONF_GIC_NUM_CPUS == EXYNOS990_GIC_NUM_CPUS, "GIC CPU count mismatch");
_Static_assert(CONF_GIC_MAINT_PPI == EXYNOS990_PPI_MAINT, "GIC maintenance PPI mismatch");
_Static_assert(CONF_GIC_MAINT_INTID == 16U + EXYNOS990_PPI_MAINT, "GIC maintenance INTID mismatch");
_Static_assert(CONF_ARCH_TIMER_HZ == EXYNOS990_ARCH_TIMER_HZ, "timer frequency mismatch");
_Static_assert(CONF_ARCH_TIMER_EL1_VIRT_PPI == EXYNOS990_PPI_EL1_VIRT, "EL1 virtual timer PPI mismatch");
_Static_assert(CONF_ARCH_TIMER_EL1_VIRT_INTID == 16U + EXYNOS990_PPI_EL1_VIRT, "EL1 virtual timer INTID mismatch");
_Static_assert(CONF_ARCH_TIMER_EL1_PHYS_PPI == EXYNOS990_PPI_EL1_PHYS, "EL1 physical timer PPI mismatch");
_Static_assert(CONF_ARCH_TIMER_EL1_PHYS_INTID == 16U + EXYNOS990_PPI_EL1_PHYS, "EL1 physical timer INTID mismatch");
_Static_assert(CONF_ARCH_TIMER_EL2_PHYS_PPI == EXYNOS990_PPI_EL2_PHYS, "EL2 physical timer PPI mismatch");
_Static_assert(CONF_ARCH_TIMER_EL2_PHYS_INTID == 16U + EXYNOS990_PPI_EL2_PHYS, "EL2 physical timer INTID mismatch");
_Static_assert(CONF_ARCH_TIMER_EL2_VIRT_PPI == EXYNOS990_PPI_EL2_VIRT, "EL2 virtual timer PPI mismatch");
_Static_assert(CONF_ARCH_TIMER_EL2_VIRT_INTID == 16U + EXYNOS990_PPI_EL2_VIRT, "EL2 virtual timer INTID mismatch");
_Static_assert(CONF_ARCH_TIMER_EL3_PHYS_PPI == EXYNOS990_PPI_EL3_PHYS, "EL3 physical timer PPI mismatch");
_Static_assert(CONF_ARCH_TIMER_EL3_PHYS_INTID == 16U + EXYNOS990_PPI_EL3_PHYS, "EL3 physical timer INTID mismatch");
_Static_assert(CONF_MCT_BASE == EXYNOS990_MCT_BASE, "MCT base mismatch");
_Static_assert(CONF_MCT_SIZE == EXYNOS990_MCT_SIZE, "MCT size mismatch");
_Static_assert(CONF_MCT_SPI_FIRST == EXYNOS990_MCT_GLOBAL_SPI_FIRST, "MCT first SPI mismatch");
_Static_assert(CONF_MCT_SPI_COUNT == EXYNOS990_MCT_SPI_COUNT, "MCT SPI count mismatch");
_Static_assert(CONF_UART_DBG_BASE == EXYNOS990_UART_DBG_BASE, "UART debug base mismatch");
_Static_assert(CONF_UART_DBG_SIZE == EXYNOS990_UART_DBG_SIZE, "UART debug size mismatch");
_Static_assert(CONF_UART_DBG_USI_BASE == EXYNOS990_UART_DBG_USI_BASE, "UART USI base mismatch");
_Static_assert(CONF_UART_DBG_BAUD == EXYNOS990_UART_DBG_BAUD, "UART baud mismatch");
_Static_assert(CONF_UART_BT_BASE == EXYNOS990_UART_BT_BASE, "UART BT base mismatch");
_Static_assert(CONF_RAM_TOTAL_BYTES == Z3S_RAM_TOTAL_BYTES, "RAM total mismatch");
_Static_assert(CONF_FB_BASE == Z3S_FRAMEBUFFER_BASE, "framebuffer base mismatch");
_Static_assert(CONF_FB_BYTES == Z3S_FRAMEBUFFER_BYTES, "framebuffer size mismatch");
_Static_assert(CONF_FB_WIDTH == Z3S_FRAMEBUFFER_WIDTH, "framebuffer width mismatch");
_Static_assert(CONF_FB_HEIGHT == Z3S_FRAMEBUFFER_HEIGHT, "framebuffer height mismatch");
_Static_assert(CONF_FB_STRIDE == Z3S_FRAMEBUFFER_STRIDE, "framebuffer stride mismatch");

/* CPU topology ranges are contiguous and cover all eight cores. */
_Static_assert(EXYNOS990_CPU_SMALL_FIRST + EXYNOS990_CPU_SMALL_COUNT == EXYNOS990_CPU_MID_FIRST,
    "small/mid CPU ranges not adjacent");
_Static_assert(EXYNOS990_CPU_MID_FIRST + EXYNOS990_CPU_MID_COUNT == EXYNOS990_CPU_BIG_FIRST,
    "mid/big CPU ranges not adjacent");
_Static_assert(EXYNOS990_CPU_BIG_FIRST + EXYNOS990_CPU_BIG_COUNT == EXYNOS990_CPU_COUNT,
    "big CPU range does not end at CPU count");
_Static_assert(EXYNOS990_CPU_SMALL_FIRST == 0U, "small cluster does not start at CPU 0");
_Static_assert(EXYNOS990_CPU_SMALL_COUNT == 4U, "small cluster CPU count mismatch");
_Static_assert(EXYNOS990_CPU_MID_COUNT == 2U, "mid cluster CPU count mismatch");
_Static_assert(EXYNOS990_CPU_BIG_COUNT == 2U, "big cluster CPU count mismatch");
_Static_assert(EXYNOS990_CLUSTER_SMALL < EXYNOS990_CLUSTER_COUNT &&
    EXYNOS990_CLUSTER_MID < EXYNOS990_CLUSTER_COUNT &&
    EXYNOS990_CLUSTER_BIG < EXYNOS990_CLUSTER_COUNT, "CPU cluster ID out of range");

/* Register layouts stay inside the DT-declared windows. */
_Static_assert(EXYNOS990_GIC_DIST_BASE + EXYNOS990_GIC_DIST_SIZE == EXYNOS990_GIC_CPU_BASE,
    "GICD and GICC windows are not adjacent");
_Static_assert(EXYNOS990_GIC_CPU_BASE + EXYNOS990_GIC_CPU_SIZE <= EXYNOS990_GIC_HYP_BASE,
    "GICC window overlaps or passes GICH");
_Static_assert(EXYNOS990_GIC_SGI_COUNT + EXYNOS990_GIC_PPI_COUNT + EXYNOS990_GIC_SPI_COUNT_MAX == 512U,
    "GIC INTID layout mismatch");
_Static_assert(EXYNOS990_GICD_ISENABLER + 4U * (511U / 32U) + 4U <= EXYNOS990_GIC_DIST_SIZE,
    "GICD ISENABLER window too small");
_Static_assert(EXYNOS990_GICD_ICENABLER + 4U * (511U / 32U) + 4U <= EXYNOS990_GIC_DIST_SIZE,
    "GICD ICENABLER window too small");
_Static_assert(EXYNOS990_GICD_ISPENDR + 4U * (511U / 32U) + 4U <= EXYNOS990_GIC_DIST_SIZE,
    "GICD ISPENDR window too small");
_Static_assert(EXYNOS990_GICD_ICPENDR + 4U * (511U / 32U) + 4U <= EXYNOS990_GIC_DIST_SIZE,
    "GICD ICPENDR window too small");
_Static_assert(EXYNOS990_GICD_SGIR + 4U <= EXYNOS990_GIC_DIST_SIZE, "GICD SGIR outside distributor window");
_Static_assert(EXYNOS990_GICD_IPRIORITYR + 32U + EXYNOS990_GIC_SPI_COUNT_MAX <= EXYNOS990_GIC_DIST_SIZE,
    "GICD priority window too small");
_Static_assert(EXYNOS990_GICD_ITARGETSR + 32U + EXYNOS990_GIC_SPI_COUNT_MAX <= EXYNOS990_GIC_DIST_SIZE,
    "GICD target window too small");
_Static_assert(EXYNOS990_GICD_ICFGR + 4U * ((32U + EXYNOS990_GIC_SPI_COUNT_MAX) / 16U) <= EXYNOS990_GIC_DIST_SIZE,
    "GICD config window too small");
_Static_assert(EXYNOS990_GICC_HPPIR + 4U <= EXYNOS990_GIC_CPU_SIZE, "GICC HPPIR outside CPU interface window");
_Static_assert(EXYNOS990_GIC_HYP_BASE + EXYNOS990_GIC_HYP_SIZE == EXYNOS990_GIC_VIRT_BASE,
    "GICH and GICV windows are not adjacent");
_Static_assert(EXYNOS990_UART_DBG_USI_BASE + EXYNOS990_UART_DBG_USI_SIZE <=
    EXYNOS990_UART_DBG_BASE + EXYNOS990_UART_DBG_SIZE, "UART USI outside debug UART window");
_Static_assert(EXYNOS990_MCT_GLOBAL_SPI_FIRST + EXYNOS990_MCT_GLOBAL_SPI_COUNT == EXYNOS990_MCT_LOCAL_SPI_FIRST,
    "MCT global and local SPI ranges are not adjacent");
_Static_assert(EXYNOS990_MCT_LOCAL_SPI_FIRST + EXYNOS990_MCT_LOCAL_SPI_COUNT ==
    EXYNOS990_MCT_GLOBAL_SPI_FIRST + EXYNOS990_MCT_SPI_COUNT, "MCT SPI count mismatch");
_Static_assert(EXYNOS990_MCT_GLOBAL_SPI_FIRST + EXYNOS990_MCT_SPI_COUNT <=
    EXYNOS990_GIC_SPI_COUNT_MAX, "MCT SPIs outside GIC SPI range");

static void
check_ram_banks_config(void)
{
	const char *p = CONF_RAM_BANKS;
	size_t i = 0;

	while (*p != '\0') {
		char *end;
		char *size_end;
		uint64_t base;
		uint64_t size;

		assert(i < Z3S_RAM_BANK_COUNT);
		base = strtoull(p, &end, 0);
		assert(end != p && *end == '+');
		size = strtoull(end + 1, &size_end, 0);
		assert(size_end != end + 1);
		assert(z3s_ram_banks[i].base == base);
		assert(z3s_ram_banks[i].size == size);
		i++;
		if (*size_end == ',') {
			p = size_end + 1;
		} else {
			assert(*size_end == '\0');
			p = size_end;
		}
	}
	assert(i == Z3S_RAM_BANK_COUNT);
}

static void
check_reserved_table(void)
{
	size_t i;
	unsigned int outside = 0;

	for (i = 0; i < z3s_reserved_region_count; i++) {
		const struct z3s_memory_region *a = &z3s_reserved_regions[i];
		uint64_t end;
		int inside_bank = 0;
		size_t j;

		assert(a->name != NULL && a->name[0] != '\0');
		assert(a->size != 0);
		assert(a->base <= UINT64_MAX - a->size);
		assert((unsigned int)a->kind <= (unsigned int)Z3S_REGION_DEBUG);
		assert((unsigned int)a->evidence <= (unsigned int)Z3S_EVIDENCE_UNCONFIRMED);
		end = a->base + a->size;
		for (j = 0; j < Z3S_RAM_BANK_COUNT; j++) {
			uint64_t bank_end = z3s_ram_banks[j].base + z3s_ram_banks[j].size;

			if (a->base >= z3s_ram_banks[j].base && end <= bank_end) {
				inside_bank = 1;
				break;
			}
		}
		if (!inside_bank) {
			/* Only the EL3 monitor hole is allowed outside a RAM bank. */
			outside++;
			assert(strcmp(a->name, "EL3 secure monitor reservation") == 0);
			assert(a->base == 0xBAB00000ULL);
			assert(a->size == 0x05500000ULL);
			for (j = 0; j < Z3S_RAM_BANK_COUNT; j++) {
				uint64_t bank_end = z3s_ram_banks[j].base + z3s_ram_banks[j].size;

				assert(end <= z3s_ram_banks[j].base || bank_end <= a->base);
			}
		}
		if (i > 0) {
			const struct z3s_memory_region *prev = &z3s_reserved_regions[i - 1];

			/* Sorted by base address and non-overlapping. */
			assert(prev->base + prev->size <= a->base);
		}
	}
	assert(outside == 1U);
}

int
main(void)
{
	unsigned int cpu;
	size_t i;

	/* platform.conf strings must equal the tracked headers. */
	assert(strcmp(EXYNOS990_SOC_NAME, CONF_PLATFORM_SOC_NAME) == 0);
	assert(strcmp(Z3S_MODEL, CONF_PLATFORM_MODEL) == 0);
	assert(strcmp(Z3S_CODENAME, CONF_PLATFORM_BOARD) == 0);
	assert(strcmp(Z3S_PRODUCT_NAME, CONF_PLATFORM_PRODUCT) == 0);
	assert(strcmp(Z3S_BOARD_COMPATIBLE, CONF_BOARD_COMPATIBLE) == 0);
	assert(strcmp(Z3S_SOC_COMPATIBLE, CONF_SOC_COMPATIBLE) == 0);

	for (cpu = 0; cpu < EXYNOS990_CPU_COUNT; cpu++) {
		assert(exynos990_cpu_cluster(cpu) >= 0);
		assert(exynos990_cpu_name(cpu) != NULL);
	}
	assert(exynos990_cpu_cluster(0) == (int)EXYNOS990_CLUSTER_SMALL);
	assert(exynos990_cpu_cluster(3) == (int)EXYNOS990_CLUSTER_SMALL);
	assert(exynos990_cpu_cluster(4) == (int)EXYNOS990_CLUSTER_MID);
	assert(exynos990_cpu_cluster(5) == (int)EXYNOS990_CLUSTER_MID);
	assert(exynos990_cpu_cluster(6) == (int)EXYNOS990_CLUSTER_BIG);
	assert(exynos990_cpu_cluster(7) == (int)EXYNOS990_CLUSTER_BIG);
	assert(exynos990_cpu_cluster(8) == -1);
	assert(exynos990_cpu_cluster(1000) == -1);
	assert(strcmp(exynos990_cpu_name(0), "Cortex-A55") == 0);
	assert(strcmp(exynos990_cpu_name(4), "Cortex-A76") == 0);
	assert(strcmp(exynos990_cpu_name(6), "Mongoose-M5") == 0);
	assert(exynos990_cpu_name(8) == NULL);

	assert(exynos990_gic_ppi_intid(9) == 25U);
	assert(exynos990_gic_ppi_intid(11) == 27U);
	assert(exynos990_gic_ppi_intid(14) == 30U);
	assert(exynos990_gic_ppi_intid(15) == 31U);
	assert(exynos990_gic_spi_intid(466) == 498U);
	assert(exynos990_gic_spi_intid(477) == 509U);
	assert(exynos990_gic_spi_intid(479) == 511U);
	assert(exynos990_gic_ppi_intid(CONF_GIC_MAINT_PPI) == CONF_GIC_MAINT_INTID);
	assert(exynos990_gic_ppi_intid(CONF_ARCH_TIMER_EL1_VIRT_PPI) == CONF_ARCH_TIMER_EL1_VIRT_INTID);
	assert(exynos990_gic_ppi_intid(CONF_ARCH_TIMER_EL1_PHYS_PPI) == CONF_ARCH_TIMER_EL1_PHYS_INTID);
	assert(exynos990_gic_ppi_intid(CONF_ARCH_TIMER_EL2_PHYS_PPI) == CONF_ARCH_TIMER_EL2_PHYS_INTID);
	assert(exynos990_gic_ppi_intid(CONF_ARCH_TIMER_EL2_VIRT_PPI) == CONF_ARCH_TIMER_EL2_VIRT_INTID);
	assert(exynos990_gic_ppi_intid(CONF_ARCH_TIMER_EL3_PHYS_PPI) == CONF_ARCH_TIMER_EL3_PHYS_INTID);

	assert(exynos990_gicd_isenabler_offset(466) == 0x138U);
	assert(exynos990_gicd_ipriorityr_offset(466) == 0x5D2U);
	assert(exynos990_gicd_itargetsr_offset(466) == 0x9D2U);
	assert(exynos990_gicd_icfgr_offset(466) == 0xC74U);
	assert(exynos990_gicd_icenabler_offset(32) == 0x184U);
	assert(exynos990_gicd_isenabler_offset(511) == 0x13CU);
	assert(exynos990_gicd_ipriorityr_offset(511) == 0x5FFU);
	assert(exynos990_gicd_itargetsr_offset(511) == 0x9FFU);
	assert(exynos990_gicd_icfgr_offset(511) == 0xC7CU);

	assert(EXYNOS990_PPI_EL1_VIRT == 11U);
	assert(EXYNOS990_PPI_EL2_VIRT == 12U);
	assert(EXYNOS990_MCT_GLOBAL_SPI_FIRST + EXYNOS990_MCT_GLOBAL_SPI_COUNT == 470U);
	assert(EXYNOS990_MCT_LOCAL_SPI_FIRST + EXYNOS990_MCT_LOCAL_SPI_COUNT == 478U);
	assert(EXYNOS990_MCT_GLOBAL_SPI_FIRST + EXYNOS990_MCT_SPI_COUNT == 478U);
	assert(EXYNOS990_UART_DBG_BASE + EXYNOS990_UART_DBG_USI_SIZE <= EXYNOS990_UART_DBG_BASE + 0x100U);
	assert(EXYNOS990_UART_DBG_USI_BASE == EXYNOS990_UART_DBG_BASE + 0xC0U);
	assert(EXYNOS990_UART_DBG_FIFO_BYTES == 256U);

	assert(sizeof(z3s_ram_banks) / sizeof(z3s_ram_banks[0]) == Z3S_RAM_BANK_COUNT);
	check_ram_banks_config();
	for (i = 0; i < Z3S_RAM_BANK_COUNT; i++) {
		assert(z3s_ram_banks[i].base != 0);
		assert(z3s_ram_banks[i].size != 0);
		assert(z3s_ram_banks[i].base <= UINT64_MAX - z3s_ram_banks[i].size);
		assert(z3s_ram_banks[i].name != NULL && z3s_ram_banks[i].name[0] != '\0');
		assert(z3s_ram_banks[i].kind == Z3S_REGION_USABLE_RAM);
		assert(z3s_ram_banks[i].evidence == Z3S_EVIDENCE_OBSERVED);
	}
	check_reserved_table();
	assert(z3s_ram_banks[0].base == Z3S_RAM_BANK_0_BASE);
	assert(z3s_ram_banks[0].size == Z3S_RAM_BANK_0_SIZE);
	assert(z3s_ram_banks[1].base == Z3S_RAM_BANK_1_BASE);
	assert(z3s_ram_banks[1].size == Z3S_RAM_BANK_1_SIZE);
	assert(z3s_ram_banks[2].base == Z3S_RAM_BANK_2_BASE);
	assert(z3s_ram_banks[2].size == Z3S_RAM_BANK_2_SIZE);
	assert(z3s_ram_banks[3].base == Z3S_RAM_BANK_3_BASE);
	assert(z3s_ram_banks[3].size == Z3S_RAM_BANK_3_SIZE);
	for (i = 1; i < Z3S_RAM_BANK_COUNT; i++) {
		assert(z3s_ram_banks[i - 1].base + z3s_ram_banks[i - 1].size <=
		    z3s_ram_banks[i].base);
	}
	assert(z3s_ram_total_bytes() == 0x2F8000000ULL);
	assert(z3s_ram_total_bytes() == Z3S_RAM_TOTAL_BYTES);
	assert(Z3S_RAM_BANK_3_BASE + Z3S_RAM_BANK_3_SIZE == 0xB00000000ULL);
	assert(Z3S_RAM_BANK_3_BASE + Z3S_RAM_BANK_3_SIZE <= (1ULL << 36));

	assert(z3s_reserved_status(0x80000000ULL, 0x1000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0x80001000ULL, 0x1000ULL) == Z3S_RANGE_NOT_RESERVED);
	assert(z3s_reserved_status(0x80100000ULL, 0x1000ULL) == Z3S_RANGE_NOT_RESERVED);
	assert(z3s_reserved_status(0x83C80000ULL, 0x00200000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0x91200000ULL, 0x01000000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0x96000000ULL, 0x03200000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0x99200000ULL, 0x1000ULL) == Z3S_RANGE_NOT_RESERVED);
	assert(z3s_reserved_status(0xBAB00000ULL, 0x05500000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0xC1800000ULL, 0x00300000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0xC3000000ULL, 0x00080000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0xC3080000ULL, 0x1000ULL) == Z3S_RANGE_NOT_RESERVED);
	assert(z3s_reserved_status(0xED210000ULL, 0x00100000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0xED30FFFFULL, 1ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0xED312000ULL, 0x1000ULL) == Z3S_RANGE_NOT_RESERVED);
	assert(z3s_reserved_status(0xF4200000ULL, 0x00800000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0xF4A00000ULL, 0x1000ULL) == Z3S_RANGE_NOT_RESERVED);
	assert(z3s_reserved_status(0xF7FB0000ULL, 0x02A50000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0xFD900000ULL, 0x02700000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0xFD8FF000ULL, 0x2000ULL) == Z3S_RANGE_PARTIAL);
	assert(z3s_reserved_status(0x880000000ULL, 0x0AD00000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0x88AD00000ULL, 0x1000ULL) == Z3S_RANGE_NOT_RESERVED);
	assert(z3s_reserved_status(0xAFE800000ULL, 0x01800000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0xF1000000ULL, 0x1194000ULL) == Z3S_RANGE_RESERVED);
	assert(z3s_reserved_status(0xF1000000ULL - 0x1000ULL, 0x2000ULL) == Z3S_RANGE_PARTIAL);
	assert(z3s_reserved_status(Z3S_RAM_BANK_1_BASE, Z3S_RAM_BANK_1_SIZE) == Z3S_RANGE_PARTIAL);
	/* Holes outside the tracked reservation table are still not usable RAM. */
	assert(z3s_reserved_status(0xC0000000ULL, 0x01200000ULL) == Z3S_RANGE_NOT_RESERVED);
	assert(z3s_reserved_status(0xE0000000ULL, 0x01900000ULL) == Z3S_RANGE_NOT_RESERVED);
	assert(z3s_reserved_status(0x80000000ULL, 0) == Z3S_RANGE_INVALID);
	assert(z3s_reserved_status(UINT64_MAX, 2) == Z3S_RANGE_INVALID);

	assert(strcmp(z3s_evidence_name(Z3S_EVIDENCE_UPSTREAM), "upstream-source") == 0);
	assert(strcmp(z3s_evidence_name(Z3S_EVIDENCE_VENDOR), "vendor-source") == 0);
	assert(strcmp(z3s_evidence_name(Z3S_EVIDENCE_OBSERVED), "z3s-observed") == 0);
	assert(strcmp(z3s_evidence_name(Z3S_EVIDENCE_UNCONFIRMED), "unconfirmed") == 0);
	assert(z3s_evidence_name((enum z3s_evidence)99) == NULL);

	assert(Z3S_BOOT_IMAGE_HEADER_VERSION == 2U);
	assert(Z3S_BOOT_IMAGE_PAGE_SIZE == 2048U);
	assert(Z3S_SAMSUNG_KERNEL_LOAD_ADDR == 0x10008000ULL);
	assert(Z3S_SAMSUNG_DTB_LOAD_ADDR == 0x10000000ULL);
	assert(Z3S_DT_TABLE_MAGIC == 0xD7B7AB1EU);
	assert(Z3S_FRAMEBUFFER_WIDTH * 4U == Z3S_FRAMEBUFFER_STRIDE);
	assert((uint64_t)Z3S_FRAMEBUFFER_STRIDE * Z3S_FRAMEBUFFER_HEIGHT ==
	    Z3S_FRAMEBUFFER_BYTES);
	return 0;
}
EOF

cc=${CC:-cc}
"$cc" -std=c11 -Wall -Wextra -Werror -pedantic \
    -DCONF_BOOT_IMAGE_VERSION="$BOOT_IMAGE_VERSION" \
    -DCONF_BOOT_IMAGE_PAGE_SIZE="$BOOT_IMAGE_PAGE_SIZE" \
    -DCONF_CPU_COUNT="$CPU_COUNT" \
    -DCONF_CPU_CLUSTER_COUNT="$CPU_CLUSTER_COUNT" \
    -DCONF_GICD_BASE="$GICD_BASE" \
    -DCONF_GICC_BASE="$GICC_BASE" \
    -DCONF_GICH_BASE="$GICH_BASE" \
    -DCONF_GICV_BASE="$GICV_BASE" \
    -DCONF_GIC_NUM_CPUS="$GIC_NUM_CPUS" \
    -DCONF_GIC_MAINT_PPI="$GIC_MAINT_PPI" \
    -DCONF_GIC_MAINT_INTID="$GIC_MAINT_INTID" \
    -DCONF_ARCH_TIMER_HZ="$ARCH_TIMER_HZ" \
    -DCONF_ARCH_TIMER_EL1_VIRT_PPI="$ARCH_TIMER_EL1_VIRT_PPI" \
    -DCONF_ARCH_TIMER_EL1_VIRT_INTID="$ARCH_TIMER_EL1_VIRT_INTID" \
    -DCONF_ARCH_TIMER_EL1_PHYS_PPI="$ARCH_TIMER_EL1_PHYS_PPI" \
    -DCONF_ARCH_TIMER_EL1_PHYS_INTID="$ARCH_TIMER_EL1_PHYS_INTID" \
    -DCONF_ARCH_TIMER_EL2_PHYS_PPI="$ARCH_TIMER_EL2_PHYS_PPI" \
    -DCONF_ARCH_TIMER_EL2_PHYS_INTID="$ARCH_TIMER_EL2_PHYS_INTID" \
    -DCONF_ARCH_TIMER_EL2_VIRT_PPI="$ARCH_TIMER_EL2_VIRT_PPI" \
    -DCONF_ARCH_TIMER_EL2_VIRT_INTID="$ARCH_TIMER_EL2_VIRT_INTID" \
    -DCONF_ARCH_TIMER_EL3_PHYS_PPI="$ARCH_TIMER_EL3_PHYS_PPI" \
    -DCONF_ARCH_TIMER_EL3_PHYS_INTID="$ARCH_TIMER_EL3_PHYS_INTID" \
    -DCONF_MCT_BASE="$MCT_BASE" \
    -DCONF_MCT_SIZE="$MCT_SIZE" \
    -DCONF_MCT_SPI_FIRST="$MCT_SPI_FIRST" \
    -DCONF_MCT_SPI_COUNT="$MCT_SPI_COUNT" \
    -DCONF_UART_DBG_BASE="$UART_DBG_BASE" \
    -DCONF_UART_DBG_SIZE="$UART_DBG_SIZE" \
    -DCONF_UART_DBG_USI_BASE="$UART_DBG_USI_BASE" \
    -DCONF_UART_DBG_BAUD="$UART_DBG_BAUD" \
    -DCONF_UART_BT_BASE="$UART_BT_BASE" \
    -DCONF_RAM_TOTAL_BYTES="$RAM_TOTAL_BYTES" \
    -DCONF_FB_BASE="$FRAMEBUFFER_BASE" \
    -DCONF_FB_BYTES="$FRAMEBUFFER_BYTES" \
    -DCONF_FB_WIDTH="$FRAMEBUFFER_WIDTH" \
    -DCONF_FB_HEIGHT="$FRAMEBUFFER_HEIGHT" \
    -DCONF_FB_STRIDE="$FRAMEBUFFER_STRIDE" \
    -DCONF_RAM_BANKS="\"$RAM_BANKS\"" \
    -DCONF_PLATFORM_MODEL="\"$PLATFORM_MODEL\"" \
    -DCONF_PLATFORM_BOARD="\"$PLATFORM_BOARD\"" \
    -DCONF_PLATFORM_PRODUCT="\"$PLATFORM_PRODUCT\"" \
    -DCONF_PLATFORM_SOC_NAME="\"$PLATFORM_SOC_NAME\"" \
    -DCONF_BOARD_COMPATIBLE="\"$BOARD_COMPATIBLE\"" \
    -DCONF_SOC_COMPATIBLE="\"$SOC_COMPATIBLE\"" \
    -Iplatform/exynos990/include \
    -Iplatform/exynos990/z3s/include \
    platform/exynos990/src/exynos990_platform.c \
    platform/exynos990/z3s/src/z3s_platform.c \
    "$tmp/test_z3s_platform.c" \
    -o "$tmp/test_z3s_platform"
"$tmp/test_z3s_platform"
ok "host-compiled platform data and helpers pass"
