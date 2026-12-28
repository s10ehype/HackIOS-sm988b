/*
 * Build-only stand-ins for Apple's withheld osfmk/arm64/amcc_rorgn_ppl.c and
 * the PPL-side pmap code-signing entry points.  Apple did not publish the PPL
 * implementation, but the open-source arm/pmap/pmap.c and bsd/code_signing/ppl.c
 * reference its symbols.  These definitions let the M1 baseline link.
 *
 * The variables are zero/NULL and every function is a stub returning 0.  This
 * is NOT a PPL or code-signing implementation and is not validated at runtime.
 */
#include <sys/cdefs.h>
#include <stddef.h>
#include <stdint.h>

/* Withheld PPL/code-signing state. */
int pmap_cs = 0;
void *pmap_cs_acceleration_buf = 0;
char pmap_cs_acceleration_buf_lock[64] __attribute__((aligned(16))) = { 0 };
const void *pmap_cs_core_entitlements_runtime = 0;
const size_t pmap_cs_blob_limit = 0;

/*
 * Low-level PPL entry/return points referenced by pmap.c wrappers and
 * locore.s.  Define the exact Mach-O symbol names with a return.
 */
__asm__(
	".text\n"
	".globl _aprr_ppl_enter\n"
	".p2align 2\n"
	"_aprr_ppl_enter:\n"
	"\tmov x0, #0\n"
	"\tret\n"
	".globl _return_to_ppl\n"
	".p2align 2\n"
	"_return_to_ppl:\n"
	"\tmov x0, #0\n"
	"\tret\n"
	".globl ppl_return_to_kernel_mode\n"
	".p2align 2\n"
	"ppl_return_to_kernel_mode:\n"
	"\tmov x0, #0\n"
	"\tret\n"
	);

#define PPL_STUB(name) \
	long name(void) \
	{ \
	        return 0; \
	}

PPL_STUB(pmap_cs_enabled)
PPL_STUB(pmap_cs_allow_invalid)
PPL_STUB(pmap_cs_assert_addr)
PPL_STUB(pmap_cs_associate)
PPL_STUB(pmap_cs_blob_alloc)
PPL_STUB(pmap_cs_blob_free)
PPL_STUB(pmap_cs_code_directory_from_region)
PPL_STUB(pmap_cs_fork_prepare)
PPL_STUB(pmap_cs_lock_code_directory)
PPL_STUB(pmap_cs_register_code_signature_blob)
PPL_STUB(pmap_cs_unlock_unneeded_code_signature)
PPL_STUB(pmap_cs_unregister_code_signature_blob)
PPL_STUB(pmap_cs_verify_code_signature_blob)
PPL_STUB(pmap_get_jit_address_range_kdp)
PPL_STUB(pmap_get_trust_level_kdp)
PPL_STUB(pmap_image4_copy_nonce)
PPL_STUB(pmap_image4_copy_object)
PPL_STUB(pmap_image4_execute_object)
PPL_STUB(pmap_image4_pmap_data)
PPL_STUB(pmap_image4_roll_nonce)
PPL_STUB(pmap_image4_set_nonce)
PPL_STUB(pmap_ppl_lockdown_pages)
PPL_STUB(pmap_ppl_unlockdown_pages)
PPL_STUB(pmap_release_reserved_ppl_page)
PPL_STUB(pmap_reserve_ppl_page)
