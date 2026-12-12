int main(void) {
	int pippo = 10;
	#pragma omp parallel default(none) shared(pippo)	//: con default cambio il modo di gestione delle variabili, se non specifico nulla, tutte le variabili sono private
	{
		int pluto;
		pippo++;
	}
	return 0;
}