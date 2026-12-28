# HackIOS architecture overview

HackIOS is the active project in this repository root. It targets the Galaxy S20 Ultra 5G
(SM-G988B, `z3s`, Exynos 990) with an experimental iOS 27 port on XNU 12377.121.6.

## Two parts of the repository

| Part | Path | Purpose |
|---|---|---|
| Active HackIOS project | repository root | New development: build system, target profile, docs, tests, CI |
| Legacy reference | `reference/jesvi-ios/` | Preserved Jesvi-iOS implementation (iOS 16.5 / XNU 8796.121.2) for research and comparison |

The root build system does not read `reference/jesvi-ios/`. The reference tree is self-contained
with its own legacy build scripts, device profiles and licenses. See
[reference/jesvi-ios/REFERENCE.md](../../reference/jesvi-ios/REFERENCE.md).

## Root layout

```text
HackIOS-sm988b/
├── README.md, TODO.md, LICENSE, NOTICE
├── build.sh, Makefile              active build entry points
├── .github/workflows/ci.yml        HackIOS CI (layout/config tests + XNU source fetch check)
├── docs/
│   ├── architecture/               this file
│   ├── audits/                     M2 platform audit and evidence review
│   ├── development/                build system notes
│   ├── hardware/                   Exynos 990 reference and SM-G988B target notes
│   └── porting/                    iOS 27 plan, XNU audit, z3s platform/boot/PAC/probe docs
├── xnu/
│   ├── build/                      env.sh, fetch.sh, build.sh
│   ├── configs/                    XNU tag lock and build config
│   ├── patches/                    HackIOS z3s kernel patches (none yet)
│   └── source/                     fetched XNU source (ignored, not committed)
├── platform/exynos990/             generic SoC data; z3s/ board profile and config
│                                   (host-tested data/helpers only, no drivers)
├── loader/                         HackIOS loader notes (implementation not started)
├── tests/                          HackIOS host tests
└── reference/jesvi-ios/            preserved legacy implementation
```

## Build flow (M1 baseline)

1. `make fetch-xnu` runs `xnu/build/fetch.sh`. It fetches the tag pinned in
   `xnu/configs/xnu-12377.121.6.lock` into `xnu/source/<tag>` and checks the commit hash.
2. `make build-xnu` runs `xnu/build/build.sh`. It checks that the source tree is unmodified
   upstream XNU, reads `xnu/configs/arm64-development.conf`, and runs the upstream XNU make
   system for ARM64 `DEVELOPMENT`. It then records the kernel type, size, path and SHA-256 in
   `xnu/build/out/<tag>/kernel-manifest.txt`.

No HackIOS or legacy Redwood patches are applied in the M1 baseline. Patches go in
`xnu/patches/` later, after the baseline build works.

## Current platform layer (M2, in progress)

The root project adds only verified/observed Exynos 990 and z3s data in
`platform/exynos990/`: generic SoC constants under `include/` and `src/`, and
SM-G988B board memory/boot/framebuffer descriptors and configuration under
`z3s/`. `tests/test_z3s_platform.sh` compiles and tests the C helpers on the
host. See [the Exynos 990 reference](../hardware/exynos990.md), [the XNU audit](../porting/exynos990-xnu-audit.md),
[the z3s platform design](../porting/z3s-platform-design.md), and the
[M2 platform audit](../audits/m2-platform-audit.md). The planned
first on-device step is a [read-only EL1 probe](../porting/z3s-el1-probe-plan.md);
no probe code exists yet. None of this is a driver or a z3s kernel.

## Boot order

The target boot chain, once implemented, is:

hardware power on (legitimately unlocked) → S-LK/lk3rd or UEFI → boot shim/loader →
XNU 12377.121.6 with Exynos 990 / z3s support → iOS 27 system image and userspace.
The loader, kernel port and userspace stages are not implemented in the root project yet.
The shim must respect H-Arx EL2/TEEGRIS/S2MPU memory and boot security; it must not bypass
them. See [the z3s boot architecture](../porting/z3s-boot-architecture.md).
