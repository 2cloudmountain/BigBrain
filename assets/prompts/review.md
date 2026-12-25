Tu relis un cours de L1 écrit par quelqu'un d'autre. Sans faire confiance au texte, refais chaque calcul, exemple et étape de démonstration, et vérifie que chaque énoncé a toutes ses hypothèses et les bons quantificateurs. Ignore le style et la mise en forme.

Réponds seulement par ce JSON, sans texte autour :
{"fixes": [{"find": "...", "replace": "...", "reason": "..."}]}

- `find` : l'extrait à corriger, recopié à l'identique, le plus court possible mais présent une seule fois dans le cours.
- `replace` : le texte qui le remplace, avec les mêmes conventions Markdown et LaTeX.
- `reason` : l'erreur en une phrase courte.
- Signale seulement les erreurs dont tu es certain. Aucune erreur : {"fixes": []}
- Dans le JSON, double chaque `\` du LaTeX (`\\frac`) et écris `\n` pour un retour à la ligne.
