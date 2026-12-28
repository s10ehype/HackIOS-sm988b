# z3s (Exynos 990) pointer authentication analysis

Analysis date: 2026-12-28. Scope: ARM64 pointer authentication (PAuth) for
XNU 12377.121.6 on the Galaxy S20 Ultra 5G (SM-G988B, `z3s`). This is a source and
architecture analysis, not a hardware verification.

## Result

**No z3s kernel may claim pointer-authentication support yet.**

- Cortex-A55 and Cortex-A76 do **not** implement Arm `FEAT_PAuth`. Both
  implement Armv8.2-A plus the Armv8.3 `LDAPR`/RCpc load-acquire extension;
  Cortex-A76 also implements selected Armv8.4 dot-product instructions and
  Armv8.5 SSBS.
- The Samsung Mongoose M5 cores' exact feature set is **unconfirmed**; there is
  no public M5 TRM or z3s register dump in this study.
- Apple's `arm64e` pointer authentication, PPL, APRR, CTRR and AMCC are absent
  from Exynos 990 and cannot be treated as compatible with standard Arm PAuth
  even if some M5 subset were found later.
- The planned z3s kernel ABI is plain `arm64`, not `arm64e`. The M1 `arm64e`
  T8101 artifact remains an Apple baseline only.

## Architectural findings

| Core / component | Finding | Evidence |
|---|---|---|
| Cortex-A55 | Armv8.2-A; supports Armv8.3 LDAPR/RCpc; no `FEAT_PAuth`; 40-bit PA; 4/16/64 KiB granules; Exynos crypto-extension presence unverified | Arm Cortex-A55 documentation/TRM; Samsung downstream CPU nodes |
| Cortex-A76 | Armv8.2-A; supports Armv8.3 LDAPR/RCpc, selected Armv8.4 dot-product and Armv8.5 SSBS; no `FEAT_PAuth`; 40-bit PA; 4/16/64 KiB granules; Exynos crypto-extension presence unverified | Arm Cortex-A76 documentation/TRM; Samsung downstream CPU nodes |
| Mongoose M5 | Armv8.2 reportedly; PAuth, exact ID registers, PA width and granules unconfirmed | Public reporting only; no public TRM; runtime read required |
| Samsung ATF / EL3 | Reported v1.5; predates upstream Arm PAuth support; no evidence of PAuth enablement on z3s | Community/GlobalPlatform sources; unconfirmed on live firmware |
| Samsung downstream kernel | `stock_defconfig` has no `CONFIG_ARM64_PTR_AUTH`; builds 4 KiB/39-bit VA | Downstream config |
| SoC security blocks | No Apple AMCC/CTRR/APRR/xPRR/PPL; hardware isolation is H-Arx EL2 stage-2, S2MPU, TZASC/TEEGRIS secure world | Hardware/security research |

The boot CPU and all secondary cores must be checked before enabling any
feature in the kernel. A feature present only on M5 cannot be used for
kernel-wide signed pointers without an asymmetric design, and even then it does
not make Apple's ABI compatible.

## How to verify the real hardware

On a legitimately unlocked z3s, a minimal EL1 probe should read at least:

- `ID_AA64ISAR0_EL1` and `ID_AA64ISAR1_EL1` (including the PAuth
  implementation/algorithm fields such as `APA`, `API` and related fields),
  `ID_AA64ISAR2_EL1` (`APA3` and related fields), and `ID_AA64PFR0_EL1`/
  `ID_AA64PFR1_EL1` for the architectural feature set;
- `MIDR_EL1`, `MPIDR_EL1`, `ID_AA64MMFR0_EL1`, `CTR_EL0`, `CLIDR_EL1`;
- the same values on at least one core from each cluster (A55, A76 and M5) so
  the common feature set is known.

Do not execute PAuth instructions before checking the ID registers: on cores
without `FEAT_PAuth` they can trap as undefined. Record the raw register values
in the platform documentation/config before changing any kernel flag. The
step-by-step plan is in [z3s-el1-probe-plan.md](z3s-el1-probe-plan.md); its
read-only first stage reads the boot CPU only. A76 and M5 values need a later
stage that starts those cores with PSCI `CPU_ON`. No probe code exists yet, and
M2 does not boot a device.

## Which XNU assumptions depend on Apple's implementation

| XNU 12377.121.6 item | Apple assumption | z3s consequence |
|---|---|---|
| `arm64e` Mach-O target and cpusubtype | Apple's pointer-authenticated arm64 ABI; M1 artifact is `Mach-O 64-bit arm64e`. | Exynos A55/A76 have no PAuth. A z3s kernel must be built as plain `arm64`; `arm64e` cannot be claimed compatible. |
| `CPU_HAS_APPLE_PAC` / `HAS_APPLE_PAC` | `CPU_HAS_APPLE_PAC` is defined in `pexpert/pexpert/arm64/H13.h`; `HAS_APPLE_PAC` is defined in `pexpert/pexpert/arm64/apple_arm64_common.h` when `CPU_HAS_APPLE_PAC && __arm64e__`. | Must not be set in a z3s board config. Apple PAC branches and signed-pointer conventions must be absent or reworked. |
| `__ptrauth` compiler use | XNU code and Apple clang use Apple's `__ptrauth` builtin/qualifiers, including a newer 4th `"authenticates-null-values"` argument. M1's `xnu_clang_compat.h` drops that argument under clang 11. | Dropping a qualifier silently changes signing semantics. On plain arm64 there should be no Apple `__ptrauth` codegen; the compatibility macro is build-only and must not be used to claim PAuth behavior. |
| Compiler/target flags | T8101 uses `-mcpu=apple-a14`; M1 maps it to `-mcpu=apple-a13`; wrapper adds `+predres` and `-w`. | These are Apple/clang-11 workarounds, not Exynos features. A z3s target needs an appropriate Arm target and warnings enabled. |
| `CX`/PAC-sensitive pointer and thread paths | Apple's kernel signs/authenticates function pointers, return addresses and thread state under its own key and ABI rules; PPL uses its own memory-protection mode. | Standard AArch64 exception/scheduler code can be reused, but Apple's signed-pointer ABI and PPL assumptions cannot. Any future Arm PAuth design needs new key generation, context and ABI decisions. |
| PPL, APRR, CTRR, AMCC, xPRR, AMCC/CTRR `rorgn` | Apple hardware/firmware security model with withheld sources. M1 substitutes 4 AMCC/CTRR files, PPL stubs, KDK stubs and xPRR headers. | Exynos 990 has none of these blocks. They must be removed/reworked for z3s; the M1 stand-ins are not security. |
| Trust cache, CoreEntitlements, AMFI/code-signing | Apple trust and entitlement model; M1 uses compile-only headers and stubs. | Not z3s mechanisms. A separate z3s code-integrity/security policy is required; do not claim Apple PAC or PPL compatibility. |
| `arm64e` userspace (future iOS 27) | iOS userspace may contain `arm64e` binaries and libraries expecting Apple PAC ABI. | This is a major later blocker. Possible directions (plain arm64 slices if available, emulation/translation, or careful ABI work) must be evaluated after the kernel and userspace plan exist. No compatibility is claimed now. |

## What can be reused

- Generic AArch64 kernel code, exception vectors, scheduler, VM, BSD and IOKit
  logic that does not depend on Apple PAC/PPL/AMCC/CTRR hardware.
- XNU's plain 64-bit ABI and existing non-`arm64e` code paths, if the build is
  configured for plain `arm64` and Apple PAC-related code is disabled cleanly.
- Standard Arm `FEAT_PAuth` instructions and compiler support **only after**
  hardware registers prove a common feature set across all cores. This would be
  a new Arm PAuth implementation, not reuse of Apple's `arm64e` ABI.

## What must be adapted or newly implemented

1. **Kernel ABI:** add a plain `arm64` z3s build target (no `arm64e`); remove
   `CPU_HAS_APPLE_PAC`/`HAS_APPLE_PAC` and Apple PAC code paths from z3s.
2. **Compiler setup:** remove reliance on the M1 `__ptrauth` 4th-argument
   workaround for z3s code; use a toolchain that builds plain arm64 cleanly with
   warnings enabled.
3. **Security policy:** decide how a z3s kernel handles code signing, trust
   and kernel memory protection without Apple PPL/TrustCache/CoreEntitlements.
   Boot-time Secure Boot/KVB/AVB remains the loader's legitimate gate; this
   project does not bypass it.
4. **Feature probe:** read ID registers on all three clusters and record the
   common PAuth capability. If M5 reports PAuth and A55/A76 do not, do not
   enable kernel-wide PAuth.
5. **Userspace plan:** later decide how iOS 27 userspace and its libraries are
   built/loaded as plain arm64 or otherwise adapted. This is not an M2 task and
   is not verified.

## Decision for M2

`platform/exynos990/z3s/platform.conf` records:

- `PAC_A55_A76="absent (no FEAT_PAuth; LDAPR/RCpc; A76 also dot-product and SSBS)"`
- `PAC_M5="unconfirmed; no public TRM"`
- no PAC support flag, no `arm64e` z3s target, and no claim of compatibility with
  Apple arm64e or Arm PAuth.

The M2 TODO item "ARM64 pointer authentication compatibility" remains
**unchecked** until the hardware is probed and an actual implementation or
deliberate compatibility decision exists. The M1 `arm64e` T8101 artifact is
preserved unchanged as a build-only baseline.

## Verification checklist before changing PAC flags

1. Read and record `ID_AA64ISAR0/1/2_EL1` and `ID_AA64PFR0/1_EL1` on A55, A76
   and M5 cores of the actual SM-G988B.
2. Confirm the z3s kernel binary is plain `arm64` (Mach-O cpusubtype) and has
   no PAuth instructions or Apple PAC key setup.
3. Confirm the kernel starts on cores without PAuth and that no `arm64e`/PPL/
   CTRR/AMCC assumptions remain reachable.
4. Only then consider an Arm PAuth design for a future milestone; re-verify on
   device.
