# iOS 27 port plan — Galaxy S20 Ultra (SM-G988B, z3s)

Goal: boot iOS 27 on the S20 Ultra with XNU 12377.121.6. This is a short plan for the first steps. The full task list is in [TODO.md](../../TODO.md).

## Current state

- The active HackIOS root has a build system for an unmodified upstream XNU 12377.121.6 baseline. See [docs/development/build.md](../development/build.md).
- The XNU tag is pinned in [xnu/configs/xnu-12377.121.6.lock](../../xnu/configs/xnu-12377.121.6.lock):
  tag `xnu-12377.121.6`, commit `ac9718fb1af618d5ce8678d0dc6e8a58f252216f`.
- The legacy Jesvi-iOS implementation (iOS 16.5 / XNU 8796.121.2) is preserved in `reference/jesvi-ios/`. It is not part of the active build.
- The z3s target profile is in [platform/exynos990/z3s](../../platform/exynos990/z3s). It has not booted on a phone yet.

## First steps: get XNU 12377.121.6 building

1. **Fetch the pinned source.** The build system keeps the source in an ignored directory (`xnu/source/xnu-12377.121.6`) and never touches the reference tree.

   ```sh
   make fetch-xnu
   ```

   `xnu/build/fetch.sh` checks that the tag resolves to the commit in the lock file.

2. **Do a clean baseline build with no patches.** `make build-xnu` checks for host tools, runs the upstream XNU make system for ARM64 `DEVELOPMENT`, and records the result in `xnu/build/out/xnu-12377.121.6/kernel-manifest.txt`:
   - build system changes between 8796 and 12377;
   - compiler and SDK changes. The legacy build used the iPhoneOS 16.5 SDK; check whether 12377.121.6 builds with it or needs a newer SDK;
   - new `KERNEL_CONFIGS`, `ARCH_CONFIGS` or `MACHINE_CONFIGS` names.

3. **Set up the host toolchain.** On macOS this is Xcode. On Linux it needs clang for `arm64-apple-ios`, cctools `ld64` and an iPhoneOS SDK. The HackIOS root has no setup script for that toolchain yet; `build.sh` reports missing tools.

4. **Port the Exynos 990 changes one group at a time.** Start with what the kernel needs to compile and start on z3s: board config, GICv2, timers, UART, storage and the device tree hooks. Then add display, GPU, USB, Wi-Fi, Bluetooth, audio, cellular and sensors. Adapt from `reference/jesvi-ios/xnu/` into new patches under `xnu/patches/`. Commit each group when it builds.

5. **Check ARM64 pointer authentication.** iOS 27 uses pointer authentication on ARM64. Find where 12377.121.6 expects it and test what the Exynos 990 cores support. Record the result before changing kernel flags.

6. **Build for z3s and compare.** Build with the z3s machine config. Compare the built kernel with the 8796.121.2 build: size, symbols and load address must fit the z3s kernel slot (see `platform/exynos990/z3s/device.conf` and the reference profile).

7. **Only then test on the phone.** A successful boot on the SM-G988B is not confirmed. Do not mark any TODO as done until the phone shows it.

## Next after XNU builds

- Adapt the loader handoff for the new kernel format.
- Adapt the iOS 27 system image and userspace from the reference implementation.
- Bring up hardware in the order in [TODO.md](../../TODO.md).
