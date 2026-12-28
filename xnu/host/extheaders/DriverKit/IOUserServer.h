/* HackIOS compatibility overlay for the macOS 26.1 Kernel.framework header.
 * XNU 12377.121.6 adds IOUserServer::Panic() (IOUserServer.iig in the source
 * tree); the older SDK header has no such method.  Keep the SDK header and
 * extend the generated method table.  Compile-only compatibility. */
#ifndef HACKIOS_COMPAT_DRIVERKIT_IOUSERSERVER_H
#define HACKIOS_COMPAT_DRIVERKIT_IOUSERSERVER_H

#include_next <DriverKit/IOUserServer.h>

#ifndef kIOUserServrMaxPanicReasonLength
#define kIOUserServrMaxPanicReasonLength    1024
#endif

#undef IOUserServer_Methods
#define IOUserServer_Methods \
\
public:\
\
    virtual kern_return_t\
    Dispatch(const IORPC rpc) APPLE_KEXT_OVERRIDE;\
\
    static kern_return_t\
    _Dispatch(IOUserServer * self, const IORPC rpc);\
\
    static kern_return_t\
    Create(\
        const char * name,\
        uint64_t tag,\
        uint64_t options,\
        OSString * bundleID,\
        IOUserServer ** server);\
\
    kern_return_t\
    Panic(\
        const char * reason,\
        OSDispatchMethod supermethod = NULL);\
\
    kern_return_t\
    Exit(\
        const char * reason,\
        OSDispatchMethod supermethod = NULL);\
\
    kern_return_t\
    LoadModule(\
        const char * path,\
        OSDispatchMethod supermethod = NULL);\
\
\
protected:\
    /* _Impl methods */\
\
    kern_return_t\
    Panic_Impl(IOUserServer_Panic_Args);\
\
    kern_return_t\
    Exit_Impl(IOUserServer_Exit_Args);\
\
    kern_return_t\
    LoadModule_Impl(IOUserServer_LoadModule_Args);\
\
\
public:\
    /* _Invoke methods */\
\
    typedef kern_return_t (*Panic_Handler)(OSMetaClassBase * target, IOUserServer_Panic_Args);\
    static kern_return_t\
    Panic_Invoke(const IORPC rpc,\
        OSMetaClassBase * target,\
        Panic_Handler func);\
\
    typedef kern_return_t (*Create_Handler)(IOUserServer_Create_Args);\
    static kern_return_t\
    Create_Invoke(const IORPC rpc,\
        Create_Handler func);\
\
    typedef kern_return_t (*Exit_Handler)(OSMetaClassBase * target, IOUserServer_Exit_Args);\
    static kern_return_t\
    Exit_Invoke(const IORPC rpc,\
        OSMetaClassBase * target,\
        Exit_Handler func);\
\
    typedef kern_return_t (*LoadModule_Handler)(OSMetaClassBase * target, IOUserServer_LoadModule_Args);\
    static kern_return_t\
    LoadModule_Invoke(const IORPC rpc,\
        OSMetaClassBase * target,\
        LoadModule_Handler func);\
\

#define IOUserServer_Panic_Args \
        const char * reason

#endif /* HACKIOS_COMPAT_DRIVERKIT_IOUSERSERVER_H */
