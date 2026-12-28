# HackIOS loader

The HackIOS loader is not implemented yet. The legacy UEFI loader from Jesvi iOS is preserved
in `reference/jesvi-ios/xnuloader/` for reference only. If useful pieces are adapted later,
they will be brought here under the HackIOS build system.

Current boot plan: a legitimate unlock-aware boot shim/loader → XNU 12377.121.6 kernel →
iOS 27 system image and userspace. The shim must validate the live FDT, preserve firmware/EL2/TEE
memory reservations and hand XNU its required `boot_args` entry state. It is not implemented.
See [docs/porting/z3s-boot-architecture.md](../docs/porting/z3s-boot-architecture.md) and
[docs/architecture/overview.md](../docs/architecture/overview.md).
