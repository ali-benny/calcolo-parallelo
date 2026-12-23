#!/bin/bash
set -euo pipefail

M1=2048   # tieni allineato a run-all-weak.sh

echo "=== Inizio generazione riferimenti seriali (M1=${M1}): $(date) ==="

for P in 1 2 4 8; do
    M=$((P * M1))
    echo "--- [$(date +%H:%M:%S)] Serial M=${M} ---"
    sbatch --wait run-serial-program.sh "$M"
done

echo "=== Fine generazione riferimenti seriali: $(date) ==="
