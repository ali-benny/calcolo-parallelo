# Brute-force password cracking

### [Moreno Marzolla](https://www.unibo.it/sitoweb/moreno.marzolla)

### Last updated: 2025-10-30

![[DES cracker board](https://en.wikipedia.org/wiki/EFF_DES_cracker) developed in 1998 by the Electronic Frontier Foundation (EFF); this device can be used to brute-force a DES key. The original uploader was Matt Crypto at English Wikipedia. Later versions were uploaded by Ed g2s at en.wikipedia - CC BY 3.0 us, <https://commons.wikimedia.org/w/index.php?curid=2437815>.](des-cracker.jpg)

The program [omp-brute-force.c](omp-brute-force.c) contains an encrypted message stored in the array `enc[]` of length 64. The message has been encrypted using the _XOR_ algorithm, which applies the "exclusive or" (xor) operator between the plaintext and the encryption key. The _XOR_ algorithm is not secure, unless the key is truly random and has the same length of the plaintext; however, it is "good enough" for this exercise.

_XOR_ is a _symmetric_ encryption algorithm, meaning that the same key is used for encryption and decryption. The function `xorcrypt(in, out, n, key, keylen)` encrypts or decrypts a message with a given key. To encrypt, `in` pointw to the plaintext and `out` to a memory buffer
where the ciphertext will be stored. To decrypt, `in` points to the ciphertext and `out` to a memory buffer where the plaintext will be stored.

The parameters are as follows:

- `in` points to the source message. This buffer does not need to be zero-terminated since it may contain an encrypted message.

- `out` points to a memory buffer of at least $n$ Bytes (the same length of the source message), that must be allocated by the caller.
  At the end, this buffer contains the source message that has been encrypted/decrypted with the encryption key.

- `n` is the length, in Bytes, of the source message.

- `key` points to the encryption/decryption key. The key is a sequence of arbitrary bytes, and therefore does not need to be zero-terminated.

- `keylen` is the length of the encryption/decryption key.

The _XOR_ algorithm will happily decrypt any message with any key; if the key is not correct, the decrypted message will not make any sense.

For this exercise we know that the plaintext is a zero-terminated ASCII string that begins with `0123456789`. We also know that the encryption key is a sequence of 8 ASCII numeric characters; therefore,
the key is a string from `"00000000"` and `"99999999"`. The goal is to write a program to brute-force the key using OpenMP. The program should try every key until a valid message is found, i.e., a message
that begins with `0123456789`. At the end, the program must print the plaintext, which is a famous quote from [an old film](https://en.wikipedia.org/wiki/WarGames).

The main loop can not be parallelized with the `omp for` construct (why?). Therefore, we use `omp parallel` and manually partition the key space among threads. Remember that `omp parallel` can be applied to a _structured block_, i.e., a block with a single entry and a
single exit point. Therefore, the thread who finds the correct key can not exit the block using `return`, `break` or `goto` (the compiler gives a compile-time error). Howver, we need to terminate the program at most shortly after the correct key is found. How?

One possible solution is to use a shared variable `found`, whose initial value is 0; the thread that finds the key sets `found = 1` so everybody knows that the computation can terminate.

## The OpenMP memory model

To do so correctly we need to understand the [OpenMP memory
model](https://www.openmp.org/spec-html/5.2/openmpse4.html#x17-160001.4). In short, OpenMP threads share a common memory, but each thread may have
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

on Windows with Powershell:

		gcc -std=c99 -Wall -Wpedantic -fopenmp omp-brute-force.c -o omp-brute-force.exe

Run with:

        OMP_NUM_THREADS=2 ./omp-brute-force

on Windows with Powershell:

		$OMP_NUM_THREADS=2; .\omp-brute-force.exe

**Note**: the execution time of the parallel program might change
irregularly depending on $P$. Why?

## Files

- [omp-brute-force.c](omp-brute-force.c)
