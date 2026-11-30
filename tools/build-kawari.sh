#!/bin/sh
# VICE with the VIC-II Kawari extensions (Randy Rossi's fork of VICE 3.7.1,
# github.com/randyrossi/vicii-kawari-vice), SDL2 UI, for the c64kawari
# personality: a C64 whose VIC-II is the Kawari (64K VRAM, 80 columns, the
# extra hires modes, DMA/blitter, its own RGB/YUV palette registers).
# Doc, 2026-11-30: "add this machine also (it has been recently updated)".
# Runs INSIDE the builder container; /work is this repository's work/.
#   prefix /opt/personalities/kawari is where its image is mounted (the stick)
#   or unpacked (the C-RV32 pod), so x64sc finds its ROMs at the built-in path.
# Only x64sc and c1541 go into the image (make-images.sh).  The K4510
# placement patch (tools/patches/vice) is written for VICE 3.10 and is not
# applied: this one is VICE's own window.
set -e
REPO=${KAWARI_REPO:-https://github.com/randyrossi/vicii-kawari-vice.git}
REV=${KAWARI_REV:-290361e}               # 2026-10-01 "Fix missing kawari regs guards on some regs"
PREFIX=/opt/personalities/kawari
cd /work
[ -d vicii-kawari-vice/.git ] || git clone -q "$REPO" vicii-kawari-vice
cd vicii-kawari-vice
git fetch -q --depth 200 origin 2>/dev/null || true
git checkout -q -f "$REV"
git clean -q -fdx
# GCC 14 (trixie) makes C's old leniencies errors; the fork has one: a
# static without its type (int).  Fixed here; and the other three of GCC
# 14's new errors back to warnings, in case a later commit brings one.
sed -i 's/^static custom_state = 0;/static int custom_state = 0;/' src/viciisc/vicii-mem.c
LENIENT="-Wno-error=implicit-int -Wno-error=implicit-function-declaration -Wno-error=incompatible-pointer-types -Wno-error=int-conversion"
# The tree carries the generated configure without its x bit; the timestamps
# git gives make it want to run automake again, so do that once, here.
sh ./autogen.sh >/work/kawari-autogen.log 2>&1
./configure --prefix=$PREFIX --enable-sdl2ui --disable-pdf-docs --disable-html-docs \
    --without-pulse --with-alsa --disable-ethernet \
    --disable-catweasel --disable-hardsid --disable-parsid \
    CFLAGS="-O2 -march=x86-64-v2 $LENIENT" CXXFLAGS="-O2 -march=x86-64-v2" >/work/kawari-configure.log 2>&1
make -j"$(nproc)" >/work/kawari-make.log 2>&1
rm -rf /work/stage/kawari && make DESTDIR=/work/stage/kawari install >/work/kawari-install.log 2>&1
ls -la /work/stage/kawari$PREFIX/bin/x64sc /work/stage/kawari$PREFIX/bin/c1541
echo "kawari: $(git log -1 --format='%h %ci %s')"
