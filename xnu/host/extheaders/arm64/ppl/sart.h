/*
 * Build-only stand-in for Apple's withheld T8101 PPL header
 * <arm64/ppl/sart.h>.  Apple did not publish the PPL sources with XNU
 * 12377.121.6, but osfmk/arm/pmap/pmap.c includes this header and calls
 * sart_bootstrap() unconditionally.
 *
 * SART is Apple SoC DMA-range hardware.  The Exynos 990 target has no SART,
 * so this compile-only placeholder makes bootstrap a no-op.  It is not a
 * substitute for Apple's PPL implementation on Apple hardware.
 */
#ifndef _HACKIOS_ARM64_PPL_SART_H_
#define _HACKIOS_ARM64_PPL_SART_H_

static inline void
sart_bootstrap(void)
{
}

#endif /* _HACKIOS_ARM64_PPL_SART_H_ */
