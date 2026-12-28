#!/bin/bash
# xnu/build/setup-host.sh: install the Linux host toolchain for building XNU in the HackIOS root.
#
# Installs everything into xnu/toolchain/ (ignored by Git). It never reads reference/.
# Idempotent: what is already there is left alone.
#
# What it installs:
#   theos toolchain (L1ghtmann prebuilt clang + cctools ld64 and Mach-O tools)
#   iPhoneOS 26.0 SDK (xybp888/iOS-SDKs release)
#   macOS 26.1 SDK Kernel.framework DriverKit headers (for the iig stand-in)
#   host tools: flex, bison, m4, autoconf, automake, tcsh (Ubuntu debs, no root needed)
#   mig/migcom, unifdef built from source
#   AvailabilityVersions 157.2, libdispatch 1542.100.32 (pins below)
#   composed kernel SDK xnu/toolchain/sdk/iPhoneOS26.xnu.sdk
set -euo pipefail
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$HERE/env.sh"

log() { echo "setup-host: $*"; }
die() { echo "setup-host: $*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

[ "$(uname -s)" = Linux ] || die "this script sets up the Linux host toolchain (run build-xnu directly on macOS)"
for t in git curl tar xz unzip make gcc perl python3 dpkg-deb; do
    have "$t" || die "missing host command: $t"
done

mkdir -p "$XNU_TOOLCHAIN" "$XNUDEPS" "$XNU_TOOLCHAIN_BIN" "$XNU_TOOLCHAIN/hostinc"

# link TARGET NAME: symlink when it is not there already
link() {
    [ "$(readlink "$2" 2>/dev/null)" = "$1" ] || ln -sfn "$1" "$2"
}
# write stdin to FILE unless the content is unchanged
update() {
    [ -f "$1" ] && cmp -s - "$1" && return 0
    mkdir -p "$(dirname "$1")"
    cat > "$1.new" && mv "$1.new" "$1"
}
# fetch DIR URL COMMIT: one commit of a repository, without its history
fetch_commit() {
    local dir=$1 url=$2 commit=$3
    if [ -d "$dir/.git" ] && [ "$(git -C "$dir" rev-parse HEAD 2>/dev/null)" = "$commit" ]; then return 0; fi
    log "fetching $dir ($commit)"
    rm -rf "$dir"
    git init -q "$dir"
    git -C "$dir" remote add origin "$url"
    git -C "$dir" fetch -q --depth 1 origin "$commit" || die "cannot fetch $commit from $url"
    git -C "$dir" -c advice.detachedHead=false checkout -q FETCH_HEAD
}

# --- 1. host tools from Ubuntu packages (no root; extracted under toolchain/host) -----------
if [ ! -x "$XNU_TOOLCHAIN/host/usr/bin/flex" ] || [ ! -x "$XNU_TOOLCHAIN/host/bin/tcsh" ]; then
    log "installing host tools (flex, bison, m4, autoconf, automake, tcsh) from Ubuntu packages"
    aptwork=$(mktemp -d)
    trap 'rm -rf "$aptwork"' EXIT
    mkdir -p "$aptwork"/{state/lists,cache/archives/partial,etc}
    if [ -d /etc/apt/sources.list.d ]; then
        cp -r /etc/apt/sources.list.d "$aptwork/etc/"
    elif [ -f /etc/apt/sources.list ]; then
        cp /etc/apt/sources.list "$aptwork/etc/"
    else
        die "no apt sources; install flex bison m4 autoconf automake tcsh and re-run"
    fi
    aptopt=(-o "Dir::State=$aptwork/state" -o "Dir::Cache=$aptwork/cache"
            -o "Dir::Cache::archives=$aptwork/cache/archives"
            -o "Dir::Etc::sourcelist=/dev/null" -o "Dir::Etc::sourceparts=$aptwork/etc/sources.list.d")
    apt-get "${aptopt[@]}" update >/dev/null
    (cd "$aptwork" && apt-get "${aptopt[@]}" -qq download flex bison m4 autoconf automake autotools-dev uuid-dev libuuid1 tcsh original-awk >/dev/null)
    mkdir -p "$XNU_TOOLCHAIN/host"
    for d in "$aptwork"/*.deb; do dpkg-deb -x "$d" "$XNU_TOOLCHAIN/host"; done
fi
# the package scripts hard-code /usr/share; point them at the extracted prefix
hostshare=$XNU_TOOLCHAIN/host/usr/share
if [ -d "$hostshare" ]; then
    { grep -rlI "/usr/share/" "$XNU_TOOLCHAIN/host/usr/bin" 2>/dev/null || true; } | while read -r f; do
        grep -q "$hostshare/" "$f" || sed -i "s#/usr/share/#$hostshare/#g" "$f"
    done
    # configuration files under share/ name the same absolute paths
    { grep -rlI "/usr/share/" "$hostshare" 2>/dev/null || true; } | while read -r f; do
        grep -q "$hostshare/" "$f" || sed -i "s#/usr/share/#$hostshare/#g" "$f"
    done
    # and they call their helpers by /usr/bin path
    for t in autom4te aclocal-1.16 automake-1.16 autoconf autoheader autoreconf autoscan autoupdate ifnames; do
        { grep -rlI "/usr/bin/$t" "$XNU_TOOLCHAIN/host/usr/bin" 2>/dev/null || true; } | while read -r f; do
            grep -q "$XNU_TOOLCHAIN/host/usr/bin/$t" "$f" ||
                sed -i "s#/usr/bin/$t#$XNU_TOOLCHAIN/host/usr/bin/$t#g" "$f"
        done
    done
fi
mkdir -p "$XNU_TOOLCHAIN/host/bin"
for t in automake-1.16 aclocal-1.16; do
    f=$(find "$XNU_TOOLCHAIN/host" -type f -name "$t" 2>/dev/null | head -1)
    [ -n "$f" ] && ln -sf "$f" "$XNU_TOOLCHAIN/host/bin/${t%-1.16}"
done
[ -x "$XNU_TOOLCHAIN/host/bin/tcsh" ] || tcsh=$(find "$XNU_TOOLCHAIN/host" -type f -name tcsh | head -1)
[ -n "${tcsh:-}" ] && cp -f "$tcsh" "$XNU_TOOLCHAIN/host/bin/tcsh" && link tcsh "$XNU_TOOLCHAIN/host/bin/csh"
# PATH for building from-source host tools below
export PATH="$XNU_TOOLCHAIN/host/usr/bin:$XNU_TOOLCHAIN/host/bin:$PATH"
# autoconf/automake perl modules live in the extracted prefix, not /usr
export PERL5LIB="$hostshare/autoconf:$hostshare/automake-1.16${PERL5LIB:+:$PERL5LIB}"
export ACLOCAL_PATH="$hostshare/aclocal:$hostshare/aclocal-1.16${ACLOCAL_PATH:+:$ACLOCAL_PATH}"
export M4="$XNU_TOOLCHAIN/host/usr/bin/m4"
export BISON_PKGDATADIR="$hostshare/bison"

# --- 2. theos toolchain (clang + cctools ld64 and Mach-O tools) ----------------------------
if [ ! -x "$HACKIOS_CCTOOLS/ld" ] || [ ! -x "$HACKIOS_CCTOOLS/clang" ]; then
    url=https://github.com/L1ghtmann/llvm-project/releases/latest/download/iOSToolchain-x86_64.tar.xz
    log "downloading theos iOS toolchain (about 85 MB)"
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
    curl -L --fail --retry 3 -s -o "$tmp/tc.tar.xz" "$url" || die "toolchain download failed: $url"
    mkdir -p "$THEOS/toolchain"
    tar -xJf "$tmp/tc.tar.xz" -C "$THEOS/toolchain"
    rm -rf "$tmp"; trap - EXIT
fi
[ -x "$HACKIOS_CCTOOLS/ld" ] || die "theos toolchain did not unpack into $THEOS/toolchain/linux/iphone"
for tool in nm otool strip lipo libtool nmedit ctf_insert codesign_allocate install_name_tool \
            dsymutil size strings ar ranlib vtool; do
    [ -x "$HACKIOS_CCTOOLS/$tool" ] && link "$HACKIOS_CCTOOLS/$tool" "$XNU_TOOLCHAIN_BIN/$tool"
done
# name the cctools linker ld64 only: a plain `ld` here would be picked up by the host gcc/make
link "$HACKIOS_CCTOOLS/ld" "$XNU_TOOLCHAIN_BIN/ld64"
link "$HACKIOS_CCTOOLS/codesign_allocate" "$XNU_TOOLCHAIN_BIN/codesign_allocate"
# XNU's makesyscalls.sh relies on BSD awk printf escape handling (mawk keeps the backslash)
link "$XNU_TOOLCHAIN/host/usr/bin/original-awk" "$XNU_TOOLCHAIN_BIN/awk"

# --- 3. iPhoneOS 26.0 SDK ------------------------------------------------------------------
BASE_SDK=$THEOS/sdks/iPhoneOS26.0.sdk
if [ ! -d "$BASE_SDK/usr/include" ]; then
    url=https://github.com/xybp888/iOS-SDKs/releases/download/iOS26.0-SDKs/iPhoneOS26.0.sdk.zip
    log "downloading iPhoneOS26.0 SDK (about 50 MB)"
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
    curl -L --fail --retry 3 -s -o "$tmp/sdk.zip" "$url" || die "SDK download failed: $url"
    mkdir -p "$THEOS/sdks"
    unzip -q -o "$tmp/sdk.zip" -d "$THEOS/sdks"
    rm -rf "$THEOS/sdks/__MACOSX" "$tmp"; trap - EXIT
fi
[ -d "$BASE_SDK/usr/include" ] || die "iPhoneOS26.0.sdk did not unpack into $THEOS/sdks"

# --- 4. host sources -----------------------------------------------------------------------
AV=$XNUDEPS/AvailabilityVersions-157
DISPATCH=$XNUDEPS/libdispatch-1542
fetch_commit "$AV" https://github.com/apple-oss-distributions/AvailabilityVersions.git \
    149b1777f3e8c2133042d8e188f72e3adf6a7110
fetch_commit "$DISPATCH" https://github.com/apple-oss-distributions/libdispatch.git \
    701f4d1a24ae9c6863901bbbb22624b7d1b87321
fetch_commit "$XNUDEPS/mm_bootstrap_cmds" https://github.com/markmentovai/bootstrap_cmds \
    f337e600741638896fb6056ce87c6479f74b89a3
fetch_commit "$XNUDEPS/unifdef" https://github.com/fanf2/unifdef.git \
    08d12cd3059fe072929ea001ad9833f5487fd355

# macOS 26.1 SDK Kernel.framework headers for the iig stand-in (DriverKit .iig classes)
if [ ! -d "$XNU_IIG_HEADERS/DriverKit" ]; then
    url=https://github.com/joseluisq/macosx-sdks/releases/download/26.1/MacOSX26.1.sdk.tar.xz
    log "downloading the macOS 26.1 DriverKit headers (about 85 MB)"
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
    curl -L --fail --retry 3 -s -o "$tmp/mac.tar.xz" "$url" || die "macOS SDK download failed: $url"
    tar -xJf "$tmp/mac.tar.xz" --wildcards -C "$XNUDEPS" '*MacOSX26.1.sdk/System/Library/Frameworks/Kernel.framework*' ||
        die "cannot unpack the macOS SDK DriverKit headers"
    rm -rf "$tmp"; trap - EXIT
fi
[ -d "$XNU_IIG_HEADERS/DriverKit" ] || die "DriverKit headers missing under $XNU_IIG_HEADERS"

# --- 5. build mig and unifdef --------------------------------------------------------------
if [ ! -x "$XNU_TOOLCHAIN_BIN/migcom" ] || [ ! -x "$XNU_TOOLCHAIN_BIN/mig" ]; then
    log "building mig"
    cp -f "$hostshare/automake-1.16/config.guess" "$hostshare/automake-1.16/config.sub" \
        "$XNUDEPS/mm_bootstrap_cmds/autotools/" 2>/dev/null || true
    (cd "$XNUDEPS/mm_bootstrap_cmds" && autoreconf --install && sh configure --prefix="$XNU_TOOLCHAIN/host" &&
        make -j"$(nproc)" && make install) > "$XNUDEPS/mig-build.log" 2>&1 ||
        die "mig did not build; see $XNUDEPS/mig-build.log"
fi
if [ ! -x "$XNU_TOOLCHAIN_BIN/unifdef" ]; then
    log "building unifdef"
    [ -f "$XNUDEPS/unifdef/version.h" ] ||
        printf '"@(#) $Version: unifdef-2.12 $\\n"\n"@(#) $Date: 2020-11-06 11:22:51 +0000 $\\n"\n' > "$XNUDEPS/unifdef/version.h"
    gcc -std=gnu11 -O2 -w -o "$XNU_TOOLCHAIN_BIN/unifdef" "$XNUDEPS/unifdef/unifdef.c"
fi
link tcsh "$XNU_TOOLCHAIN_BIN/csh"

# --- 6. wrappers and host include files ----------------------------------------------------
cp -f "$HACKIOS_ROOT"/xnu/host/wrappers/* "$XNU_TOOLCHAIN_BIN/"
chmod +x "$XNU_TOOLCHAIN_BIN"/{xcrun,xnu-clang,xnu-migcc,iig,codesign,install,plutil,sw_vers}
link xnu-clang "$XNU_TOOLCHAIN_BIN/xnu-clang++"
cp -f "$HACKIOS_ROOT"/xnu/host/gen-iig-stubs.py "$XNU_TOOLCHAIN_BIN/gen-iig-stubs.py"
chmod +x "$XNU_TOOLCHAIN_BIN/gen-iig-stubs.py"
# hostinc: files for host tools built on Linux, plus three Mach-O headers from the kernel tree
cp -rn "$HACKIOS_ROOT"/xnu/host/hostinc/. "$XNU_TOOLCHAIN/hostinc/"
mkdir -p "$XNU_TOOLCHAIN/hostinc/mach-o"
for f in loader.h nlist.h fat.h; do
    src="$XNU_SRC/EXTERNAL_HEADERS/mach-o/$f"
    [ -f "$XNU_TOOLCHAIN/hostinc/mach-o/$f" ] || { [ -f "$src" ] && cp "$src" "$XNU_TOOLCHAIN/hostinc/mach-o/$f"; }
done
mkdir -p "$XNUDEPS/iig-impl"
cp -n "$HACKIOS_ROOT"/xnu/host/iig-impl/* "$XNUDEPS/iig-impl/" 2>/dev/null || true

# --- 7. composed kernel SDK ----------------------------------------------------------------
mkdir -p "$XNU_TOOLCHAIN/sdk/Platforms/iPhoneOS.platform"
if [ ! -d "$XNU_SDK_PATH/usr/include" ]; then
    log "making the kernel SDK: links to $BASE_SDK"
    rm -rf "$XNU_SDK_PATH"
    mkdir -p "$XNU_SDK_PATH"
    cp -rs "$BASE_SDK"/* "$XNU_SDK_PATH"/
fi
sdk_local=$XNU_SDK_PATH/usr/local
mkdir -p "$sdk_local/include/kernel/os" "$sdk_local/include/os" "$sdk_local/lib/kernel" "$sdk_local/libexec"
update "$sdk_local/libexec/availability.pl" < "$AV/availability.pl"
update "$sdk_local/libexec/availability" < "$AV/availability"
chmod +x "$sdk_local/libexec/availability" "$sdk_local/libexec/availability.pl"
python3 "$HACKIOS_ROOT/xnu/host/av-extend.py" "$AV/availability.dsl" \
    "$BASE_SDK/usr/include/AvailabilityVersions.h" | update "$sdk_local/libexec/availability.dsl"
{ "$XNU_TOOLCHAIN_BIN/unifdef" -DOS_FIREHOSE_SPI=1 -DKERNEL=1 "$DISPATCH/os/firehose_buffer_private.h" || [ $? -eq 1 ]; } |
    update "$sdk_local/include/kernel/os/firehose_buffer_private.h"
update "$sdk_local/include/kernel/os/firehose_types.defs" < "$DISPATCH/src/firehose/firehose_types.defs"

log "done: toolchain in $XNU_TOOLCHAIN"
log "next: make build-xnu (stage 2 builds libfirehose_kernel.a after the kernel headers are exported)"
