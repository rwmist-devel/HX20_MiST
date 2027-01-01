#!/bin/bash
# The disk controller and user_io_sd with a made up firmware: random reads and writes, images changed in
# the middle and resets. Every block carries its own number, and the bench counts the ones that go wrong.
#   sim/sd/run.sh hx20 [seeds] [millions of clocks]        CALM=1: without changes      (Verilator)
set -e
cd "$(dirname "$0")/../.."; P=$PWD; K=${1:-hx20}; O=$(mktemp -d)
D="-DEVERY=600000 -DRESETS=3000000 -DHX=0 -DTOLD=200000 -DHEADER=0 -DNIMG=2"; SD="-DN=2"
case $K in
hx20) for f in tf20_drive hx20_backup sd_mux; do cp rtl/$f.sv $O; done; cp rtl/upd765.sv $O; SD="-DN=4 -DHX20"; D="$D -UNIMG -DNIMG=4 -UHX -DHX=1 -DHX20 -DSIDES=2 -DCYLS=40 -DSECS=16 -DFIRST=1 -DNSIZE=1 -DHOLD=1 -DCE=1 -UEVERY -DEVERY=3000000";;
esac
cp rtl/user_io_sd.v $O; sed -i "s/1'b[zZ]/1'b1/" $O/user_io_sd.v
cd $O; verilator --cc --exe --build -O3 --x-assign unique --x-initial unique -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN -Wno-BLKANDNBLK -Wno-COMBDLY --top-module sd_tb $SD --Mdir obj -CFLAGS "-O2 -w $D" $P/sim/sd/sd_tb.sv $(ls *.sv *.v 2>/dev/null) $P/sim/sd/sd_tb.cpp > log 2>&1 || { grep -A4 -E '%Error|error:' log; exit 1; }
for s in $(seq ${2:-2}); do obj/Vsd_tb $s ${3:-40}; done
