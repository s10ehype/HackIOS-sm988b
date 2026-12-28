/*
 * Force-included into every XNU translation unit when building with stock
 * (non-Apple) clang. Apple's clang has builtins that describe the pointer/data
 * layout of a type for kalloc_type; upstream clang lacks them, so every type
 * is conservatively described as "mixed pointers and data".
 */
#ifndef XNU_CLANG_COMPAT_H
#define XNU_CLANG_COMPAT_H
#if !defined(ASSEMBLER) && !defined(__ASSEMBLER__)
#if !__has_builtin(__builtin_xnu_type_signature)
#define XNU_NO_TYPE_BUILTINS                     1
#define __builtin_xnu_type_signature(type)       "12"
#define __builtin_xnu_type_summary(type)         ((1U << 0) | (1U << 2))
#ifdef __cplusplus
#define __builtin_xnu_types_compatible(a, b)     __is_same(a, b)
#else
#define __builtin_xnu_types_compatible(a, b)     __builtin_types_compatible_p(a, b)
#endif
#else
#define XNU_NO_TYPE_BUILTINS                     0       /* Apple's clang: the real ones */
#endif
#endif
#endif

/* Stock clang 11 does not define the ARMv8.2 architecture macro on the Apple
 * arm64 target (Apple clang / newer clang do).  XNU 12377 uses it to require a
 * CAS-based os_atomic_rmw_loop implementation.  Exynos 990 (Cortex-A76/A55) is
 * ARMv8.2-A, so describe the target as ARMv8.2 for the preprocessor. */
#if defined(__arm64__) && !defined(__ARM_ARCH_8_2__) && !defined(__ASSEMBLER__)
#define __ARM_ARCH_8_2__ 1
#endif

/* XNU 12377 passes a 4th string argument to __ptrauth() ("authenticates-null-values"),
 * which needs clang 12+. Stock clang 11 accepts only 3 arguments: drop the 4th. */
#if defined(__clang__) && __clang_major__ < 12 && !defined(__ASSEMBLER__)
#define XNU_PTRAUTH_PICK(_1, _2, _3, _4, NAME, ...) NAME
#define XNU_PTRAUTH_3(a, b, c) __ptrauth(a, b, c)
#define XNU_PTRAUTH_4(a, b, c, d) __ptrauth(a, b, c)
#define __ptrauth(...) XNU_PTRAUTH_PICK(__VA_ARGS__, XNU_PTRAUTH_4, XNU_PTRAUTH_3)(__VA_ARGS__)
#endif

/* clang 14+ has type-generic __builtin_clzg/__builtin_ctzg; XNU 12377 uses them with a
 * zero-input fallback.  Emulate with the width-specific clang 11 builtins. */
#if defined(__clang__) && __clang_major__ < 14 && !defined(__ASSEMBLER__)
#define __builtin_clzg(x, fallback) ({ __typeof__(x) _hx = (x); \
	_hx ? (__builtin_clzll((unsigned long long)_hx) - (64 - (int)(sizeof(_hx) * 8))) : (fallback); })
#define __builtin_ctzg(x, fallback) ({ __typeof__(x) _hx = (x); \
	_hx ? (__builtin_ctzll((unsigned long long)_hx)) : (fallback); })
#endif

/* clang 11 rejects the asm goto used by STATIC_IF_NOP/STATIC_IF_BRANCH in C++ mode (the
 * label jumps past an initialization), and in C mode it rejects jumps that cross scopes
 * with __attribute__((cleanup)) variables.  Replace the three static_if macros with the
 * key's compile-time initial value.  This is a build-only fallback: no patchable static_if
 * entries are emitted. */
#if defined(__clang__) && __clang_major__ < 13 && !defined(__ASSEMBLER__)
#include <machine/static_if.h>
#undef static_if
#undef probable_static_if
#undef improbable_static_if
#define static_if(n) (__static_if_key_init_value(n))
#define probable_static_if(n) __probable((__static_if_key_init_value(n)))
#define improbable_static_if(n) __improbable((__static_if_key_init_value(n)))
#endif

/* Apple clang's arm64 popcount helper builtin; absent from stock clang 11. */
#if defined(__clang__) && !__has_builtin(__builtin_arm_clz64) && !defined(__ASSEMBLER__)
#define __builtin_arm_clz64(x) __builtin_clzll((unsigned long long)(x))
#endif

/* Apple withheld the arm64 PPL headers from XNU 12377.121.6.  pmap.c and the
 * SPTM pmap include <arm64/ppl/uat.h>, while pmap_data.c uses the XPRR helpers
 * without including it.  Pull in the compile-only stand-in for every arm64 C or
 * C++ unit; the header is under xnu/host/extheaders and is not an XNU patch. */
#if defined(__arm64__) && !defined(ASSEMBLER) && !defined(__ASSEMBLER__)
#include <arm64/ppl/uat.h>
#endif
