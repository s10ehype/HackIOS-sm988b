# HackIOS TODO — iOS 27 on Galaxy S20 Ultra (SM-G988B)

This list tracks what must work for the experimental iOS 27 port on the S20 Ultra.
The progress badge in the README shows the share of checked items in the iOS 27 list below.

Progress: **0 / 12 = 0%**. Update the badge value in `README.md` when you check or add items.

Plan and first build steps: [iOS 27 port plan](docs/porting/ios27-z3s-plan.md).

## iOS 27 port (XNU 12377.121.6) — counted in progress

Nothing in this list is done yet. The repository holds no iOS 27 or XNU 12377.121.6 code at this time.

- [ ] Get XNU 12377.121.6 sources and a working build ([plan](docs/porting/ios27-z3s-plan.md))
- [ ] Port the kernel patches to XNU 12377.121.6
- [ ] ARM64 pointer authentication compatibility
- [ ] iOS 27 system image and userspace adaptation
- [ ] Bootloader and kernel handoff on SM-G988B
- [ ] First successful boot to the lock screen on SM-G988B
- [ ] Display, touch and GPU (Metal / OpenGL ES)
- [ ] Storage, USB and charging
- [ ] Wi-Fi, Bluetooth and audio
- [ ] Cellular (LTE data, VoLTE calls, SMS)
- [ ] Sensors, cameras, haptics and flash
- [ ] Stable build for daily use

## Reference base (not counted)

The legacy iOS 16.5 / XNU 8796.121.2 work in this repository. It is a starting point only, not part of the iOS 27 port.

- [x] iOS 16.5 / XNU 8796.121.2 bring-up kept as reference
- [x] z3s platform configuration profile (`devices/exynos990/z3s`)
- [x] Exynos 990 support in the XNU kernel (legacy base)
- [x] Experimental bootloader and kernel integration (legacy base)
