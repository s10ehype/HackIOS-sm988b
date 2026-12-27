# Reference: Jesvi iOS (preserved copy)

This directory holds the legacy Jesvi-iOS-derived implementation that HackIOS was forked from.
It is kept for research, comparison and selective adaptation only.

- **Original project name:** Jesvi iOS 16.5
- **Original repository:** https://github.com/jesvi-eulah/Jesvi-iOS
- **Original author:** Jesvi Jonathan (https://jesvi.net, https://github.com/jesvi-eulah)
- **Contributors (as credited by the project):** Android-Artisan (y2s port), the HakiOS authors
  (https://github.com/oosexgang/hakios-xnu-kernel), Apple's open-source XNU, Mu-Silicium and Mesa
- **Last upstream commit before the HackIOS fork:** `1b184e5bf3d60505d1907e6a11f292b23b1b433c`
  ("Update Readme", Jesvi Jonathan, 2026-11-27)
- **Original version in this tree:** iOS 16.5 (20F66) on XNU 8796.121.2 (xnu-8796.121.2)

## What is here

Everything from the Jesvi-iOS tree at the time of the fork: the XNU 8796.121.2 patch and added
source files (`xnu/`), UEFI loader (`xnuloader/`), device profiles (`devices/`, `common/`),
userland and system image tools (`userland/`, `sysimage/`), QEMU code (`qemu/`), build scripts
(`build.sh`, `Makefile`, `release.conf`, `x1slte.sh`, `y2s.sh`), tools (`tools/`), docs (`docs/`),
CI workflows (`.github/`), prebuilts (`prebuilt/`), firmware/Wi-Fi layers (`wifi/`, `xnu-deps/`)
and the licenses (`LICENSE`, `LICENSE.APSL`, `NOTICE`).

## Local modifications present in this fork

The legacy source code itself is unchanged from upstream `1b184e5`. The fork's changes were
made only at the repository root and are listed here for an accurate record:

- `README.md` was rewritten for HackIOS (S20 Ultra SM-G988B target, iOS 27 direction, badges,
  architecture diagram, credits). The rewritten root README is not part of this reference copy.
- `LICENSE` gained a `Copyright (c) 2026 s10e-hype (HackIOS fork)` line at the root. The
  reference copy keeps the upstream HakiOS `LICENSE` as it was.
- `TODO.md`, `docs/porting/ios27-z3s-plan.md` and the `.gitignore` whitelist entry for `TODO.md`
  were added at the root. They are not part of this reference copy.
- Commits `2319559`, `ab9a339`, `04e18e1`, `46fc1ff`, `078d9a1` were made by s10e-hype
  (Freebuff) and touched only root-level documentation, license and ignore files.

This directory is **not** an untouched upstream checkout of the earlier HakiOS/vcvkk history;
it is the Jesvi-iOS fork tree as it stood at the fork point.

## Active development

Active HackIOS development happens outside this directory, in the repository root. The HackIOS
build system does not read or depend on this directory. Do not edit files here for active work;
adapt what is useful into the root project instead.

Original license notices apply inside this directory (see `LICENSE`, `LICENSE.APSL`, `NOTICE`
and `docs/legal/`).
