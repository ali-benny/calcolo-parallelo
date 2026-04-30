#!/bin/bash

# This script executes the parallel `omp-matmul` program with an
# increasing number of threads p, from 1 up to the number of logical
# cores (or up to the value of the environment variable MAX_CORES, if
# defined). For each run, we use the same input size so that the
# execution times can be used to compute the speedup and the strong
# scaling efficiency. Each run is repeated `NREPS` times; the script
# prints all individual execution times on standard output.
#
# Usage:
#
# ./demo-strong-scaling.sh [-n problem_size] [-P max_cores] [-r num_replications]
#
#-----------------------------------------------------------------------
#
# NOTE: the problem size `PROB_SIZE` is the number of rows (or
# columns) of the input matrices. You may want to change the value
# according to the performance of the CPU under test. Ideally, the
# problem size should be large enough to get a reasonable execution
# time (at least a few seconds, ideally 10s or more) on all tests.

# Last updated on 2025-10-14
# Moreno Marzolla <https://www.moreno.marzolla.name/>

## Default values
PROG=./omp-matmul       # name of the executable
PROB_SIZE=2048          # problem size; you may want to change this
MAX_CORES=`cat /proc/cpuinfo | grep processor | wc -l` # number of (logical) cores: greppo tutte le righe che contengono "processor" e conta quante sono === quanti core ha il sistema
OMP_SCHEDULE=${OMP_SCHEDULE:-static} # use static loop scheduling by default
NREPS=5                 # number of replications.

if [ ! -f "$PROG" ]; then
    echo
    echo "$PROG not found"
    echo
    exit 1
fi

# parse command line
while [[ $# -gt 0 ]]; do
    case "$1" in
        -n) # problem size
            PROB_SIZE="$2"
            shift 2
            ;;
        -P) # max cores
            MAX_CORES="$2"
            shift 2
            ;;
        -r) # number of replications
            NREPS="$2"
            shift 2
            ;;
        *) echo "Unknown option $1"
           echo "Usage: $0 [-n problem_size] [-P max_cores] [-r num_replications]"
           exit 1
           ;;
    esac
done

# print header === data provenance
echo "# Demo strong scaling"
echo "# Test date: `date`"
echo "# host `uname -a`"
echo "# `gcc --version | head -1`"
echo "# Executable: $PROG"
echo "# matrix size: $PROB_SIZE"
echo "# max cores: $MAX_CORES"
echo "# n. of replications: $NREPS"
echo "# OMP_SCHEDULE=$OMP_SCHEDULE"
echo "# OMP_PLACES=$OMP_PLACES"
echo "# OMP_PROC_BIND=$OMP_PROC_BIND"
echo -n "# p"
for rep in `seq $NREPS`; do
    echo -e -n "\tt${rep}"
done
echo

# run tests
for p in `seq $MAX_CORES`; do   //: iterate over the number of threads, from 1 to MAX_CORES
    echo -n -e "$p"
    for rep in `seq $NREPS`; do  //: for each number of threads, repeat the test NREPS times
        EXEC_TIME="$( OMP_NUM_THREADS=$p "$PROG" $PROB_SIZE | grep "Execution time" | sed 's/Execution time //' )"  //: execute the program with OMP_NUM_THREADS set to p, and extract the execution time from the output
        echo -n -e "\t${EXEC_TIME}"
    done
    echo
done
# Dump the CPU characteristics
lscpu | grep -v -i Vulnerability | sed "s/^/# /"
