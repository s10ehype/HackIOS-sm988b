# xnu/build/env.sh: shared settings for the HackIOS XNU build system.
# Source this file. It does not read anything under reference/jesvi-ios/.
#
# Environment overrides:
#   XNU_TAG    upstream tag to build        (default: xnu-12377.121.6)
#   XNU_SRC    source tree                  (default: <root>/xnu/source/<XNU_TAG>)
#   XNU_OUT    build output directory       (default: <root>/xnu/build/out/<XNU_TAG>)
#   XNU_CONFIG build config file            (default: <root>/xnu/configs/arm64-development.conf)
#   XNU_TOOLCHAIN  local toolchain and deps (default: <root>/xnu/toolchain)
#   RC_DARWIN_KERNEL_VERSION  kernel Darwin version (default: 25.5.0, the iOS 26 release
#                             family this XNU tag belongs to; there is no public System.kext)
#   XNU_BUILD_DATE fixed date stamped into the XNU version string (default: the
#                  commit time of the pinned XNU tag, Wed Jun 17 23:28:50 UTC 2026)
#   KERNEL_BUILD_DATE  XNU's own override for the same version-string date

HACKIOS_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
XNU_TAG=${XNU_TAG:-xnu-12377.121.6}
XNU_SRC=${XNU_SRC:-$HACKIOS_ROOT/xnu/source/$XNU_TAG}
XNU_OUT=${XNU_OUT:-$HACKIOS_ROOT/xnu/build/out/$XNU_TAG}
XNU_CONFIG=${XNU_CONFIG:-$HACKIOS_ROOT/xnu/configs/arm64-development.conf}
XNU_LOCK=${XNU_LOCK:-$HACKIOS_ROOT/xnu/configs/$XNU_TAG.lock}

# Linux host toolchain, installed by xnu/build/setup-host.sh (ignored by Git).
XNU_TOOLCHAIN=${XNU_TOOLCHAIN:-$HACKIOS_ROOT/xnu/toolchain}
THEOS=${THEOS:-$XNU_TOOLCHAIN/theos}
HACKIOS_CCTOOLS=${HACKIOS_CCTOOLS:-$THEOS/toolchain/linux/iphone/bin}
XNU_TOOLCHAIN_BIN=${XNU_TOOLCHAIN_BIN:-$XNU_TOOLCHAIN/host/bin}
XNUDEPS=${XNUDEPS:-$XNU_TOOLCHAIN/deps}
XNU_SDK_VERSION=${XNU_SDK_VERSION:-26.0}
XNU_SDK_PATH=${XNU_SDK_PATH:-$XNU_TOOLCHAIN/sdk/iPhoneOS${XNU_SDK_VERSION}.xnu.sdk}
XNU_KDK=${XNU_KDK:-$XNU_TOOLCHAIN/kdk}
XNU_PLATFORM_PATH=${XNU_PLATFORM_PATH:-$XNU_TOOLCHAIN/sdk/Platforms/iPhoneOS.platform}
XNU_IIG_HEADERS=${XNU_IIG_HEADERS:-$XNUDEPS/MacOSX26.1.sdk/System/Library/Frameworks/Kernel.framework/Headers}
RC_DARWIN_KERNEL_VERSION=${RC_DARWIN_KERNEL_VERSION:-25.5.0}
# Keep the XNU version-string date fixed so clean builds do not differ only by
# build time. The default is the UTC commit timestamp of xnu-12377.121.6.
XNU_BUILD_DATE="${XNU_BUILD_DATE:-Wed Jun 17 23:28:50 UTC 2026}"
KERNEL_BUILD_DATE="${KERNEL_BUILD_DATE:-$XNU_BUILD_DATE}"

export KERNEL_BUILD_DATE
# Do not export XNU_SRC/XNU_OUT: they are derived from XNU_TAG, so an override in the
# caller's environment or on the make command line always selects the matching tree.
export HACKIOS_ROOT XNU_TOOLCHAIN THEOS HACKIOS_CCTOOLS XNU_TOOLCHAIN_BIN XNUDEPS
# Exported so compiler/mig wrappers spawned from make see the SDK and the iig headers.
export XNU_SDK_VERSION XNU_SDK_PATH XNU_PLATFORM_PATH XNU_IIG_HEADERS RC_DARWIN_KERNEL_VERSION
