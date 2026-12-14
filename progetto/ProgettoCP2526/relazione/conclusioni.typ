== Confronto delle prestazioni e scalabilità

== Analisi e Confronto tra OpenMP e MPI
// Confronto tra OpenMP e MPI: quasi uguali fino a 4; MPI può usare due nodi.
#figure(
  image("plots_omp_mpi.pdf"),
  caption: [
   Diagramma di confronto dei tempi di esecuzione, speedup ed efficienza tra le versioni OpenMP e MPI testate.
  ],
)<graphs>

== Overhead di memoria e comunicazione
// Overhead: memoria replicata, Bcast e Gatherv (2048 float, circa 8 KB).

== Punti di forza e scelte architetturali
// Limiti: misure senza ottimizzazioni, p massimo 8, weak scaling non svolto se decidi di non farlo (io lo consiglio).