X barrato : è la media della varianza

$X_(i + h)$


Con `make test` posso provare a testare i valori nella versione pulita e rumorosa


Scalabilità ed efficienza dei programmi: calcolare speedup ed efficienza basati sul work-clock time, da misurare ecc.

Analisi di work/span: teorico, tipo gli esercizi.

Sono graditi diagrammi e schemi nella relazione. Come interagiscono le componenti...

"Adeguatamente commentati" != riga per riga 

Inizia a correggere dalla relazione -> curarla molto bene!

! tutte le parti relative ad I/O devono essere mantenute così.

! Nell'analisi del tempo, devo valutare solo quello che ho fatto io non I/O. Come detto a lezione.

---
Se si vuole usare `restrict` bisogna essere sicuri di starlo usando bene,
questo per dire in generale, se uso qualcosa devo farlo bene, se no vengono assegnate delle penalità e abbassata la valutazione, non è detto che tutto quello che è usato, anche se extra, abbia una buona valutazione.

È importante fare bene la parte standard, se poi si va oltre okay ma deve essere fatto bene.

```c
// usando `restrict`: non ci saranno altri puntatori che punteranno all'area di memoria di v
float vecsum(const float restrict *v, int n)
{
    float s = 0;
    for (int i = 0; i < n; i++) {
        s += v[i];
    }
    return;
}
```
