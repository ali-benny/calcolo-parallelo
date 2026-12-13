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

== Analisi e Confronto delle prestazioni
Dall'evoluzione del codice emergono due concetti chiave per le prestazioni su architetture a memoria condivisa:

// 1. *Superiorità della parallelizzazione Coarse-Grained:*
//    Nel problema del correlogramma, distribuire il ciclo esterno degli shift $h$ tra i thread azzera le comunicazioni e le barriere di sincronizzazione. Nella parallelizzazione Fine-Grained (ciclo $i$), sebbene il lavoro per iterazione sia elevato, l'overhead di 2048 sincronizzazioni `omp single` vanifica i benefici dei multi-core.
// 2. *Rilevanza della Branch Elimination e Vettorializzazione:*
//    I processori moderni sfruttano la predizione delle diramazioni (_branch prediction_) e le uniche istruzioni SIMD/AVX per eseguire più operazioni in parallelo sullo stesso core. L'eliminazione degli `if` e del `%` nelle versioni `v4` e `v5` ha permesso al compilatore di generare codice vettoriale estremamente veloce.

1. *Grana grossa:* distribuendo il ciclo sugli shift $h$, i thread lavorano in modo indipendente e si sincronizzano solo alla fine del ciclo.
2. *Ottimizzazione del ciclo interno:* la sostituzione del modulo e il centramento anticipato riducono il tempo con 1 thread da 8.93 s (`v1`) a 5.08 s (`v5`). Le misure sono state svolte senza ottimizzazioni del compilatore.

Per confrontare le diverse versioni, sono stati effettuati dei test di scalabilità e prestazioni, confrontando i tempi di esecuzione e lo speedup ottenuto con diverse configurazioni di thread. I risultati sono ottenuti eseguendo il programma tramite uno script bash `test.sh` registrando i dati su $10$ esecuzioni indipendenti per ogni numero di thread ($p in {1, 2, 3, 4}$). È stata verificata la correttezza numerica monitorando l'errore massimo e il Root Mean Square Error (RMSE) rispetto alla versione seriale di riferimento.
I risultati sono salvati in un file di log `execution-time.log` e successivamente elaborati tramite uno script Python `analytics.ipynb` per generare i grafici dei tempi di esecuzione e dello speedup.

#figure(
  image("plots_omp.pdf"),
  caption: [
   Diagramma di confronto dei tempi di esecuzione tra le versioni OpenMP testate.
  ],
)<omp-time>

Come mostrato nel grafico dei tempi @omp-time, si osserva una netta riduzione del tempo di calcolo nel passaggio da `v1` a `v5`. La versione finale `v5` registra il minor tempo assoluto sia ad $1$ thread ($5.08 text("s")$) sia a $4$ thread ($1.42 text("s")$), evidenziando l'impatto combinato dell'ottimizzazione sequenziale e del parallelismo.

// #figure(
//   image("../results/omp/output-speedup.png", width: 80%),
//   caption: [
//    Diagramma di confronto dello speedup tra le versioni OpenMP testate.
//   ],
// )<omp-speedup>

// Nel grafico dello Speedup @omp-speedup, si nota come le versioni dalla `v2` alla `v5` mostrino un fattore di accelerazione apparente superiore al limite teorico ideale di $4times$ su $4$ thread (_speedup superlineare_). Tale comportamento è giustificato da due fattori principali:
// - *Effetti di Cache:* Con più thread attivi, il sottoproblema assegnato a ciascun core presenta un'impronta di memoria ridotta che trova posto interamente nelle cache di livello L1/L2 locali al core, azzerando i tempi di attesa per l'accesso alla memoria RAM principale.
// - *Baseline di riferimento:* Lo Speedup è calcolato rispetto alla versione baseline sequenziale (`v1` ad $1$ thread, $T_1 = 8.90 text(" s")$). Le ottimizzazioni algoritmiche introdotte in `v4`/`v5` (rimozione del modulo e pre-centramento) riducono le istruzioni totali già a livello mono-thread, amplificando il rapporto $T_{1, text("v1")} / T_{p, text("vX")}$.

==== Tabella Riassuntiva delle Prestazioni

A seguire viene presentata la sintesi dei tempi di calcolo, dello Speedup e dell'Efficienza calcolati a $4$ thread per le cinque versioni sviluppate.
#align(center)[
  #table(
    columns: (auto, auto, auto, auto, auto, auto),
    align: (left, center, center, center, center, center),
    stroke: (x, y) => if y == 0 { (bottom: 1pt + black) } else { 0.5pt + gray },
    fill: (x, y) => if y == 0 { rgb("f0f0f0") } else { none },
    
    // Intestazioni
    [Versione], 
    [$T_1$], 
    [$T_4$], 
    [Speedup], 
    [Efficienza], 
    [Mean Max Error],

    // Riga v1
    [v1], [8.93 s], [2.76 s], [3.23$times$], [0.81],  [$approx 5.7 dot 10^(-5)$],
    // Riga v2
    [v2], [6.21 s], [1.75 s], [3.54$times$], [0.89], [$approx 3.9 dot 10^(-4)$],
    // Riga v3
    [v3], [6.22 s], [1.82 s], [3.43$times$], [0.86], [$approx 5.8 dot 10^(-5)$],
    // Riga v4
    [v4], [5.14 s], [1.42 s], [3.63$times$], [0.91], [$approx 3.9 dot 10^(-4)$],
    // Riga v5
    [v5], [5.08 s], [1.42 s], [3.58$times$], [0.90], [$approx 3.9 dot 10^(-4)$],
  )
]

// Versione	T(1)	T(4)	Speedup	Efficienza	Errore max
// v1	8.93	2.76	3.23	0.81	5.7·10⁻⁵
// v2	6.21	1.75	3.54	0.89	3.9·10⁻⁴
// v3	6.22	1.82	3.43	0.86	5.8·10⁻⁵
// v4	5.14	1.42	3.63	0.91	3.9·10⁻⁴
// v5	5.08	1.42	3.58	0.90	3.9·10⁻⁴