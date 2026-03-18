#!/bin/bash

# This script executes the parallel `omp-matmul` program with an
# increasing number of threads p, from 1 up to the number of logical
# cores (or up to the value of the environment variable MAX_CORES, if
# defined). For each value of p, the program sets the input size so
# that the amount of work executed by each OpenMP thread is kept
# constant. For the `omp-matmul` program, this means that the input
# size (i.e., the side of the input matrix) is N0 \times (p^(1/3))
# were N0 is a user-defined constant and represents the input size
# when p=1.
#
# Usage:
#
# ./demo-weak-scaling.sh [-n problem_size] [-P max_cores] [-r num_replications]
#
#-----------------------------------------------------------------------
#
# NOTE: the computation of the problem size above is valid ONLY FOR
# THIS IMPLEMENTATION OF THE MATMUL PROGRAM; if you want to test a
# different program, YOU NEED TO USE THE APPROPRIATE FORMULA FOR
# COMPUTING THE PROBLEM SIZE, that depende on the computational
# complexity of the program under test.

# Last updated 2025-10-14
# Moreno Marzolla <https://www.moreno.marzolla.name/>

## Default values
PROG=./omp-matmul       # name of the executable
N0=2048                 # base problem size; you may want to change this
MAX_CORES=`cat /proc/cpuinfo | grep processor | wc -l` # number of (logical) core
OMP_SCHEDULE=${OMP_SCHEDULE:-static} # use static loop scheduling by default
NREPS=5                 # number of replications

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
            N0="$2"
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
           echo "Usage: $0 [-n base_problem_size] [-P max_cores] [-r nreps]"
           exit 1
           ;;
    esac
done

# print header
echo "# Demo weak scaling"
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
for p in `seq $MAX_CORES`; do
    echo -n -e "$p"
    # the `bc` program does not provide a built-in function for the
    # cube root. Therefore, we use the identity:
    #
    # x^(1/3) = e(l(x)/3)
    #
    # where l(x) is the natural (base "e") logarithm of x, and e(x) is
    # "e" raised to the x-th power (e^x).
    #
    # The input size with p processors becomes:
    #
    # N0 * e(l(p)/3)
    PROB_SIZE=`echo "$N0 * e(l($p)/3)" | bc -l -q`
    for rep in `seq $NREPS`; do
        EXEC_TIME="$( OMP_NUM_THREADS=$p "$PROG" $PROB_SIZE | grep "Execution time" | sed 's/Execution time //' )"
        echo -n -e "\t${EXEC_TIME}"
    done
    echo
done
# Dump the CPU characteristics
lscpu | grep -v -i Vulnerability | sed "s/^/# /"

