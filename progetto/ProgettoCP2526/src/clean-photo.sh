#!/bin/bash

for file in ../results/omp/"${1}"{4,8,16,32,64,80}[1-9].png; do
    [ -e "$file" ] && rm -f "$file"
done