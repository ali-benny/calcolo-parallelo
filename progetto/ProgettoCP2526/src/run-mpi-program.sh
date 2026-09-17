#!/bin/bash

#SBATCH -n 4
#SBATCH --time=0-00:05:00
#SBATCH --output slurm-%j.out
#SBATCH --partition=rtx2080

export SLURM_NTASKS=$1

echo -n "-- Compiling ${3} -- "
mpicc $2.c -o correlogramOut

# echo "== Running MPI program with $SLURM_NTASKS tasks =="
srun --mpi=pmix ./correlogramOut

# echo "== End of Job =="
