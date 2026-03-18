/****************************************************************************
 *
 * omp-mandelbrot.c - displays the Mandelbrot set
 *
 * Copyright (C) 2019, 2020, 2024--2026 by Moreno Marzolla <https://www.unibo.it/sitoweb/moreno.marzolla>
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *    http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 *
 * --------------------------------------------------------------------------
 *
 * This program computes and display the Mandelbrot set. It can be
 * compiled in two variants, with and without graphical output to the
 * screen. Graphical output relies on the gfx library from
 * http://www.nd.edu/~dthain/courses/cse20211/fall2011/gfx (the
 * library should be already included in the archive containing this
 * source file).
 *
 * To enable graphical output:
 *
 *      gcc -std=c99 -Wall -Wpedantic -fopenmp -DGUI omp-mandelbrot.c gfx.c -o omp-mandelbrot -lX11
 *
 * To compile without graphical output (the image is saved to disk):
 *
 *      gcc -std=c99 -Wall -Wpedantic -fopenmp omp-mandelbrot.c -o omp-mandelbrot-nogui
 *
 * Run with:
 *
 *      OMP_NUM_THREADS=4 ./omp-mandelbrot
 *
 * With the "runtime" scheduling clause, you can select the schedule and
 * chunksize at rumtime, e.g.,
 *
 *      OMP_NUM_THREADS=4 OMP_SCHEDULE="static,64" ./omp-mandelbrot
 *
 * At the end, click the left mouse button to close the graphical window.
 *
 ****************************************************************************/

#include <omp.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <assert.h>

#ifdef GUI
#include "gfx.h"
#endif

const int MAXIT = 10000;  /* A large value to make the program slower */

/* Picture window size, in pixels */
int xsize, ysize;

typedef struct __attribute__((__packed__)) {
    uint8_t r, g, b;
} pixel_t;

/* color gradient from https://stackoverflow.com/questions/16500656/which-color-gradient-is-used-to-color-mandelbrot-in-wikipedia */
const pixel_t COLORS[] = {
    { 66,  30,  15}, /* r, g, b */
    { 25,   7,  26},
    {  9,   1,  47},
    {  4,   4,  73},
    {  0,   7, 100},
    { 12,  44, 138},
    { 24,  82, 177},
    { 57, 125, 209},
    {134, 181, 229},
    {211, 236, 248},
    {241, 233, 191},
    {248, 201,  95},
    {255, 170,   0},
    {204, 128,   0},
    {153,  87,   0},
    {106,  52,   3} };
const int NCOLORS = sizeof(COLORS)/sizeof(COLORS[0]);

#ifndef GUI
pixel_t *bitmap;
#endif

/**
 * Iterate the recurrence:
 *
 * z_0 = 0;
 * z_{n+1} = z_n^2 + (cx + i*cy);
 *
 * Returns the first n such that ||z_n|| > 2, or |MAXIT|
 */
int iterate( float cx, float cy )
{
    float x = 0.0f, y = 0.0f, xnew, ynew;
    int it;
    for ( it = 0; (it < MAXIT) && (x*x + y*y <= 2.0*2.0); it++ ) {
        xnew = x*x - y*y + cx;
        ynew = 2.0*x*y + cy;
        x = xnew;
        y = ynew;
    }
    return it;
}

/*
 * Draw a pixel at window coordinates (x, y) with the appropriate
 * color, depending on the number of iterations it; (0,0) is the upper
 * left corner of the window, y grows downward.
 */
void drawpixel( int x, int y, int it )
{
#ifdef GUI
#pragma omp critical
    {
        if (it < MAXIT) {
            gfx_color( COLORS[it % NCOLORS].r,
                       COLORS[it % NCOLORS].g,
                       COLORS[it % NCOLORS].b );
        } else {
            gfx_color( 0, 0, 0 );
        }
        gfx_point( x, y );
    }
#else
    pixel_t *p = &bitmap[y*xsize + x];
    if (it < MAXIT) {
        p->r = COLORS[it % NCOLORS].r;
        p->g = COLORS[it % NCOLORS].g;
        p->b = COLORS[it % NCOLORS].b;
    } else {
        p->r = p->g = p->b = 0;
    }
#endif
}

int main( int argc, char *argv[] )
{
    if ( argc > 1 ) {
        ysize = atoi(argv[1]);
    } else {
        ysize = 768;
    }

    xsize = ysize * 1.4;

    /* Coordinates of the bounding box of the Mandelbrot set */
    const double XMIN = -2.3, XMAX = 1.0;
    const double SCALE = (XMAX - XMIN)*ysize / xsize;
    const double YMIN = -SCALE/2, YMAX = SCALE/2;

#ifdef GUI
    assert(ysize <= 2048);
    gfx_open(xsize, ysize, "Mandelbrot Set");
#else
    const char* fname="omp-mandelbrot-nogui.ppm";
    FILE *out = fopen(fname, "w"); assert(out != NULL);

    /* Write the header of the output file */
    fprintf(out, "P6\n");
    fprintf(out, "%d %d\n", xsize, ysize);
    fprintf(out, "255\n");

    /* Allocate the bitmap */
    bitmap = (pixel_t*)malloc(xsize*ysize*sizeof(*bitmap));
    assert(bitmap != NULL);
#endif
    const double tstart = omp_get_wtime();
#pragma omp parallel for schedule(runtime) default(none) shared(xsize,ysize,XMIN,XMAX,YMIN,YMAX)
    for ( int y = 0; y < ysize; y++ ) {
	for ( int x = 0; x < xsize; x++ ) {
            const double re = XMIN + (XMAX - XMIN) * (float)(x) / (xsize - 1);
            const double im = YMAX - (YMAX - YMIN) * (float)(y) / (ysize - 1);
            const int nit = iterate(re, im);
	    drawpixel( x, y, nit );
	}
    }
    const double elapsed = omp_get_wtime() - tstart;
    printf("Execution time %.3f\n", elapsed);
#ifdef GUI
    printf("Click to finish\n");
    gfx_wait();
#else
    fwrite(bitmap, sizeof(*bitmap), xsize*ysize, out);
    fclose(out);
    printf("Output written to %s\n", fname);
    free(bitmap);
#endif
    return EXIT_SUCCESS;
}
