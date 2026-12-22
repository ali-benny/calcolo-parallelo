// Descrivere come il programma è stato parallelizzato sfruttando il parallelismo a memoria condivisa fornito da OpenMP; se serve è possibile aiutarsi con schemi/diagrammi. Descrivere le prestazioni della implementazione OpenMP in termini di scalabilità ed efficienza.

Per la versione OpenMP, il programma è stato parallelizzato identificando i cicli principali che offrivano un grado di parallelismo sfruttabile. Si è condotto uno studio progressivo analizzando diverse scelte architetturali di parallelizzazione e ottimizzazione della memoria. In linea generale, tutte le versioni sfruttano regioni parallele con clausola `reduction` per il calcolo preliminare della media e della varianza. La lettura del file di input è stata mantenuta sequenziale poiché, trattandosi di un'operazione di I/O un file di testo necessita di essere letto in ordine, se fosse parallelizzato si avrebbero accessi concorrenti che finirebbero comunque serializzati dai lock interni e limitati dalla banda di I/O. Di seguito viene descritta l'evoluzione delle versioni sviluppate.

== `v1` | Parallelizzazione base a grana fine <v1>

L'approccio iniziale ha applicato direttamente le direttive OpenMP al codice sequenziale originale, parallelizzando il ciclo interno dell'indice $i$ tramite una `reduction` sulla somma dell'autocovarianza per ciascun $"lag" h$. Per evitare l'overhead dovuto alla frequente creazione e distruzione del pool di thread a ogni iterazione del ciclo esterno degli shift $h$, si è creata un'unica regione parallela attorno al ciclo dell'autocorrelazione e si è fatto uso della direttiva `#pragma omp single` per le operazioni scalari, quali l'azzeramento di `ac` (condivisa tra i thread) e il salvataggio dei coefficienti in `coef[h]`. Sebbene ciò elimini il fork/join ripetuto, introduce tre barriere di sincronizzazione implicite per ogni iterazione di $h$ (due al termine dei blocchi `single` e una alla chiusura della `omp for` con `reduction`), non rimovibili senza introdurre race condition.

== `v2` | Parallelizzazione a grana grossa e ottimizzazione del modulo <v2>

Per eliminare l'overhead di sincronizzazione interno, si è spostata la direttiva `#pragma omp parallel for schedule(static)` sul ciclo esterno degli shift $h$, rendendo `ac` locale al singolo thread ed eliminando i costrutti `single` e la `reduction` sul ciclo interno. Come nella `v1`, la regione parallela del calcolo dell'autocorrelazione resta unica, ma in questo modo si azzerano le barriere implicite intermedie.

La divisione per `nvalues`, invece di essere eseguita ad ogni termine `ac += ... / nvalues`, è spostata alla fine `(ac / nvalues) / var`, riducendo il numero di operazioni in virgola mobile e migliorando le prestazioni. Inoltre, è stato sostituito l'operatore di modulo con un controllo condizionale `if (idx >= nvalues)`, riducendo l'impatto computazionale delle divisioni intere nel ciclo critico.

== `v3` | Confronto a grana fine con ottimizzazione dell'indice <v3>

Per valutare l'impatto del pattern di parallelizzazione a parità di ottimizzazioni nel ciclo interno, la versione `v3` riprende lo schema a grana fine della #link(<v1>)[`v1`] (parallelizzazione sul ciclo interno $i$ con `reduction` e `omp single`), ma applica entrambe le modifiche aritmetiche introdotte nella #link(<v2>)[`v2`]: la sostituzione dell'operatore di modulo con un controllo condizionale `if` e lo spostamento della divisione `/ nvalues` fuori dal ciclo interno. Di conseguenza, rispetto alla `v1` la `v3` non isola il solo costo del modulo, ma misura l'effetto combinato delle due ottimizzazioni del ciclo interno; il confronto diretto con la `v2` isola invece il peso della scelta di granularità.

I test sperimentali mostrano che la `v3` migliora nettamente la `v1`, ma resta leggermente più lenta della `v2`. Questa differenza residua è compatibile con il maggior costo di sincronizzazione imposto dallo schema a grana fine.

== `v4` | Pre-centramento dei dati ed eliminazione del branching <v4>

Per ridurre il numero di operazioni in virgola mobile, si è introdotto un array ausiliario `centered` in cui memorizzare preventivamente il segnale centrato rispetto alla media (`centered[i] = signal[i] - mean`). In questo modo si evita di ripetere la sottrazione della media per ogni iterazione e per ogni valore di $h$.

Per semplificare il ciclo critico, si è eliminata del tutto la presenza di controlli condizionali (`if`) all'interno del loop critico, scindendo il ciclo interno in due sotto-cicli sequenziali distinti tramite la soglia `limit = nvalues - h`:
1. Un primo ciclo per $i in [0, "limit")$, che accede direttamente a `centered[i + h]` in memoria contigua;
2. Un secondo ciclo per $i in ["limit", "nvalues")$, che gestisce il wrap-around circolare accedendo a `centered[i + h - nvalues]`.

Le due modifiche sono introdotte insieme, quindi i test non ne isolano il singolo peso; il guadagno rispetto alla #link(<v2>)[`v2`] viene però soprattutto dal pre-centramento, dato che `idx >= nvalues` cambia esito una sola volta per lag ed è facile da prevedere per la CPU. Senza flag `-O` non è inoltre attiva alcuna vettorizzazione SIMD: la struttura lineare la rende solo possibile con `-O2`/`-O3`.

== `v5` | Centramento in-place del segnale <v5>

Basandosi sulla struttura della #link(<v4>)[`v4`], la versione `v5` elimina l'allocazione dinamica della memoria ausiliaria (`centered`, circa 4 MB per $N approx 10^6$ campioni `float`) eseguendo la sottrazione della media direttamente _in-place_ sul vettore `signal` originale. La modifica è ammissibile poiché il segnale non centrato non viene più riutilizzato nelle fasi successive del programma.

A singolo thread la `v5` risulta misurabilmente più veloce della `v4` (gli intervalli delle 10 ripetizioni non si sovrappongono: 5.068–5.107 s contro 5.124–5.228 s, circa l'1.3% in meno), un comportamento compatibile con l'assenza del buffer ausiliario e il minor traffico di memoria nella fase di centramento e varianza. A 4 thread, invece, i tempi delle due varianti convergono allo stesso valore entro il rumore di misura: fanno segnare entrambe 1.42 s (1.416 s per `v4` contro 1.419 s per `v5`). I valori leggermente superiori di _speedup_ ed efficienza registrati dalla `v4` dipendono quindi dal suo tempo effettivamente più elevato a singolo thread, e non da una migliore scalabilità assoluta. Non essendo la variante più rapida a 4 thread né quella con l'efficienza parallela più alta, la `v5` rappresenta comunque il miglior compromesso complessivo: offre il minor tempo a singolo thread, pari prestazioni temporali a 4 thread e azzera la memoria ausiliaria richiesta.

== Analisi e confronto delle versioni <omp-confronto>
Per confrontare le diverse versioni, sono stati effettuati dei test di scalabilità e prestazioni, confrontando i tempi di esecuzione e lo speedup ottenuto con diverse configurazioni di thread. È stata verificata la correttezza numerica monitorando l'errore massimo e il RMSE rispetto alla versione seriale di riferimento.

Dall'evoluzione del codice emergono due concetti chiave per le prestazioni su architetture a memoria condivisa:

+ *Grana grossa:* distribuendo il ciclo sugli shift $h$, i thread lavorano in modo indipendente e si sincronizzano solo alla fine del ciclo.
+ *Ottimizzazione del ciclo interno:* la sostituzione del modulo e il centramento anticipato riducono il tempo con 1 thread da 8.93 s (`v1`) a 5.08 s (`v5`).

#figure(
  image("plots_omp.pdf"),
  caption: [
   Diagramma di confronto dei tempi di esecuzione, speedup ed efficienza tra le versioni OpenMP testate.
  ],
)<omp-time>

Come mostrato nel grafico dei tempi @omp-time, si osserva una netta riduzione del tempo di calcolo nel passaggio da `v1` a `v5`. La versione `v5` registra il minor tempo assoluto a singolo thread (5.08 s, circa l'1.3% meno della `v4`), mentre a 4 thread `v4` e `v5` convergono sostanzialmente allo stesso valore (1.42 s: 1.416 s contro 1.419 s).


// == Tabella riassuntiva delle prestazioni

A seguire viene presentata la sintesi dei tempi mediani di calcolo, dello _speedup_, dell'efficienza e delle metriche di accuratezza (`MaxError` e `RMSE` medi sulle 10 ripetizioni rispetto al riferimento sequenziale in `float`) valutati a $p = 4$ thread per le cinque versioni sviluppate.

#align(center)[
  #set text(size: 8.5pt)
  #table(
    columns: (auto, auto, auto, auto, auto, auto, auto),
    align: (left, center, center, center, center, center, center),
    stroke: (x, y) => if y == 0 { (bottom: 1pt + black) } else { 0.5pt + gray },
    fill: (x, y) => if y == 0 { rgb("f0f0f0") } else { none },

    // Intestazioni
    [Versione],
    [$T_1$],
    [$T_4$],
    [Speedup],
    [Efficienza],
    [MaxError],
    [RMSE],

    // Riga v1
    [v1], [8.930 s], [2.763 s], [3.23$times$], [0.81], [$5.70 dot 10^(-5)$], [$2.71 dot 10^(-5)$],
    // Riga v2
    [v2], [6.209 s], [1.752 s], [3.54$times$], [0.89], [$3.91 dot 10^(-4)$], [$2.85 dot 10^(-5)$],
    // Riga v3
    [v3], [6.219 s], [1.816 s], [3.43$times$], [0.86], [$5.80 dot 10^(-5)$], [$2.71 dot 10^(-5)$],
    // Riga v4
    [v4], [5.144 s], [1.416 s], [3.63$times$], [0.91], [$3.91 dot 10^(-4)$], [$2.85 dot 10^(-5)$],
    // Riga v5
    [v5], [5.078 s], [1.419 s], [3.58$times$], [0.89], [$3.91 dot 10^(-4)$], [$2.85 dot 10^(-5)$],
  )
]

A $p = 1$, `v1` coincide esattamente con il riferimento (`MaxError` e `RMSE` nulli), mentre gli scarti di `v2`/`v3` (`MaxError` $5.0 dot 10^(-5)$, `RMSE` $1.99 dot 10^(-6)$) e `v4`/`v5` (`MaxError` $1.6 dot 10^(-5)$, `RMSE` $4.31 dot 10^(-6)$) derivano dallo spostamento della divisione `/ nvalues` fuori dal ciclo interno (solo in `ac` per `v2`/`v3`, anche in `var` per `v4`/`v5`). A $p = 4$, il `MaxError` è invariante su tutte e 10 le ripetizioni e anche l'`RMSE` varia al più dalla quarta cifra significativa nelle versioni con `reduction` su `ac` (`v1`, `v3`) o su `var` con leggero riordino (`v2`). Le versioni `v4` e `v5` esibiscono metriche identiche, confermando che il centramento _in-place_ è numericamente equivalente all'uso del vettore ausiliario `centered`.

L'`RMSE` rimane molto simile in tutte e cinque le varianti, mentre il `MaxError` delle versioni a grana grossa`v2`, `v4`, `v5` è circa sette volte superiore rispetto a quelle a grana fine `v1`, `v3`; una spiegazione coerente con la struttura del codice è che nelle varianti a grana grossa `var` viene ridotta in parallelo mentre `ac` viene accumulata sequenzialmente (anche a $h = 0$), mentre in `v1`/`v3` entrambe usano la stessa `reduction` sul ciclo $i$. Tali scostamenti riflettono comunque la non associatività della somma in singola precisione (`float`) su circa $10^6$ campioni rispetto al riferimento sequenziale anch'esso in `float`; per una stima dell'errore numerico assoluto occorrerebbe confrontare tutti i risultati con un riferimento in `double`.
