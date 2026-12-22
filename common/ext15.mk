# The build switch of the Mac desktop on an external display for iPadOS 15 (statusbar/Ext15Desktop.m and its call sites, all `#if MSBD_EXT15`):
# 1 in every build. `make MSBD_EXT15=0` builds the tweak without it, to compare the two packages: nothing outside this feature may differ.
# Included by the Makefile of every part with code of the feature, after it set MSBD_EXT15_ROOT (the path from that Makefile to the tree's root).
MSBD_EXT15 ?= 1
export MSBD_EXT15
MSBD_EXT15_CFLAGS := -DMSBD_EXT15=$(MSBD_EXT15)
