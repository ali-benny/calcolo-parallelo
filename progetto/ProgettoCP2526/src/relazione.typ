#set page(paper: "a4", margin: (x: 2cm, y: 2.5cm), numbering: "1")
#set text(font: "Inter", lang: "it", size: 11pt)
#set par(justify: true)
#show heading: set text(font: ("Alice"))

#align(center)[
  #text(font: "Alice", size: 18pt)[Progetto di Calcolo Parallelo 2025/2026] \
  #v(2pt)
  #text(size: 12pt)[Alice Benatti, matr. 0001241469] \
  #text(size: 10pt, fill: luma(100))[dd/mm/2026]
]

#v(1cm)

= Introduzione
// La sezione "Introduzione" conterrà una sintetica introduzione (indicativamente, 1-2 paragrafi) del lavoro che è stato svolto. Non serve ripetere le specifiche del progetto. È ovviamente possibile aggiungere altre sezioni oltre a quelle indicate qui.
// 
// TODO: Analisi Work/Span teorica: Riporta l'analisi teorica come richiesto dalle specifiche.
#include "intro-analisi.typ"

= Versione OpenMP
#include "omp.typ"

= Versione MPI
// Descrivere come il programma è stato parallelizzato sfruttando il parallelismo a memoria distribuita fornito da MPI, oppure il parallelismo massivo CUDA (solo uno dei due, a scelta). Analizzare le prestazioni della soluzione proposta.
#lorem(100)

= Conclusioni
// Eventuali conclusioni, discussione generale dei risultati, discussione generale sul modello ecc.
#lorem(150)
== Confronto delle prestazioni e scalabilità

== Overhead di memoria e comunicazione

== Punti di forza e scelte architetturali

= Riferimenti bibliografici
// Nel caso in cui si sia consultata della documentazione, è utile indicarla nei riferimenti bibliografici. Ogni riferimento deve essere numerato, ed è necessario richiamarlo almeno una volta nel testo. Nel caso in cui non si sia consultata documentazione particolare, questa sezione può essere omessa.