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

int get_count(int r, int s, int max_s) {
    return (max_s / s) + (r < (max_s % s) ? 1 : 0);
}

int get_displ(int r, int s, int max_s) {
    int d = 0;
    for (int k = 0; k < r; k++) {
        d += get_count(k, s, max_s);
    }
    return d;
}

/**
 * Compute the lag-s autocorrelation.
 */
void autocorrelate( void )
{
    /* Compute the mean. */
    float mean = 0.0f;
    for (int i=0; i<nvalues; i++) {
        mean += signal[i];
    }
    mean /= nvalues;

    /* Compute the variance. */
    float var = 0.0f;
    for (int i=0; i<nvalues; i++) {
        var += (signal[i] - mean)*(signal[i] - mean) / nvalues;
    }

    /* Compute the lag-h autocorrelation. */
    int local_shifts = get_count(rank, size, maxshifts);
    int h_start = get_displ(rank, size, maxshifts);
    int h_end = h_start + local_shifts;
    int *recvcounts, *displs;

    if (rank == 0) {
        coef = (float*)malloc(maxshifts * sizeof(*coef));
        recvcounts = (int*)malloc(size * sizeof(int));
        displs = (int*)malloc(size * sizeof(int));
        for (int k = 0; k < size; k++) {
            recvcounts[k] = get_count(k, size, maxshifts);
            displs[k] = get_displ(k, size, maxshifts);
        }
    } else {
        coef = (float*)malloc(local_shifts * sizeof(*coef));
    }
    // assert(coef != NULL);
    if (coef == NULL)
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);


    // for (int h=0; h<maxshifts; h++) {
    for (int h = h_start; h < h_end; h++) { 
        float ac = 0.0f; /* autocovariance */
        for (int i=0; i < nvalues; i++) {
            int idx = i + h;
            if (idx >= nvalues) idx -= nvalues;
            ac += (signal[i] - mean)*(signal[idx] - mean) / nvalues;
            // ac += (signal[i] - mean)*(signal[(i+h)%nvalues] - mean) / nvalues;  // todo: meglio togliere la % è molto costosa
        }
        coef[h] = ac / var;
    }

    // for (int k = 0; k < size; k++) {
    //     int k_start = k * local_shifts;
    //     int k_end = (k == size - 1) ? maxshifts : k_start + local_shifts;
    //     recvcounts[k] = k_end - k_start;
    //     displs[k] = k_start;
    // }
    int my_count = h_end - h_start;
    if (rank == 0) {
        MPI_Gatherv(MPI_IN_PLACE, 0, MPI_DATATYPE_NULL, coef, recvcounts, displs, MPI_FLOAT, 0, MPI_COMM_WORLD);
    } else {
        MPI_Gatherv(coef, my_count, MPI_FLOAT, NULL, NULL, NULL, MPI_DATATYPE_NULL, 0, MPI_COMM_WORLD);
    }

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
        // return EXIT_FAILURE; // todo: mettere MPI_Abort è meglio non si sa mai
        MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    }

    if (argc > 2) {
        outputf_name = argv[2];
    }

    if (argc > 3) {
        maxshifts = atoi(argv[3]);
    }

    if(rank == 0) {
        if ((inputf = fopen(argv[1], "r")) == NULL) {
            fprintf(stderr, "FATAL: can not open \"%s\"\n", argv[1]);
            // return EXIT_FAILURE; // todo: mettere MPI_Abort è meglio non si sa mai
            MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
        }

        if ((outputf = fopen(outputf_name, "w")) == NULL) {
            fprintf(stderr, "FATAL: can not create \"%s\"", outputf_name);
            // return EXIT_FAILURE; // todo: mettere MPI_Abort è meglio non si sa mai
            MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
        }
        read_signal(inputf);
    }
    MPI_Bcast(&nvalues, 1, MPI_INT, 0, MPI_COMM_WORLD);

    if(rank != 0) {
        signal = (float*)malloc(nvalues * sizeof(*signal));
        if (signal == NULL)
            MPI_Abort(MPI_COMM_WORLD, EXIT_FAILURE);
    }
    MPI_Bcast(signal, nvalues, MPI_FLOAT, 0, MPI_COMM_WORLD);

    
    double tstart, elapsed; 
    if (rank == 0) tstart = hpc_gettime();
    autocorrelate();
    if (rank == 0) {
        elapsed = hpc_gettime() - tstart;
        printf("Execution time %.3f\n", elapsed);
        store(outputf);
        fclose(inputf);
        fclose(outputf);
    }
    free(signal);
    free(coef);
    
    MPI_Finalize();
        
    return EXIT_SUCCESS;
}
