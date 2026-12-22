/****************************************************************************
 *
 * correlogram.c - Compute the correlogram of a time series
 *
 * Copyright (C) 2026 Moreno Marzolla
 * Copyright (C) 2026 Alice Benatti, matr. 0001241469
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
#include "lib/hpc.h"

float *signal = NULL;   /* (array of `nvalues` elements). */
int nvalues = 0;
float *coef = NULL;     /* (array of `maxfhits` elements); `coef[j]`
                           is the lag-h autocorrelation
                           coefficient. */
int maxshifts = 2048;

/**
 * Read signal data from file `f`.
 */
void read_signal(FILE *f)
{
    float tmp;
    int nread;

    assert(f != NULL);

    /* Count the number of records. */
    nvalues = 0;
    while (fscanf(f, "%f", &tmp) == 1) {
        nvalues++;
    }
    rewind(f);
    signal = (float*)malloc(nvalues * sizeof(*signal));
    assert(signal != NULL);

    for (int i=0; i < nvalues; i++) {
        nread = fscanf(f, "%f", &signal[i]);
        assert(nread == 1);
    }
}

/**
 * Compute the lag-s autocorrelation.
 */
void autocorrelate( void )
{
    coef = (float*)malloc(maxshifts * sizeof(*coef));
    assert(coef != NULL);

    /* Compute the mean. */
    float mean = 0.0f;
#pragma omp parallel for reduction(+:mean)
    for (int i=0; i<nvalues; i++) {
        mean += signal[i];
    }
    mean /= nvalues;

    /* Compute the variance for v1-v4 */
//     float var = 0.0f;
// #pragma omp parallel for reduction(+:var)
//     for (int i=0; i<nvalues; i++) {
//         var += (signal[i] - mean)*(signal[i] - mean) / nvalues;
//     }

    /* Compute the lag-h autocorrelation. */

    // -- v1 --
//     float ac;
// #pragma omp parallel shared(ac, signal, mean, var, coef, nvalues, maxshifts)
//     for (int h=0; h<maxshifts; h++) {
// #pragma omp single
// {
//         ac = 0.0f; /* autocovariance */
// }
// #pragma omp for reduction(+:ac)
//         for (int i=0; i < nvalues; i++) {
//             ac += (signal[i] - mean)*(signal[(i+h)%nvalues] - mean) / nvalues;
//         }
// #pragma omp single
// {
//         coef[h] = ac / var;
// }
//     }

    // -- v2 --
// #pragma omp parallel for schedule(static)
//     for (int h = 0; h < maxshifts; h++) {
//         float ac = 0.0f;
//         for (int i = 0; i < nvalues; i++) {
//             int idx = i + h;
//             if (idx >= nvalues) idx -= nvalues;
//             ac += (signal[i] - mean) * (signal[idx] - mean);
//         }
//         coef[h] = (ac / nvalues) / var;
//     }

// -- v3 --
//     float ac;
// #pragma omp parallel shared(ac, signal, mean, var, coef, nvalues, maxshifts)
//     for (int h=0; h < maxshifts; h++) {
// #pragma omp single
// {
//         ac = 0.0f; /* autocovariance */
// }
// #pragma omp for reduction(+:ac)
//         for (int i=0; i < nvalues; i++) {
//             int ih = i + h;
//             if (ih >= nvalues) ih -= nvalues;
//             ac += (signal[i] - mean)*(signal[ih] - mean);
//         }
// #pragma omp single
// {
//         coef[h] = (ac / nvalues) / var;
// }
//     }

// -- v4 --
// float *centered = (float*)malloc(nvalues * sizeof(*centered));
//     assert(centered != NULL);
//     float var = 0.0f;
// #pragma omp parallel for reduction(+:var)
//     for (int i = 0; i < nvalues; i++) {
//         float diff = signal[i] - mean;
//         centered[i] = diff;
//         var += diff * diff;
//     }
//     /* Normalizzazione della varianza sul totale */
//     var /= nvalues;
// #pragma omp parallel for schedule(static)
//     for (int h = 0; h < maxshifts; h++) {
//         float ac = 0.0f;
//         int limit = nvalues - h;
//         for (int i = 0; i < limit; i++) {
//             ac += centered[i] * centered[i + h];
//         }

//         for (int i = limit; i < nvalues; i++) {
//             ac += centered[i] * centered[i + h - nvalues];
//         }

//         coef[h] = (ac / nvalues) / var;
//     }
//     free(centered);

    // -- v5 --
    float var = 0.0f;
#pragma omp parallel for reduction(+:var)
    for (int i = 0; i < nvalues; i++) {
        signal[i] -= mean;               /* Modifica in-place del segnale */
        var += signal[i] * signal[i];
    }
    var /= nvalues;

#pragma omp parallel for schedule(static)
    for (int h = 0; h < maxshifts; h++) {
        float ac = 0.0f;
        int limit = nvalues - h;

        /* Primo ciclo: indici da i+h non superano nvalues */
        for (int i = 0; i < limit; i++) {
            ac += signal[i] * signal[i + h];
        }

        /* Secondo ciclo: gestisce il wrap-around circolare (da i+h-nvalues) */
        for (int i = limit; i < nvalues; i++) {
            ac += signal[i] * signal[i + h - nvalues];
        }

        coef[h] = (ac / nvalues) / var;
    }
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

    if (argc < 2 || argc > 4) {
        fprintf(stderr, "Usage: %s input_file [output_file [max_shifts]]\n", argv[0]);
        return EXIT_FAILURE;
    }

    if (argc > 2) {
        outputf_name = argv[2];
    }

    if (argc > 3) {
        maxshifts = atoi(argv[3]);
    }

    if ((inputf = fopen(argv[1], "r")) == NULL) {
        fprintf(stderr, "FATAL: can not open \"%s\"\n", argv[1]);
        return EXIT_FAILURE;
    }

    if ((outputf = fopen(outputf_name, "w")) == NULL) {
        fprintf(stderr, "FATAL: can not create \"%s\"", outputf_name);
        return EXIT_FAILURE;
    }

    read_signal(inputf);
    
    if (maxshifts <= 0 || maxshifts > nvalues) {
        fprintf(stderr, "FATAL: max_shifts must be between 1 and %d\n", nvalues);
        free(signal);
        fclose(inputf);
        fclose(outputf);
        return EXIT_FAILURE;
    }
    
    const double tstart = omp_get_wtime();
    autocorrelate();
    const double elapsed = omp_get_wtime() - tstart;
    store(outputf);

    fclose(inputf);
    fclose(outputf);
    printf("Execution time %.3f\n", elapsed);
    free(signal);
    free(coef);
    return EXIT_SUCCESS;
}
