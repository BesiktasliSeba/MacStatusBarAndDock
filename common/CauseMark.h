// CauseMark.h -- the words before the library's name at the end of a crash's cause ("... (that class is in Other.dylib)"): the guard's helper adds
// them (CrashBlame.h) and the helper and the guard (CrashGuard.h) know by them that a stored cause names its library already. Kept in files, so
// the same in every language. Plain C, for the loader too.
#pragma once
#define MSBD_CAUSE_CLASS_MARK "(that class is in "
