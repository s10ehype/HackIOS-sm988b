#!/bin/bash
# HackIOS XNU build-configuration test (no kernel build, no network).
set -euo pipefail
cd "$(dirname "$0")/.."

fail() { echo "xnu-config: FAIL: $*" >&2; exit 1; }
ok() { echo "xnu-config: ok: $*"; }

source xnu/build/env.sh
[ "$XNU_TAG" = "xnu-12377.121.6" ] || fail "default XNU_TAG is $XNU_TAG"
[ "$XNU_SRC" = "$HACKIOS_ROOT/xnu/source/$XNU_TAG" ] || fail "default XNU_SRC is $XNU_SRC"
[ "$XNU_CONFIG" = "$HACKIOS_ROOT/xnu/configs/arm64-development.conf" ] || fail "default config path"
ok "defaults: tag=$XNU_TAG src=xnu/source/$XNU_TAG"

grep -qx 'XNU_TAG=xnu-12377.121.6' xnu/configs/xnu-12377.121.6.lock || fail "lock tag"
grep -qx 'XNU_COMMIT=ac9718fb1af618d5ce8678d0dc6e8a58f252216f' \
    xnu/configs/xnu-12377.121.6.lock || fail "lock commit"
grep -q '^XNU_REPO=https://github.com/apple-oss-distributions/xnu.git$' \
    xnu/configs/xnu-12377.121.6.lock || fail "lock repo"
ok "lock pins xnu-12377.121.6 to ac9718fb1af618d5ce8678d0dc6e8a58f252216f"

# Version selection is real: XNU_TAG changes the default source path.
picked=$(XNU_TAG=other-tag bash -c 'source xnu/build/env.sh; echo "$XNU_SRC"')
case "$picked" in */xnu/source/other-tag) ;; *) fail "XNU_TAG override not honoured: $picked" ;; esac
ok "XNU_TAG override selects another source path"

# Baseline config is ARM64 DEVELOPMENT, and the build never applies legacy patches.
grep -qx 'KERNEL_CONFIG=DEVELOPMENT' xnu/configs/arm64-development.conf || fail "kernel config"
grep -qx 'ARCH_CONFIG=ARM64' xnu/configs/arm64-development.conf || fail "arch config"
if grep -nE 'git apply|patch -p|reference/jesvi-ios' xnu/build/*.sh | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' >/dev/null; then
    fail "build script applies patches or uses the reference tree"
fi
grep -q 'M1 requires clean upstream source' xnu/build/build.sh || fail "build script lacks upstream-only guard"
ok "baseline config is ARM64 DEVELOPMENT with no legacy patches"
