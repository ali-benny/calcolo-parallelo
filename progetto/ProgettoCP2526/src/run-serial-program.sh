#!/bin/bash

#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --time=0-00:05:00
#SBATCH --output slurm-%j.out
#SBATCH --partition=rtx2080

gcc -std=c99 -Wall -Wpedantic correlogram.c -o correlogramSerial -lm
./correlogramSerial data1M_noisy.txt ../results/serial_out1M_${1:-2048}.txt ${1:-2048}
\rm -f correlogramSerial

