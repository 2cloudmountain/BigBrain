# Examen d'analyse – session de janvier

## Exercice 1 : une suite récurrente

Soit $(u_n)$ la suite définie par $u_0 = 1$ et, pour tout $n \in \mathbb{N}$, $u_{n+1} = \sqrt{3 + 2 u_n}$.

1. Montrer que, pour tout $n \in \mathbb{N}$, $0 \leq u_n \leq 3$.
2. Montrer que $(u_n)$ est croissante.
3. En déduire que $(u_n)$ converge et déterminer sa limite.

> [!success]- Correction
> **1.** On montre par récurrence la propriété $P(n)$ : « $0 \leq u_n \leq 3$ ».
>
> - **Initialisation** : $u_0 = 1$, donc $P(0)$ est vraie.
> - **Hérédité** : soit $n \in \mathbb{N}$ tel que $P(n)$ est vraie. Alors $3 \leq 3 + 2 u_n \leq 9$. La racine carrée est croissante sur $\mathbb{R}_+$, donc $\sqrt{3} \leq u_{n+1} \leq 3$ : $P(n+1)$ est vraie.
>
> D'après le principe de récurrence, $\forall n \in \mathbb{N}, \ 0 \leq u_n \leq 3$.
>
> **2.** Soit $n \in \mathbb{N}$. On veut montrer que $u_{n+1} \geq u_n$. Les deux termes sont positifs : il suffit de comparer leurs carrés. Or
>
> $$
> u_{n+1}^2 - u_n^2 = 3 + 2 u_n - u_n^2 = (3 - u_n)(1 + u_n)
> $$
>
> D'après la question 1, $3 - u_n \geq 0$ et $1 + u_n > 0$. Donc $u_{n+1}^2 \geq u_n^2$, puis $u_{n+1} \geq u_n$ : la suite $(u_n)$ est croissante.
>
> **3.** La suite $(u_n)$ est croissante (question 2) et majorée par $3$ (question 1). D'après le **théorème de la limite monotone**, elle converge vers un réel $\ell$.
>
> La fonction $x \mapsto \sqrt{3 + 2x}$ est continue sur $\mathbb{R}_+$, et $\ell \geq 0$. En passant à la limite dans $u_{n+1} = \sqrt{3 + 2 u_n}$, on obtient $\ell = \sqrt{3 + 2 \ell}$, donc $\ell^2 - 2 \ell - 3 = 0$, soit $(\ell - 3)(\ell + 1) = 0$. Comme $\ell \geq 0$, on conclut : $\ell = 3$.

## Exercice 2 : une équation

Soit $f$ la fonction définie sur $\mathbb{R}$ par $f(x) = x^3 + x - 1$. Montrer que l'équation $f(x) = 0$ a une unique solution réelle, et qu'elle est dans $]0, 1[$.

> [!warning] À vérifier
> Le dernier intervalle est peu lisible sur la photo : $]0, 1[$ est la lecture la plus probable.

> [!success]- Correction
> **Existence.** La fonction $f$ est continue sur $[0, 1]$, car polynomiale. De plus $f(0) = -1 < 0$ et $f(1) = 1 > 0$. D'après le **théorème des valeurs intermédiaires**, il existe $c \in ]0, 1[$ tel que $f(c) = 0$.
>
> **Unicité.** La fonction $f$ est dérivable sur $\mathbb{R}$ et, pour tout $x \in \mathbb{R}$, $f'(x) = 3x^2 + 1 > 0$. Donc $f$ est strictement croissante sur $\mathbb{R}$, et par suite injective : l'équation a au plus une solution.
>
> L'équation $f(x) = 0$ a donc une unique solution réelle, et elle est dans $]0, 1[$.

## Exercice 3 : un calcul d'intégrale

Calculer $I = \int_0^1 x e^x dx$.

> [!success]- Correction
> Les fonctions $u : x \mapsto x$ et $v : x \mapsto e^x$ sont de classe $C^1$ sur $[0, 1]$. Par **intégration par parties** :
>
> $$
> I = \left[ x e^x \right]_0^1 - \int_0^1 e^x dx = e - (e - 1) = 1
> $$
>
> > [!warning] À vérifier
> > Le corrigé fourni avec le sujet indique $I = e - 1$. Le calcul ci-dessus donne $I = 1$ : il semble que le terme $\int_0^1 e^x dx$ y ait été oublié ou mal soustrait.
