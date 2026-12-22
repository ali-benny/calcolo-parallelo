#!/bin/bash
set -euo pipefail

M1=2048   # cambia in 1024 se vuoi dimezzare i tempi

echo "=== Inizio weak scaling (M1=${M1}): $(date) ==="

# OpenMP (v5): P in {1, 2, 4}
for P in 1 2 4; do
    M=$((P * M1))
    echo "--- [$(date +%H:%M:%S)] OMP P=${P} M=${M} ---"
    ./test-weak.sh omp "$P" --shifts "$M"
done

# MPI (ottimizzato): P in {1, 2, 4, 8}
for P in 1 2 4 8; do
    M=$((P * M1))
    NODES=1
    if [ "$P" -eq 8 ]; then
        NODES=2
    fi
    echo "--- [$(date +%H:%M:%S)] MPI P=${P} NODES=${NODES} M=${M} ---"
    ./test-weak.sh mpi "$P" --shifts "$M" --nodes "$NODES"
done

echo "=== Fine weak scaling: $(date) ==="
