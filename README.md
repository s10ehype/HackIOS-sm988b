# HackIOS

![iOS version](https://img.shields.io/badge/iOS%20version-27-007AFF?style=flat-square&logo=apple&logoColor=white)
[![Progress](https://img.shields.io/badge/progress-13%25-orange?style=flat-square)](TODO.md)
![Stage](https://img.shields.io/badge/stage-alpha-red?style=flat-square)
![Author](https://img.shields.io/badge/author-s10e--hype-blue?style=flat-square&logo=github&logoColor=white)
![XNU](https://img.shields.io/badge/XNU-12377.121.6-1a1a1a?style=flat-square&logo=apple&logoColor=white)
![Target](https://img.shields.io/badge/SM--G988B-S20%20Ultra%205G-555555?style=flat-square)
[![CI](https://github.com/s10ehype/HackIOS-sm988b/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/s10ehype/HackIOS-sm988b/actions/workflows/ci.yml)

**Bringing native Darwin and iOS to Samsung Exynos hardware.**

HackIOS is an experimental operating system porting project focused on adapting Apple's Darwin and iOS software stack to non-Apple hardware.

The primary target is the **Samsung Galaxy S20 Ultra 5G (SM-G988B)** powered by the Exynos 990 SoC.

## Current development

The project is focused on an experimental iOS 27 port based on **XNU 12377.121.6**.

### Target hardware

- Device: Samsung Galaxy S20 Ultra 5G
- Model: SM-G988B
- Codename: z3s
- SoC: Samsung Exynos 990
- GPU: ARM Mali-G77 MP11
- Architecture: ARM64

### Core components

- Darwin XNU kernel adaptation
- Exynos 990 hardware support
- z3s platform configuration
- ARM64 pointer authentication compatibility research
- Experimental bootloader and kernel integration
- iOS system image and userspace adaptation

### Architecture overview

```mermaid
flowchart TD
    A["Samsung Galaxy S20 Ultra 5G - SM-G988B (Exynos 990)"] -->|"power on (legitimately unlocked)"| B["Boot shim / loader (planned; S-LK/lk3rd or UEFI path)"]
    B -->|"handoff not implemented"| C["XNU 12377.121.6 kernel + Exynos 990 / z3s drivers (not yet built for z3s)"]
    C -->|"not started"| D["iOS 27 system image and userspace (not started)"]
```

### Development status

HackIOS is actively developed and remains experimental.

Host-side tests and successful compilation are separate from physical device compatibility. A successful boot on the target SM-G988B has not yet been confirmed.

### Legacy development

The original Jesvi-iOS implementation (iOS 16.5 / XNU 8796.121.2) is preserved in [`reference/jesvi-ios/`](reference/jesvi-ios/). It is kept for research and comparison only. See [REFERENCE.md](reference/jesvi-ios/REFERENCE.md) for its origin, upstream commit and attribution.

## Project structure

HackIOS is the active project at the repository root and uses its own build system. The reference code is not part of the active build.

| Path | Purpose |
|---|---|
| [`build.sh`](build.sh), [`Makefile`](Makefile) | Active build entry points |
| [`xnu/build/`](xnu/build) | XNU source fetch, Linux host toolchain setup and baseline build scripts |
| [`xnu/configs/`](xnu/configs) | XNU tag lock and build configuration |
| [`xnu/patches/`](xnu/patches) | Planned tracked z3s kernel patches (none yet) |
| [`platform/exynos990/`](platform/exynos990) | Generic Exynos 990 SoC data and SM-G988B (`z3s`) board data/config (host-tested only) |
| [`docs/`](docs) | Architecture, build, hardware, audit and porting docs |
| [`tests/`](tests) | HackIOS layout and build-config tests |
| [`reference/jesvi-ios/`](reference/jesvi-ios) | Preserved legacy Jesvi-iOS implementation |

```sh
./build.sh setup-host  # install the Linux host toolchain under xnu/toolchain/
./build.sh fetch-xnu   # fetch pinned upstream XNU xnu-12377.121.6
./build.sh build-xnu   # build unmodified ARM64 DEVELOPMENT kernel
./build.sh platform-check  # validate z3s platform data and config (host only)
./build.sh test        # layout, config and platform tests
```

The Linux toolchain setup script is [`xnu/build/setup-host.sh`](xnu/build/setup-host.sh). See [docs/development/build.md](docs/development/build.md) for the build flow, stand-in audit and limits, and [docs/development/toolchain.md](docs/development/toolchain.md) for the verified tool versions. `build-xnu` produces and checks a build-only ARM64 DEVELOPMENT artifact (`xnu/build/out/xnu-12377.121.6/kernel-manifest.txt`); milestone M1 is complete and progress is 13%. On 2026-12-28 two independent clean builds from empty `BUILD` trees in separate output directories produced identical artifacts: 19,759,208 bytes, SHA-256 `5b8d7e9dfd1669f0022bad76ab85e67a9adebed332cf9a238ceb654156878ef7`, with `cmp` reporting 0 differing bytes. Earlier clean builds differed in 46 bytes because of the build time, temporary VFS-overlay paths and the resulting content-derived UUID; those differences are now fixed and the earlier artifacts are preserved. These hashes apply to the documented environment and absolute source path. The artifact is build-only, uses the Apple T8101 board configuration rather than an Exynos 990 configuration, and has not been runtime-tested on a phone. See [docs/development/build.md](docs/development/build.md) for the commands and remaining limits.

**M2 platform bring-up (in progress):** the Exynos 990 [hardware reference](docs/hardware/exynos990.md), [z3s board notes](docs/hardware/z3s.md), [XNU and stand-in audit](docs/porting/exynos990-xnu-audit.md), [platform design](docs/porting/z3s-platform-design.md), [boot architecture](docs/porting/z3s-boot-architecture.md) and [pointer-authentication analysis](docs/porting/z3s-pointer-authentication.md) are written. The initial host-tested platform data/config layer is under [`platform/exynos990/`](platform/exynos990), and its evidence, fixes and remaining gaps are reviewed in the [M2 platform audit](docs/audits/m2-platform-audit.md). The planned first on-device step is a [read-only EL1 probe](docs/porting/z3s-el1-probe-plan.md); no probe code exists yet. The layer adds no kernel drivers, no XNU machine config and no z3s kernel build. M2 remains open (progress stays 13%, 2/15), and no code has been booted on a phone.

### Disclaimer

HackIOS is an independent research project and is not affiliated with, endorsed by, or supported by Apple or Samsung.

## Credits

HackIOS is created and maintained by [s10e-hype](https://github.com/s10ehype). It is a fork of [Jesvi iOS](https://github.com/jesvi-eulah/Jesvi-iOS) by [Jesvi Jonathan](https://jesvi.net), the original author of the S20 series work this project is built on. All credit for the original work goes to him and the Jesvi iOS contributors.

[Android-Artisan](https://github.com/Android-Artisan) for her contribution in the y2s port. The project builds on [HakiOS](https://github.com/oosexgang/hakios-xnu-kernel), Apple's open-source XNU (APSL 2.0), Mu-Silicium and Mesa.

[Notices](NOTICE) · [Third-party licenses](docs/legal/THIRD_PARTY_LICENSES.md) · [Legal information](docs/legal/LEGAL.md)
