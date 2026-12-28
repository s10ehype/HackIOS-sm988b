# HackIOS host toolchain

This page records the toolchain that `xnu/build/setup-host.sh` installs under
`xnu/toolchain/` (ignored by Git) and the versions used for the verified
M1 clean build on 2026-12-28. The build is **build-only**: see
[build.md](build.md) for the stand-ins and limitations.

## Verified components

| Component | Version / identity |
|---|---|
| XNU source | `xnu-12377.121.6`, commit `ac9718fb1af618d5ce8678d0dc6e8a58f252216f` |
| Cross compiler | theos prebuilt clang 11.1.0 (`L1ghtmann/llvm-project` commit `210562a8907c5f1ec4a02c7ac969d26d81d304a0`), target `arm64-apple-ios26.0` |
| Linker | theos prebuilt cctools `ld64-609` (build dated 2023-09-06; `cctools-973.0.1`) |
| Mach-O tools | `nm`, `otool`, `ar`, `ranlib`, `libtool`, `lipo`, `strip`, `size`, `strings`, `install_name_tool`, `vtool` from the same theos package |
| SDK | composed `iPhoneOS26.0.xnu.sdk` in `xnu/toolchain/sdk/` |
| iig headers | macOS 26.1 SDK `Kernel.framework/Headers` under `xnu/toolchain/deps/` |
| Host OS (verified) | Ubuntu 24.04.5 LTS x86_64, kernel `7.0.0-38-generic` |
| Host C compiler | GCC 13.3.0 (used for host tools and `kextsym_lseek.so`) |
| Build tools | GNU Make 4.3, Perl 5.38.2, Python 3.12.3, Git 2.43.0, flex 2.6.4, bison 3.8.2, m4 1.4.19, tcsh 6.24.10, `original-awk` (Ubuntu), `dpkg-deb` 1.22.6, curl 8.5.0, xz 5.4.5, UnZip 6.00 |
| XNU helper tools | `mig`/`migcom` (`bootstrap_cmds-138`), `unifdef` 2.12 |
| Kernel version override | `RC_DARWIN_KERNEL_VERSION=25.5.0` (set in `xnu/build/env.sh`) |
| Fixed XNU build timestamp | `Wed Jun 17 23:28:50 UTC 2026` (UTC commit time of the pinned XNU tag; override with `XNU_BUILD_DATE` or `KERNEL_BUILD_DATE`) |

The host build also uses the tracked wrappers and compatibility files in
`xnu/host/` (for example `xnu-clang`, `xnu-migcc`, `iig`, `xcrun` and
`xnu/host/standins/`).

### Pinned helper sources

`setup-host.sh` fetches these repositories at fixed commits:

| Source | Commit | Purpose |
|---|---|---|
| `apple-oss-distributions/AvailabilityVersions` | `149b1777f3e8c2133042d8e188f72e3adf6a7110` | availability versions and `availability.dsl` |
| `apple-oss-distributions/libdispatch` | `701f4d1a24ae9c6863901bbbb22624b7d1b87321` | `firehose_buffer.c` and firehose headers for `libfirehose_kernel.a` |
| `markmentovai/bootstrap_cmds` | `f337e600741638896fb6056ce87c6479f74b89a3` | `mig` and `migcom` |
| `fanf2/unifdef` | `08d12cd3059fe072929ea001ad9833f5487fd355` | `unifdef` |

`xnu/host/av-extend.py` extends the public AvailabilityVersions data with
version numbers found in the iPhoneOS 26.0 SDK's `AvailabilityVersions.h`.

### Downloads without checksum pins

`setup-host.sh` downloads these prebuilt archives during `make setup-host`:

- theos iOS toolchain: `L1ghtmann/llvm-project` release `iOSToolchain-x86_64.tar.xz`
  (the URL follows the `latest` release)
- iPhoneOS 26.0 SDK: `xybp888/iOS-SDKs` release `iOS26.0-SDKs`
- macOS 26.1 SDK headers: `joseluisq/macosx-sdks` release `26.1`

The script does not record or verify checksums for these downloads. The
versions above are the ones present in the verified build environment; a new
run of `setup-host.sh` can fetch a newer theos archive if upstream replaces
the `latest` asset.

## Host prerequisites

`setup-host.sh` expects Linux and these commands: `git`, `curl`, `tar`, `xz`,
`unzip`, `make`, `gcc`, `perl`, `python3` and `dpkg-deb`. It also needs
Ubuntu-style apt sources because it runs `apt-get download` and extracts the
packages with `dpkg-deb -x` under `xnu/toolchain/host` (no root is needed).

`build-xnu` also needs `unshare` when `/bin/csh` is missing. It uses a private
mount namespace (`unshare -rm`) to make `/usr/bin/csh` point at the toolchain
`tcsh` for XNU's `doconf` script. If `/bin/csh` already exists, that step is
skipped.

## What the setup installs

`xnu/build/setup-host.sh` is idempotent and installs everything under
`xnu/toolchain/`:

- theos clang, cctools `ld64` and Mach-O tools
- iPhoneOS 26.0 SDK and the composed kernel SDK (`iPhoneOS26.0.xnu.sdk`)
- macOS 26.1 Kernel.framework DriverKit/iig headers
- host packages from Ubuntu apt: `flex`, `bison`, `m4`, `autoconf`,
  `automake`, `autotools-dev`, `uuid-dev`, `libuuid1`, `tcsh`,
  `original-awk`
- `mig`/`migcom` and `unifdef` built from source
- pinned AvailabilityVersions and libdispatch sources
- wrappers and compatibility headers copied from `xnu/host/`

## Clean build and verification

XNU's build system always writes objects to `$XNU_SRC/BUILD/obj` and the
shadow source tree to `$XNU_SRC/BUILD/source-overlay`. To make a clean rebuild,
remove `BUILD` first and use a separate empty output directory so earlier
artifacts and logs are preserved:

```sh
rm -rf xnu/source/xnu-12377.121.6/BUILD
XNU_OUT="$PWD/xnu/build/out/xnu-12377.121.6-repro-a" bash xnu/build/build.sh
```

Run clean builds one at a time in one source tree. A second independent build
must delete `BUILD` again and use its own empty `XNU_OUT` directory (for example
`xnu-12377.121.6-repro-b`). `build.sh` recreates the shadow `SOURCE_DIR` and
the firehose object/archive under `$XNU_OUT/firehose` on every run, and installs
a fresh copy of `libfirehose_kernel.a` for the link. The fixed timestamp comes
from `xnu/build/env.sh` (`XNU_BUILD_DATE`, exported as `KERNEL_BUILD_DATE`).

`build.sh` writes the complete make log to `$XNU_OUT/build.log`, the header
export log to `exporthdrs.log`, and the pipeline log is captured by the caller.
The script copies the kernel to `$XNU_OUT/mach.development.t8101` and writes
`$XNU_OUT/kernel-manifest.txt` (with `build_date`, `clang` and `linker`
fields). Each verified run also has `build-environment.txt`.

Check the result with the theos tools:

```sh
file xnu/build/out/xnu-12377.121.6-repro-a/mach.development.t8101
sha256sum xnu/build/out/xnu-12377.121.6-repro-a/mach.development.t8101
xnu/toolchain/host/bin/otool -hv xnu/build/out/xnu-12377.121.6-repro-a/mach.development.t8101
xnu/toolchain/host/bin/nm -g xnu/build/out/xnu-12377.121.6-repro-a/mach.development.t8101 | wc -l
cmp xnu/build/out/xnu-12377.121.6-repro-a/mach.development.t8101 \
    xnu/build/out/xnu-12377.121.6-repro-b/mach.development.t8101
```

On Linux, `kextsymboltool` needs `kextsym_lseek.so` through `LD_PRELOAD`
because Linux and Darwin return different seek results on `/dev/null`. The
shim is compiled before `build.sh` enters the csh mount namespace.

## Reproducibility notes

The earlier clean builds differed in 46 bytes: 16 bytes in `LC_UUID`, 10 bytes
of build-time digits in the two version strings, and the 20 random characters
in two VFS-overlay temporary paths. The causes were:

- XNU's `config/newvers.pl` uses `date` for `KERNEL_BUILD_DATE` unless the
  environment sets it. `build.sh` now sets it to the fixed UTC commit time of
  the pinned XNU tag, `Wed Jun 17 23:28:50 UTC 2026`, and passes it to make.
  `KERNEL_BUILD_OBJROOT` is still XNU's default; it appears in the version
  string as `root:xnu-12377.121.6[xnu-12377.121.6]/BUILD/obj/DEVELOPMENT_ARM64_T8101`.
- `xnu-clang` copies overlaid files to a per-process `mktemp` directory. Clang
  11 reports the VFS overlay `external-contents` path as `__FILE__`. The two
  affected source files are `osfmk/arm/pmap/pmap.c` (withheld `#error` rewrite)
  and `libkern/os/log.c` (C23 `= {}` scalar initializer rewrite). The wrapper
  now passes `-ffile-prefix-map=<temp copy>=<original source path>` for each
  overlay copy, so `__FILE__` and debug paths use the original source path.
  The temporary directory is still per process, so parallel compilation is
  safe.
- `SOURCE_DIR` is now `$XNU_SRC/BUILD/source-overlay` instead of
  `$XNU_OUT/source-overlay`. This path is embedded in assertion/panic strings
  and must not depend on the per-run output directory.
- `ld64-609` generates `LC_UUID` by default from a content hash of the linked
  output, and the output filename also contributes. XNU uses no UUID option.
  With identical content and the same link output path the UUID is identical;
  `-random_uuid` and `-no_uuid` are not used, and the finished binary is not
  patched.

The fixes were verified with two independent clean builds (`repro-a` and
`repro-b`) from empty `BUILD` trees and separate empty output directories.
Both produced 19,759,208 bytes, SHA-256
`5b8d7e9dfd1669f0022bad76ab85e67a9adebed332cf9a238ceb654156878ef7`,
`LC_UUID` `053A9ED4-486A-3F22-B909-8C8ACF5E2426`, and `cmp` found 0 differing
bytes. Build B was interrupted by a runner restart and resumed from its own
objects after incomplete `.tmp` files were removed; `BUILD` was deleted before
B, so it did not reuse any object or generated file from A. The full commands,
environment and comparison are recorded in [build.md](build.md#reproducibility-fixes-and-independent-verification-2026-12-28).

Remaining limits of this reproducibility claim:

- The kernel still embeds absolute source paths under
  `$XNU_SRC/BUILD/source-overlay` and `$XNU_SRC`. The verified hashes apply to
  this workspace/source path; a different checkout path can change the hash.
- Clean builds must be sequential in one source tree because XNU uses
  `$XNU_SRC/BUILD`; delete `BUILD` before each clean build.
- `kernel-manifest.txt`'s `built=` field, logs and generated compile-command
  JSON files contain wall-clock or temporary paths; these do not affect the
  artifact hash.
- Changing `XNU_BUILD_DATE`/`KERNEL_BUILD_DATE` changes the version string and
  therefore the hash by design. The artifact is still build-only and not
  runtime-tested.

## Linux and WSL2

The verified environment is native Linux (Ubuntu 24.04.5, x86_64). WSL2 was
not available during verification, so WSL2 is **not tested**.

WSL2 should behave like native Linux only under these conditions:

- use WSL2, not WSL1, and keep the repository on the WSL2 Linux filesystem
  (for example `~/HackIOS`), not under `/mnt/c`; DrvFs does not provide the
  same symlink, permission and performance behaviour
- the WSL2 kernel must allow `unshare -rm` (user namespaces); if it does not,
  install `csh`/`tcsh` so `/bin/csh` exists, or run the build where the
  namespace step is permitted
- use a glibc-based distribution such as Ubuntu 24.04 so `LD_PRELOAD`,
  `dpkg-deb` and the extracted Ubuntu host tools behave the same way
- provide at least the Ubuntu build prerequisites (`gcc`, `make`,
  `libc6-dev`, `perl`, `python3`, `dpkg-deb`, `curl`, `tar`, `xz`, `unzip`,
  `git`) and enough memory and disk for the ~0.6 GiB object tree plus the
  artifact (4 CPUs and 8 GiB RAM were used for the verified build)
- `/tmp` must allow executable files and the build must be able to create
  temporary directories

To test WSL2, run the same steps inside an Ubuntu 24.04 WSL2 distribution:

```sh
sudo apt-get update
sudo apt-get install -y build-essential git curl tar xz-utils unzip \
    python3 dpkg-dev libuuid1 uuid-dev perl
./build.sh setup-host
./build.sh fetch-xnu
rm -rf xnu/source/xnu-12377.121.6/BUILD
XNU_OUT="$PWD/xnu/build/out/xnu-12377.121.6-wsl2" bash xnu/build/build.sh
```

Then check `file`, `sha256sum`, `otool -hv` and `kernel-manifest.txt` as
above. Until such a run succeeds, do not treat WSL2 as supported.
