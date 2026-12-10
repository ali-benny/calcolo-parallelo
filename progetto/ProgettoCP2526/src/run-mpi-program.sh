#!/bin/bash

#SBATCH -n 4
#SBATCH --time=0-00:05:00
#SBATCH --output slurm-%j.out
#SBATCH --partition=rtx2080

# export SLURM_NTASKS=$1

export OMPI_MCA_btl='^tcp'

echo -n "-- Compiling ${2} -- "
mpicc correlogram-MPI.c -o correlogramOut

# echo "== Running MPI program with $SLURM_NTASKS tasks =="
srun --mpi=pmix ./correlogramOut data1M_noisy.txt out1M.txt 2048

# echo "== End of Job =="
