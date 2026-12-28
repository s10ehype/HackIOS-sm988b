/*
 * Galaxy S20 Ultra 5G (SM-G988B, z3s) read-only platform descriptors.
 *
 * Host-testable data only; no hardware is accessed.
 */
#include <stddef.h>
#include <stdint.h>

#include "platform/z3s.h"

const struct z3s_memory_region z3s_ram_banks[Z3S_RAM_BANK_COUNT] = {
	{
		.base = Z3S_RAM_BANK_0_BASE,
		.size = Z3S_RAM_BANK_0_SIZE,
		.name = "low RAM bank 0",
		.kind = Z3S_REGION_USABLE_RAM,
		.evidence = Z3S_EVIDENCE_OBSERVED,
	},
	{
		.base = Z3S_RAM_BANK_1_BASE,
		.size = Z3S_RAM_BANK_1_SIZE,
		.name = "low RAM bank 1",
		.kind = Z3S_REGION_USABLE_RAM,
		.evidence = Z3S_EVIDENCE_OBSERVED,
	},
	{
		.base = Z3S_RAM_BANK_2_BASE,
		.size = Z3S_RAM_BANK_2_SIZE,
		.name = "low RAM bank 2",
		.kind = Z3S_REGION_USABLE_RAM,
		.evidence = Z3S_EVIDENCE_OBSERVED,
	},
	{
		.base = Z3S_RAM_BANK_3_BASE,
		.size = Z3S_RAM_BANK_3_SIZE,
		.name = "high RAM bank (12 GB layout)",
		.kind = Z3S_REGION_USABLE_RAM,
		.evidence = Z3S_EVIDENCE_OBSERVED,
	},
};

/* Sorted by base address.  All ranges except the EL3 reservation are inside a
 * declared RAM bank.  Live FDT reserved-memory data is authoritative; this
 * table records fixed/tracked ranges only. */
const struct z3s_memory_region z3s_reserved_regions[] = {
	{
		.base = 0x0000000080000000ULL,
		.size = 0x0000000000001000ULL,
		.name = "sec_debug_magic",
		.kind = Z3S_REGION_DEBUG,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x0000000083C80000ULL,
		.size = 0x00200000ULL,
		.name = "EL2 code window A",
		.kind = Z3S_REGION_EL2,
		.evidence = Z3S_EVIDENCE_OBSERVED,
	},
	{
		.base = 0x0000000091200000ULL,
		.size = 0x0000000001000000ULL,
		.name = "Samsung RAM console (sec_debug_next)",
		.kind = Z3S_REGION_DEBUG,
		.evidence = Z3S_EVIDENCE_OBSERVED,
	},
	{
		.base = 0x0000000096000000ULL,
		.size = 0x03200000ULL,
		.name = "secure camera ION heap",
		.kind = Z3S_REGION_SECURE_FIRMWARE,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000BAB00000ULL,
		.size = 0x05500000ULL,
		.name = "EL3 secure monitor reservation",
		.kind = Z3S_REGION_SECURE_FIRMWARE,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000C1400000ULL,
		.size = 0x00200000ULL,
		.name = "EL2 code window B",
		.kind = Z3S_REGION_EL2,
		.evidence = Z3S_EVIDENCE_OBSERVED,
	},
	{
		.base = 0x00000000C1800000ULL,
		.size = 0x00300000ULL,
		.name = "EL2 S2MPU table",
		.kind = Z3S_REGION_EL2,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000C3000000ULL,
		.size = 0x0000000000080000ULL,
		.name = "Samsung seclog buffer",
		.kind = Z3S_REGION_SECURE_FIRMWARE,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000D0000000ULL,
		.size = 0x0000000004000000ULL,
		.name = "modem CP packet window",
		.kind = Z3S_REGION_PERIPHERAL_MEMORY,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000EB308000ULL,
		.size = 0x0000000000008000ULL,
		.name = "DSS pstore log",
		.kind = Z3S_REGION_DEBUG,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000EB310000ULL,
		.size = 0x01500000ULL,
		.name = "DSS S2D log",
		.kind = Z3S_REGION_DEBUG,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000EC810000ULL,
		.size = 0x00A00000ULL,
		.name = "DSS array-dump panic log",
		.kind = Z3S_REGION_DEBUG,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000ED210000ULL,
		.size = 0x0000000000100000ULL,
		.name = "Samsung camera log",
		.kind = Z3S_REGION_DEBUG,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000ED310000ULL,
		.size = 0x0000000000002000ULL,
		.name = "TEEGRIS reserved memory",
		.kind = Z3S_REGION_SECURE_FIRMWARE,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000F0000000ULL,
		.size = 0x0000000000800000ULL,
		.name = "modem CP IPC window",
		.kind = Z3S_REGION_PERIPHERAL_MEMORY,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000F1000000ULL,
		.size = Z3S_FRAMEBUFFER_BYTES,
		.name = "bootloader framebuffer",
		.kind = Z3S_REGION_DISPLAY,
		.evidence = Z3S_EVIDENCE_OBSERVED,
	},
	{
		.base = 0x00000000F4200000ULL,
		.size = 0x0000000000800000ULL,
		.name = "ABOX PCI reserved memory",
		.kind = Z3S_REGION_FIRMWARE,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000F6200000ULL,
		.size = 0x0000000000001000ULL,
		.name = "modem CP MSI window",
		.kind = Z3S_REGION_PERIPHERAL_MEMORY,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000F7200000ULL,
		.size = 0x0000000000001000ULL,
		.name = "Wi-Fi PCIe MSI window",
		.kind = Z3S_REGION_PERIPHERAL_MEMORY,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000F7FB0000ULL,
		.size = 0x0000000002A50000ULL,
		.name = "ABOX audio reserved memory",
		.kind = Z3S_REGION_FIRMWARE,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x00000000FD900000ULL,
		.size = 0x02700000ULL,
		.name = "DSS log block",
		.kind = Z3S_REGION_DEBUG,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x0000000880000000ULL,
		.size = 0x0AD00000ULL,
		.name = "sec_rdx_bootdev reservation",
		.kind = Z3S_REGION_FIRMWARE,
		.evidence = Z3S_EVIDENCE_VENDOR,
	},
	{
		.base = 0x0000000AFE800000ULL,
		.size = 0x01800000ULL,
		.name = "EL2 early memory at top of 12 GB DRAM",
		.kind = Z3S_REGION_EL2,
		.evidence = Z3S_EVIDENCE_OBSERVED,
	},
};

const size_t z3s_reserved_region_count =
    sizeof(z3s_reserved_regions) / sizeof(z3s_reserved_regions[0]);

const char *
z3s_evidence_name(enum z3s_evidence evidence)
{
	switch (evidence) {
	case Z3S_EVIDENCE_UPSTREAM:
		return "upstream-source";
	case Z3S_EVIDENCE_VENDOR:
		return "vendor-source";
	case Z3S_EVIDENCE_OBSERVED:
		return "z3s-observed";
	case Z3S_EVIDENCE_UNCONFIRMED:
		return "unconfirmed";
	default:
		return NULL;
	}
}

uint64_t
z3s_ram_total_bytes(void)
{
	uint64_t total = 0;
	size_t i;

	for (i = 0; i < Z3S_RAM_BANK_COUNT; i++) {
		total += z3s_ram_banks[i].size;
	}
	return total;
}

enum z3s_range_status
z3s_reserved_status(uint64_t base, uint64_t size)
{
	uint64_t end;
	size_t i;

	if (size == 0 || base > UINT64_MAX - size) {
		return Z3S_RANGE_INVALID;
	}
	end = base + size;

	for (i = 0; i < z3s_reserved_region_count; i++) {
		const struct z3s_memory_region *region = &z3s_reserved_regions[i];
		uint64_t region_end = region->base + region->size;

		if (base < region_end && region->base < end) {
			if (base >= region->base && end <= region_end) {
				return Z3S_RANGE_RESERVED;
			}
			return Z3S_RANGE_PARTIAL;
		}
	}
	return Z3S_RANGE_NOT_RESERVED;
}
