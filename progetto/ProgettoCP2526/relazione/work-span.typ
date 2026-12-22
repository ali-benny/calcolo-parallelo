= Analisi delle dipendenze, work e span

L'analisi riguarda la versione più ottimizzata di OpenMP, escludendo l'I/O. $N$ è il numero di campioni (`nvalues`), $M$ il numero di lag (`maxshifts`, con $M <= N$). Si numerano le istruzioni dei cicli:

```c
for (i = 0; i < N; i++)
    mean += signal[i];                        // S1
for (i = 0; i < N; i++) {
    signal[i] -= mean;                        // S2
    var += signal[i] * signal[i];             // S3
}
for (h = 0; h < M; h++) {
    float ac = 0.0f;
    for (i = 0; i < N; i++)                   // diviso in due cicli nel codice
        ac += signal[i] * signal[(i+h) % N];  // S4
    coef[h] = (ac / N) / var;                 // S5
}
```

// == Dipendenze
#let it(t, ..s) = box(
  stroke: 0.6pt + gray.darken(20%),
  radius: 3pt,
  inset: 3pt,
  align(center, stack(spacing: 2pt, t, ..s)),
)
#let riga(..c) = grid(columns: c.pos().len(), column-gutter: 5pt, align: horizon, ..c)

#figure(
  {
    set text(size: 9pt)
    grid(
      columns: (auto, auto),
      column-gutter: 12pt,
      align: horizon,
      stack(spacing: 8pt,
        riga([Ciclo 1], it($i=0$, [S1]), [$arrow.l$], it($i=1$, [S1]), [$arrow.l$], it($i=2$, [S1])),
        riga([Ciclo 2], it($i=0$, [S2], [$arrow.t$], [S3]), [$arrow.l$ #text(size: 0.85em)[(S3)]],
          it($i=1$, [S2], [$arrow.t$], [S3]), [$arrow.l$ #text(size: 0.85em)[(S3)]],
          it($i=2$, [S2], [$arrow.t$], [S3])),
      ),
      riga([Ciclo 3],
        it($h=0$, [S4 ($i=0$)], [$arrow.t$], [S4 ($i=1$)], [$arrow.t$], [$dots.v$], [S5]),
        it($h=1$, [S4 ($i=0$)], [$arrow.t$], [S4 ($i=1$)], [$arrow.t$], [$dots.v$], [S5]),
        [$dots.c$]),
    )
  },
  caption: [Dipendenze RAW.],
) <dip>

Come mostrato in @dip:
- S1, S3 e S4 hanno una dipendenza RAW _loop-carried_ sull'accumulatore (`mean`, `var`, `ac`). Per S1 e S3 si risolve con `reduction`.
- S3 dipende da S2 nella stessa iterazione (_loop-independent_), quindi non impedisce la parallelizzazione.
- Le iterazioni su $h$ non dipendono tra loro (`ac` è privata): il ciclo esterno si parallelizza direttamente.
- Tra i cicli, S2 richiede il valore finale di `mean`, S4 il segnale centrato e S5 il valore finale di `var`.

== Work e span

Si assume costo $Theta(1)$ per le operazioni elementari, riduzioni ad albero e costo trascurabile per la creazione dei thread.

#align(center, {
  set text(size: 9pt)
  table(
  columns: 3, align: (left, center, center),
	stroke: (x, y) => if y == 0 { (bottom: 1pt + black) } else { 0.5pt + gray },
	fill: (x, y) => if y == 0 { rgb("f0f0f0") } else { none },
  [*Fase*], [*Work*], [*Span*],
  [Media], [$Theta(N)$], [$Theta(log N)$],
  [Centramento e varianza], [$Theta(N)$], [$Theta(log N)$],
  [Coefficienti], [$Theta(M N)$], [$Theta(N)$],
  [*Totale*], [$Theta(M N)$], [$Theta(N)$],
)})

Lo span dei coefficienti è $Theta(N)$ perché gli $M$ lag sono indipendenti, mentre ciascuno è una catena di $N$ accumuli eseguita da un solo thread. Il grado di parallelismo, cioè lo speedup massimo teorico, è
$ "Work" / "Span" = Theta(M N) / Theta(N) = Theta(M) $

Con $P = M$ processori il tempo è $T_P = Theta(N)$, da cui:
- speedup $S = Theta(M N) \/ Theta(N) = Theta(M)$;
- efficienza $E = S \/ P = Theta(1)$;
- costo $P dot T_P = Theta(M N)$, dello stesso ordine del work: l'algoritmo è _cost-optimal_.

Nelle misure $P <= 4 << M = 2048$, quindi ci si attende uno speedup quasi lineare, coerente con il valore 3.58 ottenuto con 4 thread.

La versione a grana fine (`v1`) esegue gli $M$ lag in sequenza, ciascuno con una riduzione: lo span è $Theta(M log N)$. È minore di $Theta(N)$ se $M log N << N$, ma introduce una sincronizzazione per ogni lag.