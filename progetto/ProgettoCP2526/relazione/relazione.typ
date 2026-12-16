#set page(paper: "a4", margin: (x: 1.75cm, y: 2.2cm), numbering: "1")
#set text(font: "Inter", lang: "it", size: 10.5pt)
#set par(justify: true)
#show heading: set text(font: ("Lora"),  lang: "it")

#align(center)[
  #text(font: "Lora", weight: "bold", size: 18pt)[Progetto di Calcolo Parallelo 2025/2026] \
  #v(2pt)
  #text(size: 12pt)[Alice Benatti, matr. 0001241469] \
  #text(size: 10pt, fill: luma(100))[20/12/2026]
]

= Introduzione
// La sezione "Introduzione" conterrà una sintetica introduzione (indicativamente, 1-2 paragrafi) del lavoro che è stato svolto. Non serve ripetere le specifiche del progetto. È ovviamente possibile aggiungere altre sezioni oltre a quelle indicate qui.
Il correlogramma è una funzione matematica che misura la correlazione tra un segnale e una sua versione ritardata nel tempo. In questo progetto, l'obiettivo principale è stato implementare un algoritmo per calcolare il correlogramma di un segnale utilizzando tecniche di parallelizzazione, al fine di migliorare le prestazioni computazionali. Sono state esplorate diverse strategie di parallelizzazione, tra cui OpenMP e MPI, per confrontare le loro efficienze e scalabilità.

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