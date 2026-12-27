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
│   ├── development/                build system notes
│   ├── hardware/                   SM-G988B target notes
│   └── porting/                    iOS 27 port plan
├── xnu/
│   ├── build/                      env.sh, fetch.sh, build.sh
│   ├── configs/                    XNU tag lock and build config
│   ├── patches/                    HackIOS kernel patches (none yet)
│   └── source/                     fetched XNU source (ignored, not committed)
├── platform/exynos990/z3s/         target device profile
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

## Boot order

The target boot chain, once implemented, is:

hardware power on → UEFI loader → XNU kernel and Exynos 990 drivers → iOS 27 system image and
userspace. The loader and userspace stages are not implemented in the root project yet.
