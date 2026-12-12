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

I test sperimentali confermano che la `v3` non apporta miglioramenti rispetto alla #link(<v2>)[`v2`] e in molti casi mostra prestazioni inferiori. Questo dimostra chiaramente come l'overhead dominatante sia rappresentato dalle 2048 barriere di sincronizzazione e riduzioni di OpenMP, rendendo il modello a grana grossa della #link(<v2>)[`v2`] nettamente preferibile.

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

1. *Superiorità della parallelizzazione Coarse-Grained:*
   Nel problema del correlogramma, distribuire il ciclo esterno degli shift $h$ tra i thread azzera le comunicazioni e le barriere di sincronizzazione. Nella parallelizzazione Fine-Grained (ciclo $i$), sebbene il lavoro per iterazione sia elevato, l'overhead di 2048 sincronizzazioni `omp single` vanifica i benefici dei multi-core.
2. *Rilevanza della Branch Elimination e Vettorializzazione:*
   I processori moderni sfruttano la predizione delle diramazioni (_branch prediction_) e le uniche istruzioni SIMD/AVX per eseguire più operazioni in parallelo sullo stesso core. L'eliminazione degli `if` e del `%` nelle versioni `v4` e `v5` ha permesso al compilatore di generare codice vettoriale estremamente veloce.

Per confrontare le diverse versioni, sono stati effettuati dei test di scalabilità ed prestazioni, confrontando i tempi di esecuzione e lo speedup ottenuto con diverse configurazioni di thread. I risultati sono ottenuti eseguendo il programma tramite uno script bash `test.sh` registrando i dati su $10$ esecuzioni indipendenti per ogni numero di thread ($p in {1, 2, 3, 4}$). È stata verificata la correttezza numerica monitorando l'errore massimo e il Root Mean Square Error (RMSE) rispetto alla versione seriale di riferimento.
I risultati sono salvati in un file di log `execution-time.log` e successivamente elaborati tramite uno script Python `analytics.py` per generare i grafici dei tempi di esecuzione e dello speedup.

#figure(
  image("../results/omp/output-exec-time.png", width: 80%),
  caption: [
   Diagramma di confronto dei tempi di esecuzione tra le versioni OpenMP testate.
  ],
)<omp-time>

Come mostrato nel grafico dei tempi @omp-time, si osserva una netta riduzione del tempo di calcolo nel passaggio da `v1` a `v5`. La versione finale `v5` registra il minor tempo assoluto sia ad $1$ thread ($5.09 text(" s")$) sia a $4$ thread ($1.50 text(" s")$), evidenziando l'impatto combinato dell'ottimizzazione sequenziale e del parallelismo.

#figure(
  image("../results/omp/output-speedup.png", width: 80%),
  caption: [
   Diagramma di confronto dello speedup tra le versioni OpenMP testate.
  ],
)<omp-speedup>

Nel grafico dello Speedup @omp-speedup, si nota come le versioni dalla `v2` alla `v5` mostrino un fattore di accelerazione apparente superiore al limite teorico ideale di $4times$ su $4$ thread (_speedup superlineare_). Tale comportamento è giustificato da due fattori principali:
- *Effetti di Cache:* Con più thread attivi, il sottoproblema assegnato a ciascun core presenta un'impronta di memoria ridotta che trova posto interamente nelle cache di livello L1/L2 locali al core, azzerando i tempi di attesa per l'accesso alla memoria RAM principale.
- *Baseline di riferimento:* Lo Speedup è calcolato rispetto alla versione baseline sequenziale (`v1` ad $1$ thread, $T_1 = 8.90 text(" s")$). Le ottimizzazioni algoritmiche introdotte in `v4`/`v5` (rimozione del modulo e pre-centramento) riducono le istruzioni totali già a livello mono-thread, amplificando il rapporto $T_{1, text("v1")} / T_{p, text("vX")}$.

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
    [$T_"seq"$], 
    [$T_"par"$], 
    [Speedup], 
    [Efficienza], 
    [Mean Max Error],

    // Riga v1
    [v1], [8.90 s], [2.73 s], [3.26$times$], [81.5%],  [$approx 5.1 dot 10^(-5)$],
    // Riga v2
    [v2], [8.08 s], [1.77 s], [5.03$times$], [125.8%], [$approx 3.6 dot 10^(-4)$],
    // Riga v3
    [v3], [6.32 s], [2.04 s], [4.36$times$], [109.1%], [$approx 5.4 dot 10^(-5)$],
    // Riga v4
    [v4], [5.15 s], [1.54 s], [5.77$times$], [144.1%], [$approx 3.5 dot 10^(-4)$],
    // Riga v5
    [v5], [5.09 s], [1.50 s], [5.95$times$], [148.7%], [$approx 3.9 dot 10^(-4)$],
  )
]

=== Analisi di Work e Span (versione v5)

Siano $N$ il numero di campioni del segnale (`nvalues`) e $M$ il numero massimo di lag da calcolare (`maxshifts`, con $M <= N$). Per valutare la complessità asintotica dell'algoritmo parallelo nel modello Work-Span, si adottano le seguenti assunzioni sul runtime OpenMP:
+ Ogni operazione aritmetica elementare, assegnamento o accesso in memoria ha costo costante $Theta(1)$.
+ Le riduzioni parallele (`reduction(+:...)`) su $N$ elementi sono eseguite tramite alberi binari di sincronizzazione con profondità logaritmica $Theta(log N)$.
+ Le operazioni di I/O (`read_signal` e `store`) sono eseguite sequenzialmente.

Analizzando le singole fasi della versione finale *v5*:
- *I/O (`read_signal` e `store`):* lettura in due passate dei $N$ campioni e scrittura degli $M$ coefficienti. Essendo sequenziale: $W_("I/O") = Theta(N)$ e $D_("I/O") = Theta(N)$.
- *Calcolo della media (`mean`):* ciclo parallelo con riduzione su $N$ elementi, da cui $W_("mean") = Theta(N)$ e $D_("mean") = Theta(log N)$.
- *Centramento in-place e varianza (`var`):* ciclo parallelo su $N$ elementi con aggiornamento in-place di `signal` e riduzione finale, da cui $W_("var") = Theta(N)$ e $D_("var") = Theta(log N)$.
- *Calcolo dei coefficienti (`coef`):* il ciclo esterno di $M$ iterazioni è completamente parallelo (`#pragma omp parallel for`), mentre il corpo interno esegue sequenzialmente $N$ iterazioni suddivise nei due cicli senza branch. Pertanto: $W_("corr") = Theta(M dot N)$ e $D_("corr") = Theta(N)$.

Complessivamente, per la versione *v5* si ottiene:
$ W = Theta(N) + Theta(N) + Theta(N) + Theta(M dot N) = Theta(M dot N) $
$ D = Theta(N) + Theta(log N) + Theta(log N) + Theta(N) = Theta(N) $

Il grado di parallelismo disponibile è quindi:
$ W / D = Theta(M dot N) / Theta(N) = Theta(M) $

Sebbene la parallelizzazione a grana fine (*v1*) presenti uno span teorico inferiore nella sola fase di calcolo ($Theta(M log N)$ contro $Theta(N)$ quando $M << N$), su architetture reali in cui $P << M$ (nel nostro caso $P <= 4$ e $M = 2048$), il parallelismo $Theta(M)$ esposto dalla *v5* satura completamente i core disponibili evitando al contempo l'overhead delle $M$ barriere di sincronizzazione implicite.