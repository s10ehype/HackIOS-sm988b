#!/bin/bash
# HackIOS build entry point (active project root).
# Legacy Jesvi-iOS build scripts live in reference/jesvi-ios/ and are not used here.
#   ./build.sh setup-host        install the Linux host toolchain under xnu/toolchain/
#   ./build.sh fetch-xnu [TAG]   fetch upstream XNU source (default tag: xnu-12377.121.6)
#   ./build.sh build-xnu         build the unmodified XNU source as ARM64 DEVELOPMENT kernel
#   ./build.sh check             syntax, layout and config checks
#   ./build.sh platform-check    validate z3s platform data and config (host only)
#   ./build.sh test              run the HackIOS host tests
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-help}" in
    setup-host) bash xnu/build/setup-host.sh ;;
    fetch-xnu) shift; bash xnu/build/fetch.sh "$@" ;;
    build-xnu) shift; bash xnu/build/build.sh "$@" ;;
    check) bash tests/test_layout.sh && bash tests/test_xnu_config.sh && bash tests/test_z3s_platform.sh ;;
    platform-check) bash tests/test_z3s_platform.sh ;;
    test) bash tests/test_layout.sh && bash tests/test_xnu_config.sh && bash tests/test_z3s_platform.sh ;;
    help|-h|--help)
        sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//' ;;
    *) echo "build.sh: unknown command: $1 (try --help)" >&2; exit 2 ;;
esac
