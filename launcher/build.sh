#!/bin/sh
# Rebuilds ../Rubedo.exe. Needs mingw-w64 (on Windows: MSYS2, or run this under WSL).
set -e
cd "$(dirname "$0")"
version=$(sed -n 's/^VERSION = "\([0-9.]*\)".*/\1/p' ../rubedo/__init__.py)
[ -n "$version" ] || { echo "no version found"; exit 1; }
printf '#define VERSION_TEXT "%s"\n#define VERSION_NUMBERS %s,0\n' "$version" "$(echo "$version" | tr . ,)" > version.h
x86_64-w64-mingw32-windres rubedo.rc -O coff -o rubedo.res
x86_64-w64-mingw32-gcc -O2 -s -municode -mwindows -static launcher.c rubedo.res -o ../Rubedo.exe -lshell32
rm rubedo.res version.h
