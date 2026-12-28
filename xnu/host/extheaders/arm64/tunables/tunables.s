/*
 * Build-only stand-in for Apple's withheld osfmk/arm64/tunables/tunables.s.
 * XNU 12377.121.6 includes this file from osfmk/arm64/start.s, but Apple did
 * not publish the per-SoC MIDR tunable tables.  The open-source build has no
 * tunable data for T8101, so the baseline applies no early MIDR tunables.
 * This is not a runtime-validated substitute for Apple's tunables.
 */
.macro APPLY_TUNABLES midr, tmp1, tmp2
.endm

.macro SET_PIO_ONLY_REGISTERS reg1, reg2, reg3, reg4, reg5, reg6
.endm
