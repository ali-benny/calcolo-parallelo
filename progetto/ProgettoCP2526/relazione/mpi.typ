// a parità di carico, in alcune esecuzioni due processi impiegano molto più degli altri;
// il tempo totale è deciso dai processi più lenti;
La versione MPI adotta un approccio a memoria distribuita. La versione _base_ distribuisce il ciclo esterno sui lag (parallelizzazione a grana grossa, come nella #link(<v2>)[`v2`]) e sostituisce l'operatore di modulo con un controllo condizionale, ma mantiene la divisione `/ nvalues` all'interno del ciclo interno, come nella #link(<v1>)[`v1`]. Questa differenza giustifica lo scarto a singolo worker rispetto alla `v2` (7.25 s contro 6.21 s, ossia 1.04 s in più): l'overhead MPI con un solo processo risulta infatti trascurabile, come conferma l'allineamento tra la variante MPI _ottimizzata_ e la `v5` (5.09 s contro 5.08 s). La versione _ottimizzata_ riusa il kernel della #link(<v5>)[`v5`] (centramento _in-place_, due sotto-cicli privi di diramazioni e normalizzazione `/ nvalues` spostata fuori dal ciclo interno). Le comunicazioni restano identiche nelle due versioni.

Processo di calcolo:
1. Il rank 0 legge il file di input e invia a tutti i processi il numero di campioni $N$ e l'intero segnale tramite due chiamate a `MPI_Bcast`.
2. Ogni processo calcola localmente la media e la varianza del segnale, evitando la necessità di comunicare questi valori tra i processi.
3. I coefficienti di autocorrelazione vengono calcolati in parallelo, con ciascun processo che elabora un blocco contiguo di lag. La divisione dei lag tra i processi è uniforme, con eventuali lag rimanenti assegnati ai primi processi.
4. I coefficienti calcolati da ciascun processo vengono raccolti nel rank 0 tramite una chiamata a `MPI_Gatherv`, che consente di gestire blocchi di dimensioni diverse.

== Scelte implementative
Ogni processo possiede una copia completa del segnale, perché ogni lag lo usa per intero: distribuirlo richiederebbe ulteriori scambi di dati. Media e varianza sono ricalcolate da tutti: si evitano comunicazioni al costo di $Theta(N)$ operazioni ridondanti per processo.

Il tempo misurato parte dopo una `MPI_Barrier`, comprende calcolo e `MPI_Gatherv` ed è il massimo tra i processi (`MPI_Reduce`). La `MPI_Bcast` iniziale è esclusa dal timer poiché, trattandosi di un overhead introdotto dalla parallelizzazione, tale esclusione rende gli _speedup_ riportati ottimistici rispetto a una singola esecuzione completa; il valore è quindi da intendere come limite superiore.

== Analisi e confronto delle versioni

// Risultati: MPI base e ottimizzato, speedup ed efficienza, il calo a p = 5 e lo sbilanciamento tra rank, di causa non identificata. Le tre frasi che ci sono ora vanno scritte come paragrafo.

Come spiegato nella #link(<omp-confronto>)[sezione di confronto delle versioni OpenMP], le due versioni base e ottimizzate di MPI sfruttano lo stesso approccio dei test e analisi dei risultati. Si è testato anche con 5, 6, 7 e 8 processi per valutare la scalabilità oltre un nodo.

Nella @graphs possiamo vedere che con 1 processo l'ottimizzazione riduce il tempo da 7.25 s a 5.09 s. La versione ottimizzata raggiunge con 4 processi uno speedup di 3.70 (efficienza 0.92) e con 8 processi di 4.55 (efficienza 0.57).

Passando da 4 a 5 processi il tempo aumenta da 1.38 s a 1.55 s. In prove dedicate, a parità di carico, alcuni processi hanno impiegato circa il 50% in più degli altri, determinando il tempo totale. Il fenomeno è comparso anche con 4 processi su un solo nodo; la causa non è stata identificata.
// TODO: sarebbe carino fare un'analisi più approfondita del fenomeno, ma non è richiesto dal progetto. O almeno fare supposizioni plausibili, tipo che il processo più lento sia quello che riceve più dati da Gatherv, o che ci siano interferenze tra processi su uno stesso core.

#figure(
  image("plots_omp_mpi.pdf"),
  caption: [
   Diagramma di confronto dei tempi di esecuzione, speedup ed efficienza tra le versioni OpenMP e MPI testate.
  ],
)<graphs>