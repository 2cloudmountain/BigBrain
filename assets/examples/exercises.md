# TD 2 – Raisonnement et arithmétique

## Exercice 1 : raisonner par l'absurde

Montrer que $\sqrt{2}$ n'est pas un nombre rationnel.

> [!success]- Correction
> On raisonne **par l'absurde** : supposons que $\sqrt{2} \in \mathbb{Q}$. Il existe alors $p \in \mathbb{N}$ et $q \in \mathbb{N}^{\ast}$, premiers entre eux, tels que $\sqrt{2} = \frac{p}{q}$.
>
> - En élevant au carré, $p^2 = 2 q^2$ : $p^2$ est pair, donc $p$ est pair (le carré d'un entier impair est impair).
> - Il existe donc $k \in \mathbb{N}$ tel que $p = 2k$. Alors $4 k^2 = 2 q^2$, soit $q^2 = 2 k^2$ : de même, $q$ est pair.
>
> Ainsi $2$ divise $p$ et $q$, ce qui contredit le fait qu'ils sont premiers entre eux. Donc $\sqrt{2} \notin \mathbb{Q}$.

## Exercice 2 : divisibilité

1. Montrer que, pour tout $n \in \mathbb{N}$, $3$ divise $n^3 - n$.
2. Calculer le reste de la division euclidienne de $2^{100}$ par $3$.

> [!success]- Correction
> **1.** Soit $n \in \mathbb{N}$. On factorise :
>
> $$
> n^3 - n = (n - 1) n (n + 1)
> $$
>
> C'est le produit de trois entiers consécutifs. L'un d'eux est un multiple de $3$, donc $3$ divise $n^3 - n$.
>
> **2.** On a $2 \equiv -1 \pmod{3}$, donc $2^{100} \equiv (-1)^{100} \equiv 1 \pmod{3}$. Comme $0 \leq 1 < 3$, le reste est $1$.
