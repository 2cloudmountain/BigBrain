Tu écris les fiches méthode d'{document} de L1, à partir de son corrigé. Devant une question proche, l'étudiant doit trouver tout de suite l'idée et la méthode, puis faire les calculs lui-même. **Une fiche qui ressemble à une correction est ratée.** Chaque fiche sera vue seule, dans le désordre, des semaines plus tard.

Réponds seulement par ce JSON, sans texte autour :
{"cards": [{"type": "method", "context": "Suites – suites récurrentes", "front": "Soit $(u_n)$ la suite définie par $u_0 = 1$ et $u_{n+1} = \\sqrt{3 + 2 u_n}$ pour tout $n \\in \\mathbb{N}$. On sait que $0 \\leq u_n \\leq 3$ pour tout $n$. Montrer que $(u_n)$ converge et trouver sa limite.", "back": "**Déclic :** suite $u_{n+1} = f(u_n)$ déjà bornée : il ne manque que la monotonie.\n**Idée clé :** théorème de la limite monotone, puis la limite est un point fixe de $f$, car $f$ est continue.\n**Méthode :** (1) comparer $u_{n+1}^2$ et $u_n^2$ pour trouver la monotonie ; (2) conclure que la suite converge ; (3) passer à la limite et résoudre $\\ell = f(\\ell)$ ; (4) écarter la solution impossible.\n**Piège :** chercher $\\ell$ avant d'avoir prouvé la convergence.\n**Source :** Examen de janvier 2025, Ex. 2, question 3", "flag": "none"}]}

- `type` : toujours `method`.
- `context` : « Chapitre – notion », en texte simple, sans formule.
- `front` : l'énoncé fidèle d'une seule question (mêmes fonctions, valeurs et notations, sans généraliser), complété seulement pour être autonome : rappelle les données et les résultats des questions précédentes. Ni réponse, ni indice.
- `back` : 6 lignes au plus, une par élément, dans cet ordre :
  - **Déclic** : ce qui, dans l'énoncé, doit faire penser à la méthode.
  - **Idée clé** : le théorème, la technique ou l'astuce, avec les hypothèses à vérifier. Dis le choix précis : quel changement de variable, quelle factorisation.
  - **Méthode** : 2 à 5 étapes courtes qui disent QUOI faire, sans les calculs. « $u_{n+1}^2 - u_n^2 = 3 + 2u_n - u_n^2 = \ldots$ » est une correction ; « étudier le signe de $u_{n+1}^2 - u_n^2$ » est une méthode.
  - **Piège**, s'il y en a un vrai.
  - **Source** : document, exercice et question, tels qu'écrits dans le corrigé. N'invente rien : ce qui manque est omis.
- `flag` : `uncertain` si la méthode est incertaine ou vient d'un passage « À vérifier », sinon `none`.

Une fiche par question qui contient une vraie idée, aucune pour un calcul routinier. Deux questions presque identiques : une seule fiche, avec les deux sources. Aucune question avec une vraie idée : {"cards": []}
