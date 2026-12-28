#!/bin/bash
# HackIOS layout test: the reference project is intact and the root project is independent.
set -euo pipefail
cd "$(dirname "$0")/.."

fail() { echo "layout: FAIL: $*" >&2; exit 1; }
ok() { echo "layout: ok: $*"; }

# Reference implementation is present and keeps its key parts and licenses.
for p in REFERENCE.md LICENSE LICENSE.APSL NOTICE xnu/redwood.patch xnu/files xnuloader userland \
         sysimage tools devices docs qemu build.sh Makefile release.conf \
         .github/workflows/ci.yml ci/check.sh; do
    [ -e "reference/jesvi-ios/$p" ] || fail "missing reference/jesvi-ios/$p"
done
[ -s reference/jesvi-ios/xnu/redwood.patch ] || fail "reference XNU 8796 patch is empty"
[ ! -e reference/jesvi-ios/.git ] || fail "a second .git exists in the reference tree"
ok "reference/jesvi-ios tree and licenses are present"

# No legacy top-level implementation stayed in the active root.
for p in xnu/redwood.patch xnuloader userland sysimage qemu devices common ci release.conf \
         x1slte.sh y2s.sh prebuilt wifi xnu-deps; do
    [ ! -e "$p" ] || fail "legacy path still at root: $p"
done
ok "legacy paths are only under reference/jesvi-ios"

# Root build system exists and never reads the reference tree.
for p in build.sh Makefile xnu/build/env.sh xnu/build/fetch.sh xnu/build/build.sh xnu/build/setup-host.sh \
         xnu/configs/xnu-12377.121.6.lock xnu/configs/arm64-development.conf; do
    [ -f "$p" ] || fail "missing root build file: $p"
done
if grep -n "reference/" build.sh Makefile xnu/build/*.sh | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' >/dev/null; then
    fail "root build system refers to reference/ outside comments"
fi
grep -q "^/xnu/toolchain/$" .gitignore || fail ".gitignore does not ignore /xnu/toolchain/"
ok "root build system is independent of reference/"

# Target is z3s / SM-G988B only.
grep -q "SM-G988B" platform/exynos990/z3s/device.conf || fail "platform profile misses SM-G988B"
for p in platform/exynos990/README.md platform/exynos990/z3s/platform.conf \
         tests/test_z3s_platform.sh; do
    [ -s "$p" ] || fail "missing platform file: $p"
done
grep -q '^platform-check:' Makefile || fail "Makefile lacks platform-check target"
grep -q 'platform-check)' build.sh || fail "build.sh lacks platform-check command"
ok "z3s platform profile and check hooks present"

# Shell syntax and whitespace.
for f in build.sh xnu/build/*.sh tests/*.sh; do bash -n "$f" || fail "syntax error in $f"; done
ok "shell syntax"
git diff --check
ok "diff whitespace"

# TODO progress badge and checklist agree.
checked=$(grep -c '^- \[x\]' TODO.md || true)
open=$(grep -c '^- \[ \]' TODO.md || true)
# Only the iOS 27 milestone list counts; reference-base checks sit after "## Reference base".
counted_checked=$(sed '/^## Reference base/,$d' TODO.md | grep -c '^- \[x\]' || true)
counted_open=$(sed '/^## Reference base/,$d' TODO.md | grep -c '^- \[ \]' || true)
total=$((counted_checked + counted_open))
pct=$(( total ? counted_checked * 100 / total : 0 ))
grep -q "progress-${pct}%25" README.md || fail "README progress badge is not ${pct}% (${counted_checked}/${total})"
grep -q "${counted_checked} / ${total} = ${pct}%" TODO.md || fail "TODO progress line is not ${counted_checked} / ${total} = ${pct}%"
ok "TODO progress matches badge (${counted_checked}/${total} = ${pct}%)"
