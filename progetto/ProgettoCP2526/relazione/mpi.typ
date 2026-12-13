// a parità di carico, in alcune esecuzioni due processi impiegano molto più degli altri;
// il tempo totale è deciso dai processi più lenti;
// succede sia su uno sia su due nodi, e la causa non è stata identificata.
// 
// -
// Il rank 0 legge il file, poi con due MPI_Bcast invia N e l'intero segnale a tutti. Ogni processo calcola da sé media e varianza, poi un blocco di lag (il resto della divisione va ai primi rank). MPI_Gatherv riunisce i coefficienti nel rank 0, che li salva. Il tempo è il massimo tra i rank (MPI_Reduce) e non include la Bcast.

// Strategia: la decomposizione dei lag, le primitive usate e perché Gatherv.

// Scelte: il segnale è replicato su ogni processo (memoria Θ(N) per rank), perché ogni lag lo usa tutto. Media e varianza sono ricalcolate ovunque, senza comunicazione.


// Misure: cosa include il tempo, 10 ripetizioni, mediana, al massimo 2 nodi da 4 core.


// Risultati: MPI base e ottimizzato, speedup ed efficienza, il calo a p = 5 e lo sbilanciamento tra rank, di causa non identificata. Le tre frasi che ci sono ora vanno scritte come paragrafo.

#figure(
  image("plots_mpi.pdf"),
  caption: [
   Diagramma di confronto dei tempi di esecuzione tra le versioni OpenMP testate.
  ],
)<mpi-graphs>