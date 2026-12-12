/****************************************************************************
 *
 * cuda-letters.cu - Character counts
 *
 * Copyright (C) 2018--2026 Moreno Marzolla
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
 ****************************************************************************/

/***
% Character counts
% [Moreno Marzolla](https://www.unibo.it/sitoweb/moreno.marzolla)
% Last updated: 2026-04-29

![By Willi Heidelbach, CC BY 2.5, <https://commons.wikimedia.org/w/index.php?curid=1181525>](letters.jpg)

The file [cuda-letters.cu](cuda-letters.cu) contains a serial program
that computes the number of occurrences of each lowercase letter in an
ASCII file read from standard input. The program is case-insensitive,
meaning that uppercase characters are treated as if they were
lowercase; non-letter characters are ignored. We provide some
substantial ASCII documents to experiment with, that have been made
available by the [Project Gutenberg](https://www.gutenberg.org/);
despite the fact that these documents have been written by different
authors, the frequencies of characters are quite similar. Indeed, it
is well known that the relative frequencies of characters are
language-dependent and more or less author-independent. You may
experiment with other free books in other languages that are available
on [Project Gutenberg Web site](https://www.gutenberg.org/).

In this exercise you are required to transform the program to make use
of CUDA parallelism.

Compile with:

        nvcc cuda-letters.cu -o cuda-letters

Run with:

        ./cuda-letters < the-war-of-the-worlds.txt

## Suggestions

Map each CUDA thread to a character of the input text. The use of CUDA
atomic operations (see below) simplifies the implementation and
reduces memory contention.

Each thread block defines a local histogram of size 26 in shared
memory; each thread will analyze one character, transform it to
lowercase and atomically increment the shared histogram. When all
threads in a block are done, they accumulate the values of the shared
histogram to a global histogram in device memory.

Use `atomicAdd(T *address, T val)` to atomically add `val` to the
content of the memory location `address`; the function will execute

```C
*address += val;
```

atomically, The `atomicAdd()` function supports most CUDA datatypes
`T`, including `int`; it works correctly for addresses in shared as
well as global memory, and guarantees atomicity among threads of the
same or different blocks. See [the
documentation](https://docs.nvidia.com/cuda/cuda-programming-guide/05-appendices/cpp-language-extensions.html#atomicadd).

## Files

* [cuda-letters.cu](cuda-letters.cu) [hpc.h](hpc.h)
* [War and Peace](war-and-peace.txt) by L. Tolstoy
* [The Hound of the Baskervilles](the-hound-of-the-baskervilles.txt) by A. C. Doyle
* [The War of the Worlds](the-war-of-the-worlds.txt) by H. G. Wells

***/

#include "../../ParComp2526/hpc.h"

#include <stdio.h>
#include <stdlib.h>
#include <ctype.h>
#include <string.h>
#include <assert.h>

#define ALPHA_SIZE 26

__device__ int d_hist[ALPHA_SIZE]; /* histogram in device memory */

__global__ void hist_kernel(const char *text, int len)
{
    const int i = threadIdx.x + blockIdx.x * blockDim.x;
    __shared__ int local_hist[ALPHA_SIZE]; /* local histogram in shared memory */

    // initialize local histogram
    if (threadIdx.x < ALPHA_SIZE) { // i primi 26 thread di ogni blocco inizializzano a 0 i contatori del loro istogramma locale
        local_hist[threadIdx.x] = 0;
    }

    __syncthreads(); //: tutti i thread del blocco devono aver inizializzato il loro istogramma locale prima di poterlo usare

    if (i < len) {
    // for (int i=0; i < len; i++) {
        char c = text[i];
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) { // devo usare '' e non "" per i codice ascii e non stringhe
            if (c >= 'A' && c <= 'Z')
                c = (c - 'A') + 'a';    //: c è il codice ascii di una lettera maiuscola, lo trasformo in minuscolo
            
            // d_hist[ c - 'a' ]++; //! non posso farlo -> genererebbe race condition
            atomicAdd(&local_hist[c - 'a'], 1); //: incremento in modo atomico il contatore del carattere c | 1 è il valore da aggiungere al contatore, in questo caso 1
        }
    }
    __syncthreads();

    // facendo così idealmente, il guadagno è che viene diviso per il numero di blocchi il numero di operazioni atomiche su memoria globale, che sono più costose rispetto a quelle su memoria condivisa
    if (threadIdx.x < ALPHA_SIZE) { // i primi 26 thread di ogni blocco accumulano i valori del loro istogramma locale in quello globale
        atomicAdd(&d_hist[threadIdx.x], local_hist[threadIdx.x]);
    }
}

/**
 * Count occurrences of letters 'a'..'z' in `text`; uppercase
 * characters are transformed to lowercase, and all other symbols are
 * ignored. `text` must be zero-terminated. `hist` will be filled with
 * the computed counts. Returns the total number of letters found.
 */
int make_hist( const char *text, int hist[ALPHA_SIZE] )
{
    char *d_text; /* text in device memory */

    const size_t len = strlen(text);
    int nlet = 0; /* total number of alphabetic characters processed */
    /* [TODO] Parallelize this function */

    /* Reset the histogram */
    for (int j=0; j<ALPHA_SIZE; j++) {
        hist[j] = 0;
    }

    cudaMalloc((void **)&d_text, len+1);
    cudaMemcpy(d_text, text, len+1, cudaMemcpyHostToDevice);
    cudaMemcpyToSymbol(d_hist, hist, ALPHA_SIZE*sizeof(int));

    /* Count occurrences. Note: you can not use `isalpha()` and
       `tolower()` inside a kernel; you can substitute

       isalpha(c) with ((c >= 'a' && c <= 'z') || (c => 'A' && c <= 'Z'))

       and

       tolower(c) with (if (c >= 'A' && c <= 'Z') { c = (c - 'A') + 'a'; }

    */
    // for (int i=0; i < len; i++) {
    //     const char c = text[i];
    //     if (isalpha(c)) {
    //         nlet++;
    //         hist[ tolower(c) - 'a' ]++;
    //     }
    // }

    hist_kernel<<<(len + 1024 - 1)/1024, 1024>>>(d_text, len); cudaCheckError();

    cudaMemcpyFromSymbol(hist, d_hist, ALPHA_SIZE*sizeof(int));
    for (int i = 0; i < ALPHA_SIZE; i++) {
        nlet += hist[i];
    }
    cudaFree(d_text);

    return nlet;
}

/**
 * If `freq == 100`, draw `len` caracters; otherwise, draw a fraction
 * of `len` characters proportional to `freq`.
 */
void bar( float freq, int len )
{
    for (int i=0; i<len*freq/100; i++) {
        printf("#");
    }
}

/**
 * Print frequencies
 */
void print_hist( int hist[ALPHA_SIZE] )
{
    int nlet = 0;
    for (int i=0; i<ALPHA_SIZE; i++) {
        nlet += hist[i];
    }
    for (int i=0; i<ALPHA_SIZE; i++) {
        const float freq = 100.0*hist[i]/nlet;
        printf("%c : %8d (%6.2f%%) ", 'a'+i, hist[i], freq);
        bar(freq, 65);
        printf("\n");
    }
    printf("    %8d total\n", nlet);
}

int main( void )
{
    int hist[ALPHA_SIZE] = { 0 };
    const size_t size = 5*1024*1024; /* maximum text size: 5 MB */
    char *text = (char*)malloc(size); assert(text != NULL);

    const size_t len = fread(text, 1, size-1, stdin);
    text[len] = '\0'; /* put a termination mark at the end of the text */

    const double tstart = hpc_gettime();
    make_hist(text, hist);
    const double elapsed = hpc_gettime() - tstart;
    print_hist(hist);
    fprintf(stderr, "Execution time %.3f\n", elapsed);

    free(text);

    return EXIT_SUCCESS;
}
