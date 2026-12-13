== Analisi Work e Span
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