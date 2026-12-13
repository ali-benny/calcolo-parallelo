/****************************************************************************
 *
 * correlogram.c - Compute the correlogram of a time series
 *
 * Copyright (C) 2026 Moreno Marzolla
 * Copyright (C) 2026 Alice Benatti
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 *
 * --------------------------------------------------------------------------
 *
 * Compile with:
 *
 * gcc -std=c99 -Wall -Wpedantic correlogram.c -o correlogram
 *
 * Execute with:
 *
 * ./correlogram input [output [maxshifts]]
 *
 ****************************************************************************/
#if _XOPEN_SOURCE < 600
#define _XOPEN_SOURCE 600
#endif

#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <assert.h>
#include <mpi.h>
#include "lib/hpc.h"

float *signal = NULL;   /* (array of `nvalues` elements). */
int nvalues = 0;
float *coef = NULL;     /* (array of `maxfhits` elements); `coef[j]`
                           is the lag-h autocorrelation
                           coefficient. */
int maxshifts = 2048;
int rank, size;         /* MPI rank and size */

/**
 * Read signal data from file `f`.
 */
void read_signal(FILE *f)
{
    float tmp;
    int nread;

    // assert(f != NULL);
    if (f == NULL)
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);

    /* Count the number of records. */
    nvalues = 0;
    while (fscanf(f, "%f", &tmp) == 1) {
        nvalues++;
    }
    rewind(f);
    signal = (float*)malloc(nvalues * sizeof(*signal));
    // assert(signal != NULL);
    if (signal == NULL)
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);

    for (int i=0; i < nvalues; i++) {
        nread = fscanf(f, "%f", &signal[i]);
        // assert(nread == 1);
        if (nread != 1)
            MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    }
}

/**
 * Compute the lag-s autocorrelation.
 */
void autocorrelate( void )
{
    if (rank == 0){
        coef = (float*)malloc(maxshifts * sizeof(*coef));
        // assert(coef != NULL);
        if (coef == NULL)
            MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    }

    /* Compute the mean. */
    float mean = 0.0f;
    for (int i=0; i<nvalues; i++) {
        mean += signal[i];
    }
    mean /= nvalues;

    /* Center the signal and compute the variance. */
    float var = 0.0f;
    for (int i=0; i<nvalues; i++) {
        signal[i] -= mean;
        var += signal[i] * signal[i];
    }
    var /= nvalues;

    /* Compute the lag-h autocorrelation. */
    int *recvcounts = (int*)malloc(size * sizeof(int));
    if (recvcounts == NULL)
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    int *displs = (int*)malloc(size * sizeof(int));
    if (displs == NULL)
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);

    for (int k = 0; k < size; k++) {
        recvcounts[k] = maxshifts / size;
        recvcounts[k] += k < maxshifts % size ? 1 : 0; // distribute the remainder
        displs[k] = (k == 0) ? 0 : displs[k-1] + recvcounts[k-1];
    }
    int local_shifts = recvcounts[rank];
    int h_start = displs[rank];
    float *local_coef = (float*)malloc(local_shifts * sizeof(float));  /* partial coef with results for a rank [0, local_shifts) */
    if (local_coef == NULL && local_shifts > 0)     // malloc(0) can return NULL, but we don't want to abort in that case
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    // for (int h=0; h<maxshifts; h++) {
    double t0 = hpc_gettime();
        for (int j = 0; j < local_shifts; j++) {
        const int h = h_start + j;
        const int limit = nvalues - h;
        float ac = 0.0f;
        for (int i=0; i < limit; i++)
            ac += signal[i] * signal[i + h];
        for (int i=limit; i < nvalues; i++)
            ac += signal[i] * signal[i + h - nvalues];
        local_coef[j] = (ac / nvalues) / var;
    }
    // fprintf(stderr, "rank %d: calcolo %.3f s\n", rank, hpc_gettime() - t0);
char host[MPI_MAX_PROCESSOR_NAME];
int len;
MPI_Get_processor_name(host, &len);
fprintf(stderr, "rank %d su %s: calcolo %.3f s\n", rank, host, hpc_gettime() - t0);

    // int MPI_Gatherv(const void *sendbuf, int sendcount, MPI_Datatype sendtype,
    //             void *recvbuf, const int recvcounts[], const int displs[],
    //             MPI_Datatype recvtype, int root, MPI_Comm comm);
    MPI_Gatherv(local_coef, local_shifts, MPI_FLOAT, coef, recvcounts, displs, MPI_FLOAT, 0, MPI_COMM_WORLD);

    free(local_coef);
    free(recvcounts);
    free(displs);
}

/**
 * Store the lag-h autocorrelation coefficients into file `f`.
 */
void store( FILE* f )
{
    for (int h=0; h<maxshifts; h++) {
        fprintf(f, "%f\n", coef[h]);
    }
}

int main( int argc, char *argv[] )
{
    FILE *inputf;
    FILE *outputf;
    const char* outputf_name = "out";
    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &size);

    if (argc < 2 || argc > 4) {
        fprintf(stderr, "Usage: %s input_file [output_file [max_shifts]]\n", argv[0]);
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    }

    if (argc > 2) {
        outputf_name = argv[2];
    }

    if (argc > 3) {
        maxshifts = atoi(argv[3]);
        if (maxshifts <= 0) {
            fprintf(stderr, "FATAL: max_shifts must be a positive integer\n");
            MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
        }
    }

    if(rank == 0) {
        if ((inputf = fopen(argv[1], "r")) == NULL) {
            fprintf(stderr, "FATAL: can not open \"%s\"\n", argv[1]);
            MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
        }

        if ((outputf = fopen(outputf_name, "w")) == NULL) {
            fprintf(stderr, "FATAL: can not create \"%s\"", outputf_name);
            MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
        }
        read_signal(inputf);
    }

    MPI_Bcast(&nvalues, 1, MPI_INT, 0, MPI_COMM_WORLD);

    if (maxshifts <= 0 || maxshifts > nvalues) {
        fprintf(stderr, "FATAL: max_shifts must be a positive integer\n");
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    }

    if(rank != 0) {
        signal = (float*)malloc(nvalues * sizeof(*signal));
        if (signal == NULL)
            MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    }

    MPI_Bcast(signal, nvalues, MPI_FLOAT, 0, MPI_COMM_WORLD);
    
    double tstart, elapsed; 
    MPI_Barrier(MPI_COMM_WORLD);
    tstart = hpc_gettime();

    autocorrelate();
    double local_elapsed = hpc_gettime() - tstart;
    MPI_Reduce(&local_elapsed, &elapsed, 1, MPI_DOUBLE, MPI_MAX, 0, MPI_COMM_WORLD);

    if (rank == 0) {
        printf("Execution time %.3f\n", elapsed);
        printf("Processes %d\n", size);
        store(outputf);
        fclose(inputf);
        fclose(outputf);
        free(coef);
    }
    free(signal);
    
    MPI_Finalize();
        
    return EXIT_SUCCESS;
}
