== Confronto delle prestazioni e scalabilità

Per confrontare le diverse versioni, sono stati effettuati dei test di scalabilità e prestazioni, confrontando i tempi di esecuzione e lo speedup ottenuto con diverse configurazioni di thread. I risultati sono ottenuti eseguendo il programma tramite uno script bash `test.sh` registrando i dati su $10$ esecuzioni indipendenti per ogni numero di thread ($p in {1, 2, 3, 4}$). È stata verificata la correttezza numerica monitorando l'errore massimo e il Root Mean Square Error (RMSE) rispetto alla versione seriale di riferimento.
I risultati sono salvati in un file di log `execution-time.log` e successivamente elaborati tramite uno script Python `analytics.ipynb` per generare i grafici dei tempi di esecuzione, dello speedup ed efficienza.


=== Analisi e Confronto delle versioni OpenMP
Dall'evoluzione del codice emergono due concetti chiave per le prestazioni su architetture a memoria condivisa:

1. *Grana grossa:* distribuendo il ciclo sugli shift $h$, i thread lavorano in modo indipendente e si sincronizzano solo alla fine del ciclo.
2. *Ottimizzazione del ciclo interno:* la sostituzione del modulo e il centramento anticipato riducono il tempo con 1 thread da 8.93 s (`v1`) a 5.08 s (`v5`). Le misure sono state svolte senza ottimizzazioni del compilatore.

#figure(
  image("plots_omp.pdf"),
  caption: [
   Diagramma di confronto dei tempi di esecuzione tra le versioni OpenMP testate.
  ],
)<omp-time>

Come mostrato nel grafico dei tempi @omp-time, si osserva una netta riduzione del tempo di calcolo nel passaggio da `v1` a `v5`. La versione finale `v5` registra il minor tempo assoluto sia ad $1$ thread ($5.08 text("s")$) sia a $4$ thread ($1.42 text("s")$), evidenziando l'impatto combinato dell'ottimizzazione sequenziale e del parallelismo.

Nel grafico dello Speedup, si nota come le versioni dalla `v2` alla `v5` mostrino un fattore di accelerazione apparente superiore al limite teorico ideale di $4times$ su $4$ thread (_speedup superlineare_). Tale comportamento è giustificato da due fattori principali:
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

== Analisi e Confronto delle versioni MPI

// Risultati: MPI base e ottimizzato, speedup ed efficienza, il calo a p = 5 e lo sbilanciamento tra rank, di causa non identificata. Le tre frasi che ci sono ora vanno scritte come paragrafo.

#figure(
  image("plots_mpi.pdf"),
  caption: [
   Diagramma di confronto dei tempi di esecuzione tra le versioni OpenMP testate.
  ],
)<mpi-graphs>


== Analisi e Confronto tra OpenMP e MPI
// Confronto tra OpenMP e MPI: quasi uguali fino a 4; MPI può usare due nodi.
#figure(
  image("plots_omp_mpi.pdf"),
  caption: [
   Diagramma di confronto dei tempi di esecuzione tra le versioni OpenMP testate.
  ],
)<graphs>

== Overhead di memoria e comunicazione
// Overhead: memoria replicata, Bcast e Gatherv (2048 float, circa 8 KB).

== Punti di forza e scelte architetturali
// Limiti: misure senza ottimizzazioni, p massimo 8, weak scaling non svolto se decidi di non farlo (io lo consiglio).