#!/bin/bash
# Mac test of the memory and CPU numbers our Control Center tiles show (common/SystemStats.h, test-systemstats.c): the arithmetic on fixed
# numbers (Activity Monitor's definition, 1.8.9.11: the 12 Dec photo of the tile on a 16 GB iPad, real 16 GB / 4 GB iPad readings beside the
# kernel's memorystatus_level, the 31 Oct wired counter), the formatting, and a live sample of this Mac (the same calls exist on macOS).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -Wall -Wno-unused-function -o "$W/tss" test-systemstats.c
"$W/tss"
