/*
 * Generic Exynos 990 platform lookup helpers.
 *
 * Host-testable data only; these helpers do not touch hardware.
 */
#include <stddef.h>

#include "platform/exynos990/soc.h"

int
exynos990_cpu_cluster(unsigned int cpu)
{
	/* The static asserts in the platform test keep these ranges contiguous. */
	if (cpu < EXYNOS990_CPU_SMALL_FIRST + EXYNOS990_CPU_SMALL_COUNT) {
		return (int)EXYNOS990_CLUSTER_SMALL;
	}
	if (cpu < EXYNOS990_CPU_MID_FIRST + EXYNOS990_CPU_MID_COUNT) {
		return (int)EXYNOS990_CLUSTER_MID;
	}
	if (cpu < EXYNOS990_CPU_BIG_FIRST + EXYNOS990_CPU_BIG_COUNT) {
		return (int)EXYNOS990_CLUSTER_BIG;
	}
	return -1;
}

const char *
exynos990_cpu_name(unsigned int cpu)
{
	switch (exynos990_cpu_cluster(cpu)) {
	case (int)EXYNOS990_CLUSTER_SMALL:
		return "Cortex-A55";
	case (int)EXYNOS990_CLUSTER_MID:
		return "Cortex-A76";
	case (int)EXYNOS990_CLUSTER_BIG:
		return "Mongoose-M5";
	default:
		return NULL;
	}
}
