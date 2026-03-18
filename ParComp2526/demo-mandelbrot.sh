#!/bin/bash

# This script executes the `omp-mandelbrot-nogui` with different chunk
# sizes.
#
# Usage:
#
# ./demo-mandelbrot.sh

# Last updated on 2025-10-26
# Moreno Marzolla <https://www.moreno.marzolla.name/>

YSIZE=2048
SCHEDULE=static
PROG=./omp-mandelbrot-nogui

if [ ! -f "$PROG" ]; then
    echo
    echo "FATAL: $PROG not found"
    echo
    exit 1
fi

# print header
echo "# Demo Mandelbrot set with different chunk sizes"
echo "# Test date: `date`"
echo "# host `uname -a`"
echo "# `gcc --version | head -1`"
echo "# Executable: $PROG"
echo "# YSIZE: $YSIZE"
echo "# OpenMP schedule type: $SCHEDULE"

echo -e "# chunksize\tt1\tt2\tt3\tt4\tt5"
for CHUNKSIZE in 1 `seq 4 4 30` `seq 32 32 256`; do
    echo -n "$CHUNKSIZE"
    for rep in `seq 5`; do
        EXEC_TIME="$( OMP_SCHEDULE="$SCHEDULE,$CHUNKSIZE" $PROG $YSIZE 2>&1 | sed 's/Elapsed time //' )"
        echo -e -n "\t${EXEC_TIME}"
    done
    echo
done

# Dump the CPU characteristics
lscpu | grep -v -i Vulnerability | sed "s/^/# /"
