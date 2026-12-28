#ifndef _COREENTITLEMENTS_V2_API_H
#define _COREENTITLEMENTS_V2_API_H
/*
 * hakios (Darwin 26 / xnu-12377): CoreEntitlements was reorganized under V2/, but the open-source
 * EXTERNAL_HEADERS still ships only the flat layout, which carries the same CE* types.  This
 * forwards to them and adds the few V2-only names the kernel's AMFI interface (amfi.h) references
 * only as opaque pointers; the concrete definitions live in the closed CoreEntitlements framework
 * and are provided at runtime by the miniamfi replacement (libkern/amfi/miniamfi*).
 */
#include <CoreEntitlements/CoreEntitlements.h>
#include <CoreEntitlements/Errors.h>
#include <CoreEntitlements/Index.h>
#include <CoreEntitlements/Entitlements.h>
#ifndef CE_VERSION
#define CE_VERSION 2
#endif
/* Compile-only stand-in: Apple's Context.h is a KDK private header.  XNU embeds
 * CEContext_t as storage in pmap_cs.h and only ever passes pointers to it to the
 * (closed) CoreEntitlements framework, so an opaque storage block is enough to build. */
typedef struct CEContext { uint64_t opaque[16]; } CEContext_t;

/* Compile-only V2 types/table used by pmap_cs.h, pmap.c and amfi.h.  The real
 * definitions live in the closed CoreEntitlements framework (KDK PrivateHeaders);
 * this layout is a build stand-in and MUST NOT be treated as ABI-correct. */
typedef int CEReturn_t;
enum {
	kCEReturnSuccess = 0,
	kCEReturnError = 1,
	kCEReturnV1NotEligibleForAcceleration = 2,
};
typedef struct {
	const uint8_t *data;
	size_t length;
} CEBuffer_t;
typedef struct {
	uint64_t opaque[4];
} CEElement_t;
typedef enum {
	kCEContextTypeProvisioningProfile = 1,
	kCEContextTypeProvisioningProfileEntitlements = 2,
} CEContextType_t;
typedef struct CEKernelAPI {
	CEReturn_t (*contextValueForKey)(const CEContext_t *ctx, const char *key, CEElement_t *value);
	CEReturn_t (*elementMatchBool)(const CEElement_t *element, bool value);
	CEReturn_t (*elementGetCEBuffer)(const CEElement_t *element, CEBuffer_t *buffer);
	CEReturn_t (*contextInitWithTypeLegacy)(const void *runtime, CEContextType_t type,
	    CEContext_t *ctx, const uint8_t *data, size_t length);
	CEReturn_t (*contextGetLegacyContext)(const CEContext_t *ctx, const void **legacy_ctx);
	CEReturn_t (*contextCheckAcceleration)(const CEContext_t *ctx);
	CEReturn_t (*contextEvaluateAcceleration)(const CEContext_t *ctx, size_t *length);
	CEReturn_t (*contextAccelerate)(const CEContext_t *ctx);
} CEKernelAPI_t;
#endif /* _COREENTITLEMENTS_V2_API_H */
