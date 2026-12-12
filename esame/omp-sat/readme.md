# Risolutore SAT per forza bruta
### [Moreno Marzolla](https://www.unibo.it/sitoweb/moreno.marzolla)
### Ultimo aggiornamento: 2025-11-05

Il problema di soddisfacibilità booleana (SAT Problem) chiede se esiste
un assegnamento delle variabili booleane $x_1, \ldots, x_n$ che renda
vera una data espressione booleana. In questo esercizio consideriamo
espressioni booleane in _Forma Normale Congiuntiva_ (CNF), il che significa
che l'espressione è la congiunzione (operatore logico _and_) di clausole
che a loro volta sono la disgiunzione (operatore logico _or_) di variabili
(eventualmente negate). Per esempio, la seguente espressione con le variabili $x_1,
x_2, x_3, x_4$ è in CNF:

$$
(x_1 \vee \neg x_2 \vee x_4) \wedge
(\neg x_2 \vee x_3) \wedge
(\neg x_1 \vee x_2 \vee \neg x_4)
$$

L'espressione sopra ha tre _clausole_, cioè $(x_1 \vee \neg x_2
\vee x_4)$, $(\neg x_2 \vee x_3)$ e $(\neg x_1 \vee x_2 \vee \neg
x_4)$.

Un assegnamento di $n$ variabili booleane $x_1, x_2, \ldots, x_n$ può essere
codificato come un valore binario $v = (x_n \cdots x_2 x_1)$. In questo esercizio
sviluppiamo un risolutore SAT parallelo che prova tutti i $2^n$
assegnamenti e conta il numero di soluzioni, cioè il numero di
assegnamenti che rendono l'espressione booleana vera.

Per rendere l'approccio meno inefficiente, è importante usare una
rappresentazione opportuna dell'espressione booleana, in modo che possa
essere valutata rapidamente. A tal fine, supponiamo che ci siano al più
30 variabili booleane, così che un assegnamento possa essere codificato
in un valore `int` senza overflow (vedi il codice).

Rappresentiamo un problema SAT come una coppia di array interi `x[]` e
`nx[]` di lunghezza `nclauses`. `x[i]` e `nx[i]` rappresentano la _i_-esima
clausola nel modo seguente. Le cifre binarie di `x[i]` corrispondono alle
variabili che non sono negate nella _i_-esima clausola; le cifre binarie
di `nx[i]` corrispondono alle variabili che sono negate nella _i_-esima
clausola.

Per esempio, se la _i_-esima clausola è:

$$
x_1 \vee x_3 \vee \neg x_4 \vee \neg x_5 \vee x_7
$$

allora $x_1, x_3, x_7$ non sono negate, e quindi il primo, il terzo e il
settimo bit di `x[i]` saranno impostati a uno (il primo bit è il più a
destra); similmente, $x_4, x_5$ sono negate, e quindi il quarto e il quinto
bit di `nx[i]` saranno impostati a uno:

         x[i] = 1000101_2 = 69_10
        nx[i] = 0011000_2 = 24_10

(qui _2 e _10 denotano rispettivamente base due e base dieci). Si noti che
i letterali sono indicizzati a partire da uno. Questa rappresentazione ha
il vantaggio che la valutazione di una clausola può essere fatta in tempo
costante. Lasciamo che le cifre binarie di un intero `v` rappresentino
l'assegnamento dei letterali. Allora, la clausola _i_ è vera se e solo se

        (v & x[i]) | (~v & nx[i])

is nonzero.

Per esempio, consideriamo l'assegnamento

$$
x_1 = x_3 = x_4 = x_5 = 0 \qquad
x_2 = x_6 = x_7 = 1
$$

Questo assegnamento può essere codificato come un intero `v` la cui
rappresentazione binaria è:

$$
        v = (x_7 x_6 x_5 x_4 x_3 x_2 x_1)_2 = 1100010_2
$$
e usando i valori di `x` e `nx` sopra, otteniamo:

```
(v & x[i]) | (~v & nx[i]) =
(1100010 & 1000101) | (0011101 & 0011000) ==
1000000 | 0011000 ==
1011000
```

che è non nullo, e quindi con l'assegnamento sopra la clausola è vera.

Per compilare:

        gcc -fopenmp -Wall -Wpedantic omp-sat.c -o omp-sat

Per eseguire:

        ./omp-sat queens-05.cnf

## Formato di input

Il programma legge un problema SAT in formato DIMACS CNF (la
specifica si trova
[qui](https://www.cs.ubc.ca/~hoos/SATLIB/Benchmarks/SAT/satformat.ps)). In sostanza,
è un file di testo con la seguente struttura:

```
% comment
% another comment
p cnf L C
clause_0
clause_1
...
clause_C-1
```

dove `L` è il numero di letterali unici usati nelle clausole, `C` è il
numero di clausole, e ogni clausola è una lista di interi che rappresentano
l'indice base-1 dei letterali nella clausola; un indice negativo significa
che il letterale è negato.

Per esempio, la CNF:

$$
(x_1 \vee \neg x_2 \vee x_4) \wedge
(\neg x_2 \vee x_3) \wedge
(\neg x_1 \vee x_2 \vee \neg x_4)
$$

è descritta nel formato DIMACS CNF come:

```
p cnf 4 3
1 -2 4 0
-2 3 0
-1 2 -4 0
```

## File

- [omp-sat.c](omp-sat.c)
- Alcuni file di input: [queens-05.cnf](queens-05.cnf), [uf20-01.cnf](uf20-01.cnf), [uf20-077.cnf](uf20-077.cnf)
