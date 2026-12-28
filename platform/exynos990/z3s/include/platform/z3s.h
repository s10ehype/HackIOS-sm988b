/*
 * Galaxy S20 Ultra 5G (SM-G988B, z3s) board data.
 *
 * Memory descriptors and evidence labels for the 12 GB SM-G988B variant.
 * The values come from the documented sources in docs/hardware/exynos990.md
 * and docs/hardware/z3s.md.  Read-only platform data only: no boot code, MMU
 * setup, allocator or hardware driver is implemented here.
 */
#ifndef PLATFORM_Z3S_H
#define PLATFORM_Z3S_H

#include <stddef.h>
#include <stdint.h>

#include "platform/exynos990/soc.h"

#define Z3S_MODEL "SM-G988B"
#define Z3S_CODENAME "z3s"
#define Z3S_PRODUCT_NAME "Galaxy S20 Ultra 5G"
#define Z3S_BOARD_COMPATIBLE "samsung,z3s"
#define Z3S_SOC_COMPATIBLE "samsung,exynos990"

/* Bootloader-lit simple framebuffer reported by the community z3s port.
 * Observed, not measured: validate base, geometry and format from the live
 * FDT before any write. */
#define Z3S_FRAMEBUFFER_BASE 0xF1000000ULL
#define Z3S_FRAMEBUFFER_WIDTH 1440U
#define Z3S_FRAMEBUFFER_HEIGHT 3200U
#define Z3S_FRAMEBUFFER_STRIDE 5760U
#define Z3S_FRAMEBUFFER_BYTES 0x01194000ULL

/* 12 GB SM-G988B public RAM map as observed in /proc/iomem and the downstream DT. */
#define Z3S_RAM_BANK_COUNT 4U
#define Z3S_RAM_BANK_0_BASE 0x0000000080000000ULL
#define Z3S_RAM_BANK_0_SIZE 0x000000003AB00000ULL
#define Z3S_RAM_BANK_1_BASE 0x00000000C1200000ULL
#define Z3S_RAM_BANK_1_SIZE 0x000000001EE00000ULL
#define Z3S_RAM_BANK_2_BASE 0x00000000E1900000ULL
#define Z3S_RAM_BANK_2_SIZE 0x000000001E700000ULL
#define Z3S_RAM_BANK_3_BASE 0x0000000880000000ULL
#define Z3S_RAM_BANK_3_SIZE 0x0000000280000000ULL

#define Z3S_RAM_TOTAL_BYTES 0x00000002F8000000ULL

enum z3s_region_kind {
	Z3S_REGION_USABLE_RAM = 0,
	Z3S_REGION_FIRMWARE,
	Z3S_REGION_SECURE_FIRMWARE,
	Z3S_REGION_EL2,
	Z3S_REGION_DISPLAY,
	Z3S_REGION_PERIPHERAL_MEMORY,
	Z3S_REGION_DEBUG,
};

/*
 * Evidence classes.  "Upstream" and "vendor" mean a value exists in the named
 * source tree, not that this project has measured it on a phone.  "Observed"
 * means a community z3s port or live-device report.  "Unconfirmed" means it is
 * kept only as a lead and must not drive runtime code.
 */
enum z3s_evidence {
	Z3S_EVIDENCE_UPSTREAM = 0,
	Z3S_EVIDENCE_VENDOR,
	Z3S_EVIDENCE_OBSERVED,
	Z3S_EVIDENCE_UNCONFIRMED,
};

struct z3s_memory_region {
	uint64_t base;
	uint64_t size;
	const char *name;
	enum z3s_region_kind kind;
	enum z3s_evidence evidence;
};

enum z3s_range_status {
	Z3S_RANGE_INVALID = 0,
	Z3S_RANGE_NOT_RESERVED,
	Z3S_RANGE_RESERVED,
	Z3S_RANGE_PARTIAL,
};

/*
 * Fixed/tracked reservations from downstream rmem and community reports.
 * The table is sorted and non-overlapping; all entries are inside a RAM bank
 * except the EL3 secure-monitor reservation at 0xBAB00000.  The live FDT is
 * authoritative: downstream rmem also has dynamic size/alloc-ranges nodes
 * (ion_video_stream, ion_crypto, ion_npu_fw, abox_dbg, abox_slog, vts_rmem,
 * dp_ado_rmem, camera_heap and ion-hpa-heap children) that are not listed
 * here and need live-FDT resolution.  Bootloader settings can override the
 * downstream defaults.
 */
extern const struct z3s_memory_region z3s_ram_banks[Z3S_RAM_BANK_COUNT];
extern const struct z3s_memory_region z3s_reserved_regions[];
extern const size_t z3s_reserved_region_count;

const char *z3s_evidence_name(enum z3s_evidence evidence);
uint64_t z3s_ram_total_bytes(void);

/*
 * Classify [base, base + size) against z3s_reserved_regions[] only.
 * Z3S_RANGE_NOT_RESERVED means no tracked reservation overlaps the range; it
 * does not mean the range is usable RAM.  Callers must also check that the
 * range lies inside z3s_ram_banks[].  For example the holes
 * 0xC0000000-0xC1200000 and 0xE0000000-0xE1900000 return NOT_RESERVED.
 */
enum z3s_range_status z3s_reserved_status(uint64_t base, uint64_t size);

#endif /* PLATFORM_Z3S_H */
