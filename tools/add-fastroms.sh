#!/bin/sh
# Add the "kawarifast" personality to a Kawari image tree: the same C64 +
# VIC-II Kawari, started with the fast ROM pair (KERNAL without tape and
# RS-232 and with a fast serial bus; BASIC V2 with its slow spots fixed)
# and what the fast-ROM project built on it for the Kawari: BASIC's multiply
# and divide by the chip, and an 8K extension ROM at $8000 with keywords
# (GRAPHIC, PLOT, LINE, BOX, FILL, CIRCLE, TEXT, COPY, SCROLL, PALETTE,
# POINT) and the 80-column screen.  It starts as "C-64 KAWARI FAST",
# yellow on blue.
#
#   tools/add-fastroms.sh IMAGE_TREE HOME_FILES     (make-images.sh calls it)
#
# The pair is not ours to ship as ROMs: it is made here, by patching the two
# stock ROMs already in the image with the binary patches of the fast-ROM
# project.  local.cfg says where that project is:
#
#   FASTROMS         its checkout (tools/patch.py and patches/ inside)
#   FASTDRIVE_1541   optional: a 1541 ROM that speaks the fast serial
#                    protocol (8K upper half, or a whole 16K image).  It goes
#                    to the starting files, never into the image; without
#                    it disks run at the stock speed.
#
# Without FASTROMS nothing is added and the Chooser lists the Kawari alone.
set -e
K=$1; HOMEOUT=$2
C=$K/share/vice/C64
if [ -z "$FASTROMS" ] || [ ! -f "$FASTROMS/tools/patch.py" ]; then
    echo "kawarifast: not added (FASTROMS is not set in local.cfg)"; exit 0
fi
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
# patch.py checks the SHA-1 of the stock ROMs going in and of the pair coming out
python3 "$FASTROMS/tools/patch.py" apply "$C/basic-901226-01.bin" "$C/kernal-901227-03.bin" "$T" >/dev/null
cp "$T/basic-fast.bin" "$T/kernal-fast.bin" "$C/"
# the pair with the Kawari routines and its extension ROM (that one is the
# project's own code and comes whole), when the project has them:
# run/kawarifast then starts those
if [ -f "$T/basic-kawari.bin" ] && [ -f "$T/kernal-kawari.bin" ]; then
    cp "$T/basic-kawari.bin" "$T/kernal-kawari.bin" "$C/"
    [ -f "$T/kawari-ext.bin" ] && cp "$T/kawari-ext.bin" "$C/"
fi
# its demo disk (LOAD"MENU",10 and RUN -- our own programs) to the starting files
if [ -f "$FASTROMS/fastkawari/demo/kawarifast.d64" ]; then
    mkdir -p "$HOMEOUT"; cp "$FASTROMS/fastkawari/demo/kawarifast.d64" "$HOMEOUT/"
fi
ln -sf kawari "$K/run/kawarifast"
grep -q '^kawarifast	' "$K/list" || printf 'kawarifast\tCommodore 64 + Kawari, fast ROMs\n' >> "$K/list"
if [ -n "$FASTDRIVE_1541" ] && [ -f "$FASTDRIVE_1541" ]; then
    mkdir -p "$HOMEOUT"
    python3 - "$K/share/vice/DRIVES/dos1541-325302-01+901229-05.bin" "$FASTDRIVE_1541" "$HOMEOUT/dos1541-fast.bin" <<'PY'
import sys
stock, fast = open(sys.argv[1], 'rb').read(), open(sys.argv[2], 'rb').read()
rom = fast if len(fast) == 16384 else stock[:8192] + fast
assert len(rom) == 16384, 'FASTDRIVE_1541: expected an 8K or 16K ROM'
open(sys.argv[3], 'wb').write(rom)
PY
    echo "kawarifast: added, with the fast 1541 ROM in the starting files"
else
    echo "kawarifast: added (no FASTDRIVE_1541: disks at the stock speed)"
fi
