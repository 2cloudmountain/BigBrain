# Test du lecteur LaTeX

_Chaque section contient un cas à vérifier. Aucune formule ne doit apparaître en rouge._

## 1. Formules en ligne

Une formule simple $x^2 + 1$ au milieu d'une phrase, qui continue sur la même ligne après la formule et passe à la ligne suivante normalement.

Dans du gras : **dans $G$** et **le noyau $\operatorname{Ker} \varphi$**. Dans de l'italique : _soit $x \in \mathbb{R}$_.

Entre parenthèses ($\forall a \in G,\ a \ast e = a$), suivie d'un point-virgule $a$; d'un tiret $a$-module ou d'une barre $x$/2.

Indices et exposants qui ressemblent à de l'italique Markdown : $e_G$ et $e_H$, $a_1 \ast a_2$, $x^{\ast}$.

Une fraction en ligne $\frac{1}{x}$ et une grande fraction $\dfrac{1}{\exp(x)}$ dans le texte.

Une longue formule en ligne qui doit se couper proprement : $\varphi(G) = \lbrace h \in H \mid \exists a \in G,\ h = \varphi(a) \rbrace = \lbrace \varphi(a) \mid a \in G \rbrace$ puis la phrase continue.

## 2. Commandes recommandées par les règles de rédaction

- Accolades : $\lbrace 1, 2, 3 \rbrace$ et $\left\lbrace \frac{1}{n} \mid n \in \mathbb{N} \setminus \lbrace 0 \rbrace \right\rbrace$
- Étoile : $(G, \ast)$, $\mathbb{R}^{\ast}$, $a \ast b$
- Petit espace : $f(x) \thinspace dx$ et $a \quad b \qquad c$
- Comparaisons : $x \lt 0$, $y \gt 1$, $a \leq b$, $a \neq b$
- Intervalles : $\left]0, +\infty\right[$ et $\left[0, 1\right]$
- Symboles : $\iff$, $\implies$, $\mapsto$, $\to$, $\emptyset$, $\subset$, $\nearrow$, $\searrow$, $\square$
- Décorations : $\widetilde{\exp}$, $\overline{z}$, $\vec{u}$, $\hat{x}$

## 3. Formules en bloc

$$
\exp : \mathbb{R} \to \mathbb{R}^{\ast}, \qquad x \mapsto \exp(x)
$$

Une matrice :

$$
A = \begin{pmatrix} 1 & 2 & 3 \cr 4 & 5 & 6 \cr 7 & 8 & 9 \end{pmatrix}
$$

Des égalités alignées :

$$
\begin{aligned}
(x + 1)^2 &= (x + 1)(x + 1) \cr
&= x^2 + 2x + 1
\end{aligned}
$$

Une fonction définie par cas :

$$
|x| = \begin{cases} x & \text{si } x \geq 0 \cr -x & \text{si } x \lt 0 \end{cases}
$$

Un bloc sur une seule ligne : $$\sum_{k=1}^{n} k = \frac{n(n + 1)}{2}$$

Une formule très large, qui doit défiler de côté :

$$
\varphi^{-1}(\alpha \cdot \beta) = \varphi^{-1}(\alpha) \ast \varphi^{-1}(\beta) \iff \varphi(\varphi^{-1}(\alpha \cdot \beta)) = \varphi(\varphi^{-1}(\alpha) \ast \varphi^{-1}(\beta)) \iff \alpha \cdot \beta = \alpha \cdot \beta
$$

Limites, intégrales et coefficients :

$$
\lim_{x \to 0} \frac{\sin x}{x} = 1, \qquad \int_0^1 x^2 \thinspace dx = \frac{1}{3}, \qquad \binom{n}{k} = \frac{n!}{k!(n - k)!}
$$

## 4. Dans un encadré

> [!info] Définition (formule en bloc dans un encadré)
> L'image de $A$ par $f$ est
>
> $$
> f(A) = \lbrace f(x) \mid x \in A \rbrace
> $$
>
> avec une phrase après le bloc.

## 5. Dans une liste

- **i.** $\varphi(e_G) = e_H$ : l'image du neutre est le neutre.
- **ii.** $\forall a \in G,\ \varphi(a^{-1}) = \varphi(a)^{-1}$
  - sous-élément : $f : E \to F,\qquad x \mapsto f(x)$
1. Premier point avec $\ln(xy) = \ln(x) + \ln(y)$.
2. Second point.

## 6. Dans un tableau

| Notion | À retenir |
|---|---|
| Morphisme | $\varphi(a \ast b) = \varphi(a) \cdot \varphi(b)$ pour tous $a, b \in G$ |
| Noyau | $\lbrace a \in G \mid \varphi(a) = e_H \rbrace$ |
| Injectivité | $\varphi$ injectif $\iff \operatorname{Ker} \varphi = \lbrace e_G \rbrace$ |
| Valeur absolue | $\lvert x \rvert \leq 1$ (pas de barre droite dans un tableau) |
| Intervalle | $(\left]0, +\infty\right[, \times)$ est un groupe |

Tableau de variations (un tableau Markdown, pas de LaTeX) :

| $x$ | $-\infty$ | | $0$ | | $+\infty$ |
|---|---|---|---|---|---|
| $f'(x)$ | | $-$ | $0$ | $+$ | |
| $f(x)$ | $+\infty$ | $\searrow$ | $1$ | $\nearrow$ | $+\infty$ |

## 7. Dollars et caractères spéciaux du texte

Un prix de 5 \$ ne doit pas devenir une formule, ni 10 \$ plus loin. Des parenthèses ( a + b ) et des crochets [ a ] restent du texte. Une étoile `*.pdf` dans du code reste telle quelle.

## 8. Code

```text
Un bloc de code assez long pour dépasser la largeur de l'écran du téléphone et défiler de côté.
```

## 9. Formes déconseillées par les règles de rédaction

Ces formes sont déconseillées dans les cours générés, mais le lecteur de l'app sait les lire :

- Double barre : $\begin{pmatrix} 1 & 0 \\ 0 & 1 \end{pmatrix}$
- Accolades échappées : $\{ 1, 2 \}$
- Petits espaces : $a \, b \; c$
- Étoile directe : $(G, *)$ et $\mathbb{R}^*$
