#!/bin/bash
# Mac test of the Home Bar switch's Stage Manager footer (common/HomeBarFooter.h, test-homebarfooter.m; 304b), then the wiring as built.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -fobjc-arc -Wall -Wno-unused-function -framework Foundation -o "$W/thbf" test-homebarfooter.m
"$W/thbf"
M=../macsettings/MacSettings.x; H=../common/HomeBarFooter.h
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
check "W1 the sidebar's Home Bar row puts the footer right after it goes in (15-17 hand-out)" \
  "fn '- (NSMutableArray *)specifiers {' $M | grep -q 'MSHomeBarFooterPut(self, specs, next++);'"
check "W2 the footer's text, block and Apple's-own-text rule all from HomeBarFooter.h; the iPad's Stage Manager from StageManagerAvailable.h" \
  "fn 'static void MSHomeBarFooterPut(id list, NSArray *specs, NSUInteger row) {' $M | grep -q 'MSBDHomeBarFooterFor((long)\[NSProcessInfo processInfo\].operatingSystemVersion.majorVersion, MSBDStageManagerAvailable(), HBPillState())' && fn 'static void MSHomeBarFooterPut(id list, NSArray *specs, NSUInteger row) {' $M | grep -q 'MSBDHomeBarFooterGroup(MSBDMLCellTypes(list, specs), (NSInteger)row)' && fn 'static void MSHomeBarFooterPut(id list, NSArray *specs, NSUInteger row) {' $M | grep -q 'MSBDHomeBarFooterMayPut(\[group propertyForKey:@\"footerText\"\], text)'"
check "W3 never the row Settings fills in: cell types through the reader, the group checked readable before its footer is read or set" \
  "fn 'static void MSHomeBarFooterPut(id list, NSArray *specs, NSUInteger row) {' $M | grep -q 'if (!MSBDMLReadable(list, group) ||' && ! fn 'static void MSHomeBarFooterPut(id list, NSArray *specs, NSUInteger row) {' $M | grep -q 'identifier\]'"
check "W4 one footer only, on a group row (footerText set once, only in MSHomeBarFooterPut)" \
  "[ \$(grep -c '@\"footerText\"' $M) -eq 2 ] && [ \$(grep -c 'setProperty:[a-zA-Z]* forKey:@\"footerText\"' $M) -eq 1 ] && [ \$(fn 'static void MSHomeBarFooterPut(id list, NSArray *specs, NSUInteger row) {' $M | grep -c 'setProperty:text forKey:@\"footerText\"') -eq 1 ]"
check "W5 18's General group (SwiftUI root): no footer added there (not measured on 18 yet)" \
  "! fn 'static void MSGeneralInsertOurRows(PSListController *list) {' $M | grep -q 'footer'"
check "W6 the measured iPadOS only (16), every other version none" \
  "grep -q 'osMajor != 16' $H"
[ $fails = 0 ] && echo "test-homebarfooter: wiring checks pass" || { echo "test-homebarfooter: wiring checks FAILED"; exit 1; }
