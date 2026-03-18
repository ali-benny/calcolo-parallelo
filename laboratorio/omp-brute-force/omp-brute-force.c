/****************************************************************************
 *
 * omp-brute-force.c - Brute-force password cracking
 *
 * Copyright (C) 2017--2022, 2024, 2025 Moreno Marzolla
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 *
 ****************************************************************************/

/***
% Brute-force password cracking
% [Moreno Marzolla](https://www.unibo.it/sitoweb/moreno.marzolla)
% Last updated: 2025-10-30

![[DES cracker board](https://en.wikipedia.org/wiki/EFF_DES_cracker) developed in 1998 by the Electronic Frontier Foundation (EFF); this device can be used to brute-force a DES key. The original uploader was Matt Crypto at English Wikipedia. Later versions were uploaded by Ed g2s at en.wikipedia - CC BY 3.0 us, <https://commons.wikimedia.org/w/index.php?curid=2437815>.](des-cracker.jpg)

The program [omp-brute-force.c](omp-brute-force.c) contains an
encrypted message stored in the array `enc[]` of length 64.  The
message has been encrypted using the _XOR_ algorithm, which applies
the "exclusive or" (xor) operator between the plaintext and the
encryption key. The _XOR_ algorithm is not secure, unless the key is
truly random and has the same length of the plaintext; however, it is
"good enough" for this exercise.

_XOR_ is a _symmetric_ encryption algorithm, meaning that the same key
is used for encryption and decryption. The function `xorcrypt(in, out,
n, key, keylen)` encrypts or decrypts a message with a given key. To
encrypt, `in` pointw to the plaintext and `out` to a memory buffer
where the ciphertext will be stored. To decrypt, `in` points to the
ciphertext and `out` to a memory buffer where the plaintext will be
stored.

The parameters are as follows:

- `in` points to the source message. This buffer does not need to be
  zero-terminated since it may contain an encrypted message.

- `out` points to a memory buffer of at least $n$ Bytes (the same
  length of the source message), that must be allocated by the caller.
  At the end, this buffer contains the source message that has been
  encrypted/decrypted with the encryption key.

- `n` is the length, in Bytes, of the source message.

- `key` points to the encryption/decryption key. The key is a sequence
  of arbitrary bytes, and therefore does not need to be
  zero-terminated.

- `keylen` is the length of the encryption/decryption key.

The _XOR_ algorithm will happily decrypt any message with any key; if
the key is not correct, the decrypted message will not make any
sense.

For this exercise we know that the plaintext is a zero-terminated
ASCII string that begins with `0123456789`. We also know that the
encryption key is a sequence of 8 ASCII numeric characters; therefore,
the key is a string from `"00000000"` and `"99999999"`. The goal is to
write a program to brute-force the key using OpenMP. The program
should try every key until a valid message is found, i.e., a message
that begins with `0123456789`. At the end, the program must print the
plaintext, which is a famous quote from [an old
film](https://en.wikipedia.org/wiki/WarGames).

The main loop can not be parallelized with the `omp for` construct
(why?). Therefore, we use `omp parallel` and manually partition the
key space among threads. Remember that `omp parallel` can be applied
to a _structured block_, i.e., a block with a single entry and a
single exit point. Therefore, the thread who finds the correct key can
not exit the block using `return`, `break` or `goto` (the compiler
gives a compile-time error). Howver, we need to terminate the program
at most shortly after the correct key is found. How?

One possible solution is to use a shared variable `found`, whose
initial value is 0; the thread that finds the key sets `found = 1` so
everybody knows that the computation can terminate.

## The OpenMP memory model

To do so correctly we need to understand the [OpenMP memory
model](https://www.openmp.org/spec-html/5.2/openmpse4.html#x17-160001.4). In
short, OpenMP threads share a common memory, but each thread may have
a different _temporary view_ of the common memory, which is not
required to be always consistent with the content of the common
memory. This implies that when a thread updates a variable, the update
may reside for some time into the temporary view; likewise, when a
thread reads the content of a variable, the data might come from the
temporary view rather than the common memory.

The temporary view is just an abstraction that accounts for possible
compiler optimizations. For example, the compiler may keep the value
of some variable `a` into a register; therefore, a thread might update
`a`, but the update might not be propagated to other threads keeping
`a` into a register.

OpenMP provides an explicit `omp flush` directive that ensures that
the temporary view is consistent. Specifically, the directive:

        #pragma omp flush(a)

ensures that the value of `a` is consistent on both the temporary view
and shared memory. The

        #pragma omp flush

directive does the same for all shared variables currently in the
scope.

Flush operations are implied at synchronization points, e.g., at the
end of parallel regions, after a `omp barrier` construct, at the entry
or exit of `critical` or `atomic` regions, and so on. In other cases,
it might be necessary to insert an explicit flush.

Compile with:

        gcc -std=c99 -Wall -Wpedantic -fopenmp omp-brute-force.c -o omp-brute-force

Run with:

        OMP_NUM_THREADS=2 ./omp-brute-force

**Note**: the execution time of the parallel program might change
irregularly depending on $P$. Why?

## Files

- [omp-brute-force.c](omp-brute-force.c)

***/

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <assert.h>
#include <omp.h>

/* Decrypt `enc` of length `n` bytes into buffer `dec` using `key` of
   length `keylen`. The encrypted message, decrypted messages and key
   are treated as binary blobs; hence, they do not need to be
   zero-terminated.

    // in: contiene il messaggio da cifrare
    // out: buffer dove mettere il messaggio decifrato
    // n: lunghezza del messaggio da cifrare
    // key: chiave di cifratura/decifratura
    // keylen: lunghezza della chiave di cifratura/decifratura

   Do not modify this function. */
void xorcrypt(const char *in, char *out, int n, const char *key, int keylen)
{
    for (int i = 0; i < n; i++)
    {
        // byte della chiave vengono in continuazione riusati
        out[i] = in[i] ^ key[i % keylen];
    }
}

/*
    in termini di pattern si basa sul balancing parallel
*/
int main(void)
{
    const int KEY_LEN = 8; //: chiave numerica di 8 cifre ASCII, da "00000000" a "99999999" === spazio delle chiavi
    /* encrypted message */
    const char enc[] = {
        4, 1, 0, 1, 0, 1, 4, 1,
        12, 9, 115, 18, 71, 64, 64, 87,
        90, 87, 87, 18, 83, 85, 95, 83,
        26, 16, 102, 90, 81, 20, 93, 88,
        88, 73, 18, 69, 93, 90, 92, 95,
        90, 87, 18, 95, 91, 66, 87, 22,
        93, 67, 18, 92, 91, 64, 18, 66,
        91, 16, 66, 94, 85, 77, 28, 54};
    const int msglen = sizeof(enc);
    const char check[] = "0123456789"; /* the correctly decrypted message starts with these characters */ // dopo segue una stringa
    const int CHECK_LEN = strlen(check);
    const int n = 100000000;                     /* number of possible keys */
    char key[KEY_LEN + 1];                       /* sprintf will output the trailing \0, so we need one byte more for the key */
    int k; /* numeric value of the key to try */ //: da trasformare in stringa con sprintf, ad esempio 1234 diventa "00001234"

    int found = 0;                      //: quando abbiamo trovato la chiave
    char *out = (char *)malloc(msglen); /* where to put the decrypted message */
    assert(out != NULL);                //! se out è NULL, significa che malloc ha fallito

    //! verrebbe da usare #pragma omp parallel for
    // ma non è la cosa giusta: non compila, perché la condizione composta non è tra quelle accettabili dal parallel for

    for (k = 0; k < n && !found; k++)
    { //+ 1. togliamo il for
      // vado avanti finché non ho esplorato tutto lo spazio delle chiavi || found == 0 => non ho trovato key

        snprintf(key, KEY_LEN + 1, "%08u", (unsigned)k); //: trasforma k in stringa di 8 cifre, con zeri iniziali -> con il cast a unsigned evitiamo di avere problemi con i numeri negativi, anche se in questo caso non dovrebbero esserci
        //: le cifre più significative all'inizio

        xorcrypt(enc, out, msglen, key, KEY_LEN);
        /* `out` contains the decrypted text; if the key is not
           correct, `out` will contain garbage */
        if (0 == memcmp(out, check, CHECK_LEN))
        { //: confronto i primi CHECK_LEN caratteri di out con check, se sono uguali allora abbiamo trovato la chiave
            printf("Key found: %s\n", key);
            printf("Decrypted message: \"%s\"\n", out);
            found = 1;
        }
    }
    assert(found); /* ensure that we did found the key */ //! sappiamo che c'è qualcosa che non va, perché se non troviamo la chiave, il programma termina con un'asserzione fallita -> in questo modo mi fa vedere che c'è qualcosa che ho sbagliato
    //> o ho sbagliato la chiave, o c'è un errore nel codice, o c'è un errore nei dati
    free(out);
    return EXIT_SUCCESS;
}
