/* Hand-written stand-in for Apple iig output (HackIOS; iig is not public).
 * Source: iokit/Tests/TestServices/TestDextRematch.iig (test-only kernel class,
 * no external methods).  In the real build iig emits only documentation and
 * method-table macros here; the kernel-side class with the same name is defined
 * by Tests/TestServices/TestDextRematchKernel.h, which the iig implementation
 * file includes.  Our empty iig.cpp needs no macros, so the non-documentation
 * branch stays empty and the kernel class comes from TestDextRematchKernel.h. */
#if !__IIG
#include <IOKit/IOService.h>
#endif

#ifndef TestDextRematch_h
#define TestDextRematch_h

#include <DriverKit/OSObject.h>  /* .iig include */

#if __DOCUMENTATION__
#define KERNEL IIG_KERNEL

class KERNEL TestDextRematch : public IOService
{
public:
	virtual void free() override;
	virtual kern_return_t Start(IOService * provider) LOCAL override;
	virtual kern_return_t Stop(IOService * provider) LOCAL override;
	virtual bool ShouldStartFail();
};

#undef KERNEL
#endif /* __DOCUMENTATION__ */

#if !__DOCUMENTATION__ && !__IIG
/* Method macros normally emitted by iig; consumed by
 * OSDeclareDefaultStructorsWithDispatch(TestDextRematch) in
 * Tests/TestServices/TestDextRematchKernel.h. */
#define TestDextRematch_Start_Args \
        IOService * provider

#define TestDextRematch_Stop_Args \
        IOService * provider

#define TestDextRematch_ShouldStartFail_Args

#define TestDextRematch_Methods \
public: \
    virtual kern_return_t \
    Dispatch(const IORPC rpc) APPLE_KEXT_OVERRIDE; \
    static kern_return_t \
    _Dispatch(TestDextRematch * self, const IORPC rpc); \
    kern_return_t \
    Start(IOService * provider, OSDispatchMethod supermethod = NULL); \
    kern_return_t \
    Stop(IOService * provider, OSDispatchMethod supermethod = NULL); \
    bool \
    ShouldStartFail(OSDispatchMethod supermethod = NULL); \
protected: \
    kern_return_t \
    Start_Impl(TestDextRematch_Start_Args); \
    kern_return_t \
    Stop_Impl(TestDextRematch_Stop_Args); \
    bool \
    ShouldStartFail_Impl(TestDextRematch_ShouldStartFail_Args);

#define TestDextRematch_KernelMethods
#endif /* !__DOCUMENTATION__ && !__IIG */

#endif /* TestDextRematch_h */
