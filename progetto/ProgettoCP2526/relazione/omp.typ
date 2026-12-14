// Descrivere come il programma è stato parallelizzato sfruttando il parallelismo a memoria condivisa fornito da OpenMP; se serve è possibile aiutarsi con schemi/diagrammi. Descrivere le prestazioni della implementazione OpenMP in termini di scalabilità ed efficienza.

== Evoluzione delle versioni

Per la versione OpenMP, il programma è stato parallelizzato identificando i cicli principali che offrivano un grado di parallelismo sfruttabile. Si è condotto uno studio progressivo analizzando diverse scelte architetturali di parallelizzazione e ottimizzazione della memoria. In linea generale, tutte le versioni sfruttano regioni parallele con clausola `reduction` per il calcolo preliminare della media e della varianza. La lettura del file di input è stata mantenuta sequenziale poiché, trattandosi di un'operazione di I/O, non è thread-safe e la parallelizzazione introdurrebbe race condition o degrado dovuto alla serializzazione degli accessi al disco.

Di seguito viene descritta l'evoluzione delle versioni sviluppate.

=== `v1` | Parallelizzazione base a grana fine <v1>

L'approccio iniziale ha applicato direttamente le direttive OpenMP al codice sequenziale originale, parallelizzando il ciclo interno dell'indice $i$ tramite una `reduction` sulla somma dell'autocovarianza per ciascun $"lag" h$. Per evitare l'overhead dovuto alla frequente creazione e distruzione del pool di thread a ogni iterazione del ciclo esterno degli shift $h$, si è creata un'unica regione parallela all'esterno e si è fatto uso della direttiva `#pragma omp single` per le operazioni scalari, quali l'azzeramento dell'autocovarianza e il salvataggio dei coefficienti in `coef[h]`.

Tuttavia, questo approccio a grana fine (_fine-grained_) introduce la clausola `single` a ogni spostamento $h$, generando 2048 barriere di sincronizzazione implicite che limitano fortemente la scalabilità. Inoltre, nel ciclo interno viene mantenuto l'operatore di modulo (`%`), operazione aritmetica estremamente onerosa ad ogni iterazione.

=== `v2` | Parallelizzazione a grana grossa e ottimizzazione del modulo <v2>

Per eliminare l'overhead di sincronizzazione, si è spostata la direttiva `#pragma omp parallel for` sul ciclo esterno degli shift $h$ (parallelizzazione a grana grossa, _coarse-grained_). In questo modo la regione parallela viene aperta e chiusa una sola volta e ciascun thread elabora in totale autonomia un blocco di shift. 

Inoltre, è stato sostituito l'operatore di modulo (`%`) con un controllo condizionale `if (idx >= nvalues)`, riducendo l'impatto computazionale delle divisioni intere nel ciclo critico.

=== `v3` | Confronto a grana fine con ottimizzazione dell'indice <v3>

Per valutare l'effettivo impatto isolato dell'operatore di modulo rispetto al pattern di parallelizzazione, la versione `v3` riprende lo schema a grana fine della `v1` (parallelizzazione sul ciclo interno $i$ con `reduction` e `omp single`), applicando però l'ottimizzazione dell'indice tramite controllo condizionale `if` introdotta nella #link(<v2>)[`v2`].

I test sperimentali mostrano che la `v3` migliora la `v1` (1.82 s contro 2.76 s a 4 thread), ma resta di poco più lenta della `v2` (1.75 s), che ha speedup 3.54 contro 3.43. La differenza è compatibile con il maggior costo di sincronizzazione della grana fine.

=== `v4` | Pre-centramento dei dati ed eliminazione del branching <v4>

Per ridurre il numero di operazioni in virgola mobile, si è introdotto un array ausiliario `centered` in cui memorizzare preventivamente il segnale centrato rispetto alla media (`centered[i] = signal[i] - mean`). In questo modo si evita di ripetere la sottrazione della media per ogni iterazione e per ogni valore di $h$.

Per incrementare ulteriormente l'efficienza, si è eliminata del tutto la presenza di controlli condizionali (`if`) all'interno del loop critico, scindendo il ciclo interno in due sotto-cicli sequenziali distinti tramite la soglia `limit = nvalues - h`:
1. Un primo ciclo per $i in [0, "limit")$, che accede direttamente a `centered[i + h]` in memoria contigua;
2. Un secondo ciclo per $i in ["limit", "nvalues")$, che gestisce il wrap-around circolare accedendo a `centered[i + h - nvalues]`.

L'assenza di diramazioni condizionali (_branch elimination_) rende il flusso di esecuzione del tutto lineare e prevedibile. Questo azzera le penalità dovute alla predizione errata dei salti (_branch misprediction_) e consente all'hardware della CPU di sfruttare al massimo il pipelining delle istruzioni a livello di singolo core (ILP), riducendo drasticamente i cicli di clock necessari per completare le iterazioni.

=== `v5` | Centramento in-place del segnale <v5>

Basandosi sulla struttura ottimizzata della `v4`, la versione `v5` elimina l'allocazione dinamica della memoria ausiliaria (`centered`) eseguendo la sottrazione della media direttamente _in-place_ sul vettore `signal` originale. 

Questa versione combina la parallelizzazione a grana grossa sul ciclo esterno, l'assenza di branching e riduzioni nei cicli interni e un'impronta di memoria minima senza allocazioni aggiuntive, rappresentando la soluzione finale più efficiente.

// TODO: perché la parallelizzazione coarse-grained sul ciclo dei lag $h$ batte quella fine-grained con reduction, e come il padding elimina i branch condizionali). 
