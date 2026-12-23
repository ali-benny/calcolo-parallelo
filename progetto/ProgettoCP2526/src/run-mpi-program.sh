#!/bin/bash

#SBATCH -n 4
#SBATCH --time=0-00:05:00
#SBATCH --output slurm-%j.out
#SBATCH --error slurm-%j.err
#SBATCH --partition=rtx2080
#SBATCH --exclusive

echo -n "-- Compiling ${2} -- "
mpicc mpi-correlogram.c -o correlogramOut

# echo "== Running MPI program with $SLURM_NTASKS tasks =="
MAX_SHIFTS=${3:-2048}
srun --mpi=pmix ./correlogramOut data1M_noisy.txt out1M.txt "$MAX_SHIFTS"

# echo "== End of Job =="
