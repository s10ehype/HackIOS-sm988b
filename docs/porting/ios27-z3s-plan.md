# iOS 27 port plan — Galaxy S20 Ultra (SM-G988B, z3s)

Goal: boot iOS 27 on the S20 Ultra with XNU 12377.121.6. This is a short plan for the first steps. The full task list is in [TODO.md](../../TODO.md).

## Current state

- The tree builds XNU 8796.121.2 (iOS 16.5). See [xnu/apply.sh](../../xnu/apply.sh) and [xnu/xnu-build.sh](../../xnu/xnu-build.sh).
- The z3s profile is in [devices/exynos990/z3s](../../devices/exynos990/z3s). It has not booted on a phone yet.
- No XNU 12377.121.6 code is in this repo yet.

## First steps: get XNU 12377.121.6 building

1. **Fetch the source in a separate tree.** Do not touch the legacy `xnu-src/xnu-8796.121.2` tree.

   ```sh
   git init xnu-src/xnu-12377.121.6
   cd xnu-src/xnu-12377.121.6
   git remote add origin https://github.com/apple-oss-distributions/xnu.git
   git fetch --depth 1 origin tag xnu-12377.121.6
   git checkout -b ios27 xnu-12377.121.6
   ```

   Check that the tag exists first (`git ls-remote --tags origin | grep 12377`). Record the commit hash, the same way `xnu/apply.sh` pins 8796.121.2.

2. **Do a clean baseline build with no patches.** Build Apple's unmodified 12377.121.6 kernel for ARM64 first. This shows what the new version needs before our changes get in the way:
   - build system changes (makefiles, `SDKROOT`, `MACHINE_CONFIGS`, new tools);
   - compiler and SDK changes. Check if the iPhoneOS 16.5 SDK in `xnu-deps` is still enough. If not, add a newer SDK path for the iOS 27 build;
   - new `KERNEL_CONFIGS` or `ARCH_CONFIGS` names.

3. **Add the version to the scripts.** Teach `xnu/xnu-env.sh`, `xnu/apply.sh` and `xnu/xnu-build.sh` to take the XNU tag and source directory from an environment variable (for example `XNU_TAG=xnu-12377.121.6` and `XNU_SRC=xnu-src/xnu-12377.121.6`). Keep 8796.121.2 as the default until the new build works.

4. **Port the Exynos 990 changes one group at a time.** Start with what the kernel needs to compile and start on z3s: board config, GICv2, timers, UART, storage and the device tree hooks. Then add display, GPU, USB, Wi-Fi, Bluetooth, audio, cellular and sensors. Copy new files from `xnu/files/` and move hunks from `xnu/redwood.patch` into a new patch for 12377.121.6. Commit each group when it builds.

5. **Check ARM64 pointer authentication.** iOS 27 uses pointer authentication on ARM64. Find where 12377.121.6 expects it and test what the Exynos 990 cores support. Record the result before changing kernel flags.

6. **Build for z3s and compare.** Build with the z3s machine config and `GIC_V2=1`. Compare the built kernel with the 8796.121.2 build: size, symbols and load address must fit the z3s kernel slot (see `devices/exynos990/z3s/device.json`).

7. **Only then test on the phone.** A successful boot on the SM-G988B is not confirmed. Do not mark any TODO as done until the phone shows it.

## Next after XNU builds

- Adapt the iOS 27 system image and userspace (`sysimage/`, `userland/`).
- Update the loader handoff for the new kernel format.
- Bring up hardware in the order in [TODO.md](../../TODO.md).
