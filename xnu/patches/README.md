# HackIOS XNU patches

No HackIOS kernel patches exist yet.

The M1 baseline builds unmodified upstream XNU `xnu-12377.121.6`. The legacy Jesvi-iOS
Redwood patch for XNU 8796.121.2 stays in `reference/jesvi-ios/xnu/` and is not applied to the
new source tree. Ported patches for Exynos 990 / z3s will be added here after M1. The planned patch
groups and blockers are listed in
[docs/porting/z3s-platform-design.md](../../docs/porting/z3s-platform-design.md) and
[docs/porting/exynos990-xnu-audit.md](../../docs/porting/exynos990-xnu-audit.md).
No z3s machine config, boot shim or kernel build exists yet.
