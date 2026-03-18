#!/bin/bash

# This script test the performance of P/E-cores on modern CPUs. It
# launches `demo-strong-scaling.sh` with various combinations of the
# `OMP_SCHEDULE` and `OMP_PLACES` variables, and produces several
# output files for subsequent analysis.
#
# ----------------------------------------------------------------------------
#
# NOTE: This program assumes that there are 8+8 P-cores and 8 E-cores;
# furthermore, it assumes that P-cores are hyperthreaded and numbered
# as 0..15 (where 0/1, 2/3, ... are on the same physical core), and
# E-cores are numbered as 16..23.  If you have a different CPU with a
# different number of cores and/or different core mapping, you must
# modify this script accordingly.

# First version 2025-10-03 Moreno Marzolla <https://www.moreno.marzolla.name/>
# Last modified on 2025-10-14

# the full path of the executable
EXE=./demo-strong-scaling.sh
# the basename of the log files
BASE_NAME=test-pcores

OMP_SCHEDULE=static ${EXE} | tee ${BASE_NAME}-static.out
OMP_SCHEDULE=static OMP_PLACES="0:8:2,16:8:1,1:8:2" ${EXE} | tee ${BASE_NAME}-static-8P-8E-8P.out
OMP_SCHEDULE=static OMP_PLACES="0:8:2,1:8:2,16:8:1" ${EXE} | tee ${BASE_NAME}-static-8P-8P-8E.out
OMP_SCHEDULE=dynamic ${EXE} | tee ${BASE_NAME}-dynamic.out

