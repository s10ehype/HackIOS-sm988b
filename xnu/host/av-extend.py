#!/usr/bin/env python3
"""Add SDK availability versions that public AvailabilityVersions lacks.

Usage: av-extend.py <availability.dsl> <AvailabilityVersions.h>

Public AvailabilityVersions stops at iOS 17.3 / macOS 14.3. An iOS 26 SDK's
AvailabilityVersions.h defines newer __IPHONE_x_y / __MAC_x_y versions. Each
missing version is added as a "version" line after the last existing line of
its platform. Only version numbers are taken from the header. Writes to stdout.
"""
import re
import sys


def key(v):
    return tuple(int(x) for x in v.split("."))


def main():
    dsl_path, header_path = sys.argv[1], sys.argv[2]
    lines = open(dsl_path, encoding="utf-8").read().splitlines()
    have = {"ios": set(), "macos": set()}
    last = {}
    for i, line in enumerate(lines):
        m = re.match(r"version\s+(ios|macos)\s+([0-9.]+)\s*$", line)
        if m:
            have[m.group(1)].add(m.group(2))
            last[m.group(1)] = i

    sdk = {"ios": set(), "macos": set()}
    for line in open(header_path, encoding="utf-8"):
        m = re.match(r"#define\s+__(IPHONE|MAC)_(\d+)_(\d+)(?:_(\d+))?\s+\d+", line)
        if not m:
            continue
        plat = "ios" if m.group(1) == "IPHONE" else "macos"
        v = "%s.%s" % (m.group(2), m.group(3))
        if m.group(4):
            v += "." + m.group(4)
        sdk[plat].add(v)

    adds = {}
    for plat in ("ios", "macos"):
        top = max(key(v) for v in have[plat])
        adds[plat] = sorted((v for v in sdk[plat] - have[plat] if key(v) > top), key=key)

    out = []
    for i, line in enumerate(lines):
        out.append(line)
        for plat in ("ios", "macos"):
            if last.get(plat) == i and adds[plat]:
                out.append("# added by HackIOS xnu/host/av-extend.py from the SDK's AvailabilityVersions.h")
                out += ["version     %-19s %s" % (plat, v) for v in adds[plat]]
    sys.stdout.write("\n".join(out) + "\n")


main()
