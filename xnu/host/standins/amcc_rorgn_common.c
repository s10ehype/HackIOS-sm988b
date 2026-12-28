/*
 * Build-only stand-in for Apple's withheld osfmk/arm64/amcc_rorgn_common.c.
 * Apple omitted the AMCC/CTRR read-only region implementation from the XNU
 * 12377.121.6 source drop, but the nos_arm_asm configuration still lists it.
 * The M1 baseline links with this stand-in so that the open-source pmap and
 * asm code can build.  It is not a working CTRR implementation and is not
 * validated on Apple hardware.
 */
#include <sys/cdefs.h>
#include <stdbool.h>
#include <mach/vm_types.h>
#include <arm64/amcc_rorgn.h>

/* No CTRR region is registered in the build-only baseline. */
vm_offset_t rorgn_begin = 0;
vm_offset_t rorgn_end = 0;

void
rorgn_stash_range(void)
{
}

void
rorgn_lockdown(void)
{
}

bool
rorgn_contains(vm_offset_t addr, vm_size_t size, bool defval)
{
	(void)addr;
	(void)size;
	return defval;
}

void
rorgn_validate_core(void)
{
}
