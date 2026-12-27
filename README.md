# HackIOS

![iOS version](https://img.shields.io/badge/iOS%20version-27-007AFF?style=flat-square&logo=apple&logoColor=white)
[![Progress](https://img.shields.io/badge/progress-0%25-orange?style=flat-square)](TODO.md)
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
    A["Samsung Galaxy S20 Ultra 5G - SM-G988B (Exynos 990)"] -->|"power on"| B["UEFI loader (xnuloader)"]
    B -->|"loads and starts"| C["XNU 12377.121.6 kernel + Exynos 990 / z3s drivers"]
    C -->|"starts after kernel boot"| D["iOS 27 system image and userspace (in progress)"]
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
| [`xnu/build/`](xnu/build) | XNU source fetch and baseline build scripts |
| [`xnu/configs/`](xnu/configs) | XNU tag lock and build configuration |
| [`platform/exynos990/z3s/`](platform/exynos990/z3s) | SM-G988B target profile |
| [`docs/`](docs) | Architecture, build, hardware and porting docs |
| [`tests/`](tests) | HackIOS layout and build-config tests |
| [`reference/jesvi-ios/`](reference/jesvi-ios) | Preserved legacy Jesvi-iOS implementation |

```sh
./build.sh fetch-xnu   # fetch pinned upstream XNU xnu-12377.121.6
./build.sh build-xnu   # build unmodified ARM64 DEVELOPMENT kernel
./build.sh test        # layout and config tests
```

### Disclaimer

HackIOS is an independent research project and is not affiliated with, endorsed by, or supported by Apple or Samsung.

## Credits

HackIOS is created and maintained by [s10e-hype](https://github.com/s10ehype). It is a fork of [Jesvi iOS](https://github.com/jesvi-eulah/Jesvi-iOS) by [Jesvi Jonathan](https://jesvi.net), the original author of the S20 series work this project is built on. All credit for the original work goes to him and the Jesvi iOS contributors.

[Android-Artisan](https://github.com/Android-Artisan) for her contribution in the y2s port. The project builds on [HakiOS](https://github.com/oosexgang/hakios-xnu-kernel), Apple's open-source XNU (APSL 2.0), Mu-Silicium and Mesa.

[Notices](NOTICE) · [Third-party licenses](docs/legal/THIRD_PARTY_LICENSES.md) · [Legal information](docs/legal/LEGAL.md)
