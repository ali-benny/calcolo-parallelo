1. === Evoluzione delle versioni OpenMP

==== v1 — Baseline (parallelizzazione base)

*Idea:* applicazione diretta di OpenMP senza ristrutturare l'algoritmo sequenziale originale.

*Caratteristiche:* il codice calcola media e varianza in tempo reale o ad ogni iterazione, mantenendo l'operatore modulo (`%`) oppure controlli condizionali (`if`) nel loop interno per gestire l'indicizzazione circolare.

*Prestazioni e limiti:* la versione mostra un elevato overhead di calcolo e di sincronizzazione; le diramazioni logiche impediscono una buona vettorializzazione SIMD da parte del compilatore.

==== v2 — Fine-grained vs coarse-grained (parallelizzazione del ciclo esterno)

*Idea:* spostare la direttiva `#pragma omp parallel for` solo sul ciclo esterno degli shift $h$, cioè su una parallelizzazione a grana grossa (coarse-grained).

*Differenza rispetto a v1:* riduce in modo drastico l'overhead di apertura/chiusura delle regioni parallele e delle barriere di sincronizzazione rispetto a tentativi di parallelizzazione sul ciclo interno con `reduction`.

*Risultato:* lo speedup a 4 thread aumenta oltre $5x$ rispetto alla baseline v1, mostrando una prima forte scalabilità.

==== v3 — Pre-calcolo della media e della varianza (ottimizzazione sequenziale)

*Idea:* scomporre il calcolo dell'autocorrelazione in fasi distinte:

#enum(
  [calcolo della media $bar{X}$ con `reduction(+:mean)`],
  [pre-centering dei dati e calcolo della varianza $c_0$],
  [calcolo dell'autocovarianza $c_h$ sui dati già centrati],
)

*Differenza rispetto a v2:* elimina le sottrazioni ridondanti `signal[i] - mean`, ripetute $N times text(max_"shifts")$ volte nei cicli interni.

*Risultato:* il tempo di esecuzione sequenziale ad 1 thread scende da $8.90 text{ s}$ di v1 a $6.32 text{ s}$.

==== v4 — Eliminazione dei branch e dell'operatore modulo (%)

*Idea:* ristrutturare il ciclo interno dell'autocovarianza per gestire l'indicizzazione circolare senza diramazioni condizionali.

*Differenza rispetto a v3:* il ciclo interno di lunghezza $N$ viene diviso in due sotto-cicli contigui:

#enum(
  [*Ciclo 1:* da $i = 0$ a $N - h - 1$, accedendo a `signal[i + h]` senza toccare il limite dell'array],
  [*Ciclo 2:* da $i = N - h$ a $N - 1$, accedendo a `signal[i + h - N]` per gestire il wrap-around],
)

*Risultato:* si azzerano le istruzioni di salto (`branching`), migliorando il pipelining e favorendo l'ottimizzazione dei registri CPU. Inoltre, il tempo sequenziale scende a $5.15 text{s}$ e a 4 thread a $1.54 text{ s}$.

==== v5 — In-place centering e unico ciclo contiguo (ghost cells / padding / signal extension)

*Idea:* minimizzare gli overhead di memoria e degli iteratori.

*Differenza rispetto a v4:* sovrascrive il segnale in-place per evitare riallocazioni inutili; estende/duplica il prefisso del segnale in coda, con una lunghezza $N + text{max_"shifts"}$, così da trasformare il calcolo dell'autocorrelazione per qualsiasi shift $h$ in un unico ciclo contiguo in memoria da $0$ a $N-1$.

*Risultato:* il prefetcher della CPU lavora in modo più efficiente e si ottiene il minor tempo assoluto di calcolo: $5.09 text{ s}$ ad 1 thread e $1.50 text{ s}$ a 4 thread.

In sintesi, l'evoluzione mostra un chiaro percorso di ottimizzazione: da una parallelizzazione diretta del codice sequenziale, si passa a una ristrutturazione del kernel per eliminare branch, modulo e ridondanze, fino a ottenere un ciclo contiguo, cache-friendly e più facilmente ottimizzabile dal compilatore e dall'hardware.
