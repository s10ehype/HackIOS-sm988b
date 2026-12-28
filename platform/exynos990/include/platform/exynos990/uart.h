/*
 * Exynos 990 debug UART and USI v2 constants.
 *
 * Source: Samsung downstream exynos9830-usi.dtsi, include/linux/serial_s3c.h,
 * and drivers/tty/serial/samsung.c.  The downstream UART0 node at 0x10540000
 * is the debug channel candidate ("USI_PERIC0_UART_DBG"), configured for
 * 115200 8N1 and a 256-byte FIFO, but its status is disabled by default.
 * The controller is an Exynos/S3C-style UART behind a USI v2 block, not an
 * 8250/PL011.
 *
 * serial_s3c.h defines USI_CON at 0xC4 and USI_OPTION at 0xC8 from the UART
 * base, and samsung.c exynos_usi_init() writes both.  USI_SIZE 0x20 follows
 * the mainline USIv2 convention, not a vendor DT size.  Pinmux, clock and USI
 * protocol selection (separate sysreg at 0x10421004) are unverified at boot.
 * A community 0x108C0000 debug UART choice is unverified.
 *
 * Constants only.  No console driver or MMIO function is implemented here.
 */
#ifndef PLATFORM_EXYNOS990_UART_H
#define PLATFORM_EXYNOS990_UART_H

#define EXYNOS990_UART_DBG_BASE 0x10540000ULL
#define EXYNOS990_UART_DBG_SIZE 0x100ULL
#define EXYNOS990_UART_DBG_USI_BASE 0x105400C0ULL
#define EXYNOS990_UART_DBG_USI_SIZE 0x20ULL
#define EXYNOS990_UART_DBG_BAUD 115200U
#define EXYNOS990_UART_DBG_FIFO_BYTES 256U

#define EXYNOS990_UART_BT_BASE 0x10840000ULL
#define EXYNOS990_UART_BT_SIZE 0x100ULL

/* S3C/Exynos UART register offsets from the UART base. */
#define EXYNOS990_UART_ULCON 0x00U
#define EXYNOS990_UART_UCON 0x04U
#define EXYNOS990_UART_UFCON 0x08U
#define EXYNOS990_UART_UMCON 0x0CU
#define EXYNOS990_UART_UTRSTAT 0x10U
#define EXYNOS990_UART_UERSTAT 0x14U
#define EXYNOS990_UART_UFSTAT 0x18U
#define EXYNOS990_UART_UMSTAT 0x1CU
#define EXYNOS990_UART_UTXH 0x20U
#define EXYNOS990_UART_URXH 0x24U
#define EXYNOS990_UART_UBRDIV 0x28U
#define EXYNOS990_UART_UFRACVAL 0x2CU
#define EXYNOS990_UART_UINTP 0x30U
#define EXYNOS990_UART_UINTS 0x34U
#define EXYNOS990_UART_UINTM 0x38U

/* USI v2 offsets from the USI sub-block base (UART base + 0xC0), verified
 * from downstream serial_s3c.h and samsung.c exynos_usi_init(). */
#define EXYNOS990_USI_CON_OFFSET 0x04U
#define EXYNOS990_USI_OPTION_OFFSET 0x08U

#endif /* PLATFORM_EXYNOS990_UART_H */
