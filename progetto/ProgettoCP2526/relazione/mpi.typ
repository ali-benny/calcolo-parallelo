// a parità di carico, in alcune esecuzioni due processi impiegano molto più degli altri;
// il tempo totale è deciso dai processi più lenti;
// succede sia su uno sia su due nodi, e la causa non è stata identificata.
// 
// -
// Il rank 0 legge il file, poi con due MPI_Bcast invia N e l'intero segnale a tutti. Ogni processo calcola da sé media e varianza, poi un blocco di lag (il resto della divisione va ai primi rank). MPI_Gatherv riunisce i coefficienti nel rank 0, che li salva. Il tempo è il massimo tra i rank (MPI_Reduce) e non include la Bcast.

// Strategia: la decomposizione dei lag, le primitive usate e perché Gatherv.
La versione MPI del calcolo del correlogramma sfrutta l'analisi e il confronto delle evoluzioni della #link(<omp>)[versione OpenMP], adottando un approccio a memoria distribuita. In particolare, partendo dalla #link(<v2>)[v2] si implementa una versione base che replica il segnale su ogni processo e calcola i coefficienti di correlazione per un blocco di lag assegnato a ciascun processo. Successivamente, si introduce una versione ottimizzata, sfruttando e prendendo ispirazione dalle ottimizzazioni della #link(<v5>)[v5] che migliora l'efficienza complessiva del calcolo. 

Processo di calcolo:
1. Il rank 0 legge il file di input e invia a tutti i processi il numero di campioni $N$ e l'intero segnale tramite due chiamate a `MPI_Bcast`.
2. Ogni processo calcola localmente la media e la varianza del segnale, evitando la necessità di comunicare questi valori tra i processi.
3. I coefficienti di autocorrelazione vengono calcolati in parallelo, con ciascun processo che elabora un blocco contiguo di lag. La divisione dei lag tra i processi è uniforme, con eventuali lag rimanenti assegnati ai primi processi.
4. I coefficienti calcolati da ciascun processo vengono raccolti nel rank 0 tramite una chiamata a `MPI_Gatherv`, che consente di gestire blocchi di dimensioni diverse

// Scelte: il segnale è replicato su ogni processo (memoria Θ(N) per rank), perché ogni lag lo usa tutto. Media e varianza sono ricalcolate ovunque, senza comunicazione.
== Scelte implementative
Per quanto riguarda la decomposizione del lavoro, si è scelto di suddividere i lag tra i processi in modo uniforme, assegnando a ciascun processo un blocco contiguo di lag da calcolare. Questa scelta permette di bilanciare il carico di lavoro tra i processi e ridurre al minimo la comunicazione necessaria per raccogliere i risultati finali. In particolare, ogni processo calcola la media e la varianza del segnale localmente, questa scelta evita la necessità di comunicare questi valori tra i processi, riducendo ulteriormente il sovraccarico di comunicazione.

// Misure: cosa include il tempo, 10 ripetizioni, mediana, al massimo 2 nodi da 4 core.

== Analisi e Confronto delle versioni

// Risultati: MPI base e ottimizzato, speedup ed efficienza, il calo a p = 5 e lo sbilanciamento tra rank, di causa non identificata. Le tre frasi che ci sono ora vanno scritte come paragrafo.

Come spiegato nella #link(<omp-confronto>)[sezione di confronto delle versioni OpenMP], le due versioni base e ottimizzato di MPI sfruttano lo stesso approccio dei test e analisi dei risultati. In questo caso però, si è voluto testare anche con 5, 6, 7, 8 processi (enfatizzata dall'area azzurra nella @mpi-graphs di seguito), per valutare l'effetto della distribuzione dei lag tra un numero di processi non divisibile per il numero totale di lag. I risultati mostrano che la versione ottimizzata migliora le prestazioni rispetto alla versione base, con tempi di esecuzione più brevi e uno speedup maggiore. Tuttavia, si osserva un calo delle prestazioni quando si utilizzano 5 processi, dovuto a uno sbilanciamento nel carico di lavoro tra i processi dato dalle macchine del cluster HPC del dipartimento che hanno al massimo 2 nodi da 4 core.

#figure(
  image("plots_mpi.pdf"),
  caption: [
   Diagramma di confronto dei tempi di esecuzione tra le versioni MPI testate.
  ],
)<mpi-graphs>