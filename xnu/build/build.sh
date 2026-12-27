#!/bin/bash
# xnu/build/build.sh: build the unmodified upstream XNU source as an ARM64 DEVELOPMENT kernel.
# M1 baseline only: no HackIOS/Redwood patches are applied here, and nothing from reference/ is used.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/env.sh"

die() { echo "build: $*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

# --- verify source tree --------------------------------------------------------------------
[ -d "$XNU_SRC/.git" ] || die "no XNU source at $XNU_SRC; run: make fetch-xnu"
[ "$(git -C "$XNU_SRC" describe --tags --exact-match 2>/dev/null || true)" = "$XNU_TAG" ] ||
    die "$XNU_SRC is not at tag $XNU_TAG"
if [ -f "$XNU_LOCK" ]; then
    want=$(sed -n 's/^XNU_COMMIT=//p' "$XNU_LOCK")
    got=$(git -C "$XNU_SRC" rev-parse HEAD)
    [ "$got" = "$want" ] || die "$XNU_TAG is $got, lock expects $want"
fi
[ -z "$(git -C "$XNU_SRC" status --porcelain)" ] ||
    die "$XNU_SRC has local changes; the M1 baseline must be unmodified upstream XNU"
if [ -e "$XNU_SRC/redwood.patch" ] || grep -rqs "REDWOOD" "$XNU_SRC/osfmk/arm64" 2>/dev/null; then
    die "$XNU_SRC contains legacy Redwood work; M1 requires clean upstream source"
fi

# --- build configuration -------------------------------------------------------------------
# shellcheck disable=SC1090
. "$XNU_CONFIG"
KERNEL_CONFIG=${KERNEL_CONFIG:-DEVELOPMENT}
ARCH_CONFIG=${ARCH_CONFIG:-ARM64}
SDKROOT=${SDKROOT:-iphoneos}
BUILD_LTO=${BUILD_LTO:-0}

# --- host toolchain ------------------------------------------------------------------------
# Linux cross builds need the same kind of setup the legacy project used (clang targeting
# arm64-apple-ios, a Mach-O linker such as cctools ld64, Apple's mig and an iPhoneOS SDK).
# That toolchain is not set up in the HackIOS root yet, so this script only checks for it and
# reports what is missing instead of pretending the build works.
host=$(uname -s)
missing=""
for tool in make git; do have "$tool" || missing="$missing $tool"; done
if [ "$host" = Darwin ]; then
    for tool in clang xcrun; do have "$tool" || missing="$missing $tool"; done
else
    for tool in clang clang++; do have "$tool" || missing="$missing $tool"; done
    [ -x "${THEOS:-$HOME/theos}/toolchain/linux/iphone/bin/ld" ] ||
        missing="$missing theos-linux-cctools(ld64)"
    [ -d "${THEOS:-$HOME/theos}/sdks/${XNU_SDK:-iPhoneOS16.5}.sdk/usr/include" ] ||
        missing="$missing XNU_SDK(${XNU_SDK:-iPhoneOS16.5})"
fi
if [ -n "$missing" ]; then
    die "host toolchain incomplete; missing:$missing"
fi

mkdir -p "$XNU_OUT"
log="$XNU_OUT/build.log"
echo "build: XNU_TAG=$XNU_TAG commit=$(git -C "$XNU_SRC" rev-parse HEAD)"
echo "build: host=$host config=$KERNEL_CONFIG arch=$ARCH_CONFIG sdk=$SDKROOT"
echo "build: log=$log"

# The upstream XNU make system takes the SDKROOT, architecture and kernel variant as arguments.
# LTO and warnings-as-errors are off for the first baseline build so codegen issues stay visible.
if [ "$host" = Darwin ]; then
    sdkroot=${XNU_SDKROOT:-$SDKROOT}
else
    sdkroot=${XNU_SDKROOT:-${THEOS:-$HOME/theos}/sdks/${XNU_SDK:-iPhoneOS16.5}.sdk}
fi
set +e
make -C "$XNU_SRC" -j"$(nproc 2>/dev/null || echo 4)" \
    SDKROOT="$sdkroot" ARCH_CONFIGS="$ARCH_CONFIG" KERNEL_CONFIGS="$KERNEL_CONFIG" \
    BUILD_LTO="$BUILD_LTO" BUILD_WERROR=0 DO_CTFMERGE=0 CONCISE=1 \
    > "$log" 2>&1
rc=$?
set -e
if [ "$rc" -ne 0 ]; then
    tail -40 "$log" >&2 || true
    die "make failed (exit $rc); full log: $log"
fi

# --- validate the artifact -----------------------------------------------------------------
kernel=$(find "$XNU_SRC/BUILD/obj" -type f \( -name "kernel.${KERNEL_CONFIG,,}*" -o -name "mach.${KERNEL_CONFIG,,}*" \) \
    ! -name '*.dSYM' ! -name '*.link' ! -name '*.a' -printf '%T@ %p\n' 2>/dev/null |
    sort -nr | head -1 | cut -d' ' -f2-)
[ -n "$kernel" ] && [ -s "$kernel" ] || die "build produced no kernel artifact under $XNU_SRC/BUILD/obj"
case "$kernel" in *.unstripped) ;; esac
file_out=$(file -b "$kernel" 2>/dev/null || echo unknown)
size=$(wc -c < "$kernel" | tr -d ' ')
if have sha256sum; then sha=$(sha256sum "$kernel" | cut -d' ' -f1); else sha=$(shasum -a 256 "$kernel" | cut -d' ' -f1); fi
mkdir -p "$XNU_OUT"
out_kernel="$XNU_OUT/$(basename "$kernel")"
cp "$kernel" "$out_kernel"
cat > "$XNU_OUT/kernel-manifest.txt" <<EOF
tag=$XNU_TAG
commit=$(git -C "$XNU_SRC" rev-parse HEAD)
config=$KERNEL_CONFIG
arch=$ARCH_CONFIG
source=$kernel
artifact=$out_kernel
type=$file_out
size=$size
sha256=$sha
built=$(date -u +%Y-%m-%dT%H:%M:%SZ)
host=$host
EOF
cat "$XNU_OUT/kernel-manifest.txt"
case "$file_out" in *arm64*|*ARM64*) ;; *) die "kernel artifact is not ARM64: $file_out" ;; esac
echo "build: OK"
