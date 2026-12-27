#!/bin/bash
# xnu/build/fetch.sh [TAG]: fetch one unmodified upstream XNU tag into xnu/source/<tag>.
# Checks the resolved tag against xnu/configs/<tag>.lock. Never touches reference/.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/env.sh"

[ $# -le 1 ] || { echo "usage: $0 [TAG]" >&2; exit 2; }
tag=${1:-$XNU_TAG}
url=${XNU_REPO:-https://github.com/apple-oss-distributions/xnu.git}

if [ -d "$XNU_SRC/.git" ]; then
    echo "fetch: $XNU_SRC already exists; verifying it"
else
    mkdir -p "$(dirname "$XNU_SRC")"
    git init -q "$XNU_SRC"
    git -C "$XNU_SRC" remote add origin "$url"
    git -C "$XNU_SRC" fetch -q --depth 1 --no-tags origin \
        "refs/tags/$tag:refs/tags/$tag"
    git -C "$XNU_SRC" checkout -q -b "hackios-${tag#xnu-}" "$tag"
fi

commit=$(git -C "$XNU_SRC" rev-parse HEAD)
[ "$(git -C "$XNU_SRC" describe --tags --exact-match 2>/dev/null || true)" = "$tag" ] ||
    { echo "fetch: $XNU_SRC is not at tag $tag" >&2; exit 1; }

if [ -f "$XNU_LOCK" ] && [ "$tag" = "$XNU_TAG" ]; then
    want=$(sed -n 's/^XNU_COMMIT=//p' "$XNU_LOCK")
    [ "$commit" = "$want" ] ||
        { echo "fetch: $tag is $commit, lock expects $want" >&2; exit 1; }
elif [ "${XNU_ALLOW_UNPINNED:-0}" != 1 ]; then
    echo "fetch: no lock file for $tag ($XNU_LOCK); set XNU_ALLOW_UNPINNED=1 to use it anyway" >&2
    exit 1
fi

echo "fetch: $XNU_SRC"
echo "fetch: tag=$tag commit=$commit"
