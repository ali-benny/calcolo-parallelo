#set page(paper: "a4", margin: (x: 1.75cm, y: 2.2cm), numbering: "1")
#set text(font: "Inter", lang: "it", size: 10.5pt)
#set par(justify: true)
#show heading: set text(font: ("Lora"),  lang: "it")

#align(center)[
  #text(font: "Lora", weight: "bold", size: 16pt)[Progetto di Calcolo Parallelo 2025/2026] \
  #v(2pt)
  #text(size: 12pt)[Alice Benatti, matr. 0001241469] \
  #text(size: 10pt, fill: luma(100))[20/12/2026]
]

= Introduzione
// La sezione "Introduzione" conterrà una sintetica introduzione (indicativamente, 1-2 paragrafi) del lavoro che è stato svolto. Non serve ripetere le specifiche del progetto. È ovviamente possibile aggiungere altre sezioni oltre a quelle indicate qui.
Il correlogramma è il grafico dei coefficienti di autocorrelazione di un segnale in funzione del ritardo (_lag_) $h$. Come nel codice seriale di riferimento, in questo progetto si calcola l'_autocorrelazione circolare_: per ogni lag $h in [0, M)$, il segnale è traslato con _wrap-around_ periodico (`(i + h) % N`), quindi ogni lag coinvolge tutti gli $N$ campioni. L'obiettivo è parallelizzare questo calcolo in OpenMP e MPI per confrontarne prestazioni, efficienza e scalabilità.

== Ambiente di prova

I test sono stati eseguiti sul cluster HPC del dipartimento (partizione `rtx2080`, due nodi da 4 core fisici), compilando senza flag di ottimizzazione (`-O`). L'input contiene $N approx 10^6$ campioni `float` con $M = 2048$ lag. L'analisi è di _strong scaling_, con misure separate per OpenMP ($p in {1, 2, 3, 4}$) e MPI ($p in {1, ..., 8}$): per ogni configurazione si riporta la mediana di 10 esecuzioni e si calcolano _speedup_ ed efficienza rispetto alla stessa versione con $p = 1$. In entrambi i casi i tempi escludono lettura e scrittura su disco.

= Versione OpenMP <omp>
#include "omp.typ"

#include "work-span.typ"

= Versione MPI <mpi>
// Descrivere come il programma è stato parallelizzato sfruttando il parallelismo a memoria distribuita fornito da MPI, oppure il parallelismo massivo CUDA (solo uno dei due, a scelta). Analizzare le prestazioni della soluzione proposta.
#include "mpi.typ"


= Conclusioni <conclusioni>
// Eventuali conclusioni, discussione generale dei risultati, discussione generale sul modello ecc.
#include "conclusioni.typ"

// = Riferimenti bibliografici
// Nel caso in cui si sia consultata della documentazione, è utile indicarla nei riferimenti bibliografici. Ogni riferimento deve essere numerato, ed è necessario richiamarlo almeno una volta nel testo. Nel caso in cui non si sia consultata documentazione particolare, questa sezione può essere omessa.