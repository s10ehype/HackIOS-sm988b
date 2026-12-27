# HackIOS — Galaxy S20 Ultra (SM-G988B)

HackIOS brings iOS to the Exynos 990 **Galaxy S20 Ultra 5G** (`SM-G988B`, `z3s`). The current base is iOS 16.5 (20F66). Work is in progress to bring **iOS 27** to the S20 Ultra; it is not ready yet.

HackIOS is a fork of [Jesvi iOS](https://github.com/jesvi-eulah/Jesvi-iOS) maintained by [s10e-hype](https://github.com/s10ehype). The project builds the XNU 8796.121.2 kernel, UEFI loader, drivers and device services. The iOS system image comes from Apple's iPhone firmware.

[![Latest Release](https://img.shields.io/github/v/release/s10ehype/HackIOS-sm988b?label=Download&style=flat-square&logo=github&color=brightgreen)](https://github.com/s10ehype/HackIOS-sm988b/releases/latest)
![Model](https://img.shields.io/badge/Model-SM--G988B%20%7C%20z3s-555555?style=flat-square)
![SoC](https://img.shields.io/badge/SoC-Exynos%20990-555555?style=flat-square)
![iOS](https://img.shields.io/badge/iOS-16.5-007AFF?style=flat-square&logo=apple&logoColor=white)
![iOS 27](https://img.shields.io/badge/iOS%2027-In%20progress-orange?style=flat-square&logo=apple&logoColor=white)
![Status](https://img.shields.io/badge/Status-Beta-orange?style=flat-square)

[![Jesvi iOS running on a Galaxy S20. Watch the demo on YouTube.](docs/IMG_5690%202.jpg)](https://www.youtube.com/watch?v=-4pcSUe0ny0)

> The YouTube demo is from the original Jesvi iOS project, the base of this fork.

## Focus device

This project targets **only the Galaxy S20 Ultra 5G (SM-G988B, `z3s`)**. Other Exynos 990 devices (Galaxy S20, S20+, Note20, Note20 Ultra, S20 FE) are not a focus of this fork. Their profiles stay in the tree from the upstream Jesvi iOS base, but this fork does not test or support them.

## Feature status on S20 Ultra

The S20 Ultra profile is still in development. The table shows the current state of the `z3s` build profile in this repository.

| Area | Status on S20 Ultra |
|---|---|
| Display | QHD+ 1440x3200 @ 60/120 Hz, touch, AOD |
| Graphics | Metal acceleration on Mali-G77 and OpenGL ES through Mesa |
| Cellular | Modem 5G/S20 Ultra profile with LTE data, VoLTE calls and SMS |
| Connectivity | Dual-band Wi-Fi, Bluetooth and hotspot, USB |
| Cameras | Not enabled yet in the `z3s` profile (108 MP main + periscope need their own profile) |
| Audio | Speaker, earpiece and microphone |
| Sensors | Motion and basic sensors; sensor hub (auto-brightness, rotation), haptics and flash are off in the first-boot profile |
| Power | USB PD charging and thermal management |
| Storage | Persistent UFS storage; 12 GB RAM models covered (16 GB models not yet) |
| USB | USB networking and serial console |
| Security | Passcode; Touch ID / fingerprint and Apple ID are not part of the S20 Ultra profile yet |

App Store downloads do not work because of Apple's FairPlay DRM check. iMessage and FaceTime are not available. Other bugs and stutters remain.

**iOS 27:** in progress, not ready. No install instructions exist yet.

[Device configuration](devices/exynos990/z3s/target.conf) · [S20 Ultra notes](docs/devices/z3s.md) · [Development log](docs/SHIPPING.md)

## [Download and install](https://github.com/s10ehype/HackIOS-sm988b/releases/latest)

1. Get the `z3s` package for your **SM-G988B** from Releases. For a development build, extract the artifact from a successful [TWRP workflow run](https://github.com/s10ehype/HackIOS-sm988b/actions/workflows/private-images.yml).
2. **Fresh install erases existing Android or iOS userdata.** Write-enabled installers built from current main start after a 10-second cancel window when launched from TWRP's Install screen. Press Volume Down or Power during that window to cancel, and **Volume Up to continue**.

Use TWRP 3.7.1 or newer. With the phone connected directly to your computer, run one of the commands below, replacing the path with the real path to the verified ZIP. A preserving update requires an existing iOS data volume of the correct size.

```sh
# First install or deliberate erase
tools/install/twrp-install.sh --erase /path/to/fresh_z3s.zip

# Preserve an existing installation
tools/install/twrp-install.sh /path/to/update_z3s.zip
```

The computer helper asks for approval before copying an install ZIP.

**Back to Android:** Use the Restore ZIP for `z3s`. It checks the phone, then waits for a **Volume Up** press before erasing iOS data. Press **Volume Down** or **Power**, or let the prompt time out, to stop after the checks. [Install guide](docs/release/install.md) · [Rollback guide](docs/release/rollback.md)

## Build

On a prepared macOS checkout:

```sh
make doctor    # Check tools and inputs
make check     # Run source checks and host tests
make kernel    # Build the kernel
make release   # Package the outputs selected in release.conf
```

To build a writable S20 Ultra installer:

```sh
./build.sh release --set TARGETS=z3s --set MODE=fresh --set WRITES=true --set OUTPUTS=twrp
```

## Repository layout

| Path | Contents |
|---|---|
| [`xnu/`](xnu) | Kernel patches and board drivers for Apple's XNU 8796.121.2 |
| [`xnuloader/`](xnuloader) | UEFI loader that starts XNU |
| [`userland/`](userland) and [`sysimage/`](sysimage) | Native services, injected libraries, first-boot defaults, and system-image assembly |
| [`devices/`](devices) | Per-device profiles; the target here is [`devices/exynos990/z3s`](devices/exynos990/z3s) |
| [`tools/`](tools) | Install, release, camera, cellular, Touch ID, and device build tools |
| [`docs/`](docs) | Install and build guides, device evidence, and development notes |
| [`build.sh`](build.sh), [`Makefile`](Makefile), and [`x1slte.sh`](x1slte.sh) | Build entry points and the developer flash loop |

## Credits and licenses

HackIOS is created and maintained by [s10e-hype](https://github.com/s10ehype).

[**Jesvi Jonathan**](https://jesvi.net) — original author of [Jesvi iOS](https://github.com/jesvi-eulah/Jesvi-iOS) for the S20 series and the base of this project. All credit for the original work goes to him and the Jesvi iOS contributors.
[Android-Artisan](https://github.com/Android-Artisan) for her contribution in the y2s port.
The project builds on [HakiOS](https://github.com/oosexgang/hakios-xnu-kernel), Apple's open-source XNU (APSL 2.0), Mu-Silicium and Mesa.

The project is AI friendly & do feel free to contribute & use for further developement, <br>Please credit HackIOS, Jesvi iOS and their contributors when building on this work.

This project (HackIOS) is independent of Apple and Samsung. It is a fork of Jesvi iOS and is not affiliated with or endorsed by the Jesvi iOS project.

[Notices](NOTICE) · [Third-party licenses](docs/legal/THIRD_PARTY_LICENSES.md) · [Legal information](docs/legal/LEGAL.md)
