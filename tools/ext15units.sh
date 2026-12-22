# ext15units.sh (sourced by test-ext15r*.sh): the external desktop's call sites outside statusbar/Ext15Desktop.m live in many units of
# MacStatusBarCore. ext15_units <file> writes those units one after another into one file, each under a line "//@unit <name>", so a test asks
# one text "is this rule used where it must be" and a made-to-fail copy changes that one text. MSBDWindowChrome.x comes first: the traffic
# lights' -hover: is asked by its first line, which other classes have too.
ext15_units() {
  local f
  : > "$1"
  for f in MSBDWindowChrome.x $(cd ../statusbar && grep -l '^#if MSBD_EXT15' *.x *.m | grep -v -e '^MSBDWindowChrome\.x$' -e '^Ext15Desktop\.m$'); do
    printf '//@unit %s\n' "$f" >> "$1"; cat "../statusbar/$f" >> "$1"
  done
  [ "$(grep -c '^//@unit ' "$1")" -ge 12 ] || { echo "FAIL  the units with call sites of the external desktop were not found"; exit 1; }
}
