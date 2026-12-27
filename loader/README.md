# HackIOS loader

The HackIOS loader is not implemented yet. The legacy UEFI loader from Jesvi iOS is preserved
in `reference/jesvi-ios/xnuloader/` for reference only. If useful pieces are adapted later,
they will be brought here under the HackIOS build system.

Current boot plan: UEFI loader → XNU 12377.121.6 kernel → iOS 27 system image and userspace.
See [docs/architecture/overview.md](../docs/architecture/overview.md).
