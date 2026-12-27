#!/bin/bash
# HackIOS build entry point (active project root).
# Legacy Jesvi-iOS build scripts live in reference/jesvi-ios/ and are not used here.
#   ./build.sh fetch-xnu [TAG]   fetch upstream XNU source (default tag: xnu-12377.121.6)
#   ./build.sh build-xnu         build the unmodified XNU source as ARM64 DEVELOPMENT kernel
#   ./build.sh check             syntax and layout checks
#   ./build.sh test              run the HackIOS host tests
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-help}" in
    fetch-xnu) shift; bash xnu/build/fetch.sh "$@" ;;
    build-xnu) shift; bash xnu/build/build.sh "$@" ;;
    check) bash tests/test_layout.sh && bash tests/test_xnu_config.sh ;;
    test) bash tests/test_layout.sh && bash tests/test_xnu_config.sh ;;
    help|-h|--help)
        sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//' ;;
    *) echo "build.sh: unknown command: $1 (try --help)" >&2; exit 2 ;;
esac
