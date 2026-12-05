#!/bin/sh
# Assemble the personality images and the user's starting files from what
# build-vice.sh and build-amiberry.sh left in work/stage.
#
#   work/out/personalities/vice.squashfs   x64sc x128 xpet + ROMs + libs
#   work/out/personalities/amiga.squashfs  amiberry + 2 Kickstarts + libs
#   work/out/personalities/x16.squashfs    x16emu + the X16 ROM (r49)
#   work/out/personalities/apple2.squashfs sa2 (AppleWin, its ROMs inside)
#   work/out/personalities/kawari.squashfs x64sc with the VIC-II Kawari (its
#                                          own VICE 3.7.1, build-kawari.sh)
#                                          and, with FASTROMS in local.cfg,
#                                          the same with the fast ROM pair
#                                          (kawarifast, add-fastroms.sh)
#   work/out/personalities/*.list          name<TAB>title, one per personality
#   work/out/home/personalities/<name>/    floppies, the A1200's DH0 -- these
#                                          go to the disk (p4), never to RAM
#
# Libraries: whatever the binaries need that the K4510x base does not have
# (asked of k4510-base-mimic, built from the K4510 repo's packages.list, or
# of BASE_IMAGE: e.g. localhost/k4532, the C-RV32 pod's own image) is
# copied from the builder into the image's lib/.  Same Debian, same versions.
#
#   tools/make-images.sh             every family but the sidelined Amiga
#                                    (and the starting files);
#   tools/make-images.sh amiga ...   only those images: the others, and
#                                    work/out/home, stay as they are
set -e
FAMS="$*"
want() { [ -z "$FAMS" ] || case " $FAMS " in *" $1 "*) ;; *) return 1 ;; esac; }
HERE=$(cd "$(dirname "$0")/.." && pwd)
W=$HERE/work; OUT=$W/out; IMG=$W/img
# Your own Amiga files -- Kickstart ROMs are not ours to give away -- named in
# local.cfg (see local.cfg.example), or in the environment.
[ -f "$HERE/local.cfg" ] && . "$HERE/local.cfg"
KS31=${KS31:-$HOME/Amiga/kick31-a1200.rom}         # Kickstart 3.1 (40.68), A1200
WB=${WB:-$HOME/Amiga/Workbench}                    # amiga-os-134-*.adf, amiga-os-310-*.adf
GAMES=${GAMES:-$HOME/Amiga/Floppies}               # optional: more .adf for the A1200
if want amiga; then
    for f in "$KS31" "$WB"; do [ -e "$f" ] || { echo "make-images.sh: missing $f (set it in local.cfg)"; exit 1; }; done
fi
if [ -z "$FAMS" ]; then
    FAMS="vice x16 apple2 kawari"                   # the Amiga sidelined (Doc, 2026-10-20): only when asked for
    for fam in $FAMS; do rm -rf "$IMG/$fam" "$OUT/personalities/$fam".*; done; ALL=1
else
    for fam in $FAMS; do rm -rf "$IMG/$fam" "$OUT/personalities/$fam".*; done; ALL=
fi
mkdir -p "$IMG" "$OUT/personalities" "$OUT/home/personalities"

# --- vice: only the three machines, their data, and the disk tools
if want vice; then
V=$IMG/vice; S=$W/stage/vice/opt/personalities/vice
mkdir -p $V/bin $V/share/vice $V/lib $V/run
cp $S/bin/x64sc $S/bin/x128 $S/bin/xpet $S/bin/c1541 $S/bin/petcat $V/bin/
for d in C64 C128 PET DRIVES PRINTER common hotkeys; do [ -d $S/share/vice/$d ] && cp -a $S/share/vice/$d $V/share/vice/; done
cp "$HERE/machine/vice/run" $V/run/vice; cp "$HERE/machine/vice/list" $V/list
# The PET's screens beside VICE's green, amber and white: white on blue (its
# default since 2026-10-18) and grey -- the sidebar's SCREEN buttons
cp "$HERE"/machine/vice/PET/*.vpl $V/share/vice/PET/
# The C64's power-on screen white on dark blue (Doc, 2026-10-17): the stock
# KERNAL with three bytes changed -- LDA #$0E at $E534 (the text colour)
# becomes #$01, and VIC-II's start values at $ECD9/$ECDA (border, screen)
# both $06.  run/vice starts x64sc with -kernal kernal-k4532.bin.
python3 - $V/share/vice/C64/kernal-901227-03.bin $V/share/vice/C64/kernal-k4532.bin <<'PATCH'
import sys
k = bytearray(open(sys.argv[1], 'rb').read())
assert k[0x534:0x539] == bytes.fromhex('a90e8d8602') and k[0xcd9:0xcdb] == bytes.fromhex('0e06'), 'not the 901227-03 KERNAL'
k[0x535] = 0x01; k[0xcd9] = 0x06; k[0xcda] = 0x06
open(sys.argv[2], 'wb').write(k)
PATCH
# Dir Browser for the SD volume (tools/get-dirbrowser.sh; not redistributable, so
# only in this image, made here, never in the repository)
if [ -f $W/dirbrowser/DB64 ]; then mkdir -p $V/share/dirbrowser && cp $W/dirbrowser/DB64 $W/dirbrowser/DB128 $W/dirbrowser/README.md $V/share/dirbrowser/
else echo "make-images: no Dir Browser (tools/get-dirbrowser.sh): the SD volume will have none"; fi
fi

# --- amiga
if want amiga; then
A=$IMG/amiga; S=$W/stage/amiga/opt/personalities/amiga
mkdir -p $A/kickstarts $A/run $A/conf
cp -a $S/bin $S/lib $S/share $A/
cp "$KS31" $A/kickstarts/kick31-a1200.rom          # (the A500 went, 2026-10-12: FEATURES O6)
cp "$HERE/machine/amiga/run" $A/run/amiga; cp "$HERE/machine/amiga/conf/"*.uae $A/conf/
# the A1200's sidebar letters in its own Topaz 8, out of this Kickstart (tools/topaz.py)
python3 "$HERE/tools/topaz.py" "$KS31" $A/topaz.bin
# DH1:, Work, 20 MB (tools/make-amiga-hd.sh; into work/out/home, kept on the machine once there)
"$HERE/tools/make-amiga-hd.sh" >/dev/null
cp "$HERE/machine/amiga/list" $A/list
# RTG: Picasso96 2.0 as its installer would put it on SYS: for uaegfx (Amiberry's
# graphics card), in $A/p96 (tools/get-picasso96.sh; only in this image, never
# in the repository); the A1200's run script copies it onto DH0 once
rm -rf $A/p96
if [ -f $W/picasso96/Picasso96.lha ]; then
    t=$(mktemp -d); (cd $t && lha xq $W/picasso96/Picasso96.lha); P=$t/Picasso96Install; Q=$A/p96
    mkdir -p $Q/Libs/Picasso96 $Q/Devs/Monitors $Q/Prefs/Env-Archive/Picasso96
    cp $P/Libs/Picasso96API.library $Q/Libs/
    for f in rtg.library fastlayers.library emulation.library uaegfx.card; do cp $P/Libs/Picasso96/$f $Q/Libs/Picasso96/; done
    cp $P/Devs/Monitors/Picasso96 $Q/Devs/Monitors/uaegfx
    python3 "$HERE/tools/amiga-icon.py" $P/Devs/Monitors/Picasso96.info $Q/Devs/Monitors/uaegfx.info \
        "(DisplayChain=Yes)" "IgnoreMask=Yes" "(SoftSprite=Yes)" "(BigSprite=Yes)" "(BorderBlank=Yes)" \
        "SettingsFile=SYS:Devs/Picasso96Settings" "BoardType=uaegfx"
    cp $P/Devs/Picasso96Settings.64 $Q/Devs/Picasso96Settings
    # its picture.datatype, which its installer calls "absolutely required"
    # (deep pictures on its screens; Scalos's desktop picture needs it)
    mkdir -p $Q/Classes/DataTypes && cp $P/Classes/DataTypes/picture.datatype $Q/Classes/DataTypes/
    # the installer's environment variables, at its defaults
    for v in AmigaVideo=15kHz BlackSwitching=No DirectColorMask=No DoNotSetMMU=No ShowModes=Essential \
             PlanarOnlyDIPFDBUF=No PlanesToFast=No EnableBootVGA=No DisableAmigaBlitter=No Debug=No Experimental=No; do
        printf '%s' "${v#*=}" > $Q/Prefs/Env-Archive/Picasso96/${v%%=*}
    done
    cp $W/picasso96/Picasso96.readme $Q/
    chmod -R a+rx,u+w $Q; rm -rf $t        # every file executable: Amiberry gives AmigaDOS the e bit from it
else echo "make-images: no Picasso96 (tools/get-picasso96.sh): the A1200 will have no RTG"; fi
# Scalos and PeterK's icon.library, laid out as on DH0 in $A/dh0
# (tools/get-scalos.sh; only in this image, never in the repository); the
# A1200's run script copies it onto DH0 once
rm -rf $A/dh0
if [ -f $W/scalos/ScalosBeta_41.7_68K.lha ]; then "$HERE/tools/install-scalos.sh" $A/dh0 $W/scalos
    [ -f $A/p96/Classes/DataTypes/picture.datatype ] && cp $A/p96/Classes/DataTypes/picture.datatype $A/dh0/Classes/DataTypes/
else echo "make-images: no Scalos (tools/get-scalos.sh): the A1200 will have Workbench only"; fi
fi

# --- x16
if want x16; then
X=$IMG/x16; S=$W/stage/x16
mkdir -p $X/bin $X/lib $X/run
cp $S/bin/x16emu $X/bin/; cp $S/rom.bin $X/
cp "$HERE/machine/x16/run" $X/run/x16; cp "$HERE/machine/x16/list" $X/list
fi

# --- apple2: AppleWin's sa2 (tools/build-apple2.sh); its first disks go to
# the disk (p4) with the starting files, never into the image
if want apple2; then
P2=$IMG/apple2; S=$W/stage/apple2
mkdir -p $P2/bin $P2/lib $P2/run
cp $S/bin/sa2 $P2/bin/
cp "$HERE/machine/apple2/run" $P2/run/apple2; cp "$HERE/machine/apple2/list" $P2/list
rm -rf "$OUT/home/personalities/apple2"; mkdir -p "$OUT/home/personalities/apple2"
cp $S/disks/* "$OUT/home/personalities/apple2/"
fi

# --- kawari: the C64 with the VIC-II Kawari (tools/build-kawari.sh), x64sc
# and c1541 alone; its utility and demo disks (Kawari's own releases, GPL-3)
# go to the disk with the starting files, the utility disk in drive 8 at
# start (80COL-51200.PRG, the 80-column mode, is on it)
if want kawari; then
K=$IMG/kawari; S=$W/stage/kawari/opt/personalities/kawari
mkdir -p $K/bin $K/lib $K/run $K/share/vice
cp $S/bin/x64sc $S/bin/c1541 $K/bin/
for d in C64 DRIVES PRINTER common; do [ -d $S/share/vice/$d ] && cp -a $S/share/vice/$d $K/share/vice/; done
cp "$HERE/machine/kawari/run" $K/run/kawari; cp "$HERE/machine/kawari/list" $K/list
KREL=${KAWARI_RELEASE:-v1.20}             # 2026-11-26
KD=$W/kawari-disks/$KREL; mkdir -p $KD
for f in kawari_util_1.6.d64 kawari_demo_1.d64; do
    [ -s $KD/$f ] || curl -fsSL -o $KD/$f "https://github.com/randyrossi/vicii-kawari/releases/download/$KREL/$f"
done
# and the Kawari Inside demo, two disks (v1.19's release; it wants a real
# 1541: drive 8, true drive emulation, which VICE has on by default)
[ -s $W/kawari-disks/kawari_inside.zip ] || curl -fsSL -o $W/kawari-disks/kawari_inside.zip \
    "https://github.com/randyrossi/vicii-kawari/releases/download/v1.19/kawari_inside.zip"
rm -rf "$OUT/home/personalities/kawari"; mkdir -p "$OUT/home/personalities/kawari"
cp $KD/*.d64 "$OUT/home/personalities/kawari/"
python3 -c 'import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' \
    $W/kawari-disks/kawari_inside.zip "$OUT/home/personalities/kawari/"
# kawarifast: the same machine with the fast ROM pair, made from the stock
# ROMs just copied (FASTROMS in local.cfg; without it, the Kawari alone)
FASTROMS=$FASTROMS FASTDRIVE_1541=$FASTDRIVE_1541 sh "$HERE/tools/add-fastroms.sh" $K "$OUT/home/personalities/kawari"
fi

for fam in vice amiga; do
    want $fam || continue
    for n in $(cut -f1 $IMG/$fam/list); do ln -s $fam $IMG/$fam/run/$n; done
done
# the C128: not in the Chooser (Doc, 2026-10-20), reached from the C64's sidebar
want vice && ln -s vice $IMG/vice/run/c128

# strip, bundle the missing libraries (until nothing is missing), squash
podman run --rm -v "$W:/work:Z" personalities-builder sh -c '
    cd /work/img && find '"$FAMS"' -type f \( -path "*/bin/*" -o -name "*.so*" \) -exec sh -c "file -b \"\$1\" | grep -q ELF && strip --strip-unneeded \"\$1\"" _ {} \;'
for fam in $FAMS; do
    for pass in 1 2 3 4 5; do
        missing=$(podman run --rm --entrypoint sh -v "$IMG/$fam:/opt/personalities/$fam:ro,Z" "${BASE_IMAGE:-k4510-base-mimic}" -c "
            export LD_LIBRARY_PATH=/opt/personalities/$fam/lib:/opt/personalities/$fam/lib/amiberry
            find /opt/personalities/$fam -type f \( -path '*/bin/*' -o -name '*.so*' -o -path '*/lib/gcc/*' -perm -u+x \) | while read f; do ldd \"\$f\" 2>/dev/null; done" \
            | awk '/not found/{print $1}' | sort -u)
        missing=$(echo $missing); [ -n "$missing" ] || break
        echo "$fam pass $pass: bundling $(echo $missing | wc -w) libraries"
        podman run --rm -v "$IMG/$fam:/img:Z" personalities-builder sh -c "
            for l in $missing; do p=\$(ldconfig -p | awk -v l=\$l '\$1==l && /x86-64/{print \$NF; exit}');
              [ -n \"\$p\" ] && cp -L \"\$p\" /img/lib/ && strip --strip-unneeded /img/lib/\$l || echo \"  NOT IN BUILDER: \$l\"; done"
    done
    [ -z "$missing" ] || { echo "$fam: still missing: $missing"; exit 1; }
    cp $IMG/$fam/list "$OUT/personalities/$fam.list"
    mksquashfs $IMG/$fam "$OUT/personalities/$fam.squashfs" -comp zstd -Xcompression-level 19 \
        -all-root -noappend -quiet
    echo "$fam.squashfs: $(du -h "$OUT/personalities/$fam.squashfs" | cut -f1)"
done

# --- the user's starting files (the disk, not RAM): a whole run only (the
# K4532's disk is in its image; run/k4532 copies it)
[ -n "$ALL" ] || exit 0
H=$OUT/home/personalities
mkdir -p $H/c64 $H/c128 $H/pet $H/x16 $H/a1200/floppies
cp "$GAMES"/*.adf $H/a1200/floppies/ 2>/dev/null || true
rm -f $H/a1200/floppies/wb31-*.adf $H/a1200/floppies/EmergencyBootFloppy.adf
cp "$WB"/amiga-os-310-*.adf $H/a1200/floppies/
# Workbench 3.1 on the A1200's hard drive: the six disks unpacked into one
# directory, the way an install by hand copies them.  Every file executable
# on the host, or Amiberry marks it not executable (the 'e' bit) for AmigaDOS.
podman run --rm -v "$H/a1200:/h:Z" personalities-builder sh -c '
    set -e; t=$(mktemp -d); cd $t
    for d in workbench extras fonts locale storage; do mkdir $t/$d; unadf /h/floppies/amiga-os-310-$d.adf -d $t/$d >/dev/null 2>&1; done
    mkdir -p /h/DH0
    cp -a $t/workbench/. /h/DH0/
    cp -an $t/extras/. /h/DH0/
    mkdir -p /h/DH0/Fonts /h/DH0/Locale /h/DH0/Storage
    cp -an $t/fonts/. /h/DH0/Fonts/; cp -an $t/locale/. /h/DH0/Locale/; cp -an $t/storage/. /h/DH0/Storage/
    # its icon a hard drive, not the Workbench floppy: the one Workbench 3.1
    # installer puts on a hard drive (Install disk, Update/Disk.info)
    mkdir $t/install; unadf /h/floppies/amiga-os-310-install.adf -d $t/install >/dev/null 2>&1
    cp $t/install/Update/Disk.info /h/DH0/Disk.info
    chmod -R a+rx,u+w /h/DH0'

# Where the pictures go, for every personality (the X16's F12 menu changes
# it; deploy-dell.sh never overwrites one already there): left, with the
# K4510's ant farm in the free area -- the C128's other display, on the C128.
printf 'placement=left\nscale=fit\nsidebar=antfarm\n' > $H/display.cfg

# Doc's C64/C128 software, curated (tools/curate-c64.sh -> work/library):
# GAMES DEMOS UTILS LANGUAGES DOCS, where VICE's file browser starts.
if [ -d $W/library ]; then
    cp -a $W/library/c64/. $H/c64/; cp -a $W/library/c128/. $H/c128/
    cp $W/library/MANIFEST.txt $H/c64/MANIFEST.txt
fi

# Attack of the PETSCII Robots, shareware (tools/get-robots.sh): each machine's
# edition where its file browser starts.  The C64 REU edition wants the REU,
# which run/vice turns on for the C64; the PET's wants a 40-column 4032.
R=$W/robots/zip
if [ -d "$R" ]; then
    unz() { python3 - "$@" <<'PY'
import zipfile, sys, os
z, dest = sys.argv[1], sys.argv[2]; os.makedirs(dest, exist_ok=True)
for i in zipfile.ZipFile(z).infolist():
    if i.is_dir() or "__MACOSX" in i.filename: continue
    name = os.path.basename(i.filename)
    if sys.argv[3:] and not any(name.lower().endswith(x) for x in sys.argv[3:]): continue
    open(os.path.join(dest, name), "wb").write(zipfile.ZipFile(z).read(i))
PY
    }
    G="GAMES/PetsciiRobots"
    unz $R/C64-Robots-Shareware-06-04-2022.zip "$H/c64/$G"
    unz $R/C64-REU-Shareware-07-07-2022.zip "$H/c64/$G"
    unz $R/C128-shareware-07-07-2022.zip "$H/c128/$G"
    unz $R/Pet-Robots-Shareware-03-29-2022.zip "$H/pet/$G"
    mv "$H/pet/$G/petrobots-shareware v1.1.d64" "$H/pet/$G/petrobots-shareware-v1.1.d64"
    unz $R/Amiga-Robots-Shareware-03-22-2022.zip "$H/a1200/floppies" .adf
    unz $R/Amiga-Robots-Shareware-03-22-2022.zip "$H/a1200/manuals" .pdf
    unz $R/X16Robots-12-19-2024.zip "$H/x16/ROBOTS"
fi
du -sh $H/*
