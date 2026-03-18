#!/bin/bash
# run-mpi-program.sh

#SBATCH -n 4
#SBATCH --time=0-00:05:00
#SBATCH --output slurm-%j.out
#SBATCH --partition=rtx2080

echo "=== Compiling ==="
mpicc mpi-program.c -o mpi-program

echo "== Running MPI program with $SLURM_NTASKS tasks =="
srun --mpi=pmix ./mpi-program

echo "== End of Job =="
