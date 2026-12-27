# HackIOS build system

The active build system lives at the repository root. It does not use
`reference/jesvi-ios/`.

## Commands

```sh
./build.sh fetch-xnu [TAG]   # fetch upstream XNU source (default: xnu-12377.121.6)
./build.sh build-xnu         # build unmodified ARM64 DEVELOPMENT kernel
./build.sh check             # layout, syntax and config checks
./build.sh test              # same tests as check
make fetch-xnu               # same as ./build.sh fetch-xnu
make build-xnu               # same as ./build.sh build-xnu
make clean-xnu               # remove xnu/source and xnu/build/out
```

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

## Host prerequisites for `build-xnu`

The baseline build uses the upstream XNU make system with:

- `SDKROOT`: `iphoneos` (on Linux, `$THEOS/sdks/<XNU_SDK>.sdk`, default `iPhoneOS16.5`)
- `ARCH_CONFIGS=ARM64`
- `KERNEL_CONFIGS=DEVELOPMENT`
- `BUILD_LTO=0`, `BUILD_WERROR=0`, `DO_CTFMERGE=0`

On macOS this needs Xcode command line tools (`clang`, `xcrun`, `make`).

On Linux it needs a cross toolchain: clang with the `arm64-apple-ios` target, cctools `ld64`
at `$THEOS/toolchain/linux/iphone/bin/ld`, and an iPhoneOS SDK at
`$THEOS/sdks/${XNU_SDK:-iPhoneOS16.5}.sdk`. The HackIOS root has no setup script for that
toolchain yet. `build.sh` checks for these tools and reports what is missing.

## Output

`xnu/build/build.sh` copies the built kernel to `xnu/build/out/<tag>/` and writes
`kernel-manifest.txt` with the tag, commit, config, architecture, artifact type, size and
SHA-256.
