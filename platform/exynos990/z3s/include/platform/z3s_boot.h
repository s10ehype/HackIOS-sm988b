/*
 * Galaxy S20 Ultra 5G (SM-G988B, z3s) stock S-LK boot-image constants.
 *
 * These values describe the community-observed stock Samsung boot image for
 * z3s: Android boot image header v2, 2048-byte pages, and a Samsung DT table
 * in the DTB section.  They are not a generic arm64 boot protocol, do not
 * apply to every loader (lk3rd/uniLoader use their own addresses), and have
 * not been verified by this project on a phone.
 *
 * Note: TAGS_ADDR is an Android boot header field, not an ATAG handoff.
 * arm64 hands off a Flattened Device Tree (FDT) pointer in x0.
 */
#ifndef PLATFORM_Z3S_BOOT_H
#define PLATFORM_Z3S_BOOT_H

#define Z3S_BOOT_IMAGE_HEADER_VERSION 2U
#define Z3S_BOOT_IMAGE_PAGE_SIZE 2048U

#define Z3S_SAMSUNG_KERNEL_LOAD_ADDR 0x10008000ULL
#define Z3S_SAMSUNG_RAMDISK_LOAD_ADDR 0x11000000ULL
#define Z3S_SAMSUNG_TAGS_ADDR 0x10000100ULL
#define Z3S_SAMSUNG_DTB_LOAD_ADDR 0x10000000ULL

/* AOSP dt_table_header magic, used by S-LK in the z3s DTB section. */
#define Z3S_DT_TABLE_MAGIC 0xD7B7AB1EU

#endif /* PLATFORM_Z3S_BOOT_H */
