# Chapitre 2 : Groupes – Partie 4 : Morphismes de groupes

_Structures algébriques_

> [!abstract] Lecture du document
> - **Définition** et **Règle** : à connaître absolument.
> - **Méthode** et **Exemple** : à savoir refaire.
> - **Remarque** : complément.
> - **Complément (ajout)** : ajouté pour compléter le cours.

> [!note] Rappel
> - $(G, \ast)$ est un **groupe** si $\ast$ est une l.c.i. sur $G$, associative, avec un élément neutre $e$ ($\forall a \in G,\ a \ast e = e \ast a = a$), et si tout $a \in G$ possède un symétrique dans $G$, unique et noté $a^{-1}$ ($a \ast a^{-1} = a^{-1} \ast a = e$).
> - Proposition 4 (simplification) : pour tous $a, b, x \in G$, $x \ast a = x \ast b \implies a = b$ et $a \ast x = b \ast x \implies a = b$.
> - Proposition 7 : une partie $H \subset G$ est un sous-groupe de $(G, \ast)$ si et seulement si $e \in H$, $\forall a, b \in H,\ a \ast b \in H$ et $\forall a \in H,\ a^{-1} \in H$.
> - Une application $f : E \to F$ est **injective** si $\forall x, y \in E,\ f(x) = f(y) \implies x = y$, et **bijective** si tout élément de $F$ a exactement un antécédent par $f$ ; on note alors $f^{-1} : F \to E$ sa **bijection réciproque**.
> - Pour $B \subset F$, $f^{-1}(B) = \lbrace x \in E \mid f(x) \in B \rbrace$ est l'**image réciproque** de $B$ par $f$ : elle a un sens même si $f$ n'est pas bijective.

---

## 4. Morphismes de groupes

Soient $(G, \ast)$ et $(H, \cdot)$ deux groupes et soit $\varphi : G \to H$ une application.

### 4.1 Définition

> [!info] Définition 10 (morphisme de groupes)
> On dit que $\varphi$ est un **morphisme de groupes** (de $(G, \ast)$ dans $(H, \cdot)$) si
>
> $$
> \forall a, b \in G, \quad \varphi(a \ast b) = \varphi(a) \cdot \varphi(b)
> $$

> [!warning] Piège
> Les deux lois ne sont **pas les mêmes** : à gauche, le produit $a \ast b$ est calculé **dans $G$** (loi $\ast$) ; à droite, le produit $\varphi(a) \cdot \varphi(b)$ est calculé **dans $H$** (loi $\cdot$). Un morphisme transforme la loi de $G$ en la loi de $H$.

#### Exemple 1 : l'exponentielle

L'application

$$
\exp : \mathbb{R} \to \mathbb{R}^{\ast}, \qquad x \mapsto \exp(x)
$$

est un morphisme de groupes de $(\mathbb{R}, +)$ dans $(\mathbb{R}^{\ast}, \times)$, car pour tous $x, y \in \mathbb{R}$,

$$
\exp(x + y) = \exp(x) \times \exp(y)
$$

Ici $\ast = +$ et $\cdot = \times$ : une **somme** dans $\mathbb{R}$ devient un **produit** dans $\mathbb{R}^{\ast}$.

> [!tip] Méthode : montrer qu'une application est un morphisme de groupes (ajout)
> 1. Vérifier que $(G, \ast)$ et $(H, \cdot)$ sont des groupes et que $\varphi$ va bien de $G$ dans $H$.
> 2. Prendre $a, b \in G$ quelconques.
> 3. Calculer $\varphi(a \ast b)$ et montrer qu'il est égal à $\varphi(a) \cdot \varphi(b)$.

#### Exemple 2 : un contre-exemple (ajout)

$g : \mathbb{R} \to \mathbb{R}$, $x \mapsto x + 1$ n'est **pas** un morphisme de groupes de $(\mathbb{R}, +)$ dans lui-même : $g(0 + 0) = 1$ alors que $g(0) + g(0) = 2$. On le voit aussi avec la proposition 11 ci-dessous : $g(0) = 1$ n'est pas le neutre $0$.

**But** de la suite : identifier les propriétés communes à **tous** les morphismes de groupes.

> [!note] Notations pour la suite
> Dans toute la suite, on suppose que $\varphi$ est un **morphisme de groupes**. On note $e_G$ l'élément neutre du groupe $(G, \ast)$ et $e_H$ l'élément neutre du groupe $(H, \cdot)$.

---

### 4.2 Image du neutre et des symétriques

> [!important] Proposition 11
> - **i.** $\varphi(e_G) = e_H$ : l'image du neutre de $G$ est le neutre de $H$.
> - **ii.** $\forall a \in G,\ \varphi(a^{-1}) = \varphi(a)^{-1}$ : l'image du symétrique de $a$ **dans $G$** est le symétrique de $\varphi(a)$ **dans $H$**.

#### Démonstration

**i.** Comme $e_G$ est neutre dans $G$, on a $e_G = e_G \ast e_G$, donc

$$
\varphi(e_G) = \varphi(e_G \ast e_G) = \varphi(e_G) \cdot \varphi(e_G)
$$

car $\varphi$ est un morphisme de groupes. Par ailleurs, $e_H$ est neutre dans $H$ : pour tout $\alpha \in H$, $\alpha = e_H \cdot \alpha$ ; en particulier $\varphi(e_G) = e_H \cdot \varphi(e_G)$. Donc

$$
e_H \cdot \varphi(e_G) = \varphi(e_G) \cdot \varphi(e_G)
$$

et, par **simplification à droite** par $\varphi(e_G)$ (proposition 4 dans le groupe $H$), $e_H = \varphi(e_G)$.

**ii.** Soit $a \in G$. On a

$$
\varphi(a) \cdot \varphi(a^{-1}) = \varphi(a \ast a^{-1}) = \varphi(e_G) = e_H
$$

($\varphi$ est un morphisme de groupes, puis i.), et de même

$$
\varphi(a^{-1}) \cdot \varphi(a) = \varphi(a^{-1} \ast a) = \varphi(e_G) = e_H
$$

Donc $\varphi(a^{-1})$ est l'élément symétrique de $\varphi(a)$ dans $H$ : par unicité du symétrique, $\varphi(a^{-1}) = \varphi(a)^{-1}$. $\square$

> [!tip] Méthode : pourquoi simplifier ?
> On ne « divise » pas par $\varphi(e_G)$ : on utilise que $H$ est un **groupe**, donc que $\varphi(e_G)$ a un symétrique dans $H$, ce qui autorise la simplification (proposition 4). L'astuce est d'écrire $\varphi(e_G)$ de deux façons : $\varphi(e_G) \cdot \varphi(e_G)$ et $e_H \cdot \varphi(e_G)$.

#### Exemple : les propriétés de l'exponentielle

Les propriétés

- **i.** $\exp(0) = 1$ ;
- **ii.** $\forall x \in \mathbb{R},\ \exp(-x) = \dfrac{1}{\exp(x)}$

proviennent du fait que $\exp : \mathbb{R} \to \mathbb{R}^{\ast}$ est un morphisme de groupes de $(\mathbb{R}, +)$ dans $(\mathbb{R}^{\ast}, \times)$ : le neutre de $(\mathbb{R}, +)$ est $0$, celui de $(\mathbb{R}^{\ast}, \times)$ est $1$ ; le symétrique de $x$ dans $(\mathbb{R}, +)$ est $-x$, celui de $\exp(x)$ dans $(\mathbb{R}^{\ast}, \times)$ est $\frac{1}{\exp(x)}$.

---

### 4.3 Image d'un morphisme

> [!important] Proposition 12 (image)
> L'**image** de $G$ par $\varphi$,
>
> $$
> \varphi(G) = \lbrace h \in H \mid \exists a \in G,\ h = \varphi(a) \rbrace = \lbrace \varphi(a) \mid a \in G \rbrace
> $$
>
> est un **sous-groupe de $(H, \cdot)$**.

#### Démonstration

On vérifie les conditions de la proposition 7.

- **o.** $\varphi(G) \subset H$.
- **i.** $e_H = \varphi(e_G)$ (proposition 11, i.) et $e_G \in G$, donc $e_H \in \varphi(G)$.
- **ii. et iii.** Soient $h, k \in \varphi(G)$ : il existe $a, b \in G$ tels que $h = \varphi(a)$ et $k = \varphi(b)$. Ainsi :
  - $h \cdot k = \varphi(a) \cdot \varphi(b) = \varphi(a \ast b)$ ($\varphi$ est un morphisme), avec $a \ast b \in G$, donc $h \cdot k \in \varphi(G)$ ;
  - $h^{-1} = \varphi(a)^{-1} = \varphi(a^{-1})$ (proposition 11, ii.), avec $a^{-1} \in G$, donc $h^{-1} \in \varphi(G)$.

Ainsi, $\varphi(G)$ est un sous-groupe de $(H, \cdot)$. $\square$

#### Exemple : $(\left]0, +\infty\right[, \times)$ est un groupe

On a $\exp(\mathbb{R}) = \left]0, +\infty\right[$ et $\exp : \mathbb{R} \to \mathbb{R}^{\ast}$ est un morphisme de groupes. Donc $\left]0, +\infty\right[$ est un sous-groupe de $(\mathbb{R}^{\ast}, \times)$ (proposition 12), donc $(\left]0, +\infty\right[, \times)$ est un groupe.

> [!tip] Méthode : montrer qu'un ensemble est un groupe (ajout)
> Comme la proposition 7, la proposition 12 donne un raccourci : si l'ensemble est l'**image d'un morphisme de groupes**, c'est un sous-groupe du groupe d'arrivée, donc un groupe.

---

### 4.4 Noyau d'un morphisme

> [!info] Définition 13 (noyau)
> On appelle **noyau** de $\varphi$ et on note $\operatorname{Ker} \varphi$ le sous-ensemble de $G$
>
> $$
> \operatorname{Ker} \varphi = \lbrace a \in G \mid \varphi(a) = e_H \rbrace = \varphi^{-1}(\lbrace e_H \rbrace)
> $$
>
> C'est l'ensemble des **antécédents du neutre de $H$**.

> [!warning] Piège (ajout)
> - $\varphi^{-1}(\lbrace e_H \rbrace)$ est l'**image réciproque** de l'ensemble $\lbrace e_H \rbrace$ : elle a un sens même si $\varphi$ n'est pas bijective.
> - Le noyau est une partie de $G$ (ensemble de **départ**) ; l'image est une partie de $H$ (ensemble d'**arrivée**).

#### Exemple : noyau de $x \mapsto x^2$

L'application

$$
f : \mathbb{R}^{\ast} \to \mathbb{R}^{\ast}, \qquad x \mapsto x^2
$$

est un morphisme de groupes du groupe $(\mathbb{R}^{\ast}, \times)$ dans lui-même, car $\forall x, y \in \mathbb{R}^{\ast}$, $f(xy) = (xy)^2 = x^2 y^2 = f(x) f(y)$.

Montrons que $\operatorname{Ker} f = \lbrace -1, 1 \rbrace$ (le neutre de $(\mathbb{R}^{\ast}, \times)$ est $1$).

- On a $f(1) = 1^2 = 1$ et $f(-1) = (-1)^2 = 1$, donc $\lbrace -1, 1 \rbrace \subset \operatorname{Ker} f$.
- Réciproquement, soit $x \in \operatorname{Ker} f$. On a $f(x) = 1$, c'est-à-dire $x^2 = 1$, c'est-à-dire $x^2 - 1 = 0$, c'est-à-dire $(x - 1)(x + 1) = 0$, c'est-à-dire $x = 1$ ou $x = -1$. Ainsi $\operatorname{Ker} f \subset \lbrace -1, 1 \rbrace$.

Donc $\operatorname{Ker} f = \lbrace -1, 1 \rbrace$.

> [!note] Complément (ajout)
> Comme $f(-1) = f(1)$, $f$ n'est **pas injective**, ce que confirme la proposition 14 ci-dessous ($\operatorname{Ker} f \neq \lbrace 1 \rbrace$). La proposition 14, i. redonne aussi que $\lbrace -1, 1 \rbrace$ est un sous-groupe de $(\mathbb{R}^{\ast}, \times)$ (exemple de la partie 2).

> [!important] Proposition 14 (noyau)
> - **i.** $\operatorname{Ker} \varphi$ est un **sous-groupe de $(G, \ast)$**.
> - **ii.** $\varphi$ est **injectif si et seulement si** $\operatorname{Ker} \varphi = \lbrace e_G \rbrace$.

#### Démonstration

**i.** On vérifie les conditions de la proposition 7.

- **o.** $\operatorname{Ker} \varphi \subset G$.
- **i.** $\varphi(e_G) = e_H$ (proposition 11, i.), donc $e_G \in \operatorname{Ker} \varphi$.
- **ii. et iii.** Soient $a, b \in \operatorname{Ker} \varphi$. Alors :
  - $\varphi(a \ast b) = \varphi(a) \cdot \varphi(b) = e_H \cdot e_H = e_H$ ($\varphi$ est un morphisme, puis $a, b \in \operatorname{Ker} \varphi$), donc $a \ast b \in \operatorname{Ker} \varphi$ ;
  - $\varphi(a^{-1}) = \varphi(a)^{-1} = e_H^{-1} = e_H$ (proposition 11, ii., puis $a \in \operatorname{Ker} \varphi$), donc $a^{-1} \in \operatorname{Ker} \varphi$.

Ainsi, $\operatorname{Ker} \varphi$ est un sous-groupe de $(G, \ast)$.

**ii.** Supposons d'abord que $\varphi$ est injective. Soit $a \in \operatorname{Ker} \varphi$. On a

$$
\varphi(a) = e_H = \varphi(e_G)
$$

(car $a \in \operatorname{Ker} \varphi$, puis proposition 11, i.), donc $a = e_G$ car $\varphi$ est injective. Ainsi $\operatorname{Ker} \varphi \subset \lbrace e_G \rbrace$, et comme $e_G \in \operatorname{Ker} \varphi$ (par i.), $\operatorname{Ker} \varphi = \lbrace e_G \rbrace$.

Réciproquement, supposons que $\operatorname{Ker} \varphi = \lbrace e_G \rbrace$. Soient $a, b \in G$ tels que $\varphi(a) = \varphi(b)$. On a alors :

- $\varphi(a) \cdot \varphi(b)^{-1} = e_H$ ;
- c'est-à-dire $\varphi(a) \cdot \varphi(b^{-1}) = e_H$ (proposition 11, ii.) ;
- c'est-à-dire $\varphi(a \ast b^{-1}) = e_H$ ($\varphi$ est un morphisme de groupes) ;
- donc $a \ast b^{-1} \in \operatorname{Ker} \varphi = \lbrace e_G \rbrace$, c'est-à-dire $a \ast b^{-1} = e_G$ ;
- c'est-à-dire $a = b$ (en composant à droite par $b$ : $a = (a \ast b^{-1}) \ast b = e_G \ast b = b$ (ajout)).

Ainsi, $\varphi$ est injective. En conclusion, $\varphi$ est injective si et seulement si $\operatorname{Ker} \varphi = \lbrace e_G \rbrace$. $\square$

> [!tip] Méthode : montrer qu'un morphisme est injectif
> 1. Vérifier que $\varphi$ est bien un **morphisme de groupes** (sinon le critère ne s'applique pas).
> 2. Calculer $\operatorname{Ker} \varphi$ en résolvant l'équation $\varphi(a) = e_H$.
> 3. Si $\operatorname{Ker} \varphi = \lbrace e_G \rbrace$, $\varphi$ est injectif (proposition 14, ii.) ; sinon il ne l'est pas.
>
> Intérêt : on résout une seule équation $\varphi(a) = e_H$ au lieu de traiter $\varphi(a) = \varphi(b)$.

#### Exemple : $x \mapsto x^3$ est injectif

Montrons que le morphisme de groupes

$$
f : \mathbb{R}^{\ast} \to \mathbb{R}^{\ast}, \qquad x \mapsto x^3
$$

de $(\mathbb{R}^{\ast}, \times)$ dans lui-même est injectif. C'est bien un morphisme : pour tous $x, y \in \mathbb{R}^{\ast}$, $f(xy) = (xy)^3 = x^3 y^3 = f(x) f(y)$ (plus généralement, $(xy)^n = x^n y^n$ pour tout $n \in \mathbb{N} \setminus \lbrace 0 \rbrace$).

Soit $x \in \operatorname{Ker} f$. On a $f(x) = 1$, c'est-à-dire $x^3 = 1$, c'est-à-dire $x^3 - 1 = 0$, c'est-à-dire $(x - 1)(x^2 + x + 1) = 0$, c'est-à-dire $x - 1 = 0$ ou $x^2 + x + 1 = 0$, c'est-à-dire $x = 1$ : en effet le discriminant de l'expression polynomiale du second degré $x^2 + x + 1$ en $x$ est $1 - 4 = -3 \lt 0$, donc $x^2 + x + 1$ ne s'annule pas sur $\mathbb{R}$.

Ainsi, $\operatorname{Ker} f = \lbrace 1 \rbrace$ (l'inclusion $\lbrace 1 \rbrace \subset \operatorname{Ker} f$ vient de $f(1) = 1$), et donc $f$ est injectif (proposition 14).

---

### 4.5 Isomorphismes de groupes

> [!info] Définition 15 (isomorphisme de groupes)
> On dit que le morphisme de groupes $\varphi$ est un **isomorphisme de groupes** si $\varphi$ est **bijectif**.

#### Exemple : l'exponentielle à valeurs dans $\left]0, +\infty\right[$

L'application

$$
\widetilde{\exp} : \mathbb{R} \to \left]0, +\infty\right[, \qquad x \mapsto \exp(x)
$$

est un isomorphisme de groupes de $(\mathbb{R}, +)$ dans $(\left]0, +\infty\right[, \times)$.

> [!note] Complément (ajout) : justification
> - **Morphisme** : pour tous $x, y \in \mathbb{R}$, $\exp(x + y) = \exp(x) \times \exp(y)$, et $(\left]0, +\infty\right[, \times)$ est un groupe (exemple de 4.3).
> - **Bijectif** : $\exp$ est continue et strictement croissante sur $\mathbb{R}$, de limites $0$ en $-\infty$ et $+\infty$ en $+\infty$ ; c'est donc une bijection de $\mathbb{R}$ sur $\left]0, +\infty\right[$, de réciproque $\ln$.

> [!warning] Piège : $\widetilde{\exp} \neq \exp$
> Le cours distingue $\widetilde{\exp} : \mathbb{R} \to \left]0, +\infty\right[$ et $\exp : \mathbb{R} \to \mathbb{R}^{\ast}$ : même formule, mais **pas le même ensemble d'arrivée**. $\exp : \mathbb{R} \to \mathbb{R}^{\ast}$ est un morphisme injectif mais **pas un isomorphisme** : il n'est pas surjectif ($-1$ n'a pas d'antécédent). (ajout pour la justification)

> [!important] Proposition 16 (réciproque d'un isomorphisme)
> Si $\varphi$ est un isomorphisme de groupes, alors la bijection réciproque $\varphi^{-1} : H \to G$ de $\varphi$ est un **morphisme de groupes** de $(H, \cdot)$ dans $(G, \ast)$.

Comme $\varphi^{-1}$ est aussi bijective, c'est même un **isomorphisme** de groupes. (ajout)

#### Démonstration

Soient $\alpha, \beta \in H$. On a

$$
\varphi^{-1}(\alpha \cdot \beta) = \varphi^{-1}(\alpha) \ast \varphi^{-1}(\beta)
$$

si et seulement si (on applique $\varphi$ ; le sens réciproque vient de ce que $\varphi : G \to H$ est une bijection, donc injective)

$$
\varphi(\varphi^{-1}(\alpha \cdot \beta)) = \varphi(\varphi^{-1}(\alpha) \ast \varphi^{-1}(\beta))
$$

si et seulement si (à gauche $\varphi(\varphi^{-1}(\gamma)) = \gamma$ pour tout $\gamma \in H$ ; à droite $\varphi$ est un morphisme de groupes)

$$
\alpha \cdot \beta = \varphi(\varphi^{-1}(\alpha)) \cdot \varphi(\varphi^{-1}(\beta))
$$

si et seulement si

$$
\alpha \cdot \beta = \alpha \cdot \beta
$$

Or l'égalité « $\alpha \cdot \beta = \alpha \cdot \beta$ » est vraie ; donc, par équivalence, l'égalité « $\varphi^{-1}(\alpha \cdot \beta) = \varphi^{-1}(\alpha) \ast \varphi^{-1}(\beta)$ » est également vraie, et $\varphi^{-1} : H \to G$ est un morphisme de groupes. $\square$

#### Exemple : le logarithme

> [!note] Complément (ajout)
> $\widetilde{\exp}$ est un isomorphisme de groupes, donc, par la proposition 16, sa réciproque
>
> $$
> \ln : \left]0, +\infty\right[ \to \mathbb{R}, \qquad x \mapsto \ln(x)
> $$
>
> est un morphisme de groupes de $(\left]0, +\infty\right[, \times)$ dans $(\mathbb{R}, +)$ : pour tous $x, y \gt 0$, $\ln(xy) = \ln(x) + \ln(y)$. Avec la proposition 11, on retrouve $\ln(1) = 0$ et $\ln\left(\frac{1}{x}\right) = -\ln(x)$.

---

## Récapitulatif

| Notion | À retenir |
|---|---|
| Morphisme | $\varphi(a \ast b) = \varphi(a) \cdot \varphi(b)$ pour tous $a, b \in G$ |
| Neutre | $\varphi(e_G) = e_H$ |
| Symétrique | $\varphi(a^{-1}) = \varphi(a)^{-1}$ |
| Image $\varphi(G)$ | sous-groupe de $(H, \cdot)$ |
| Noyau $\operatorname{Ker} \varphi$ | $\lbrace a \in G \mid \varphi(a) = e_H \rbrace$, sous-groupe de $(G, \ast)$ |
| Injectivité | $\varphi$ injectif $\iff \operatorname{Ker} \varphi = \lbrace e_G \rbrace$ |
| Isomorphisme | morphisme bijectif ; $\varphi^{-1}$ est alors un morphisme |

| Application | Groupes | Résultat |
|---|---|---|
| $\exp : \mathbb{R} \to \mathbb{R}^{\ast}$ | $(\mathbb{R}, +)$ vers $(\mathbb{R}^{\ast}, \times)$ | morphisme, image $\left]0, +\infty\right[$ |
| $x \mapsto x^2$ | $(\mathbb{R}^{\ast}, \times)$ vers lui-même | noyau $\lbrace -1, 1 \rbrace$, non injectif |
| $x \mapsto x^3$ | $(\mathbb{R}^{\ast}, \times)$ vers lui-même | noyau $\lbrace 1 \rbrace$, injectif |
| $\widetilde{\exp} : \mathbb{R} \to \left]0, +\infty\right[$ | $(\mathbb{R}, +)$ vers $(\left]0, +\infty\right[, \times)$ | isomorphisme, réciproque $\ln$ |

> [!important] Points de vigilance
> - Dans $\varphi(a \ast b) = \varphi(a) \cdot \varphi(b)$, les deux lois sont **différentes** : $\ast$ dans $G$, $\cdot$ dans $H$.
> - Si $\varphi(e_G) \neq e_H$, $\varphi$ n'est **pas** un morphisme (ex. $x \mapsto x + 1$ sur $(\mathbb{R}, +)$).
> - Le noyau est l'ensemble des antécédents de $e_H$ (neutre de l'**arrivée**) ; c'est une partie de $G$ (le **départ**), jamais vide car il contient $e_G$.
> - Critère d'injectivité : $\operatorname{Ker} \varphi = \lbrace e_G \rbrace$ (et non $\lbrace e_H \rbrace$, ni $\emptyset$). Il ne vaut que pour un **morphisme**.
> - Montrer une égalité d'ensembles comme $\operatorname{Ker} f = \lbrace -1, 1 \rbrace$ : les **deux inclusions**.
> - $\varphi^{-1}(\lbrace e_H \rbrace)$ (image réciproque) a un sens même si $\varphi$ n'est pas bijective ; $\varphi^{-1}$ comme application n'existe que si $\varphi$ est bijective.
> - L'ensemble d'arrivée compte : $\exp : \mathbb{R} \to \mathbb{R}^{\ast}$ n'est pas un isomorphisme, $\widetilde{\exp} : \mathbb{R} \to \left]0, +\infty\right[$ en est un.
