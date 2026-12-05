#!/bin/sh
# Check the Kawari image's two personalities, kawari and kawarifast, on the
# base stand-in, by text through VICE's monitor (no picture):
#   tools/test-kawarifast.sh          -> PASS/FAIL lines, work/shots/kawarifast.txt
# Each runs from its own run script; the test reads the ROMs out of the
# running machine and compares them with the image's files, loads the
# directory of the utility disk (timed: with dos1541-fast.bin in the
# starting files kawarifast is the quicker), multiplies on the Kawari's
# math registers, and runs a line of BASIC.
# The image is unsquashed (rootless podman cannot loop-mount) to the path the
# machine mounts it at; HOME is a copy of work/out/home.
set -e
HERE=$(cd "$(dirname "$0")/.." && pwd); W=${W:-$HERE/work}
mkdir -p $W/shots; rm -rf $W/test-kawari $W/test-home
unsquashfs -q -no-xattrs -d $W/test-kawari $W/out/personalities/kawari.squashfs
mkdir -p $W/test-home && cp -a $W/out/home/personalities $W/test-home/
names=$(cut -f1 $W/test-kawari/list | tr '\n' ' ')
podman run --rm -v $W/test-kawari:/opt/personalities/kawari:ro,Z -v $W/test-home:/home/k4510:Z \
    -v "$HERE/tools:/tools:ro,Z" -e HOME=/home/k4510 -e SDL_AUDIODRIVER=dummy k4510-base-test sh -c "
    Xvfb :1 -screen 0 1024x768x24 >/dev/null 2>&1 & sleep 1; export DISPLAY=:1; rc=0
    for n in $names; do
        /opt/personalities/kawari/run/\$n -sounddev dummy +VICIIfull -warp \
            -remotemonitor -remotemonitoraddress ip4://127.0.0.1:6510 >/dev/null 2>&1 & p=\$!
        python3 /tools/test-kawarifast.py \$n || rc=1
        sleep 1; kill -9 \$p 2>/dev/null; wait \$p 2>/dev/null
    done; exit \$rc" | tee $W/shots/kawarifast.txt
