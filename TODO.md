# HackIOS TODO — iOS 27 on Galaxy S20 Ultra (SM-G988B)

This list tracks what must work for the experimental iOS 27 port on the S20 Ultra.
The progress badge in the README shows the share of checked items in the milestones below.

Progress: **2 / 15 = 13%**. Update the badge value in `README.md` when you check or add items.

Plan and first build steps: [iOS 27 port plan](docs/porting/ios27-z3s-plan.md).

M2 is in progress: the hardware research, XNU/stand-in audit and pointer-authentication analysis are written, and the initial host-tested platform data/config layer exists. M2's three checkboxes stay open because no z3s kernel build, PAC implementation or fitted z3s kernel image exists. See [Exynos 990 hardware](docs/hardware/exynos990.md), [XNU audit](docs/porting/exynos990-xnu-audit.md), [z3s platform design](docs/porting/z3s-platform-design.md), [boot architecture](docs/porting/z3s-boot-architecture.md) and [pointer authentication](docs/porting/z3s-pointer-authentication.md).

Active HackIOS development is at the repository root. The legacy Jesvi-iOS implementation is preserved in `reference/jesvi-ios/` and is not part of the active build.

## Milestones

Milestone M1 is complete. M2–M6 remain open; the XNU baseline is a host-built, build-only artifact and has not been ported to z3s or run on a phone.

### M1 — XNU 12377.121.6 baseline builds

**Done when:** unmodified XNU 12377.121.6 builds an ARM64 DEVELOPMENT kernel on the host, and the build scripts can select the new XNU tag and source directory. No phone is needed for this milestone.

The host build uses documented build-only stand-ins for withheld Apple-private sources and symbols. It produces a verified Mach-O `arm64e` artifact but is not runtime-tested. The M1 artifact uses the upstream Apple T8101 machine config, not an Exynos 990 config. On 2026-12-28 two independent clean builds from empty `BUILD` trees in separate output directories produced identical 19,759,208-byte artifacts with SHA-256 `5b8d7e9dfd1669f0022bad76ab85e67a9adebed332cf9a238ceb654156878ef7` and 0 differing bytes. Earlier clean builds differed in 46 bytes (build time, temporary overlay paths and content UUID); the fixes and the remaining source-path limitation are recorded in [docs/development/build.md](docs/development/build.md).

- [x] Get XNU 12377.121.6 sources and a working build ([plan](docs/porting/ios27-z3s-plan.md))
- [x] Record toolchain and SDK changes, and add XNU tag selection to the build scripts

### M2 — Exynos 990 kernel port builds for z3s

**Done when:** the ported kernel with the Exynos 990 and z3s changes builds for ARM64 on the host, the pointer authentication result is written down, and the built kernel fits the z3s kernel slot. This is a host build only; it does not prove the kernel runs on the phone.

- [ ] Port the kernel patches to XNU 12377.121.6
- [ ] ARM64 pointer authentication compatibility
- [ ] Build the z3s kernel and fit the z3s kernel slot

### M3 — Loader and kernel start on the phone

**Done when:** a real boot attempt is made on the SM-G988B, and a captured log (USB or serial) shows the UEFI loader handing off to the kernel and the kernel starting. A successful host build does not count. A panic after the kernel starts can still complete M3; reaching a panic-free boot is M4.

- [ ] Bootloader and kernel handoff on SM-G988B
- [ ] Kernel starts and prints an early log on SM-G988B

### M4 — iOS 27 system image and userspace

**Done when:** the SM-G988B boots iOS 27 to the lock screen. This depends on M3 (a working kernel boot on the phone) and on enough userspace working to start the basic system services (launchd, SpringBoard and the window server). Hardware that is still missing (see M5) does not block M4.

- [ ] iOS 27 system image and userspace adaptation
- [ ] First successful boot to the lock screen on SM-G988B (needs M3 and enough userspace)

### M5 — Hardware bring-up

**Done when:** each item below works on the SM-G988B running iOS 27, and the result is seen on the phone. Check an item only after an on-device test. The milestone is complete when all items are checked.

- [ ] Display, touch and GPU (Metal / OpenGL ES)
- [ ] Storage, USB and charging
- [ ] Wi-Fi, Bluetooth and audio
- [ ] Cellular (LTE data, VoLTE calls, SMS)
- [ ] Sensors, cameras, haptics and flash

### M6 — Stable release

**Done when:** a build with the M5 core functions (display and touch, storage, USB and charging, Wi-Fi, cellular) survives normal daily use and reboots on the SM-G988B without crashes or data loss.

- [ ] Stable build for daily use

## Reference base (not counted)

The legacy iOS 16.5 / XNU 8796.121.2 work in this repository. It is a starting point only, not part of the iOS 27 port.

- [x] iOS 16.5 / XNU 8796.121.2 bring-up kept as reference
- [x] z3s platform configuration profile (`devices/exynos990/z3s`)
- [x] Exynos 990 support in the XNU kernel (legacy base)
- [x] Experimental bootloader and kernel integration (legacy base)
