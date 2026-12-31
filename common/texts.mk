# The build switch of the translated texts (common/Texts.h): 1 in every build. `make MSBD_TEXTS=0` builds the tweak without them: no table in the
# package, and every text is its English literal again. Included by the Makefile of every part that Settings alone loads, after it set MSBD_TEXTS_ROOT
# (the path from that Makefile to the tree's root); no part that SpringBoard or an app loads may include it.
# A language: texts/<language>.tsv, and its name in MSBD_TEXT_LANGUAGES.
MSBD_TEXTS ?= 1
MSBD_TEXT_LANGUAGES ?= zh-Hans
export MSBD_TEXTS MSBD_TEXT_LANGUAGES
# (Texts.h comes before everything else in these parts: the headers they share with SpringBoard say TX( ) and have the text itself for it otherwise)
MSBD_TEXTS_CFLAGS := -DMSBD_TEXTS=$(MSBD_TEXTS) -include $(MSBD_TEXTS_ROOT)/common/Texts.h
