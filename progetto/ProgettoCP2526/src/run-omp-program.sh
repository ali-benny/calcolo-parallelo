#!/bin/bash

## run-omp-program.sh
##
## This script can be used to submit an OpenMP program to the DISI HPC
## cluster using the Slurm job scheduler.
##
## To submit a job:
##      sbatch run-omp-program.sh
##
## To submit a job specifying the number of threads
## (bypassws the default value specified by --cpus-per-task)
##
##      sbatch -c 2 run-omp-program.sh
##
## To check the queue:
##      squeue
##
## To cancel a job:
##      scancel <jobid>
##
## Last modified in 2026-09-14 by Alice Benatti

#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task 4	##: può essere cambiato in base a quante cpu
#SBATCH --time=0-00:05:00
#SBATCH --output slurm-%j.out
#SBATCH --partition=rtx2080

export OMP_NUM_THREADS=$1

echo -n "-- Compiling ${2} -- "
gcc -std=c99 -Wall -Wpedantic -fopenmp correlogram-OMP.c -o correlogramOut
gcc -std=c99 -Wall -Wpedantic gen.c -o gen -lm

# echo "-- Generating input data --"
./gen 2 1000000 data1M

# echo "-- Running OpenMP program with $OMP_NUM_THREADS threads --"
./correlogramOut data1M_noisy.txt out1M.txt 2048

# echo "-- End of Job --"
