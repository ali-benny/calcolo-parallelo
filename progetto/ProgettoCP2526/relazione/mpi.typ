// a parità di carico, in alcune esecuzioni due processi impiegano molto più degli altri;
// il tempo totale è deciso dai processi più lenti;
// succede sia su uno sia su due nodi, e la causa non è stata identificata.
// 
// -
// Il rank 0 legge il file, poi con due MPI_Bcast invia N e l'intero segnale a tutti. Ogni processo calcola da sé media e varianza, poi un blocco di lag (il resto della divisione va ai primi rank). MPI_Gatherv riunisce i coefficienti nel rank 0, che li salva. Il tempo è il massimo tra i rank (MPI_Reduce) e non include la Bcast.

// Strategia: la decomposizione dei lag, le primitive usate e perché Gatherv.
La versione MPI del calcolo del correlogramma sfrutta l'analisi e il confronto delle evoluzioni della #link(<omp>)[versione OpenMP], adottando un approccio a memoria distribuita. In particolare, partendo dalla #link(<v1>)[v1] si implementa una versione base che replica il segnale su ogni processo e calcola i coefficienti di correlazione per un blocco di lag assegnato a ciascun processo. Successivamente, si introduce una versione ottimizzata, sfruttando e prendendo ispirazione dalle ottimizzazioni della #link(<v5>)[v5] che riduce la comunicazione tra i processi e migliora l'efficienza complessiva del calcolo. 

// Scelte: il segnale è replicato su ogni processo (memoria Θ(N) per rank), perché ogni lag lo usa tutto. Media e varianza sono ricalcolate ovunque, senza comunicazione.
== Scelte implementative
Per quanto riguarda la decomposizione del lavoro, si è scelto di suddividere i lag tra i processi in modo uniforme, assegnando a ciascun processo un blocco contiguo di lag da calcolare. Questa scelta permette di bilanciare il carico di lavoro tra i processi e ridurre al minimo la comunicazione necessaria per raccogliere i risultati finali. In particolare, ogni processo calcola la media e la varianza del segnale localmente, questa scelta evita la necessità di comunicare questi valori tra i processi, riducendo ulteriormente il sovraccarico di comunicazione.

// Misure: cosa include il tempo, 10 ripetizioni, mediana, al massimo 2 nodi da 4 core.

