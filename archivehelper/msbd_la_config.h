// msbd_la_config.h -- libarchive's build settings for msbdarchive (iPadOS 15 and later; the Mac for its tests). Hand-made instead of configure's
// config.h (PLATFORM_CONFIG_H, archive_platform.h). What it reads with: zlib, bzip2, liblzma, iconv and CommonCrypto, all of them iPadOS's own.
// Changed in it, one place: file_open in archive_read_open_filename.c follows no link and takes a plain file only (Engine.c says why). All else is as
// libarchive 3.8.12 has it.
// Not in it: zstd and lz4 (iPadOS has no library for them), xar (XML), mtree and warc (formats that name files of the disk), programs started for a format.
#pragma once
#undef DEBUG   // (a debug build of ours must not switch on libarchive's own prints; Theos puts its -DDEBUG behind the Makefile's flags)
#define HAVE_ARC4RANDOM_BUF 1
#define HAVE_BZLIB_H 1
#define HAVE_COPYFILE_H 1
#define HAVE_DECL_INT32_MAX 1
#define HAVE_DECL_INT32_MIN 1
#define HAVE_DECL_INT64_MAX 1
#define HAVE_DECL_INT64_MIN 1
#define HAVE_DECL_INTMAX_MAX 1
#define HAVE_DECL_INTMAX_MIN 1
#define HAVE_DECL_SIZE_MAX 1
#define HAVE_DECL_SSIZE_MAX 1
#define HAVE_DECL_UINT32_MAX 1
#define HAVE_DECL_UINT64_MAX 1
#define HAVE_DECL_UINTMAX_MAX 1
#define HAVE_EFTYPE 1
#define HAVE_EILSEQ 1
#define HAVE_ERRNO_H 1
#define HAVE_FCHMOD 1
#define HAVE_FCHOWN 1
#define HAVE_FCNTL 1
#define HAVE_FCNTL_H 1
#define HAVE_GETEGID 1
#define HAVE_GETEUID 1
#define HAVE_GETPID 1
#define HAVE_ICONV 1
#define HAVE_ICONV_H 1
#define HAVE_INTTYPES_H 1
#define HAVE_ISSETUGID 1
#define HAVE_LANGINFO_H 1
#define HAVE_LIBLZMA 1
#define HAVE_LIMITS_H 1
#define HAVE_LOCALTIME_R 1
#define HAVE_LZMA_H 1
#define HAVE_MBRTOWC 1
#define HAVE_MKSTEMP 1
#define HAVE_NL_LANGINFO 1
#define HAVE_PTHREAD_H 1
#define HAVE_STDINT_H 1
#define HAVE_STDLIB_H 1
#define HAVE_STRING_H 1
#define HAVE_STRNLEN 1
#define HAVE_STRUCT_STAT_ST_BIRTHTIME 1
#define HAVE_STRUCT_STAT_ST_BIRTHTIMESPEC_TV_NSEC 1
#define HAVE_STRUCT_STAT_ST_MTIMESPEC_TV_NSEC 1
#define HAVE_SYSCONF 1
#define HAVE_SYS_IOCTL_H 1
#define HAVE_SYS_STAT_H 1
#define HAVE_SYS_TIME_H 1
#define HAVE_SYS_TYPES_H 1
#define HAVE_SYS_WAIT_H 1
#define HAVE_TIMEGM 1
#define HAVE_UNISTD_H 1
#define HAVE_WCHAR_H 1
#define HAVE_WCRTOMB 1
#define HAVE_WCSLEN 1
#define HAVE_WCTOMB 1
#define HAVE_WMEMCMP 1
#define HAVE_WMEMCPY 1
#define HAVE_WMEMMOVE 1
#define HAVE_ZLIB_H 1
#define ICONV_CONST
#define SIZEOF_INT 4
#define SIZEOF_LONG 8
#define ARCHIVE_CRYPTO_MD5_LIBSYSTEM 1
#define ARCHIVE_CRYPTO_SHA1_LIBSYSTEM 1
#define ARCHIVE_CRYPTO_SHA256_LIBSYSTEM 1
#define ARCHIVE_CRYPTO_SHA384_LIBSYSTEM 1
#define ARCHIVE_CRYPTO_SHA512_LIBSYSTEM 1
// Names are UTF-8 here whatever the process's locale is (a helper started by launchd has "C": every name with an accent would become "?").
#include <langinfo.h>
#define nl_langinfo(x) "UTF-8"
