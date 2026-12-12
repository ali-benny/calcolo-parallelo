#!/bin/bash

# echo "-- Generating input data --"
gcc -std=c99 -Wall -Wpedantic gen.c -o gen -lm
./gen 2 1000000 data1M