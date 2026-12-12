# All-pair shortest paths
### [Moreno Marzolla](https://www.unibo.it/sitoweb/moreno.marzolla)
### Last updated: 2026-04-29

The file [cuda-floyd-warshall.cu](cuda-floyd-warshall.cu) contains a
serial implementation of [Floyd and Warshall's
algorithm](https://en.wikipedia.org/wiki/Floyd%E2%80%93Warshall_algorithm)
for computing shortest-path distances among all pair of nodes on a
directed, weighted graph.

Floyd-Warshall's algorithm uses dynamic programming. Let $d_{uv}^k$
the (shortest) distance from node $u$ to node $j$, $0 \leq u,v< n$,
with the assumption that all intermediate nodes (if any) must belong
to the set $\{0, \ldots, k\}$; $d_{uv}^{-1}$ is the shortest-path
distance from $u$ to $v$ that does not visit intermediate
nodes. Therefore, we have:

$$
d_{uv}^{-1} = \begin{cases}
0 & \text{if}\ u = v \\
w(u,v) & \text{otherwise}
\end{cases}
$$

where $w(u,v)$ is the weight of edge $(u,v)$; if no such edge exists,
then $w(u,v) = +\infty$.

For each $k=0, \ldots, n-1$ we can define $d_{uv}^k$ recursively as
follows:

$$
d_{uv}^k = \min \left\lbrace d_{uv}^{k-1} , d_{uk}^{k-1} + d_{kv}^{k-1} \right\rbrace
$$

the idea being that the shortest path from $u$ to $v$ that only visits
intermediate nodes in $\{0, \ldots, k\}$ can either pass through node
$k$ or not:

- If the shortest path does not pass through node $k$, then its
  length is $d_{uv}^{k-1}$;

- If the shortest path does pass through node $k$, then it can be
  broken into two sub-paths, the first one from $u$ to $k$, and the
  second one from $k$ to $v$. By construction, those sub-paths will
  use intermediate nodes in $\{0, \ldots, k-1\}$ only, since shortest
  paths can not have cycles and therefore node $k$ can only be visited
  once. So, the sum of their lengths is $d_{uk}^{k-1} + d_{kv}^{k-1}$.

It can be shown that we can drop the subscript and compute the
distances $d_{uv}$ iteratively using the following Java (pseudo-)code:

```Java
// Return true if there are negative-weight cycles
boolean floyd_warshall(double d[][], Graph G) {
   final int n = G.n; // number of nodes

   // Initialization
   for (int u=0; u<n; u++) {
     for (int v=0; v<n; v++) {
       d[u][v] = (u == v ? 0 : Double.POSITIVE_INFINITY);
     }
   }

   for (Edge e: G.edges()) {
     d[e.src][e.dst] = e.w;
   }

   // k relaxation phases
   for (int k=0; k<n; k++) {
     for (int u=0; u<n; u++) {
       for (int v=0; v<n; v++) {
         if (d[u][k] + d[k][v] < d[u][v])
           d[u][v] = d[u][k] + d[k][v];
       }
     }
   }

   // check for negative-weight cycles
   for (int u=0; u<n; u++) {
     if ( d[u][u] < 0 ) {
       return true;
     }
   }
   return false;
}
```

The program reads input in [DIMACS
format](http://www.diag.uniroma1.it/challenge9/index.shtml) from
standard input; at the end, it computes all distances and prints to
stadandard ouptut the minimum distance from node $0$ to $n-1$, where
$n$ is the number of nodes of the input.

Some test files are provided; Table 1 shows the number of nodes $n$
and edges $m$ of each one, plus the distances between node $0$ and
$n-1$.

:Table 1: Parameters of the input datasets.

Graph                             Nodes ($n$)    Edges ($m$)    Distance $0 \rightarrow n-1$
------------------------------  ------------- -------------- -------------------------------
[graph10.gr](graph10.gr)                   10             52                            41.0
[graph100.gr](graph100.gr)                100           4932                            16.0
[graph1000.gr](graph1000.gr)             1000         499623                             4.0
[graph2000.gr](graph2000.gr)             2000         800066                             4.0
[rome99.gr](rome99.g)                    3353           8870                         30290.0

The goal of this exercise is to parallelize the function
`floyd_warshall()` using CUDA. The main nested loop of the
Floyd-Warshall algorithm has loop-carried dependences, so it can not
be trivially parallelized. However, in the provided serial code we
have broken down the loop into three sequential phases, each phase
being embarrassingly parallel[^1].

[^1]: See Tang, Peiyi. _Rapid development of parallel blocked all-pairs shortest paths code for multi-core computers_, proc. IEEE SOUTHEASTCON 2014, <https://doi.org/10.1109/SECON.2014.6950734>

![Figure 1: Data dependences for the Floyd-Warshall algorithm.](https://www.moreno.marzolla.name/teaching/parallel-etudes/handouts/floyd-warshall.svg)

The dependences for the Floyd-Warshall algorithm are shown in Figure
1. We observe that:

1. The distance $d_{kk}$ has no dependence;
2. Distances of row and column $k$ depend on $d_{kk}$;
3. All other distances depend on row and column $k$.

This suggests that the computation is broken into three steps:

1. Compute $d_{kk}$;
2. Compute the distances on row and column $k$, in parallel;
3. Compute everything else, in parallel.

The steps above should be realized using three kernels.

Compile with:

        nvcc cuda-floyd-warshall.cu -o cuda-floyd-warshall

Execute with:

        ./cuda-floyd-warshall graph100.gr

## Files

- [cuda-floyd-warshall.cu](cuda-floyd-warshall.cu)
- [hpc.h](hpc.h)