// I test OpenMP e MPI sono stati eseguiti sul cluster del dipartimento (partizione rtx2080, nodi da 4 core), e le due analisi sono indipendenti.

== Confronto delle prestazioni e scalabilità
Dai test effettuati, emerge che le versioni OpenMP e MPI ottimizzate hanno prestazioni simili fino a 4 core, con tempi di esecuzione quasi identici, come possiamo vedere in @graphs, ($T_1 = 5.08 " s"$ vs $5.09" s"$; a 4 thread $1.42" s"$ con efficienza $0.89$ per OpenMP contro $1.38" s"$ con efficienza $0.92$ per MPI). Questo è dovuto al fatto che entrambe le versioni eseguono lo stesso kernel senza branch su 4 core dello stesso nodo.

Andando oltre i 4 core, OpenMP si ferma al limite fisico del singolo nodo, mentre MPI sfrutta il secondo nodo riducendo il tempo fino a circa $1.12" s"$ con 8 processi (speedup 4.55$times$). Tuttavia, l'efficienza cala da $0.92$ ($p = 4$) a $0.57$ ($p = 8$), con un rallentamento a $p = 5$ ($1.55$ s) la cui causa non è stata identificata; il tempo complessivo è comunque dettato dal processo più lento.

== Overhead di memoria e comunicazione
// Overhead: memoria replicata, Bcast e Gatherv (2048 float, circa 8 KB).

OpenMP v5 ha un'impronta minima, poiché condivide in lettura l'array signal centrato in-place e alloca solo il vettore coef di dimensione $M$. Al contrario, MPI deve replicare l'intero segnale nella memoria privata di ciascun rank ($Theta(P dot N)$ complessivo), perché ogni lag $h$ accede all'intero array.

MPI richiede il broadcast iniziale (`MPI_Bcast`, escluso dalle misure ma presente nell'esecuzione reale) e la raccolta finale dei risultati (`MPI_Gatherv`), oltre al ricalcolo locale di media e varianza su ogni processo ($Theta(N)$ operazioni ridondanti) per evitare ulteriori comunicazioni collettive.

== Punti di forza e scelte architetturali
// // Limiti: misure senza ottimizzazioni, p massimo 8, weak scaling non svolto se decidi di non farlo (io lo consiglio).
Non sono stati prefissati vincoli architetturali, sono accettati qualsiasi valore di `N`, `M ≤ N` e `p > M`, grazie a `local_shifts = 0`, inoltre le misure sono state svolte senza ottimizzazioni del compilatore.


// Gli $M$ lag sono indipendenti, quindi OpenMP e MPI usano la stessa decomposizione. In MPI la comunicazione si riduce a due `MPI_Bcast` e una `MPI_Gatherv`, e fino a 4 processi l'efficienza resta circa 0.9, come in OpenMP.

// Le misure usano un solo input (circa $10^6$ campioni, 2048 lag) e sono svolte senza ottimizzazioni del compilatore. Con MPI si sono usati al massimo 8 processi su due nodi. Non sono stati valutati il weak scaling e il costo della `MPI_Bcast`, esclusa dai tempi.
