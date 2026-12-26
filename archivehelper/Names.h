// Names.h -- names in an old encoding made readable (Names.c).
#pragma once
int MANameIsUTF8(const char *s);
int MANamesGuess(const char *const *names, int count, const char *const *langs, int langCount);   // (-1: none needed, or none fits)
const char *MANamesEncodingName(int enc);
char *MANameDecoded(const char *raw, int enc);                                                     // (UTF-8, malloc'd)
