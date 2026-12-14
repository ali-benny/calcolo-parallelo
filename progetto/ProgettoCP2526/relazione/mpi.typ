// a parità di carico, in alcune esecuzioni due processi impiegano molto più degli altri;
// il tempo totale è deciso dai processi più lenti;
// succede sia su uno sia su due nodi, e la causa non è stata identificata.

La versione MPI del calcolo del correlogramma sfrutta l'analisi e il confronto delle evoluzioni della #link(<omp>)[versione OpenMP], adottando un approccio a memoria distribuita. In particolare, partendo dalla #link(<v2>)[v2] si implementa una versione base che replica il segnale su ogni processo e calcola i coefficienti di correlazione per un blocco di lag assegnato a ciascun processo. Successivamente, si introduce una versione ottimizzata, sfruttando e prendendo ispirazione dalle ottimizzazioni della #link(<v5>)[v5] che migliora l'efficienza complessiva del calcolo. 

Processo di calcolo:
1. Il rank 0 legge il file di input e invia a tutti i processi il numero di campioni $N$ e l'intero segnale tramite due chiamate a `MPI_Bcast`.
2. Ogni processo calcola localmente la media e la varianza del segnale, evitando la necessità di comunicare questi valori tra i processi.
3. I coefficienti di autocorrelazione vengono calcolati in parallelo, con ciascun processo che elabora un blocco contiguo di lag. La divisione dei lag tra i processi è uniforme, con eventuali lag rimanenti assegnati ai primi processi.
4. I coefficienti calcolati da ciascun processo vengono raccolti nel rank 0 tramite una chiamata a `MPI_Gatherv`, che consente di gestire blocchi di dimensioni diverse

== Scelte implementative
Per quanto riguarda la decomposizione del lavoro, si è scelto di suddividere i lag tra i processi in modo uniforme, assegnando a ciascun processo un blocco contiguo di lag da calcolare. Questa scelta permette di bilanciare il carico di lavoro tra i processi e ridurre al minimo la comunicazione necessaria per raccogliere i risultati finali. In particolare, ogni processo calcola la media e la varianza del segnale localmente, questa scelta evita la necessità di comunicare questi valori tra i processi, riducendo ulteriormente il sovraccarico di comunicazione.

// misura del tempo (massimo con Reduce, Bcast esclusa)
Il tempo di esecuzione totale del calcolo è misurato come il massimo tra i tempi di esecuzione dei singoli processi, ottenuto tramite una chiamata a `MPI_Reduce`. Le operazioni di broadcasting iniziale del segnale e del numero di campioni non sono incluse nella misura del tempo, in quanto rappresentano un overhead iniziale che non influisce direttamente sul calcolo dei coefficienti di autocorrelazione.

// memoria Θ(N) per processo
Il costo di memoria per ciascun processo è Θ(N), in quanto ogni processo mantiene una copia completa del segnale. Questa scelta è motivata dal fatto che ogni lag richiede l'accesso all'intero segnale per il calcolo dei coefficienti di autocorrelazione, rendendo impraticabile una decomposizione del segnale tra i processi.

== Analisi e Confronto delle versioni

// Risultati: MPI base e ottimizzato, speedup ed efficienza, il calo a p = 5 e lo sbilanciamento tra rank, di causa non identificata. Le tre frasi che ci sono ora vanno scritte come paragrafo.

Come spiegato nella #link(<omp-confronto>)[sezione di confronto delle versioni OpenMP], le due versioni base e ottimizzato di MPI sfruttano lo stesso approccio dei test e analisi dei risultati. Si è testato anche con 5, 6, 7 e 8 processi per valutare la scalabilità oltre un nodo, dato che per i test si è utilizzato il Cluster HPC del dipartimento composto da due nodi da 4 core ciascuno.

I risultati mostrano che la versione ottimizzata migliora le prestazioni rispetto alla versione base. Si osserva un calo delle prestazioni con 5 processi, ma le misure non permettono di attribuirlo a una causa specifica. In alcune esecuzioni si sono rilevati rank più lenti degli altri anche usando 4 processi su un solo nodo; pertanto, lo sbilanciamento osservato non è spiegato dal numero di nodi disponibili e la sua causa resta da identificare.

#figure(
  image("plots_mpi.pdf"),
  caption: [
   Diagramma di confronto dei tempi di esecuzione, speedup ed efficienza tra le versioni MPI testate.
  ],
)<mpi-graphs>