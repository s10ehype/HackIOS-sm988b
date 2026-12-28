/*
 * Build-only stand-in for Apple's withheld T8101 PPL header
 * <arm64/ppl/uat.h>.  Apple did not publish the PPL sources with XNU
 * 12377.121.6, but the open-source pmap code uses the XPRR permission
 * constants and helpers declared here.  The xPRR values below encode the
 * AP[1:0], PXN and UXN bits of a PTE so that pte_to_xprr_perm() and
 * xprr_perm_to_pte() are consistent with each other.
 *
 * This is a compile/link compatibility header for the M1 host baseline.
 * It is not a substitute for Apple's PPL implementation and its constants
 * are not validated for runtime use on Apple hardware.
 */
#ifndef _HACKIOS_ARM64_PPL_UAT_H_
#define _HACKIOS_ARM64_PPL_UAT_H_

/* PTE bits that make up an xPRR permission (AP[1:0], PXN, UXN). */
#define ARM_PTE_XPRR_MASK              0x00600000000000C0ULL

/*
 * xPRR permission values: bits 0-1 are AP[1:0], bit 2 is PXN, bit 3 is UXN.
 * All 16 values are distinct so they can be used as case labels.
 */
enum {
	XPRR_KERN0_RW_PERM = 0x0, /* AP_RWNA, PXN=0, UXN=0 */
	XPRR_FIRM_RW_PERM = 0x1, /* AP_RWRW, PXN=0, UXN=0 */
	XPRR_PPL_RX_PERM = 0x2,  /* AP_RONA, PXN=0, UXN=0 */
	XPRR_USER_XO_PERM = 0x3, /* AP_RORO, PXN=0, UXN=0 */
	XPRR_FIRM_RO_PERM = 0x4, /* AP_RWNA, PXN=1, UXN=0 */
	XPRR_USER_JIT_PERM = 0x5, /* AP_RWRW, PXN=1, UXN=0 */
	XPRR_FIRM_RX_PERM = 0x6, /* AP_RONA, PXN=1, UXN=0 */
	XPRR_USER_RX_PERM = 0x7, /* AP_RORO, PXN=1, UXN=0 */
	XPRR_PPL_RW_PERM = 0x8,  /* AP_RWNA, PXN=0, UXN=1 */
	XPRR_USER_TPRO_PERM = 0x9, /* AP_RWRW, PXN=0, UXN=1 */
	XPRR_KERN_RX_PERM = 0xA, /* AP_RONA, PXN=0, UXN=1 */
	XPRR_KERN0_RO_PERM = 0xB, /* AP_RORO, PXN=0, UXN=1 */
	XPRR_KERN_RW_PERM = 0xC, /* AP_RWNA, PXN=1, UXN=1 */
	XPRR_USER_RW_PERM = 0xD, /* AP_RWRW, PXN=1, UXN=1 */
	XPRR_KERN_RO_PERM = 0xE, /* AP_RONA, PXN=1, UXN=1 */
	XPRR_USER_RO_PERM = 0xF, /* AP_RORO, PXN=1, UXN=1 */
	XPRR_MAX_PERM = 0x10
};

/* Compatibility aliases for names used by other XNU configurations. */
#define XPRR_KERN0_RX_PERM XPRR_KERN_RX_PERM

static inline unsigned long long
xprr_perm_to_pte(unsigned int perm)
{
	unsigned long long pte = ((unsigned long long)(perm & 0x3U)) << 6;

	if (perm & 0x4U) {
		pte |= 0x0020000000000000ULL; /* PXN */
	}
	if (perm & 0x8U) {
		pte |= 0x0040000000000000ULL; /* UXN */
	}
	return pte;
}

static inline unsigned int
pte_to_xprr_perm(unsigned long long pte)
{
	return (unsigned int)(((pte >> 6) & 0x3ULL) |
	       ((pte & 0x0020000000000000ULL) ? 0x4U : 0U) |
	       ((pte & 0x0040000000000000ULL) ? 0x8U : 0U));
}

/* Compile-only check used by MACH_ASSERT in pmap.c. */
static inline int
is_pte_xprr_protected(const void *pmap, unsigned long long pte)
{
	(void)pmap;
	return pte_to_xprr_perm(pte) != XPRR_KERN_RW_PERM;
}

#endif /* _HACKIOS_ARM64_PPL_UAT_H_ */

/*
 * The open-source arm/pmap/pmap.c also uses a few declarations that Apple
 * withheld from the XNU 12377.121.6 drop.  This block is active only when
 * pmap.c includes this header itself after its types are defined (include
 * level 1), never through the forced compatibility include (level 2).
 */
#if __INCLUDE_LEVEL__ == 1 && !defined(_HACKIOS_ARM64_PPL_UAT_TYPED_H_)
#define _HACKIOS_ARM64_PPL_UAT_TYPED_H_

/* Static helpers referenced before their definitions in pmap.c. */
static void pmap_ppl_lockdown_page(vm_address_t kva, uint64_t lockdown_flag,
    bool ppl_writable);
static void pmap_ppl_lockdown_page_with_prot(vm_address_t kva,
    uint64_t lockdown_flag, bool ppl_writable, vm_prot_t prot);
static void pmap_ppl_unlockdown_page_locked(unsigned int pai,
    uint64_t lockdown_flag, bool ppl_writable);
static void pmap_phys_write_disable(vm_address_t va);

/* PPL handler table slots missing from the published pmap.h. */
#define PMAP_LOOKUP_IN_STATIC_TRUST_CACHE_INDEX 37
#define PMAP_LOOKUP_IN_LOADED_TRUST_CACHES_INDEX 38
#define PMAP_CS_ALLOW_INVALID_INDEX 39

/* Withheld pmap CS state and blob types. */
struct pmap_cs_blob {
	void *blob;
};
#define pmap_cs_main reserved0
extern char pmap_cs_acceleration_buf_lock[];
extern void *pmap_cs_acceleration_buf;
extern int pmap_cs;
extern const void *pmap_cs_core_entitlements_runtime;

#endif /* __INCLUDE_LEVEL__ == 1 */
