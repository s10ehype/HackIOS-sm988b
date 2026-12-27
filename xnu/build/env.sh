# xnu/build/env.sh: shared settings for the HackIOS XNU build system.
# Source this file. It does not read anything under reference/jesvi-ios/.
#
# Environment overrides:
#   XNU_TAG    upstream tag to build        (default: xnu-12377.121.6)
#   XNU_SRC    source tree                  (default: <root>/xnu/source/<XNU_TAG>)
#   XNU_OUT    build output directory       (default: <root>/xnu/build/out/<XNU_TAG>)
#   XNU_CONFIG build config file            (default: <root>/xnu/configs/arm64-development.conf)

HACKIOS_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
XNU_TAG=${XNU_TAG:-xnu-12377.121.6}
XNU_SRC=${XNU_SRC:-$HACKIOS_ROOT/xnu/source/$XNU_TAG}
XNU_OUT=${XNU_OUT:-$HACKIOS_ROOT/xnu/build/out/$XNU_TAG}
XNU_CONFIG=${XNU_CONFIG:-$HACKIOS_ROOT/xnu/configs/arm64-development.conf}
XNU_LOCK=${XNU_LOCK:-$HACKIOS_ROOT/xnu/configs/$XNU_TAG.lock}
# Do not export XNU_SRC/XNU_OUT: they are derived from XNU_TAG, so an override in the
# caller's environment or on the make command line always selects the matching tree.
export HACKIOS_ROOT
