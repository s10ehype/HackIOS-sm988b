# iOS 27 port plan — Galaxy S20 Ultra 5G (SM-G988B, z3s)

Goal: boot iOS 27 on the S20 Ultra with XNU 12377.121.6. This is a short plan for the first steps. The full task list is in [TODO.md](../../TODO.md).

## Current state

- The active HackIOS root has a build system for an unmodified upstream XNU 12377.121.6 baseline. See [docs/development/build.md](../development/build.md).
- The Linux host toolchain setup script is [`xnu/build/setup-host.sh`](../../xnu/build/setup-host.sh), run with `make setup-host`. It installs clang 11, cctools `ld64`, the iPhoneOS 26.0 SDK and helper tools under `xnu/toolchain/` without touching `reference/`. Tool versions are recorded in [docs/development/toolchain.md](../development/toolchain.md).
- The baseline host build produces and checks an ARM64 DEVELOPMENT kernel artifact (`xnu/build/out/xnu-12377.121.6/mach.development.t8101`, Mach-O `arm64e`, build-only and not runtime-tested). Milestone M1 is complete; progress is 13% (2/15).
- Two independent clean builds from empty `BUILD` trees in separate output directories succeeded on 2026-12-28 (`build: OK`, `xnu/build/out/xnu-12377.121.6-repro-a/` and `xnu/build/out/xnu-12377.121.6-repro-b/`) and produced identical 19,759,208-byte artifacts with SHA-256 `5b8d7e9dfd1669f0022bad76ab85e67a9adebed332cf9a238ceb654156878ef7` and 0 differing bytes. Earlier clean builds differed in 46 bytes from build time, temporary overlay paths and the content UUID; the fixes, commands and remaining source-path limit are in [docs/development/build.md](../development/build.md). The M1 artifact uses the upstream Apple T8101 machine config, not an Exynos 990 config; it is not an Exynos 990 kernel.
- The XNU tag is pinned in [xnu/configs/xnu-12377.121.6.lock](../../xnu/configs/xnu-12377.121.6.lock):
  tag `xnu-12377.121.6`, commit `ac9718fb1af618d5ce8678d0dc6e8a58f252216f`.
- The legacy Jesvi-iOS implementation (iOS 16.5 / XNU 8796.121.2) is preserved in `reference/jesvi-ios/`. It is not part of the active build.
- The z3s target profile is in [platform/exynos990/z3s](../../platform/exynos990/z3s). It has not booted on a phone yet.
- M2 platform bring-up research is recorded in [docs/hardware/exynos990.md](../hardware/exynos990.md), [docs/hardware/z3s.md](../hardware/z3s.md), [the XNU audit](exynos990-xnu-audit.md), [the platform design](z3s-platform-design.md), [the boot architecture](z3s-boot-architecture.md) and [the pointer-authentication analysis](z3s-pointer-authentication.md). The initial host-tested platform data/config layer is in `platform/exynos990/` (`common` SoC definitions and `z3s` board data). It has no drivers, no XNU machine config and no z3s kernel build. The planned first on-device step is a read-only EL1 probe ([plan](z3s-el1-probe-plan.md)); it is not implemented. M2 remains open and progress stays 13% (2/15).

## First steps: get XNU 12377.121.6 building

1. **Fetch the pinned source.** The build system keeps the source in an ignored directory (`xnu/source/xnu-12377.121.6`) and never touches the reference tree.

   ```sh
   make fetch-xnu
   ```

   `xnu/build/fetch.sh` checks that the tag resolves to the commit in the lock file.

2. **Set up the host toolchain.** On macOS this is Xcode. On Linux run `make setup-host` (`xnu/build/setup-host.sh`). The script installs the Linux toolchain under `xnu/toolchain/` and never reads `reference/`:
   - theos clang 11 and cctools `ld64`;
   - the iPhoneOS 26.0 SDK and the composed kernel SDK;
   - host tools (`flex`, `bison`, `m4`, `autoconf`, `automake`, `tcsh`, `original-awk`), `mig` and `unifdef`;
   - pinned AvailabilityVersions and libdispatch helper sources.

   The script needs network access and Ubuntu-style apt sources, but no root. See [docs/development/build.md](../development/build.md) for requirements, limits and the full list of installed parts.

3. **Do a clean baseline build with no patches.** `make build-xnu` checks for the toolchain and for clean upstream source, runs the upstream XNU make system for ARM64 `DEVELOPMENT`, and records the result in `xnu/build/out/xnu-12377.121.6/kernel-manifest.txt`:
   - build system changes between 8796 and 12377;
   - compiler and SDK changes. The legacy build used the iPhoneOS 16.5 SDK; the Linux toolchain uses the iPhoneOS 26.0 SDK;
   - new `KERNEL_CONFIGS`, `ARCH_CONFIGS` or `MACHINE_CONFIGS` names.

   M1 is checked now that `build-xnu` produces and checks that artifact. The artifact uses build-only stand-ins for withheld Apple internals; do not treat it as runtime-tested. A reproducible clean rebuild is done by removing `xnu/source/xnu-12377.121.6/BUILD` and running `build-xnu` with a separate empty `XNU_OUT`; run clean builds one at a time (see [docs/development/build.md](../development/build.md)).

4. **Port the Exynos 990 changes one group at a time.** Use the [XNU audit](exynos990-xnu-audit.md) and [boot architecture](z3s-boot-architecture.md) as the starting point. Do not build until a minimal EL1 probe has checked H-Arx EL2 state, timer/cache traps, memory access and the live FDT; the read-only first stage is planned in [z3s-el1-probe-plan.md](z3s-el1-probe-plan.md). Start with a z3s machine config and boot handoff, then GICv2, timer, early console, multi-bank memory and PSCI/SMP. Only then add storage and the remaining peripherals. The legacy `reference/jesvi-ios/xnu/` code is a hypothesis source only; do not trust its y2s-derived z3s memory or partition values.

5. **Pointer authentication:** the [analysis](z3s-pointer-authentication.md) records that A55/A76 lack `FEAT_PAuth` and M5 is unconfirmed. A z3s kernel must be plain `arm64`, not `arm64e`; do not claim Apple PAC or Arm PAuth compatibility before hardware probing and an actual design.

6. **Build for z3s and compare.** Build with the z3s machine config. Compare the built kernel with the 8796.121.2 build: size, symbols and load address must fit the z3s kernel slot (see `platform/exynos990/z3s/device.conf` and the reference profile).

7. **Only then test on the phone.** A successful boot on the SM-G988B is not confirmed. Do not mark any TODO as done until the phone shows it.

## Next after XNU builds

- Adapt the loader handoff for the new kernel format.
- Adapt the iOS 27 system image and userspace from the reference implementation.
- Bring up hardware in the order in [TODO.md](../../TODO.md).
