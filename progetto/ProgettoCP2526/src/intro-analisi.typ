== Analisi dei cicli e delle dipendenze
Il calcolo dell'autocorrelazione si articola in tre fasi logiche:
1. Lettura dell'input del segnale da file: le operazioni I/O se fossero gestite su memoria condivisa non sarebbero thread-safe e la loro concorrenza porterebbe a race condition. Per questo motivo, la lettura del segnale è stata implementata in maniera sequenziale.

2. Calcolo della media e varianza: sono due cicli di accumulo indipendenti di lunghezza N. Dato che non presenta dipendenze tra le iterazioni diverse, può essere parallelizzato.

3. Calcolo dei coefficienti di autocorrelazione:
	- ciclo esterno su $h in [0, "max_shifts" - 1]$: itera su `lag`, calcolando il coefficiente che dipende dal segnale originale e dalla varianza in modo indipendente dagli altri coefficienti; dunque può essere parallelizzato.
	- ciclo interno su $i in [0, N - 1]$: fa una sommatoria circolare dei prodotti, si ha quindi una dipendenza di accumulo sulla autocovarianza.

Resta quindi da considerare le possibili scelte implementative per il calcolo dei coefficienti di autocorrelazione. In particolare se si parallelizza il ciclo interno (a grana fine) tramite riduzioni sulla sommatoria, può portare a l'esecuzione di barriere implicite, considerando che $"max_shifts" = 2048$ si avrebbe un overhead di sincronizzazione degradando la scalabilità. Invece, parallelizzando il ciclo esterno (a grana grossa) si ha la creazione di un'unica regione parallella dove ciascun thread elabora in autonomia il proprio blocco senza dipendenze con gli altri thread, evitando overhead di sincronizzazione e garantendo una scalabilità ottimale.