#!/bin/bash
# xnu/build/build.sh: build the unmodified upstream XNU source as an ARM64 DEVELOPMENT kernel.
# M1 baseline only: no HackIOS/Redwood patches are applied here, and nothing from reference/ is used.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/env.sh"

die() { echo "build: $*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
log() { echo "build: $*"; }

# --- verify source tree --------------------------------------------------------------------
[ -d "$XNU_SRC/.git" ] || die "no XNU source at $XNU_SRC; run: make fetch-xnu"
[ "$(git -C "$XNU_SRC" describe --tags --exact-match 2>/dev/null || true)" = "$XNU_TAG" ] ||
    die "$XNU_SRC is not at tag $XNU_TAG"
if [ -f "$XNU_LOCK" ]; then
    want=$(sed -n 's/^XNU_COMMIT=//p' "$XNU_LOCK")
    got=$(git -C "$XNU_SRC" rev-parse HEAD)
    [ "$got" = "$want" ] || die "$XNU_TAG is $got, lock expects $want"
fi
[ -z "$(git -C "$XNU_SRC" status --porcelain -- . ':(exclude)BUILD')" ] ||
    die "$XNU_SRC has local changes; the M1 baseline must be unmodified upstream XNU"
if [ -e "$XNU_SRC/redwood.patch" ] || grep -rqs "REDWOOD" "$XNU_SRC/osfmk/arm64" 2>/dev/null; then
    die "$XNU_SRC contains legacy Redwood work; M1 requires clean upstream source"
fi

# --- build configuration -------------------------------------------------------------------
# shellcheck disable=SC1090
. "$XNU_CONFIG"
KERNEL_CONFIG=${KERNEL_CONFIG:-DEVELOPMENT}
ARCH_CONFIG=${ARCH_CONFIG:-ARM64}
MACHINE_CONFIG=${MACHINE_CONFIG:-T8101}
SDKROOT=${SDKROOT:-iphoneos}
BUILD_LTO=${BUILD_LTO:-0}

host=$(uname -s)
mkdir -p "$XNU_OUT"
log_file="$XNU_OUT/build.log"
log "XNU_TAG=$XNU_TAG commit=$(git -C "$XNU_SRC" rev-parse HEAD)"
log "host=$host config=$KERNEL_CONFIG arch=$ARCH_CONFIG machine=$MACHINE_CONFIG sdk=$SDKROOT build_date=$KERNEL_BUILD_DATE"
log "log=$log_file"

# --- Linux host toolchain and /bin/csh mount namespace -------------------------------------
if [ "$host" = Linux ]; then
    for tool in make git python3 perl gcc unshare; do
        have "$tool" || die "missing host command: $tool"
    done
    [ -x "$XNU_TOOLCHAIN_BIN/xnu-clang" ] && [ -x "$XNU_TOOLCHAIN_BIN/mig" ] && [ -d "$XNU_SDK_PATH/usr/include" ] ||
        die "host toolchain not installed; run: make setup-host (or: bash xnu/build/setup-host.sh)"

    # kextsymboltool checks lseek() on /dev/null; Linux always returns 0.
    # Build the shim before the csh mount namespace changes /usr/bin.
    KEXT_LSEEK_PRELOAD="$XNU_OUT/kextsym_lseek.so"
    if [ -z "${HACKIOS_CSH_NS:-}" ]; then
        gcc -shared -fPIC -O2 -o "$KEXT_LSEEK_PRELOAD" "$HACKIOS_ROOT/xnu/host/linux/kextsym_lseek.c" -ldl ||
            die "failed to build Linux kextsymboltool seek shim"
    fi
    [ -f "$KEXT_LSEEK_PRELOAD" ] || die "missing Linux kextsymboltool seek shim"

    # XNU's doconf is a /bin/csh script. On Linux systems without csh, put a fake
    # /usr/bin/csh (=> /bin/csh) into a private mount namespace and re-exec there.
    if [ ! -x /bin/csh ] && [ -z "${HACKIOS_CSH_NS:-}" ]; then
        unshare -rm true 2>/dev/null || die "/bin/csh is missing and 'unshare -rm' is not available"
        export HACKIOS_CSH_NS=1 HACKIOS_TCSH="$XNU_TOOLCHAIN/host/bin/tcsh"
        exec unshare -rm bash -c '
            set -e
            rm -rf /tmp/hackios-origbin /tmp/hackios-fakeusr
            mkdir -p /tmp/hackios-origbin /tmp/hackios-fakeusr
            mount --bind /usr/bin /tmp/hackios-origbin
            for f in /tmp/hackios-origbin/*; do ln -s "$f" /tmp/hackios-fakeusr/; done
            ln -sf "$HACKIOS_TCSH" /tmp/hackios-fakeusr/csh
            mount --bind /tmp/hackios-fakeusr /usr/bin
            exec "$0" "$@"
        ' "$0" "$@"
    fi

    # Always refresh the wrappers and forced-include headers from the tracked tree.
    # Preserve timestamps so an unchanged header does not force a full rebuild.
    cp -pf "$HACKIOS_ROOT"/xnu/host/wrappers/* "$XNU_TOOLCHAIN_BIN"/
    chmod +x "$XNU_TOOLCHAIN_BIN"/{xcrun,xnu-clang,xnu-migcc,iig,codesign,install,plutil,sw_vers}
    cp -rpf "$HACKIOS_ROOT"/xnu/host/hostinc/. "$XNU_TOOLCHAIN/hostinc/"
    mkdir -p "$XNUDEPS/iig-impl"
    cp -f "$HACKIOS_ROOT"/xnu/host/iig-impl/* "$XNUDEPS/iig-impl/" 2>/dev/null || true
    # Refresh incremental build copies of generated iig stand-ins.
    if [ -d "$XNU_SRC/BUILD/obj" ]; then
        while IFS= read -r f; do
            src="$HACKIOS_ROOT/xnu/host/iig-impl/$(basename "$f")"
            if [ -f "$src" ] && ! cmp -s "$src" "$f"; then
                cp -f "$src" "$f"
            fi
        done < <(find "$XNU_SRC/BUILD/obj" -name OSObject.iig.cpp -type f 2>/dev/null)
    fi

    # Keep the theos cctools directory off PATH: its `ld` is Apple ld64 and must not be
    # picked up when host tools (SETUP/config, migcom, kextsymboltool) link with the host linker.
    export PATH="$XNU_TOOLCHAIN_BIN:$XNU_TOOLCHAIN/host/usr/bin:$XNU_TOOLCHAIN/host/bin:$PATH"
    export HOST_CC="$HACKIOS_CCTOOLS/clang -fuse-ld=/usr/bin/ld \
        -include $XNU_TOOLCHAIN/hostinc/hostcompat.h -I$XNU_TOOLCHAIN/hostinc \
        -I$XNU_TOOLCHAIN/host/usr/include -L$XNU_TOOLCHAIN/host/usr/lib/x86_64-linux-gnu \
        -Wl,-rpath,$XNU_TOOLCHAIN/host/usr/lib/x86_64-linux-gnu \
        -Wno-unused-command-line-argument -Wno-error=implicit-function-declaration"
    export BISON_PKGDATADIR="$XNU_TOOLCHAIN/host/usr/share/bison" M4="$XNU_TOOLCHAIN/host/usr/bin/m4"

    # Upstream MASTER.arm64.iPhoneOS leaves the open-source arm64 pmap, low-level
    # asm and pcb/pinst/machine_routines_asm files disabled (Apple's internal build
    # provides them elsewhere). Enable the upstream NOS_ARM_PMAP and NOS_ARM_ASM
    # options through a config overlay, so the clean source tree is not modified.
    config_overlay="$XNU_OUT/config-overlay"
    mkdir -p "$config_overlay"
    for f in "$XNU_SRC"/config/*; do
        b=$(basename "$f")
        [ "$b" = MASTER.arm64.iPhoneOS ] && continue
        [ -e "$config_overlay/$b" ] || ln -s "$f" "$config_overlay/$b"
    done
    tmpcfg=$(mktemp)
    sed 's/^#  ARM_EXTRAS_BASE = \[ config_pmap_ppl \]/#  ARM_EXTRAS_BASE = [ config_pmap_ppl nos_arm_asm nos_arm_pmap ]/' \
        "$XNU_SRC/config/MASTER.arm64.iPhoneOS" > "$tmpcfg"
    if ! cmp -s "$tmpcfg" "$config_overlay/MASTER.arm64.iPhoneOS"; then
        cp "$tmpcfg" "$config_overlay/MASTER.arm64.iPhoneOS"
    fi
    rm -f "$tmpcfg"
    mkdir -p "$XNU_KDK/System/Library/KernelSupport" "$XNU_KDK/usr/local/lib/kernel/platform" \
        "$XNU_KDK/usr/local/include/kernel/platform"

    # Apple withheld four AMCC/CTRR source files that the nos_arm_asm object list
    # expects.  Build a symlink shadow of the clean source tree with tracked
    # build-only stand-ins for those four files, and point SOURCE_DIR at the shadow.
    # The XNU source tree itself stays unmodified.  Keep this path under BUILD so
    # the source paths embedded in the kernel do not depend on XNU_OUT.
    source_overlay="$XNU_SRC/BUILD/source-overlay"
    rm -rf "$source_overlay"
    mkdir -p "$source_overlay/osfmk/arm64"
    for f in "$XNU_SRC"/*; do
        b=$(basename "$f")
        case "$b" in osfmk|BUILD) continue ;; esac
        ln -s "$f" "$source_overlay/$b"
    done
    for f in "$XNU_SRC"/osfmk/*; do
        b=$(basename "$f")
        [ "$b" = arm64 ] && continue
        ln -s "$f" "$source_overlay/osfmk/$b"
    done
    for f in "$XNU_SRC"/osfmk/arm64/*; do
        ln -s "$f" "$source_overlay/osfmk/arm64/$(basename "$f")"
    done
    for f in "$HACKIOS_ROOT"/xnu/host/standins/amcc_rorgn_*.c; do
        ln -s "$f" "$source_overlay/osfmk/arm64/$(basename "$f")"
    done

    mem_bytes=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) * 1024 ))
    cpus=$(nproc)
    MAKEARGS=(SDKROOT=iphoneos ARCH_CONFIGS="$ARCH_CONFIG" KERNEL_CONFIGS="$KERNEL_CONFIG"
        MACHINE_CONFIGS="$MACHINE_CONFIG" BUILD_LTO="$BUILD_LTO" BUILD_WERROR=0 DO_CTFMERGE=0 CONCISE=1
        KDKROOT="$XNU_KDK" MASTERCONFDIR="$config_overlay" SOURCE_DIR="$source_overlay"
        KERNEL_BUILD_DATE="$KERNEL_BUILD_DATE"
        CC=xnu-clang CXX=xnu-clang++ MIGCC=xnu-migcc HOST_CC="$HOST_CC" HOST_FLEX=flex HOST_BISON=bison HOST_GM4=m4
        XCRUN=xcrun HOST_CODESIGN="$XNU_TOOLCHAIN_BIN/codesign"
        HOST_CODESIGN_ALLOCATE="$XNU_TOOLCHAIN_BIN/codesign_allocate"
        PLUTIL="$XNU_TOOLCHAIN_BIN/plutil" MEMORY_SIZE="$mem_bytes" SYSCTL_HW_PHYSICALCPU="$cpus")
else
    for tool in make git clang xcrun; do have "$tool" || die "missing host command: $tool"; done
    cpus=$(sysctl -n hw.ncpu 2>/dev/null || echo 4)
    MAKEARGS=(SDKROOT="$SDKROOT" ARCH_CONFIGS="$ARCH_CONFIG" KERNEL_CONFIGS="$KERNEL_CONFIG"
        KERNEL_BUILD_DATE="$KERNEL_BUILD_DATE"
        BUILD_LTO="$BUILD_LTO" BUILD_WERROR=0 DO_CTFMERGE=0 CONCISE=1)
fi

run_make() {
    if [ -n "${KEXT_LSEEK_PRELOAD:-}" ]; then
        LD_PRELOAD="$KEXT_LSEEK_PRELOAD${LD_PRELOAD:+:$LD_PRELOAD}" \
            make -C "$XNU_SRC" -j"$cpus" "${MAKEARGS[@]}" "$@"
    else
        make -C "$XNU_SRC" -j"$cpus" "${MAKEARGS[@]}" "$@"
    fi
}

# --- Linux stage 2: exported headers and libfirehose_kernel.a ------------------------------
if [ "$host" = Linux ]; then
    log "exporting kernel headers (exporthdrs)"
    if ! run_make exporthdrs > "$XNU_OUT/exporthdrs.log" 2>&1; then
        tail -30 "$XNU_OUT/exporthdrs.log" >&2 || true
        die "exporthdrs failed; log: $XNU_OUT/exporthdrs.log"
    fi
    hdrs="$XNU_SRC/BUILD/obj/EXPORT_HDRS"
    fw_out="$XNU_OUT/firehose"
    fw_lib_out="$fw_out/libfirehose_kernel.a"
    fw_lib="$XNU_SDK_PATH/usr/local/lib/kernel/libfirehose_kernel.a"
    log "building libfirehose_kernel.a (libdispatch-1542.100.32)"
    mkdir -p "$fw_out" "$(dirname "$fw_lib")"
    rm -f "$fw_lib_out" "$fw_lib"
    if ! xnu-clang -arch arm64e -c -Os -mkernel -nostdinc -fno-builtin \
        -isystem "$THEOS/toolchain/linux/iphone/lib/clang/11.1.0/include" \
        -DKERNEL=1 -DKERNEL_PRIVATE=1 -DXNU_KERNEL_PRIVATE=1 -DPRIVATE=1 -D__DARWIN_64_BIT_INO_T=1 \
        -DDISPATCH_USE_DTRACE=0 -DOS_ATOMIC_CONFIG_MEMORY_ORDER_DEPENDENCY=1 \
        -DOS_ATOMIC_CONFIG_STARVATION_FREE_ONLY=0 -DOS_FIREHOSE_SPI=1 -DARM64_BOARD_CONFIG_"$MACHINE_CONFIG" \
        -I"$XNUDEPS/libdispatch-1542" -I"$XNUDEPS/libdispatch-1542/src" -I"$XNUDEPS/libdispatch-1542/src/firehose" \
        -I"$hdrs/osfmk" -I"$hdrs/bsd" -I"$hdrs/libkern" -I"$hdrs/pexpert" -I"$hdrs/iokit" -I"$hdrs/security" \
        -I"$XNU_SRC/libkern/firehose" -I"$hdrs/libkern/os" -I"$XNU_SRC/EXTERNAL_HEADERS" \
        -I"$XNU_SDK_PATH/usr/local/include/kernel" \
        -o "$fw_out/firehose_buffer.o" "$XNUDEPS/libdispatch-1542/src/firehose/firehose_buffer.c" \
        > "$XNU_OUT/firehose.log" 2>&1; then
        tail -30 "$XNU_OUT/firehose.log" >&2 || true
        die "libfirehose_kernel.a compile failed; log: $XNU_OUT/firehose.log"
    fi
    libtool -static -o "$fw_lib_out" "$fw_out/firehose_buffer.o" >> "$XNU_OUT/firehose.log" 2>&1 ||
        die "libfirehose_kernel.a archive failed; log: $XNU_OUT/firehose.log"
    cp -f "$fw_lib_out" "$fw_lib" || die "cannot install libfirehose_kernel.a"
fi

# --- kernel build --------------------------------------------------------------------------
set +e
run_make > "$log_file" 2>&1
rc=$?
set -e
if [ "$rc" -ne 0 ]; then
    tail -40 "$log_file" >&2 || true
    die "make failed (exit $rc); full log: $log_file"
fi

# --- validate the artifact -----------------------------------------------------------------
kernel=$(find "$XNU_SRC/BUILD/obj" -type f \
    \( -name "kernel.${KERNEL_CONFIG,,}.${MACHINE_CONFIG,,}" -o -name "mach.${KERNEL_CONFIG,,}.${MACHINE_CONFIG,,}" \) \
    -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -1 | cut -d' ' -f2-)
[ -n "$kernel" ] && [ -s "$kernel" ] || die "build produced no kernel artifact under $XNU_SRC/BUILD/obj"
file_out=$(file -b "$kernel" 2>/dev/null || echo unknown)
size=$(wc -c < "$kernel" | tr -d ' ')
if have sha256sum; then sha=$(sha256sum "$kernel" | cut -d' ' -f1); else sha=$(shasum -a 256 "$kernel" | cut -d' ' -f1); fi
out_kernel="$XNU_OUT/$(basename "$kernel")"
cp "$kernel" "$out_kernel"
clang_version=$("$HACKIOS_CCTOOLS/clang" --version 2>/dev/null | head -1 || true)
ld_version=$("$XNU_TOOLCHAIN_BIN/ld64" -v 2>&1 | head -1 || true)
cat > "$XNU_OUT/kernel-manifest.txt" <<EOF
tag=$XNU_TAG
commit=$(git -C "$XNU_SRC" rev-parse HEAD)
config=$KERNEL_CONFIG
arch=$ARCH_CONFIG
machine=$MACHINE_CONFIG
source=$kernel
artifact=$out_kernel
type=$file_out
size=$size
sha256=$sha
built=$(date -u +%Y-%m-%dT%H:%M:%SZ)
build_date=$KERNEL_BUILD_DATE
clang=${clang_version:-unknown}
linker=${ld_version:-unknown}
host=$host
EOF
cat "$XNU_OUT/kernel-manifest.txt"
case "$file_out" in *arm64*|*ARM64*) ;; *) die "kernel artifact is not ARM64: $file_out" ;; esac
echo "build: OK"
