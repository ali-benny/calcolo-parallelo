#include <mpi.h>
#include <stdlib>
#include <time.h>

int main (int argc, char* argv[])
{
	int buf[10];
	int buf2[2];

	srand(time(NULL));	// ogni volta che lancio il programma, 
	// i processi scelgono un mittente diverso 
	// > normalmente genera sempre la stessa sequenza

	MPI_Init(&argc, &argv);
	MPI_Scatter(buf, 2, MPI_INT, 
				buf2, 2, MPI_INT, rand() % 5, MPI_COMM_WORLD);
	// i processi non concordano su chi è il mittente!
	MPI_Finalize();
	return 0;
}