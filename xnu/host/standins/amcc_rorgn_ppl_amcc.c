/*
 * Build-only stand-ins for Apple's withheld osfmk/arm64/amcc_rorgn_ppl_amcc.c
 * and for private KDK/libT8101 symbols referenced by the open-source XNU
 * tree.  These definitions let the M1 baseline link; they are not a working
 * implementation of CTRR, cache maintenance, production fuse detection or
 * LLVM PGO runtime support, and are not validated at runtime.
 */
#include <sys/cdefs.h>
#include <stdint.h>

#define KDK_STUB(name) \
	long name(void) \
	{ \
	        return 0; \
	}

KDK_STUB(CleanPoC_DcacheRegion_Force_nopreempt)
KDK_STUB(CleanPoC_DcacheRegion_Force_nopreempt_nohid)
KDK_STUB(check_entitlement_pmap)
KDK_STUB(disable_dc_mva_ops)
KDK_STUB(enable_dc_mva_ops)
KDK_STUB(is_profile_upp)
KDK_STUB(ml_device_is_prod_fused)
KDK_STUB(ml_enable_monitor)
KDK_STUB(pmap_pending_preemption)
KDK_STUB(pmap_performs_stage2_translations)
KDK_STUB(ptep_get_iommu)

/* Network byte order conversion used by pmap.c's code-signature parser. */
uint32_t
ntohl(uint32_t value)
{
	return __builtin_bswap32(value);
}

/* LLVM PGO runtime entry points referenced by OSKext.cpp. */
unsigned long long
__llvm_profile_get_size_for_buffer_internal(void)
{
	return 0;
}

int
__llvm_profile_write_buffer_internal(void)
{
	return 0;
}

/* build-only stubs for withheld / nos_arm_pmap-excluded private exports */
__asm__(
    ".text\n.globl _nvme_ppl_get_desc\n.p2align 2\n_nvme_ppl_get_desc:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_acquire_iommu_scratch_area\n.p2align 2\n_pmap_acquire_iommu_scratch_area:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_alloc_iommu_page\n.p2align 2\n_pmap_alloc_iommu_page:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_create_aligned_buffer\n.p2align 2\n_pmap_create_aligned_buffer:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_cs_configuration\n.p2align 2\n_pmap_cs_configuration:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_destroy_aligned_buffer\n.p2align 2\n_pmap_destroy_aligned_buffer:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_free_iommu_page\n.p2align 2\n_pmap_free_iommu_page:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_has_iofilter_protected_write\n.p2align 2\n_pmap_has_iofilter_protected_write:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_iommu_alloc_contiguous_pages\n.p2align 2\n_pmap_iommu_alloc_contiguous_pages:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_iommu_init\n.p2align 2\n_pmap_iommu_init:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_iommu_ioctl\n.p2align 2\n_pmap_iommu_ioctl:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_iommu_iovmalloc\n.p2align 2\n_pmap_iommu_iovmalloc:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_iommu_iovmfree\n.p2align 2\n_pmap_iommu_iovmfree:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_iommu_map\n.p2align 2\n_pmap_iommu_map:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_iommu_unmap\n.p2align 2\n_pmap_iommu_unmap:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_ref_iommu_table\n.p2align 2\n_pmap_ref_iommu_table:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_register_iommu_mapping\n.p2align 2\n_pmap_register_iommu_mapping:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_release_iommu_scratch_area\n.p2align 2\n_pmap_release_iommu_scratch_area:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _pmap_unregister_iommu_mapping\n.p2align 2\n_pmap_unregister_iommu_mapping:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sart_get_desc\n.p2align 2\n_sart_get_desc:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_clamp_tlimits\n.p2align 2\n_sptm_gen3dart_clamp_tlimits:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_clear_all_interrupts\n.p2align 2\n_sptm_gen3dart_clear_all_interrupts:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_clear_err\n.p2align 2\n_sptm_gen3dart_clear_err:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_clear_exception\n.p2align 2\n_sptm_gen3dart_clear_exception:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_clear_perf_interrupts\n.p2align 2\n_sptm_gen3dart_clear_perf_interrupts:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_disable_all_interrupts\n.p2align 2\n_sptm_gen3dart_disable_all_interrupts:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_disable_translation\n.p2align 2\n_sptm_gen3dart_disable_translation:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_enable_translation\n.p2align 2\n_sptm_gen3dart_enable_translation:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_init\n.p2align 2\n_sptm_gen3dart_init:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_map\n.p2align 2\n_sptm_gen3dart_map:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_map_table\n.p2align 2\n_sptm_gen3dart_map_table:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_powerdown\n.p2align 2\n_sptm_gen3dart_powerdown:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_powerup\n.p2align 2\n_sptm_gen3dart_powerup:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_query_tlb\n.p2align 2\n_sptm_gen3dart_query_tlb:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_read_smmu_stt_index\n.p2align 2\n_sptm_gen3dart_read_smmu_stt_index:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_set_smmu_window\n.p2align 2\n_sptm_gen3dart_set_smmu_window:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_test_translation\n.p2align 2\n_sptm_gen3dart_test_translation:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_unmap\n.p2align 2\n_sptm_gen3dart_unmap:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _sptm_gen3dart_unmap_table\n.p2align 2\n_sptm_gen3dart_unmap_table:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _t6000dart_get_desc\n.p2align 2\n_t6000dart_get_desc:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _t6000dart_vo_tte\n.p2align 2\n_t6000dart_vo_tte:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _t8020dart_get_desc\n.p2align 2\n_t8020dart_get_desc:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _t8020dart_vo_tte\n.p2align 2\n_t8020dart_vo_tte:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _t8110dart_get_desc\n.p2align 2\n_t8110dart_get_desc:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _t8110dart_max_translation_levels\n.p2align 2\n_t8110dart_max_translation_levels:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _t8110dart_vo_tt_index\n.p2align 2\n_t8110dart_vo_tt_index:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _t8110dart_vo_tte\n.p2align 2\n_t8110dart_vo_tte:\n\tmov x0, #0\n\tret\n"
    ".text\n.globl _uat_get_desc\n.p2align 2\n_uat_get_desc:\n\tmov x0, #0\n\tret\n"
);
