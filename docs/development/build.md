# HackIOS build system

The active build system lives at the repository root. It does not use
`reference/jesvi-ios/`.

## Current status

The Linux host toolchain setup, baseline build scripts and compatibility layer
are in place. Milestone M1 in [TODO.md](../../TODO.md) is complete and the
progress value is 13% (2/15).

Verification on 2026-12-28:

- The preserved artifact `xnu/build/out/xnu-12377.121.6/mach.development.t8101`
  is a Mach-O 64-bit `arm64e` executable, 19,759,160 bytes, SHA-256
  `69cace2401f80f5a503e5d107c838fff855ce76f3938a754389cb9a470135f5a`.
  Its fields agree with `kernel-manifest.txt`.
- Earlier clean rebuilds from an empty `BUILD` tree succeeded with `build: OK`
  and were kept for comparison. They are not bit-for-bit identical to each
  other or to the preserved artifact; the earlier comparison is under
  [Historical comparison: preserved artifact vs earlier clean run 1](#historical-comparison-preserved-artifact-vs-earlier-clean-run-1)
  and [Earlier clean builds: run 1 vs run 2](#earlier-clean-builds-run-1-vs-run-2).
- Two independent clean builds after the reproducibility fixes (`repro-a` and
  `repro-b`, in separate empty output directories) both produced a 19,759,208
  byte artifact with SHA-256
  `5b8d7e9dfd1669f0022bad76ab85e67a9adebed332cf9a238ceb654156878ef7`.
  `cmp` reports no differing bytes. The full build commands, environment and
  fixed inputs are under [Reproducibility fixes and independent verification](#reproducibility-fixes-and-independent-verification-2026-12-28).

The artifacts are **build-only**: they use stand-ins for withheld Apple-private
sources and symbols, so they are not runtime-validated and none has been booted
on a phone.

## Commands

```sh
./build.sh setup-host        # install the Linux host toolchain under xnu/toolchain/
./build.sh fetch-xnu [TAG]   # fetch upstream XNU source (default: xnu-12377.121.6)
./build.sh build-xnu         # build unmodified ARM64 DEVELOPMENT kernel
./build.sh check             # layout, syntax and config checks
./build.sh test              # same tests as check
make setup-host              # same as ./build.sh setup-host
make fetch-xnu               # same as ./build.sh fetch-xnu
make build-xnu               # same as ./build.sh build-xnu
make clean-xnu               # remove xnu/source and xnu/build/out
```

For a clean rebuild that keeps earlier artifacts, use a new empty output
directory and remove `BUILD` first:

```sh
rm -rf xnu/source/xnu-12377.121.6/BUILD
XNU_OUT="$PWD/xnu/build/out/xnu-12377.121.6-repro-a" bash xnu/build/build.sh
```

XNU always writes objects to `$XNU_SRC/BUILD/obj`. Removing that directory is
required to avoid stale objects. A separate `XNU_OUT` keeps the logs, manifest
and per-run firehose archive separate from earlier outputs. The source shadow
is at `$XNU_SRC/BUILD/source-overlay` so its embedded source paths do not depend
on `XNU_OUT`; `build.sh` recreates it from the clean source tree on every run.
Do not run two builds in one source tree at the same time; remove `BUILD`
before each clean build.

## Version selection

`xnu/build/env.sh` sets the defaults:

```sh
XNU_TAG=xnu-12377.121.6
XNU_SRC=xnu/source/xnu-12377.121.6
```

Override `XNU_TAG`, `XNU_SRC`, `XNU_OUT` or `XNU_CONFIG` in the environment or on the `make`
command line. The source directory is ignored by Git.

## Pinned source

`xnu/configs/xnu-12377.121.6.lock` records the verified source identity:

- repository: `https://github.com/apple-oss-distributions/xnu.git`
- tag: `xnu-12377.121.6`
- tag object: `9b6e7590204b89788e28b137ddfc897bb1292d8b`
- commit: `ac9718fb1af618d5ce8678d0dc6e8a58f252216f`

`fetch.sh` refuses a source tree whose commit does not match the lock.
`build.sh` checks that the source is at the locked tag and commit and has no
local changes outside `BUILD`.

## Host prerequisites for `build-xnu`

The baseline build uses the upstream XNU make system with:

- `ARCH_CONFIGS=ARM64`
- `KERNEL_CONFIGS=DEVELOPMENT`
- `MACHINE_CONFIGS=T8101` (default in `build.sh`; see
  [Configuration and T8101](#configuration-and-t8101))
- `BUILD_LTO=0`, `BUILD_WERROR=0`, `DO_CTFMERGE=0`, `CONCISE=1`
- `RC_DARWIN_KERNEL_VERSION=25.5.0`
- `SDKROOT=iphoneos`; on Linux this resolves to the composed SDK at
  `xnu/toolchain/sdk/iPhoneOS${XNU_SDK_VERSION:-26.0}.xnu.sdk`

On macOS this needs Xcode command line tools (`clang`, `xcrun`, `make`).

### Linux toolchain setup

The HackIOS root has its own setup script: `xnu/build/setup-host.sh`, run with
`make setup-host` or `./build.sh setup-host`. It installs everything under
`xnu/toolchain/` (ignored by Git), reads nothing from `reference/`, and can be
run again safely.

Host requirements:

- Linux x86_64 with `git`, `curl`, `tar`, `xz`, `unzip`, `make`, `gcc`, `perl`,
  `python3` and `dpkg-deb`
- network access to GitHub and to the configured apt package sources
- Ubuntu-style apt sources: the script downloads the needed `.deb` packages and
  extracts them under `xnu/toolchain/host`, so it does not need root
- `unshare -rm` support when `/bin/csh` is missing; `build-xnu` uses a private
  mount namespace to make `csh` point at the toolchain `tcsh` for XNU's
  `doconf` script

The exact versions and pinned helper commits are recorded in
[toolchain.md](toolchain.md). In short, the verified setup uses theos clang
11.1.0 (`arm64-apple-ios26.0`), cctools `ld64-609`, the iPhoneOS 26.0 SDK,
macOS 26.1 Kernel.framework headers for the iig stand-in, and host tools from
Ubuntu packages.

`build.sh` checks for the installed toolchain and stops with `host toolchain not
installed; run: make setup-host` if it is missing.

### Linux build flow

`xnu/build/build.sh` on Linux:

1. checks that the XNU source is at the locked tag and commit with no local changes
2. refreshes the wrappers, forced-include headers and iig stand-ins from
   `xnu/host/`, and builds the Linux `kextsymboltool` seek shim
   (`kextsym_lseek.so`) before entering the csh mount namespace
3. enters a private mount namespace to supply `csh` when `/bin/csh` is absent
4. prepares a config overlay that enables the upstream `nos_arm_asm` and
   `nos_arm_pmap` options, and a shadow `SOURCE_DIR` at
   `$XNU_SRC/BUILD/source-overlay` with tracked build-only stand-ins for
   withheld AMCC/CTRR files (the path is stable across `XNU_OUT` values)
5. runs upstream XNU make target `exporthdrs`; mig preprocessing uses
   `MIGCC=xnu-migcc` so the mig parser does not receive the compile-only
   compatibility declarations
6. compiles `libdispatch-1542/src/firehose/firehose_buffer.c` into
   `$XNU_OUT/firehose/firehose_buffer.o`, archives it as
   `$XNU_OUT/firehose/libfirehose_kernel.a`, and installs a copy at the SDK
   path used by the link
7. runs the upstream XNU make system for ARM64 `DEVELOPMENT` with the fixed
   `KERNEL_BUILD_DATE` and logs to `xnu/build/out/xnu-12377.121.6/build.log`
   (or `$XNU_OUT/build.log`)
8. checks that the result is an ARM64 kernel file, copies it to `$XNU_OUT` and
   writes `kernel-manifest.txt` (including `build_date`, compiler and linker
   version lines)

### Compile compatibility

Stock clang 11 cannot build XNU 12377.121.6 as-is. The build uses wrapper
options and compatibility headers from `xnu/host/` without changing the XNU
source tree:

- `xnu-clang` maps unsupported compiler flags and target options, always passes
  `-w` (suppresses warnings, in addition to stripping `-Werror`/`-Weverything`),
  adds `-Xclang -target-feature -Xclang +predres`, and rewrites
  the C23 empty initializer `= {}` for scalar objects to `= {0}` through a VFS
  overlay. It also adds `-ffile-prefix-map=<temp copy>=<original path>` for
  every overlay copy so `__FILE__` and debug paths keep the original source
  path instead of a random temporary path
- `xnu-migcc` runs the same cross clang target without the compile-only
  compatibility headers, only for mig's preprocessing step
- `xnu/host/hostinc/xnu_clang_compat.h` provides compile-only replacements for
  missing clang builtins and macros (for example `__ptrauth` argument handling,
  `__builtin_clzg`/`__builtin_ctzg`, C++ `static_if`, and `__ARM_ARCH_8_2__`)
- `xnu/host/extheaders/` and `xnu/host/iig-headers/` contain compile-only
  stand-ins for private Apple headers and for Apple's private `iig` output
- `xnu/host/standins/` supplies build-only stand-ins for the four withheld
  AMCC/CTRR files and for withheld PPL, KDK and tunables symbols (including
  export-check stubs for disabled or withheld PMAP/IOMMU/DART/UAT code)
- `xnu/host/iig-impl/` supplies the stand-in iig implementation, including
  forwarders and stub definitions for expected iig exports
- `xnu/host/linux/kextsym_lseek.c` emulates Darwin's nonzero seek result on
  `/dev/null` so the unmodified `kextsymboltool` export check passes on Linux

These stand-ins are not ABI-complete. Some have only build-time behavior (for
example, C++ `static_if` has no patchable entries, and PPL/iig stubs return
unsupported or no-op results). Any kernel that this toolchain produces is a
build-only artifact; it is not tested for runtime behavior on the phone. See
[Build-only stand-ins and export stubs](#build-only-stand-ins-and-export-stubs-audit)
for the full audit.

## Verification (2026-12-28)

The verification was run on the Linux host described in
[toolchain.md](toolchain.md). XNU source stayed unmodified: `git status
--porcelain` in the source tree (excluding `BUILD`) was empty before and after
each build.

### Existing artifact verification

Artifact: `xnu/build/out/xnu-12377.121.6/mach.development.t8101`

| Check | Result |
|---|---|
| `file` | `Mach-O 64-bit arm64e 00) executable, flags:<NOUNDEFS\|PIE>` |
| Mach header (`otool -hv`) | `MH_MAGIC_64`, cputype `ARM64` (16777228), cpusubtype `E` (2), caps `0x00`, filetype `EXECUTE` (2), `ncmds=29`, `sizeofcmds=5872`, flags `NOUNDEFS PIE` |
| `LC_BUILD_VERSION` | platform 2 (iOS), minos 26.0, sdk 26.0, tool 3 (ld), version 609.0 |
| `LC_UUID` | `6487E056-5E8C-35BC-A689-464865524215` |
| File size | 19,759,160 bytes |
| SHA-256 | `69cace2401f80f5a503e5d107c838fff855ce76f3938a754389cb9a470135f5a` |
| Global symbols (`nm -g`) | 23,862 lines; includes `_machine_startup` and `_pmap_bootstrap` |
| `kernel-manifest.txt` | `tag=xnu-12377.121.6`, `commit=ac9718fb1af618d5ce8678d0dc6e8a58f252216f`, `config=DEVELOPMENT`, `arch=ARM64`, `machine=T8101`; `size`, `sha256` and `type` agree with the artifact |
| Embedded version string | `Darwin Kernel Version 25.5.0: Mon Dec 28 13:16:13 UTC 2026; root:xnu-12377.121.6[xnu-12377.121.6]/BUILD/obj/DEVELOPMENT_ARM64_T8101` |

The manifest was written at `built=2026-12-28T14:54:08Z`, but the embedded
version time is 13:16:13 UTC. That showed the existing artifact had been
produced incrementally and reused objects from an earlier build.

### Configuration and T8101

`xnu/configs/arm64-development.conf` selects only `KERNEL_CONFIG=DEVELOPMENT`,
`ARCH_CONFIG=ARM64`, `SDKROOT=iphoneos` and `BUILD_LTO=0`. The machine config
comes from the default `MACHINE_CONFIG=${MACHINE_CONFIG:-T8101}` in
`xnu/build/build.sh`.

T8101 is an upstream Apple board profile, not a generic ARM64 baseline:

- `makedefs/MakeInc.def` lists `T8101` in
  `SUPPORTED_ARM64_MACHINE_CONFIGS` and sets
  `MACHINE_FLAGS_ARM64_T8101 = -DARM64_BOARD_CONFIG_T8101 -mcpu=apple-a14`.
  The `xnu-clang` wrapper maps `-mcpu=apple-a14` to `-mcpu=apple-a13` because
  clang 11 does not know `apple-a14`.
- `pexpert/pexpert/arm64/board_config.h` for `ARM64_BOARD_CONFIG_T8101`
  includes `pexpert/pexpert/arm64/H13.h`, defines `MAX_CPUS 8`, `MAX_CPU_CLUSTERS 2`,
  `PMAP_CS`/`XNU_MONITOR` (unless `CONFIG_SPTM`) and `USE_APPLEARMSMP`.
- The artifact name `mach.development.t8101` comes from the make variable
  `MACHINE_CONFIGS=T8101`; it is not an Exynos 990 target.

T8101 is appropriate only as an upstream-supported Apple `arm64e` target to
prove the M1 host build path. It is **not** appropriate as a generic ARM64
baseline or as a kernel for the SM-G988B. M2 must add the z3s/Exynos 990
machine and board configuration. Do not describe this artifact as an Exynos 990
kernel.

### Clean rebuild

The clean runs in this section and the two comparison sections below used the
build scripts before the reproducibility fixes. Their artifacts and logs are
preserved. The newer fixed builds are in
[Reproducibility fixes and independent verification](#reproducibility-fixes-and-independent-verification-2026-12-28).

The existing artifact was copied to
`xnu/build/out/xnu-12377.121.6-preserved/` before the clean work. The original
artifact at `xnu/build/out/xnu-12377.121.6/` was not overwritten.

The first attempt removed `xnu/source/xnu-12377.121.6/BUILD` and ran
`build.sh` with `XNU_OUT=xnu/build/out/xnu-12377.121.6-clean`. It failed in the
`exporthdrs` stage. The log showed mig parsing compile-only compatibility
headers and failing on `stdint.h`, `static_if.h` and `uat.h`, then failing to
find `EXPORT_HDRS/bsd/arm/types.h`. Root cause: `MIGCC` defaulted to `CC`
(`xnu-clang`), so mig's preprocessor got `xnu_clang_compat.h` and the shadow
`uat.h`/`static_if.h`, while the machine-dependent export headers did not exist
yet. This did not show up in the incremental build because the old exported
headers were already present.

The fix is `xnu/host/wrappers/xnu-migcc`, which sets `HACKIOS_SKIP_COMPAT=1`
before calling `xnu-clang`; `xnu-clang` then omits the compile-only include
and extheaders include path for mig preprocessing only. `build.sh` passes
`MIGCC=xnu-migcc`, and `setup-host.sh`/`build.sh` install and chmod the wrapper.
The clean build was then repeated from an empty `BUILD` tree with no other
changes.

Clean build run 1 (log: `xnu/build/out/xnu-12377.121.6-clean-run1/`):

| Item | Result |
|---|---|
| Pipeline | `build: OK`, exit 0 (`build-pipeline.log`) |
| Build log | `build.log` captured; only make's `-j1 forced in submake` warning; no compiler errors |
| `exporthdrs` | passed (`exporthdrs.log`); `MIG checked` and all symbol-set steps ran |
| Artifact | `mach.development.t8101`, Mach-O 64-bit `arm64e` executable, flags `NOUNDEFS PIE` |
| Size | 19,759,216 bytes |
| SHA-256 | `f0d223984036695286430826161360da753669b8925d22178530fc5eae340773` |
| Manifest | `built=2026-12-28T17:37:14Z`; size, sha256, tag, commit, config and arch agree with the artifact |
| Embedded version | `Darwin Kernel Version 25.5.0: Mon Dec 28 17:36:43 UTC 2026; ...` |
| `LC_UUID` | `5EE5A290-30FD-38E2-8141-6DCC0BB816C2` |
| Global symbols | 23,862; `_machine_startup`, `_pmap_bootstrap` and the stand-in symbols are present |

Clean build run 2 (`xnu/build/out/xnu-12377.121.6-clean/`, same output path
as run 1):

| Item | Result |
|---|---|
| Pipeline | `build: OK`, exit 0 |
| Artifact | `mach.development.t8101`, Mach-O 64-bit `arm64e` executable, flags `NOUNDEFS PIE` |
| Size | 19,759,216 bytes |
| SHA-256 | `8dce392992dc048ad39ceb424ea3f4b0b505da6c0d373e580545c331807e9e52` |
| Manifest | `built=2026-12-28T18:02:29Z`; size, sha256, tag, commit, config and arch agree with the artifact |
| Embedded version | `Darwin Kernel Version 25.5.0: Mon Dec 28 18:02:05 UTC 2026; ...` |
| `LC_UUID` | `FE4DFA1B-19D3-3525-86BC-F652BFC79763` |
| Global symbols | 23,862; same symbol names and addresses as run 1 |

Run 2 was started from another empty `BUILD` tree with the same `XNU_OUT`
path. A runner restart interrupted it during the IOKit C++ compile; after
removing the incomplete `.tmp` file, it was resumed with the same output path.
All objects present at resume time came from run 2 itself (no objects from
run 1 or the preserved artifact were present). Its complete logs are
`build-run2-part1.log` (before the interruption) and `build.log` (resume to
link).

### Historical comparison: preserved artifact vs earlier clean run 1

Preserved incremental artifact vs clean build run 1:

| Item | Preserved artifact | Clean build run 1 |
|---|---|---|
| Type / arch / config | Mach-O 64-bit `arm64e` executable, `DEVELOPMENT`, `ARM64`, `T8101` | same |
| Size | 19,759,160 | 19,759,216 (+56) |
| SHA-256 | `69cace2401f80f5a503e5d107c838fff855ce76f3938a754389cb9a470135f5a` | `f0d223984036695286430826161360da753669b8925d22178530fc5eae340773` |
| Source commit | `ac9718fb1af618d5ce8678d0dc6e8a58f252216f` | same |
| Compiler / linker | clang 11.1.0 / ld64-609 | same |
| Build time in manifest | 2026-12-28T14:54:08Z | 2026-12-28T17:37:14Z |
| Embedded version time | Mon Dec 28 13:16:13 UTC 2026 | Mon Dec 28 17:36:43 UTC 2026 |
| `LC_UUID` | `6487E056-5E8C-35BC-A689-464865524215` | `5EE5A290-30FD-38E2-8141-6DCC0BB816C2` |
| Global symbols | 23,862 | 23,862 (same symbol names and count) |

The hashes differ, and the difference is not only the timestamp:

- The preserved artifact contains 3 absolute `source-overlay` path strings and
  241 absolute `xnu/source/xnu-12377.121.6` path strings. Clean run 1 contains
  229 `source-overlay` path strings and 15 `xnu/source/xnu-12377.121.6` path
  strings (mostly headers). The clean build consistently compiles through the
  shadow `SOURCE_DIR`; the preserved artifact kept object files from an earlier
  build setup with the direct source path.
- `__TEXT,__cstring` grew from `0x105f2a` to `0x10746c` bytes; the `__DATA_CONST`
  segment grew by 56 bytes.
- The symbol set is identical (0 symbol-name differences), but some symbol
  addresses moved; 6,926,576 bytes differ in a byte-by-byte comparison.
- The embedded build time differs because XNU's `config/version.c.template`
  stamps `KERNEL_BUILD_DATE` (default: current time) into `version[]`.

This means the preserved incremental artifact is **not** reproducible from a
clean tree. Clean run 1 was the verified result of the pre-fix build scripts;
the current scripts and their independent verification are below.

### Earlier clean builds: run 1 vs run 2

Both runs used the build scripts before the reproducibility fixes. They were
made from empty `BUILD` trees with the same source, config, toolchain and
`XNU_OUT` path (`xnu/build/out/xnu-12377.121.6-clean`).

| Item | Clean run 1 | Clean run 2 |
|---|---|---|
| Size | 19,759,216 | 19,759,216 |
| SHA-256 | `f0d223984036695286430826161360da753669b8925d22178530fc5eae340773` | `8dce392992dc048ad39ceb424ea3f4b0b505da6c0d373e580545c331807e9e52` |
| Global symbols | 23,862 | 23,862 (same names and addresses) |
| Section names and sizes | identical | identical |
| `LC_UUID` | `5EE5A290-30FD-38E2-8141-6DCC0BB816C2` | `FE4DFA1B-19D3-3525-86BC-F652BFC79763` |
| Embedded version time | Mon Dec 28 17:36:43 UTC 2026 | Mon Dec 28 18:02:05 UTC 2026 |

`cmp -l` finds exactly 46 differing bytes between the two clean artifacts:

- 16 bytes are the `LC_UUID` load command value (it changes when the file
  content changes);
- 10 bytes are the differing time digits in the two generated version strings
  (`__kernelVersionString` and `version[]`);
- 20 bytes are the 10 random characters in each of two temporary VFS-overlay
  paths of the form `/tmp/tmp.XXXXXXXXXX/h1`. `xnu-clang` copies overlaid
  source files into a `mktemp` directory; the `__FILE__` strings in their
  assertions keep that temporary path. The temporary name changes on every
  build. (Two source files were affected: `osfmk/arm/pmap/pmap.c` and
  `libkern/os/log.c`; see the root-cause table below.)

The earlier clean build was stable apart from the build time, temporary
VFS-overlay paths and the resulting UUID. The SHA-256 differed, so those runs
were **not** bit-for-bit reproducible. The fixes and new independent builds
are recorded next.

### Reproducibility fixes and independent verification (2026-12-28)

#### Root causes

| Difference | Origin | Cause |
|---|---|---|
| 10 bytes of build-time digits in the two embedded version strings | XNU version generator (`config/newvers.pl` and `config/version.c.template`), not the compiler or linker | `newvers.pl` runs `date` unless `KERNEL_BUILD_DATE` is set; XNU already supports `KERNEL_BUILD_DATE` and `KERNEL_BUILD_OBJROOT` overrides |
| 20 differing bytes: the 10 random characters in each of two temporary VFS-overlay paths (`/tmp/tmp.XXXXXXXXXX/h1`) | The tracked `xnu-clang` compiler wrapper, not XNU source or ld64 | Clang 11 reports the VFS overlay `external-contents` path as `__FILE__`. Two source files were copied to per-process `mktemp` files for rewrites: `osfmk/arm/pmap/pmap.c` (the withheld `#error "XPRR configuration error"` placeholder) and `libkern/os/log.c` (C23 scalar `= {}` initializers). Their assertion strings kept the random copy path |
| Path dependence when `XNU_OUT` differs | `xnu/build/build.sh` | `SOURCE_DIR` was `$XNU_OUT/source-overlay`; that absolute path appears in 229 assertion/panic strings, so two builds with separate output directories would differ even after fixing the timestamp and temporary paths |
| 16 bytes in `LC_UUID` | Linker (`ld64-609`), indirectly | `ld64-609` has no `-uuid` value option. By default it computes a content UUID (`OutputFile::computeContentUUID`, MD5 in this ld64) from the linked output, and the output filename contributes to the hash. When we linked the same object to the same output path twice, the UUID and file bytes were identical; linking to two different output paths changed only the 16 UUID bytes. `-random_uuid` produced different UUIDs on every link; `-no_uuid` removes the command. XNU uses the default (no uuid option in its link flags), so once content and output path are fixed the UUID is deterministic |

To check the linker behavior directly, a test with `version.o` gave:

- same object, same output path, default flags: identical SHA-256 and identical `LC_UUID`;
- same object, different output paths, default flags: only bytes 593-608 (the `LC_UUID` payload) differed;
- `-random_uuid`: different UUID on each link;
- `-no_uuid`: no `LC_UUID` command.

No linker option was added. `-no_uuid` would remove a useful load command and
`-random_uuid` is the opposite of what is needed. The artifact was not patched
after linking.

#### Changes made

| File | Change |
|---|---|
| `xnu/build/env.sh` | Added documented `XNU_BUILD_DATE` default `Wed Jun 17 23:28:50 UTC 2026`, the UTC commit time of pinned XNU commit `ac9718fb1af618d5ce8678d0dc6e8a58f252216f`; sets and exports `KERNEL_BUILD_DATE` (also overridable directly). The kernel version string still contains the version, variant, builder and objroot |
| `xnu/build/build.sh` | Passes `KERNEL_BUILD_DATE` in `MAKEARGS` for Linux and macOS; moves the shadow source overlay to `$XNU_SRC/BUILD/source-overlay` (independent of `XNU_OUT`, excluding `BUILD` from its symlink loop); builds fresh firehose object/archive under `$XNU_OUT/firehose` and copies the archive into the SDK; logs `build_date` and writes `build_date`, `clang` and `linker` fields to `kernel-manifest.txt` |
| `xnu/host/wrappers/xnu-clang` | Adds `-ffile-prefix-map=<temp copy>=<original source path>` for every VFS overlay copy. The per-process `mktemp` directory stays, so parallel builds stay safe, but `__FILE__` and debug paths use the original source path. Dependency files still have the temporary path rewritten to the original path |

No XNU source file, stand-in, linker flag or finished binary was changed for
reproducibility.

#### Commands and environment

Both builds used the same pinned source, configuration, compiler, linker and
documented environment, and separate empty output directories:

```sh
rm -rf xnu/source/xnu-12377.121.6/BUILD
XNU_OUT="$PWD/xnu/build/out/xnu-12377.121.6-repro-a" bash xnu/build/build.sh

rm -rf xnu/source/xnu-12377.121.6/BUILD
XNU_OUT="$PWD/xnu/build/out/xnu-12377.121.6-repro-b" bash xnu/build/build.sh
```

- Host: Ubuntu 24.04.5 LTS x86_64, Linux `7.0.0-38-generic`, 4 CPUs, 7.8 GiB RAM
- XNU: tag `xnu-12377.121.6`, commit `ac9718fb1af618d5ce8678d0dc6e8a58f252216f`
- Configuration: `KERNEL_CONFIG=DEVELOPMENT`, `ARCH_CONFIG=ARM64`,
  `MACHINE_CONFIG=T8101`, `SDKROOT=iphoneos`, `BUILD_LTO=0`, `BUILD_WERROR=0`,
  `DO_CTFMERGE=0`, `CONCISE=1`, `SDKROOT` resolved to
  `iPhoneOS26.0.xnu.sdk`, `RC_DARWIN_KERNEL_VERSION=25.5.0`
- Fixed date: `XNU_BUILD_DATE=KERNEL_BUILD_DATE=Wed Jun 17 23:28:50 UTC 2026`
- Compiler/linker: theos clang `11.1.0` (`L1ghtmann/llvm-project` commit
  `210562a8907c5f1ec4a02c7ac969d26d81d304a0`), `ld64-609` (build
  18:23:25 Sep 6 2023); `CC=xnu-clang`, `CXX=xnu-clang++`, `MIGCC=xnu-migcc`
- Helper tools: GNU Make 4.3, GCC 13.3.0, Python 3.12.3, Perl 5.38.2, Git 2.43.0,
  flex 2.6.4, bison 3.8.2, m4 1.4.19, tcsh 6.24.10, `original-awk`,
  `mig`/`migcom` (`bootstrap_cmds-138`, commit
  `f337e600741638896fb6056ce87c6479f74b89a3`), unifdef 2.12
- Each run has `build-environment.txt`, `kernel-manifest.txt`,
  `build.log`, `build-pipeline.log`, `exporthdrs.log`, `firehose.log`,
  `firehose/`, `config-overlay/`, `kextsym_lseek.so` and
  `mach.development.t8101` under its `XNU_OUT`
- Build A ran from 19:15:53Z to 19:41:46Z. Build B started at 19:43:27Z, was
  interrupted by a runner restart at 19:57:53Z with 569 objects from its own
  tree, had incomplete `.tmp` files removed, and resumed at 19:58:35Z; it
  completed at 20:10:29Z. B's logs are `build-run-b-part1.log` and
  `build-pipeline-part1.log` for phase 1, and `build.log` and
  `build-pipeline.log` for the resume. `BUILD` was deleted before B, so no
  object, generated file or cached product from A was reused. B's phase 1 and
  phase 2 both came only from B's own `BUILD` tree. The clean source tree
  stayed unmodified (`git status --porcelain` excluding `BUILD` was empty)

#### Results

| Check | Build A (`repro-a`) | Build B (`repro-b`) |
|---|---|---|
| Pipeline | `build: OK`, exit 0 | `build: OK`, exit 0 (resume) |
| Artifact | `mach.development.t8101` | `mach.development.t8101` |
| Size | 19,759,208 bytes | 19,759,208 bytes |
| SHA-256 | `5b8d7e9dfd1669f0022bad76ab85e67a9adebed332cf9a238ceb654156878ef7` | `5b8d7e9dfd1669f0022bad76ab85e67a9adebed332cf9a238ceb654156878ef7` |
| `file` | Mach-O 64-bit `arm64e` executable, flags `NOUNDEFS PIE` | same |
| Mach header | `MH_MAGIC_64`, `ARM64`, subtype `E`, caps `0x00`, `EXECUTE`, `ncmds=29`, `sizeofcmds=5872`, `NOUNDEFS PIE` | same |
| `LC_BUILD_VERSION` | platform 2 (iOS), minos 26.0, sdk 26.0, tool 3 (ld), version 609.0 | same |
| `LC_UUID` | `053A9ED4-486A-3F22-B909-8C8ACF5E2426` | `053A9ED4-486A-3F22-B909-8C8ACF5E2426` |
| Global symbols (`nm -g`) | 23,862 lines | 23,862 lines |
| Embedded version | `Darwin Kernel Version 25.5.0: Wed Jun 17 23:28:50 UTC 2026; root:xnu-12377.121.6[xnu-12377.121.6]/BUILD/obj/DEVELOPMENT_ARM64_T8101` | same |
| Temporary `/tmp/tmp.` strings | 0 | 0 |
| `XNU_OUT` path strings | 0 | 0 |
| Section layout signature | `2de1c56fbc3eb77c81c2544dd089f3663aec6d3296692042a668ba5aa8206c8f` | same |
| Manifest | `built=2026-12-28T19:41:46Z`, `build_date=Wed Jun 17 23:28:50 UTC 2026`, size/sha/tag/commit/config/arch agree | `built=2026-12-28T20:10:29Z`, `build_date=Wed Jun 17 23:28:50 UTC 2026`, size/sha/tag/commit/config/arch agree |

Byte-for-byte comparison:

```text
$ cmp xnu/build/out/xnu-12377.121.6-repro-a/mach.development.t8101 \
      xnu/build/out/xnu-12377.121.6-repro-b/mach.development.t8101
$ echo $?
0
```

`cmp` reports **0 differing bytes** and both files have the same SHA-256.
This is a verified **bit-for-bit reproducible** result for the documented
environment and the same absolute source tree path.

#### Remaining limitations

- The kernel still embeds absolute source paths (`$XNU_SRC/BUILD/source-overlay/...`
  and `$XNU_SRC/...` headers) in `__FILE__`/assertion strings and the version
  string uses the XNU `BUILD/obj` path. Identical hashes require the same
  absolute source tree path. This was verified at
  `/workspace/chats/b5e0ff5f5ec30a1579555e76/xnu/source/xnu-12377.121.6`; a
  different checkout path is expected to change the hash. No path-independent
  claim is made.
- Builds in one source tree are sequential: XNU writes objects to
  `$XNU_SRC/BUILD/obj` and the shadow source to `$XNU_SRC/BUILD/source-overlay`.
  Each clean build must remove `BUILD` first; do not run two builds there at
  once.
- `kernel-manifest.txt`'s `built=` field records wall-clock time, and the
  generated `compile_commands`/`.o.json` files and logs contain build-time
  paths and temporary overlay locations. These are not part of the kernel
  artifact and do not affect the matching SHA-256.
- `KERNEL_BUILD_OBJROOT` is not overridden; XNU's default value appears as
  `root:xnu-12377.121.6[xnu-12377.121.6]/BUILD/obj/DEVELOPMENT_ARM64_T8101`.
  Setting `XNU_BUILD_DATE`/`KERNEL_BUILD_DATE` to another value changes the
  embedded version string and therefore the hash by design.
- The result is still build-only (stand-ins, no runtime test) and the Apple
  T8101 configuration is not an Exynos 990 target.

## Build-only stand-ins and export stubs (audit)

None of these stand-ins is a substitute for a validated Apple implementation.
They exist so the open-source XNU tree can compile and link on the M1 host.
Every entry below records: what it replaces, why the build needs it, whether it
changes kernel code or only build tooling, whether it could conceal an
unresolved dependency, and what a real device build needs.

### Withheld AMCC/CTRR/PPL/KDK/tunables sources

| Stand-in | Replaces | Why needed | Effect (kernel code or tooling) | Could hide an unresolved dependency? | Must be replaced for a real device? |
|---|---|---|---|---|---|
| `xnu/host/standins/amcc_rorgn_common.c` | Apple withheld `osfmk/arm64/amcc_rorgn_common.c` | `nos_arm_asm` object list expects it | Compiled into kernel: `rorgn_begin`/`rorgn_end` are 0; `rorgn_stash_range`, `rorgn_lockdown`, `rorgn_validate_core` are no-ops; `rorgn_contains` returns `defval` | Yes: CTRR/AMCC read-only region protection is absent | Yes: implement or adapt the memory-protection design for z3s |
| `xnu/host/standins/amcc_rorgn_ppl.c` | withheld `osfmk/arm64/amcc_rorgn_ppl.c` and PPL/code-signing entry points referenced by `pmap.c`, `ppl.c` and `locore.s` | PPL code is not in the public source drop | Compiled into kernel: 5 zero/NULL data symbols (`pmap_cs`, `pmap_cs_acceleration_buf`, lock, runtime pointer, blob limit), 25 `PPL_STUB` functions returning 0, 3 asm entry points (`_aprr_ppl_enter`, `_return_to_ppl`, `ppl_return_to_kernel_mode`) | Yes: PPL and code-signing paths silently do nothing | Yes: replace with real PPL or remove/rework the paths for z3s |
| `xnu/host/standins/amcc_rorgn_ppl_amcc.c` | withheld `osfmk/arm64/amcc_rorgn_ppl_amcc.c` plus private KDK/libT8101 symbols | referenced by open-source pmap/code-signing code and required by export lists | Compiled into kernel: 11 `KDK_STUB` functions returning 0 (`CleanPoC_DcacheRegion_Force_*`, `check_entitlement_pmap`, `disable/enable_dc_mva_ops`, `is_profile_upp`, `ml_device_is_prod_fused`, `ml_enable_monitor`, `pmap_pending_preemption`, `pmap_performs_stage2_translations`, `ptep_get_iommu`); 2 LLVM PGO runtime stubs returning 0; a functional `ntohl` (`bswap32`); 48 zero-return export stubs (see below) | Yes: cache maintenance, production-fuse detection, monitor init, stage-2/IOMMU hooks and all DART/SPTM/UAT/PMAP private exports are placeholders | Yes |
| `xnu/host/standins/amcc_rorgn_pv_ctrr.c` | withheld `osfmk/arm64/amcc_rorgn_pv_ctrr.c` | build list references the file | Compiled, but the file is empty; T8101 uses CTRR rather than PV CTRR | It provides no PV CTRR symbols; another configuration can fail to link | Yes for any configuration that uses PV CTRR |
| `xnu/host/extheaders/arm64/ppl/uat.h` | withheld T8101 `<arm64/ppl/uat.h>` and PPL declarations used by `pmap.c` | open-source pmap includes it and uses xPRR permissions/types | Kernel code: xPRR enum values, `xprr_perm_to_pte`, `pte_to_xprr_perm`, `is_pte_xprr_protected`, PPL lockdown prototypes, CS state externs and handler-table indices. The constants are stand-in values, not validated Apple ABI | Yes: wrong permission/ABI assumptions can compile cleanly | Yes: replace with real PPL headers and validate against target |
| `xnu/host/extheaders/arm64/ppl/sart.h` | withheld `<arm64/ppl/sart.h>` | `pmap.c` calls `sart_bootstrap()` | Kernel code: inline empty `sart_bootstrap`; no SART init | Yes for Apple hardware; Exynos 990 has no Apple SART | Replace or remove for z3s; do not treat as functional |
| `xnu/host/extheaders/arm64/tunables/tunables.s` | withheld `osfmk/arm64/tunables/tunables.s` | `start.s` includes it | Kernel code: `APPLY_TUNABLES` and `SET_PIO_ONLY_REGISTERS` are empty macros; no early MIDR tunables are applied | Yes: missing errata/tunable setup can be invisible | Replace with target-appropriate tunables or document their absence for z3s |
| `xnu/host/extheaders/CoreEntitlements/V2/API.h`, `Kernel.h` | withheld CoreEntitlements V2/KDK headers | AMFI/pmap CS code includes V2 names | Kernel build: `CEContext_t` is an opaque `uint64_t[16]`; `CEKernelAPI_t` is a stand-in function table; `CEReturn_t`/`CEBuffer_t`/`CEElement_t` are stand-in layouts | Yes: struct sizes and function-table layout are not verified ABI | Yes |
| `xnu/host/extheaders/TrustCache/*` | TrustCache headers absent from the public iPhoneOS 26.0 SDK | kernel code uses trust-cache types and helpers | Compile-time declarations and inline helpers/config table; no new out-of-line implementations | Possible ABI mismatch if struct layouts differ from Apple's runtime | Verify/replace with matching SDK headers for a real build |
| `xnu/host/extheaders/CodeSignature/Entitlements.h` | closed CodeSignature framework entitlement names | browser-engine gating code needs the string constants | Kernel code: four entitlement string constants; no function stubs | Only if those entitlement strings matter to a shipped feature | Confirm/replace against the real SDK if used |
| `xnu/host/extheaders/DriverKit/IOUserServer.h` | macOS 26.1 SDK DriverKit header missing `IOUserServer::Panic` from XNU 12377 | `IOUserServer.iig` source uses the newer method | Kernel C++ declarations/method-table macros are changed at compile time: the header does `#undef IOUserServer_Methods` and redefines the entire method macro (`Create`, `Panic`, `Exit`, `LoadModule`, invoke/impl entries), not just an appended method. It must be kept in sync with the SDK's other methods | Yes if the redefined method table does not match the real iig output or the SDK changes | Use matching iig/SDK headers |
| `xnu/host/iig-headers/TestDextRematch.h` | iig-generated header for the test-only `TestDextRematch` class | Apple's iig is not public | Kernel test class method-table macros only | Test-only; hides iig differences for this class | Use real iig or disable the test class for a device build |

### iig DriverKit and Private/IOKit export stubs

`xnu/host/iig-impl/OSObject.iig.cpp` (with `xnu/host/wrappers/iig`,
`xnu/host/gen-iig-stubs.py` and the empty `.iig.cpp` fallbacks) replaces the
output of Apple's closed-source `iig` tool. `iig` normally generates the
DriverKit class implementations, RPC dispatch methods and export symbols.
The stand-in file contains:

- 9 `OSDefineMetaClass...` definitions for classes that only exist as DriverKit
  interfaces (`IODispatchSource`, `IOEventLink`, `IOWorkGroup`,
  `IODispatchQueue`, `OSAction`, `IODataQueueDispatchSource`,
  `IOInterruptDispatchSource`, `IOServiceNotificationDispatchSource`,
  `IOServiceStateNotificationDispatchSource`);
- 21 asm forwarders that branch to the open-source `*_Impl` methods (for
  example `IOUserClient::_ExternalMethod`, `IOUserServer::LoadModule/Exit`,
  `IOService::Start/Stop/SetPowerState/...`); 14 of these match `IOKit.exports`
  and 7 are internal/alias entries;
- 51 `__iig_stub_*` DriverKit RPC/dispatch stubs returning
  `kIOReturnUnsupported` (the `Dispatch(IORPC)` and related `_Dispatch`/Session
  methods);
- 123 `__iig_export_stub_*` export stubs (IOKit/Private/Libkern classes such as
  `IOUserClient`, `IOUserServer`, `IOMemoryDescriptor`, `IODMACommand`,
  `IODataQueueDispatchSource`, `IOInterruptDispatchSource`, `IOService`,
  `IOExtensiblePaniclog`, `OSAction`, `OSObject` and `IOUnifiedAddressTranslator`).
  Of the 174 stub aliases, 153 match entries in the XNU export lists
  (`IOKit.exports` 99, `Private.exports` 20, `Libkern.exports` 18,
  `Private.arm64.exports` 16); the other 21 are alias forms (for example
  `getPimaryInterruptTimestamp`/`getPrimaryInterruptTimestamp` and
  `resources`/`getResourceService`), dispatch/test entries or symbols outside
  the checked export lists;
- 6 zero-valued data stand-ins: `IOUnifiedAddressTranslator` and
  `OSAction_IOUserClient_KernelCompletion` `gMetaClass`, `superClass` and
  vtable entries.

Effect: this changes kernel code and the exported symbol table. It satisfies
the link and `check_all_exports` checks, but DriverKit RPC/user-client paths,
IOExtensiblePaniclog and IOUnifiedAddressTranslator (UAT) methods are not
functional. It can conceal missing iig-generated methods. A real device build
needs real iig output or a deliberate replacement for every used method.

### DART, IOMMU, UAT, SART, SPTM and PMAP export stubs

The asm block in `xnu/host/standins/amcc_rorgn_ppl_amcc.c` defines 48
zero-return symbols:

- 19 PMAP/IOMMU/NVMe symbols: `nvme_ppl_get_desc`,
  `pmap_acquire_iommu_scratch_area`, `pmap_alloc_iommu_page`,
  `pmap_create_aligned_buffer`, `pmap_cs_configuration`,
  `pmap_destroy_aligned_buffer`, `pmap_free_iommu_page`,
  `pmap_has_iofilter_protected_write`, `pmap_iommu_alloc_contiguous_pages`,
  `pmap_iommu_init`, `pmap_iommu_ioctl`, `pmap_iommu_iovmalloc`,
  `pmap_iommu_iovmfree`, `pmap_iommu_map`, `pmap_iommu_unmap`,
  `pmap_ref_iommu_table`, `pmap_register_iommu_mapping`,
  `pmap_release_iommu_scratch_area`, `pmap_unregister_iommu_mapping`;
- 19 `sptm_gen3dart_*` symbols (`init`, `map`, `map_table`, `unmap`,
  `unmap_table`, translation/interrupt/power/SMMU helpers);
- 4 `t6000dart_*`/`t8020dart_*` symbols and 4 `t8110dart_*` symbols;
- 1 `sart_get_desc` and 1 `uat_get_desc`.

All 48 appear in the XNU export lists: 46 in `Private.arm64.exports` and 2 in
`Private.exports`. They are needed because `check_all_exports` requires every
listed export to have a definition, while the corresponding PMAP/IOMMU/DART/
SPTM/UAT implementations are withheld or compiled out by the baseline config.
Effect: they create real zero-return function symbols in the kernel image, but
they are not IOMMU/DART/UAT implementations. They can conceal missing private
export implementations. For a real device build, replace them with target
implementations or rework the export/configuration decisions. Apple DART,
SART and SPTM hardware does not exist on the Exynos 990; M2 must not mistake
these symbols for z3s IOMMU support.

### Linux and compiler compatibility stand-ins

| Stand-in | Replaces / purpose | Effect | Could hide an unresolved dependency? | Device/reproducibility requirement |
|---|---|---|---|---|
| `xnu/host/linux/kextsym_lseek.c` loaded with `LD_PRELOAD` | Linux `lseek` on `/dev/null` returns 0; Darwin returns the requested offset, and `kextsymboltool` treats the mismatch as a write error. The shim returns the requested offset when the real `lseek` returns 0 and `offset != 0` | **Build tooling only**; no kernel code. `LD_PRELOAD` covers make and all child processes during the build | The condition is broader than `/dev/null`: any descriptor whose real seek returns 0 for a nonzero offset is changed. It could mask an unrelated seek bug or edge case. It is not used on macOS | Keep for Linux builds; do not use it on Darwin. It does not replace any kernel symbol |
| `xnu/host/wrappers/xnu-clang`, `xnu-migcc`, `xnu/host/hostinc/xnu_clang_compat.h` | clang 11 lacks newer builtins/syntax; `xnu-clang` maps flags, applies a VFS overlay and force-includes compatibility macros; `xnu-migcc` skips the compile-only include for mig. `-ffile-prefix-map` maps every temporary overlay copy back to its original source path for `__FILE__` and debug paths (no semantic change; keeps hashes stable) | **Kernel code and build tooling.** Includes conservative `xnu_type_signature` (`"12"`), dropped 4th `__ptrauth` argument, `static_if` constant folding, `__ARM_ARCH_8_2__`, `sb` to `isb`+NOP, sysreg token rewrites, C23 `{}` to `{0}`, and removed `-Werror`/sanitizer checks | Yes: compile-time checks are weakened and PPL/PAC/static_if semantics are approximated (for example the literal `#error "XPRR configuration error"` is replaced by a comment, and `static_assert(...)` is rewritten to pass) | Must be revisited with a newer Apple-compatible clang and real PPL headers; the `static_if` and ptrauth approximations are build-only |
| `xnu/host/wrappers/{xcrun,iig,codesign,install,plutil,sw_vers}`, `xnu/host/hostinc/*` except `xnu_clang_compat.h`, `xnu/host/av-extend.py`, `xnu/host/gen-iig-stubs.py` | Linux/missing-macOS tool replacements, host-tool compile headers (`byte_order.h`, `copyfile.h`, `hostcompat.h`, `libc.h`, `mach-o/*`, `mach/*`), availability-version extension and iig stub generator | Mostly build tooling; `codesign`/`plutil` are no-ops, `sw_vers` returns 13.4, `install` drops `-S`; the other `hostinc` headers are for host tools; `iig`/generator feed the kernel iig stand-in | Yes for missing code-signing/tool steps; these host-tool headers do not change kernel code. `hostinc/xnu_clang_compat.h` is different: it is force-included into kernel code and is audited in the row above | Build-only; a real device artifact also needs proper signing, which this Linux pipeline does not do |
| `xnu/build/build.sh` config overlay (`nos_arm_asm nos_arm_pmap`) and shadow `SOURCE_DIR` | Upstream iPhoneOS master config disables open-source arm64 asm/pmap; four AMCC/CTRR files are withheld. The config overlay enables the upstream options and the shadow tree at `$XNU_SRC/BUILD/source-overlay` swaps in the tracked stand-ins without changing XNU source | **Kernel build inputs.** The clean source tree stays unmodified; the stable shadow path keeps embedded source paths independent of `XNU_OUT` | Yes: it can hide a configuration mismatch with a real z3s target and adds absolute source paths to some strings | Replace with the real z3s configuration and required implementations in M2 |

## Linux and WSL2 compatibility

Native Linux is verified: Ubuntu 24.04.5 LTS x86_64, kernel
`7.0.0-38-generic`, with `unshare -rm` available. The verified build used the
Linux filesystem semantics, glibc `LD_PRELOAD`, GCC 13.3.0, and the extracted
Ubuntu host packages described in [toolchain.md](toolchain.md).

WSL2 was **not available and was not tested**. Do not treat WSL2 as supported
until a build succeeds there. WSL2 details, differences and a test procedure
are in [toolchain.md](toolchain.md#linux-and-wsl2). The main differences from
native Linux are:

- filesystem: use the WSL2 Linux filesystem, not `/mnt/c` (DrvFs), for symlink,
  permission and performance behaviour
- `unshare -rm`: required for the `/bin/csh` mount-namespace step when
  `/bin/csh` is absent; install `csh`/`tcsh` if user namespaces are not enabled
- `LD_PRELOAD`: works with glibc-based WSL2 distributions; the shim is built
  before the mount namespace is entered
- system libraries and tools: use Ubuntu 24.04 and install the prerequisites
  listed in `toolchain.md`; `dpkg-deb` and the extracted host tools are
  required
- performance: a native ext4 filesystem and at least 4 CPUs and 8 GiB RAM are
  recommended (the verified build took about 23 minutes on 4 CPUs and about
  568 MiB of build objects)

## Output

`xnu/build/build.sh` copies the built kernel to `xnu/build/out/<tag>/` (or
`$XNU_OUT`) and writes `kernel-manifest.txt` with the tag, commit, config,
architecture, artifact type, size, SHA-256, fixed `build_date`, compiler and
linker versions. Each reproducible run also has `build-environment.txt` with
its command, build window, environment and toolchain versions.

The original M1 artifact remains at
`xnu/build/out/xnu-12377.121.6/mach.development.t8101`, with the earlier
`-preserved`, `-clean-run1` and `-clean` outputs and logs kept for history.
The verified bit-for-bit reproducible builds are
`xnu/build/out/xnu-12377.121.6-repro-a/` and
`xnu/build/out/xnu-12377.121.6-repro-b/` (both SHA-256
`5b8d7e9dfd1669f0022bad76ab85e67a9adebed332cf9a238ceb654156878ef7`). All of
these are build-only artifacts: none has been booted or runtime-tested.
