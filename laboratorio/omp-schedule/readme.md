# Simulate the "schedule()" clause

## [Moreno Marzolla](https://www.unibo.it/sitoweb/moreno.marzolla)

## Last updated: 2025-10-21

OpenMP allows the use of the `schedule(static)` and
`schedule(dynamic)` clauses to choose how to assign loop iterations to
OpenMP threads. The purpose of this exercise is to simulate these
clauses using the `omp parallel` construct only.

The file [omp-schedule.c](omp-schedule.c) contains a serial program
that creates two arrays `vin[]` and `vout[]` of length $n$ such that
`vout[i] = Fib(vin[i])` for each $i$, where `Fib(k)` the _k_-th number
of the Fibonacci sequence. `Fib(k)` is intentionally computed using
the inefficient recursive algorithm, so that the computation time
varies widely depending on $k$.

There are two functions, `do_static()` and `do_dynamic()` that perform
the computation above.

1. Modify `do_static()` to distribute the loop iterations as would be
   done by the `schedule(static, chunk_size)` clause using the `omp
parallel` directive (not `omp for`).

2. Modify `do_dynamic()` to distribute the loop iterations according
   to the _master-worker_ paradigm, as would be done by the
   `schedule(dynamic, chunk_size)` clause. Again, use the `omp
parallel` directive (not `omp for`).

See the source code for suggestions, referring to Figure 1, dove nell'immagine i quadratini sono $\times$.

![Figure 1: Static scheduling.](https://www.moreno.marzolla.name/teaching/CP/handouts/omp-schedule.svg)

START: indica l'inizio del ciclo,

END: indica la fine del ciclo,

CHUNK_SIZE: è la dimensione del chunk,

THREADS: è il numero di thread.

STRIDE: usate in situazioni con blocchi della stessa dimensione, spaziato; ogni thread deve elaborare blocchi il cui inizio è separato da STRIDE iterazioni; = P $\times$ CHUNK_SIZE.

To compile:

        gcc -std=c99 -Wall -Wpedantic -fopenmp omp-schedule.c -o omp-schedule

To execute:

        ./omp-schedule [n]

Example:

        OMP_NUM_THREADS=2 ./omp-schedule

## Files

- [omp-schedule.c](omp-schedule.c)
