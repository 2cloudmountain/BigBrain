# Design system « Mot géant »

Ce document dit à quoi ressemble **toute** l'app BigBrain : les écrans actuels et ceux qui viendront. Il se suffit à lui-même. En cas de doute, il l'emporte sur l'habitude et sur le style Material par défaut.

Toutes les tailles sont en unités Flutter (dp).

## 1. L'idée

**Une affiche de musée qu'on peut utiliser.** Des mots immenses, des blocs de couleur qui touchent les bords, et des compositions géométriques dignes d'un tableau. Et pourtant, tout se lit d'un coup d'œil.

Le secret tient en une phrase : **les zones riches et les zones de lecture ne se mélangent jamais.**

1. **Zone tableau** : une composition géométrique, dense, colorée, sans aucun texte dessus.
2. **Zone de lecture** : un aplat uni, avec du texte noir, gros, et de l'air autour.
3. **L'échelle fait le luxe.** Un écran a un élément vraiment énorme et le reste est nettement plus petit. Des éléments tous moyens donnent un écran banal.
4. **Les blocs se touchent et vont jusqu'aux bords.** Pas de cartes qui flottent avec des marges autour. L'écran est un assemblage de rectangles, comme une façade.
5. **L'asymétrie est voulue.** Texte à gauche, tableau à droite. Jamais une grille d'icônes toutes pareilles.

Si un écran paraît trop chargé, on retire du détail dans la zone de lecture. S'il paraît trop banal, on **agrandit** le titre ou le tableau : on n'ajoute pas d'éléments.

## 2. Couleurs

| Nom (`AppColors`) | Clair | Sombre | Rôle |
|---|---|---|---|
| `page` | `#E8E1D6` beige | `#171512` | Fond des onglets |
| `paper` | `#FBF8F2` papier | `#24211C` | Zone de lecture, navigation, boîtes de dialogue, formulaires |
| `ink` | `#111111` | `#F5EFE4` | Texte et icônes sur `page` et `paper` |
| `inkSoft` | `#4A453D` | `#C4BCAE` | Texte secondaire, sur `page` et `paper` seulement |
| `action` | `#111111` | `#F5EFE4` | Bloc de l'action principale |
| `onAction` | `#FFFFFF` | `#111111` | Texte sur `action` |
| `line` | `ink` à 18 % | `ink` à 20 % | Filets |
| `error` | `#A3281B` | `#FF9E8F` | Texte d'erreur sur `page` et `paper` |
| `question` | `#E8E1D6` (comme `page`) | `#4E4A44` (`line` posé sur `paper`) | Fond des questions dans une conversation, texte `ink`. Aucun autre usage |

**Les quatre aplats**, identiques en clair et en sombre. Le texte posé dessus est **toujours** `#111111` (`onFlat`), sans exception ni version adoucie.

| Nom | Valeur |
|---|---|
| `coral` | `#F3A89C` |
| `blue` | `#4F8FD0` |
| `apricot` | `#F7CF9E` |
| `cream` | `#FBF8F2` |

Couleurs des quatre notes : À revoir `coral`, Difficile `apricot`, Bien `blue`, Facile `action`.

### Le budget, par écran

- **Le noir est réservé** au texte, aux tableaux et à l'action principale. Un seul bloc `action` par écran. (Exception : la note « Facile ».)
- **Un écran de contenu a une seule couleur d'aplat** : celle de son dossier, dans l'en-tête. Sans dossier, c'est l'aplat du tableau choisi pour l'écran, `coral` (tableau 0) par défaut. Elle ne change pas pendant qu'on remplit un formulaire.
- **La liste des dossiers principaux** utilise les quatre aplats, un par bande. La couleur d'une bande est choisie à la création du dossier, différente de celles de ses voisines, puis ne change plus (section 5). Un dossier rangé dans un autre n'est pas une bande : sa couleur reste dans son tableau (« Ligne de dossier », section 7).
- Sur `blue`, seulement du texte de 17 ou plus.
- Pas de dégradé, pas d'ombre, pas de transparence décorative (celles des filets et des états sont écrites ici), pas de couleur hors de ces tableaux.

> Le mode sombre est déduit du mode clair par calcul de contraste. Il n'a pas encore été validé à l'œil par le propriétaire. Dans les tableaux, les couleurs ne changent pas en mode sombre.

## 3. Typographie

Le mot géant des onglets n'utilise pas de police : ses lettres sont dessinées (section 5). Pour tout le reste, une seule famille : **Outfit** (`Outfit`), en 400, 500 et 600. Jamais plus gras : la force vient de la taille. Les formules gardent la police de `flutter_math_fork`.

| Style (`AppText`) | Taille / interligne | Graisse | Espacement | Usage |
|---|---|---|---|---|
| `poster` | 43 / 0,98 | 500 | -1,7 | Titre d'un en-tête coloré |
| `verdict` | 57 / 0,92 | 500 | -2,5 | Bilan (« Session terminée ») |
| `posterWide` | 88 / 0,95 | 500 | -3,4 | Titre de la colonne, grand écran |
| `bar` | 28 / 1,1 | 500 | -0,7 | Titre réduit, après défilement |
| `band` | 26 / 1,05 | 500 | -0,3 | Nom de dossier, action principale |
| `heading` | 21 / 1,2 | 500 | 0 | Titre d'un bloc, ligne importante |
| `reading` | 21 / 1,55 | 400 | 0 | Question et réponse d'une fiche |
| `body` | 17 / 1,5 | 400 | 0 | Cours, explications |
| `strong` | 18 / 1,25 | 600 | 0 | Titre d'une ligne |
| `small` | 16 / 1,35 | 400 | 0 | Second niveau |
| `label` | 15 / 1,2 | 400 (600 si actif) | 0 | Navigation |
| `tag` | 14 / 1,2 | 600 | 0,8 | Étiquettes en majuscules |

**Trois échelles par écran** : énorme (43 et plus), moyenne (21 à 28), petite (14 à 18). Les styles d'une même échelle peuvent cohabiter ; le saut entre deux échelles doit se voir.

Tout est aligné à gauche. Seuls une consigne courte (« Touchez pour retourner ») et le texte d'un bloc d'action isolé peuvent être centrés. Pas d'italique, sauf la mention d'une fiche. Pas de texte souligné.

## 4. Espaces, formes, relief

**Espaces** : 4, 8, 14, 20, 28, 44 (et 24 dans les boîtes de dialogue). Marge de lecture : **20** à gauche et à droite. Les blocs de couleur et les tableaux, eux, n'ont **pas** de marge.

**Formes** : tout est à **angles droits**. Rayon 0 pour les blocs, boutons, champs, menus, images, boîtes de dialogue et messages. Seules rondeurs : les formes dans les tableaux, les cercles d'état, la pastille de nombre, et la pilule de navigation sur grand écran.

**Relief** : aucun. Pas d'ombre ni d'élévation Material, même au défilement. Seule exception : un menu ouvert (flou 30, décalage 10, noir à 20 %).

**Filets** : 1 d'épaisseur, `line`, entre deux lignes d'une même zone de lecture. Entre deux blocs de couleur : rien, ils se touchent.

## 5. Les tableaux

Une composition est un carré de 200 × 200, dessiné en `CustomPainter`, sans image. Elle est attribuée par `subject.id % 8`, avec son aplat de fond. Un dossier garde donc le même tableau et la même couleur sur tous les écrans, à tous les niveaux. À partir du neuvième dossier, les tableaux reviennent.

Lecture des tables :
- `rect x y l h` : rectangle.
- `disque cx cy r` : disque plein.
- `part cx cy r début balayage` : part de disque, angles en degrés, comme `Canvas.drawArc` avec `useCenter: true` (0 = à droite, sens des aiguilles d'une montre).
- `tri` : triangle par ses trois sommets.
- `trait` : ligne noire de 1,6 **à l'écran**, quelle que soit la taille du tableau. C'est cette finesse à côté des gros aplats qui fait le raffinement : ne pas l'oublier, ne pas l'épaissir.
- `noir` = `#111111`. Dessiner dans l'ordre, du fond vers l'avant.

| N° | Aplat | Formes |
|---|---|---|
| 0 | `coral` | rect 100 0 100 200 `apricot` ; part 200 0 78 90 90 `blue` ; disque 100 112 60 noir ; part 100 112 60 -90 180 `cream` ; trait en arc : centre 100 112, rayon 84, de 90 sur 180 ; traits (100,0)-(100,200), (0,112)-(40,112) |
| 1 | `blue` | part 50 100 50 180 180 `coral` ; part 150 100 50 0 180 noir ; part 50 200 50 180 180 noir ; rect 0 100 100 18 `cream` ; disque 150 52 30 `apricot` ; rect 150 150 50 50 `coral` ; trait (0,100)-(200,100) ; traits verticaux de y 160 à 200 en x 108, 116, 124, 132, 140 ; de y 8 à 28 en x 108, 116, 124 |
| 2 | `apricot` | rect 0 0 100 100 `blue` ; part 100 100 100 180 90 `cream` ; part 100 100 100 270 90 noir ; rect 0 100 50 100 `coral` ; disque 75 150 25 noir ; part 150 200 50 180 180 `blue` ; rect 100 100 100 26 `coral` ; traits (100,0)-(100,200), (50,100)-(50,200), (0,150)-(50,150) |
| 3 | `cream` | disque 100 100 92 `blue` ; part 100 100 92 270 180 `coral` ; disque 100 100 62 noir ; part 100 100 62 90 180 `apricot` ; disque 100 100 28 `cream` ; traits (100,0)-(100,200), (0,100)-(72,100), (128,100)-(200,100) |
| 4 | `cream` | tri (0,200) (100,24) (100,200) noir ; tri (100,24) (200,200) (100,200) `coral` ; disque 160 48 32 `blue` ; rect 0 0 50 50 `apricot` ; traits (0,0)-(200,200), (100,0)-(100,24) |
| 5 | `coral` | carrés de 50, coin en haut à gauche : noir (0,0) (100,50) (50,100) (150,150) ; `cream` (50,50) (150,0) (0,150) ; `apricot` (100,0) (150,100) (100,150) ; `blue` (0,100) |
| 6 | `apricot` | disque 72 100 66 `blue` ; disque 128 100 66 `cream` ; leur intersection en noir ; trait (0,100)-(200,100) |
| 7 | `blue` | neuf disques de rayon 24, centres en 36, 100, 164 : diagonale (36,36) (100,100) (164,164) `cream` ; (100,36) (36,164) (164,100) noir ; (164,36) (36,100) (100,164) `coral` |

**Couleur d'une bande** (`BandColor`, enregistrée avec le dossier) : choisie quand un dossier principal est créé, importé ou remonté à la racine. C'est l'aplat de son tableau ; si une bande voisine l'a déjà, le suivant qui est libre dans l'ordre `coral`, `blue`, `apricot`, `cream`. Ensuite elle ne change plus quand on ajoute, renomme ou supprime un dossier : après un changement de nom, une suppression ou un déplacement, deux bandes voisines peuvent donc avoir la même couleur. Elle ne sert que dans les listes de bandes.

**Usage**
- Un tableau touche toujours au moins deux bords de son bloc. Il n'est **jamais** centré dans un cadre avec du vide autour, comme une icône.
- Taille minimale : 84 de côté. En dessous, ce n'est plus un tableau : on n'en met pas.
- Il peut être recadré (`BoxFit.cover`), jamais déformé.
- Un tableau par bloc. Deux côte à côte seulement dans un bilan ou un message plein écran : ils forment alors une frise, sans espace entre eux.
- **Sans dossier** (créer, régler, message) : tableau 0, 1, 2 ou 3, choisi une fois pour toutes par écran. Déjà choisis : nouveau cours, 0 ; révision de tous les dossiers, 1 ; préparation d'un cours tant que son dossier n'est pas connu, 2 ; parcours des fiches d'un seul cours, 2 ; modification d'une fiche ouverte sans dossier connu, 2 ; conversations avec l'IA, 2 ; frise des messages d'erreur, 0-1 ; frise de fin de session, de fin d'import, de fin d'export et des écrans vides, 2-3 ; import de notes, 0 ; export de tous les dossiers vers Obsidian, 0.
- **Écran ouvert depuis un dossier** : son tableau et son aplat viennent de l'identifiant de dossier que l'écran connaît déjà (paramètre de la route ou donnée du ViewModel). On n'ajoute jamais une lecture de données pour les obtenir. Si l'identifiant arrive après le chargement, l'en-tête n'est dessiné qu'une fois connu : il ne change pas de couleur sous les yeux.
- **Nouveau tableau** : 3 à 6 formes, au moins 3 des 4 aplats, une grande masse noire, un ou deux traits fins, des coordonnées multiples de 25 si possible.

**Les lettres de formes** (`ShapeLetters`) : l'alphabet du mot géant. Chaque lettre est construite avec les formes et les traits d'un tableau, sans fond, sans contour et sans police.
- Grille commune : haut des majuscules 0, haut des minuscules 50, ligne de base 150, bas du « g » 207 ; 9 entre deux lettres. Traits de 1,6 à l'écran, comme dans les tableaux.
- D'où vient chaque lettre : D, tableau 0 ; F, i, s, 1 ; R, e, é, r, 2 ; c, o, 3 ; h, t, 4 ; T, 5 ; a, g, 6 ; l, 7.
- En mode sombre, le noir et le crème s'échangent, sauf les traits et les petits ronds noirs posés sur une couleur : le bord d'une lettre doit ressortir du fond. Les autres couleurs ne changent pas.
- **Équilibre des couleurs** : l'abricot couvre environ un cinquième d'un mot (au moins 15 %), sinon le mot paraît seulement bleu et rose.
- Le crème reste à l'intérieur d'une lettre ou entre deux couleurs plus fortes : au bord, il se perdrait dans le fond clair. L'abricot peut toucher le bord, si une forme noire ou bleue de la même lettre garde sa silhouette.
- Une lettre répétée dans un mot (les « s » de Dossiers) peut échanger ses couleurs une fois sur deux.
- Nouvel onglet avec une lettre absente : la dessiner dans `ShapeLetters`, d'après un tableau. Ces lettres ne servent qu'au mot géant.

**L'icône de l'app** : un cerveau vu de dessus, six lobes arrondis sur `apricot`, dans le même style (`ic_launcher_foreground.xml`). Mêmes couleurs en clair et en sombre ; une version d'une seule couleur sert aux icônes à thème d'Android 13 et plus.

## 6. Les gabarits d'écran

### A. Onglet (Dossiers, Tchat, Fiches, Réglages)
1. **Mot géant** sur `page` (marge haute 14, basse 16). Le titre de l'onglet, entier, en lettres de formes (section 5), calé à gauche. Majuscules de 84 au maximum ; la taille diminue pour que le plus long des titres d'onglets tienne sur la largeur, et elle est la même dans tous les onglets. Le mot n'est jamais coupé.
2. Dans l'onglet Cours, la ligne « Reprendre » (section 7), puis l'état en cours s'il y en a, sur `page`.
3. La liste, en bandes ou en lignes.
4. L'action principale : bloc `action` pleine largeur, collé au-dessus de la navigation, ou juste sous le mot géant si c'est la première chose à faire. Dans l'onglet Tchat, c'est la **barre de message** : on écrit sa question ou on ajoute une photo directement, et l'envoi crée la conversation et l'ouvre. Elle reste en bas quand la liste défile, et passe au-dessus du clavier.
5. La navigation.

Au défilement, le mot géant laisse place à une barre de 64 (`CollapsedBar`) : titre entier en `bar`, puis les actions, l'action principale devenant un carré `action` de 64. Le bloc d'action du bas disparaît alors : jamais deux actions noires. La barre n'apparaît que lorsque le mot géant est **entièrement** sorti de l'écran ; si la liste est trop courte pour ça, ou si la fenêtre fait moins de 420 de haut, il n'y a pas de barre. Son apparition ne décale jamais le contenu et ne clignote pas.

Une action secondaire (« Nouveau dossier ») se place en haut à droite, au-dessus du mot géant, puis dans la barre. Deux au plus : « Importer des notes », puis « Nouveau dossier ». Un onglet vide garde son mot géant : seul le texte du vide remplace la liste.

### B. Écran ouvert (dossier, parcours des fiches, préparation)
**En-tête coloré**, puis zone `paper` jusqu'en bas. L'en-tête a l'aplat du dossier. Ligne du haut, 48 : retour à gauche, chemin s'il y en a un, actions à droite. Dessous, le titre `poster` à gauche, sur deux lignes au maximum, calé en bas ; à droite, le tableau, collé au bord droit et au bord bas, sur 35 à 50 % de la largeur. Hauteur totale : 176 environ, 200 avec un titre sur deux lignes. Le titre ne passe jamais sur le tableau.

**Écran d'un dossier** : le chemin en haut, la ligne « Reprendre », les dossiers qu'il contient (lignes de dossier), puis ses cours (lignes de lecture). Sous le titre, « Annale » ou « TD » ; rien pour un cours. Le même ordre, les sous-dossiers d'abord, vaut pour le parcours des fiches et le choix des cours à réviser. « Nouveau dossier » et le menu du dossier ouvert sont en haut à droite ; une nouvelle action sur le dossier s'ajoute dans ce menu (« Importer des notes », « Exporter vers Obsidian »), pour laisser sa place au chemin. Action principale : « Nouveau cours », en bas. Le retour mène au dossier parent ; si ce parent se déplie seulement, au dossier le plus proche au-dessus qui a un écran, sinon à la racine. Dans le chemin, toucher un dossier qui se déplie seulement le montre déplié, là où mène ce retour.

**Déplier ou ouvrir** (onglet Cours, `FolderScreens`) : un dossier se déplie sur place, sauf s'il ressemble à une période d'études par son nom (« L2 », « Semestre 1 », « 2026-2027 », « MPSI ») et ne contient aucune autre période. Une matière et un chapitre se déplient donc toujours, une année qui contient des semestres aussi ; un semestre ouvre son écran. La flèche l'annonce : `expand_more` (retournée une fois déplié) ou `chevron_right` (`FoldArrow`). Les dossiers dépliés, le dernier écran de dossier et le dernier cours lu sont gardés quand l'app se ferme ; elle rouvre sur ce dernier écran.

### C. Formulaire ou tâche (créer, envoyer)
En-tête de B. Dessous, zone `paper` d'un seul tenant, découpée par des filets, dans l'ordre où on remplit. Les choix de même niveau forment une **rangée de blocs collés**, bord à bord. L'action principale est un bloc `action` pleine largeur, collé en bas de l'écran.

### D. Concentration (révision)
En-tête de B, réduit à 132 (48 + 84). Dessous, le texte seul sur `paper`, marge 22. En bas, les réponses en blocs pleins collés aux bords. Rien d'autre.

### E. Lecture (cours)
En-tête de B, qui disparaît au défilement au profit de la barre de 64, avec le bouton retour et l'aplat de l'en-tête pour fond (mêmes règles d'apparition que pour un onglet). Une action rare (« Exporter en Markdown ») reste dans l'en-tête et n'est pas reprise dans la barre : le titre a besoin de la place. Texte `body` sur `paper`, marge 20, sans aucune décoration.

**Conversation avec l'IA** : même gabarit, avec les questions dans leur bloc et les réponses en texte `body`, pleine largeur. En bas, la barre de message, toujours là. La liste s'ouvre à sa fin et suit le texte qui arrive, jamais contre le doigt : dès qu'on remonte, elle ne bouge plus, et elle suit de nouveau quand on revient en bas.

### F. Bilan ou message plein écran (session terminée, vide, erreur)
Une frise de deux tableaux, pleine largeur, hauteur 210. Dessous, `verdict`, une ou deux lignes, puis le bloc `action` en bas. Pour un message long, `poster` à la place de `verdict`. C'est le composant `PosterMessage`. Si on peut quitter l'écran, une ligne de 48 au-dessus de la frise porte le retour, le nom de l'écran et les actions (`MessageTopBar`). Dans une fenêtre basse, la frise se réduit à 84.

### Grand écran
- **600 à 999 de large** : mêmes blocs, pleine largeur ; le texte à lire est limité à 680.
- **1000 et plus** : mot géant avec des majuscules de 168, réduites si la largeur manque. Les dossiers principaux deviennent des **affiches verticales** collées les unes aux autres et au bord bas, de hauteurs différentes (330, 382, 300, 356, puis on recommence) : tableau carré en haut, nom en bas sur l'aplat. L'action principale est un grand bloc `action` dans l'angle en bas à droite, texte 50. Une affiche ne se déplie pas : toute affiche ouvre l'écran de son dossier, où les dossiers se déplient. Navigation en pilule `paper`, centrée en haut dans sa propre bande `page`, onglet actif en `action`. Les affiches font 212 de large ; si elles ne tiennent pas toutes, la rangée défile sur le côté. Si la hauteur manque, elles et leurs tableaux raccourcissent : un nom n'est jamais coupé, ni en bas, ni au milieu d'un mot. Pour Tchat, Fiches et Réglages, le contenu reste une liste sous le mot géant, limitée à 680 ; dans Tchat, la barre de message occupe tout le bas.
- **Écrans B à E en 1000 et plus** : l'en-tête devient une colonne de 380 à gauche, sur toute la hauteur : retour en haut, tableau de 380, titre `posterWide` dessous. Le texte est à droite. Si la fenêtre est basse, le tableau et le titre défilent.

## 7. Composants

**Navigation (mobile)** : fond `paper`, hauteur 78, quatre onglets (Cours, Tchat, Fiches, Réglages), icône 24 et `label`. Onglet actif : `ink`, graisse 600, barre `blue` de 5 en haut. Les autres : `inkSoft`, graisse 400. La hauteur grandit avec la taille du texte. Un nom d'onglet ne se coupe jamais : si le plus long ne tient pas dans son quart de largeur, les quatre noms rétrécissent ensemble. Pas de pilule Material derrière l'icône.

**Pastille de nombre** : `coral`, texte `onFlat` 12 en 600, ronde, hauteur 20. C'est le seul texte sous 14.

**Icônes** : Material `outlined`, taille 24 à 26, 30 à 34 dans un bloc d'action. Elles servent uniquement à agir ou à signaler un état. **Une icône n'est jamais une décoration** et ne représente jamais un dossier.

**Bloc d'action** : rectangle `action`, hauteur minimale 66 (92 tout en bas d'un écran sans navigation, avec 14 de marge sous le texte), texte `onAction` en `band`. Texte à gauche et icône à droite, marge 20. Désactivé : fond `ink` à 12 %, texte `ink` à 55 %, même place. Pressé : fond à 85 %. Pendant l'envoi, l'anneau remplace l'icône. En bas d'un écran, le bloc descend jusqu'au bord, derrière la barre du système, et sa hauteur augmente d'autant. Son contour de sélection clavier est en `onAction`.

**Action secondaire** : bouton d'icône 48 × 48 sans fond, ou texte `strong` avec icône, sans contour.

**Rangée de choix** : deux à quatre blocs égaux, collés, hauteur minimale 92, sur `page` avec un filet vertical entre eux. Icône 28 en haut à gauche, mot en `strong` en bas à gauche, marge 14. Désactivé : contenu à 40 %. Si un mot ne tient pas, les blocs s'empilent. Ces blocs collés n'ont pas besoin des 8 d'écart entre zones tactiles : ils sont assez grands.

**Rangée de sélection** : deux à quatre blocs égaux, collés, dont un seul est choisi. Hauteur minimale 66, mot en `strong` à gauche, marge 14, filet entre deux blocs. Choisi : fond `paper`, texte `ink` en 600, barre `ink` de 4 en bas. Les autres : fond `page`, texte `inkSoft` en 400. Désactivé : texte atténué. Si un mot ne tient pas, les blocs s'empilent (`SelectRow`). Dans un formulaire, le nom du champ est au-dessus en `small`, avec un filet au-dessus et en dessous des blocs (`SelectField`).

**Bande de dossier** (dossiers principaux) : pleine largeur, hauteur 92 (84 à partir de 6 dossiers), aplat du dossier. Nom `band` à gauche (marge 20), puis menu de 48 (onglet Cours), flèche de 48, puis tableau carré collé à droite. Si un mot du nom ne tient plus (petit écran et grande police), la flèche passe sous le menu (`FolderEnd`). Aucun filet, aucun écart (`SubjectBand`).

**Bande dépliée** : les choix s'affichent dessous, sur le même aplat, en lignes de 50 séparées par un filet noir à 20 %. Icône 22, texte 17 en 500, 600 pour le choix principal de l'onglet Fiches (`ExpandableSubjectBand`, `UnfoldedEntries`). Une ligne peut finir par un bouton d'icône de 48 pour une seconde action (« Réviser ce cours ») ou par le menu « Options », séparé du texte de 8. Un dossier rangé dans celui de la bande est une ligne sans icône, nom en 600, puis une action et une flèche : il se déplie sur place, toujours sur l'aplat de la bande, et son contenu est décalé de 20 par niveau, 4 fois au plus et moins si un mot ne tient pas (`BandFolder`). S'il a son propre écran, sa flèche est un chevron et il l'ouvre. Un dossier vide déplié le dit en une ligne, en 400 : « Ce dossier est vide. » (`BandNote`).

**Ligne de dossier** : un dossier rangé dans un autre, au-dessus des cours. Fond `page`, hauteur minimale 84, filet en dessous. Nom `heading` à gauche (marge 20), menu de 48, flèche de 48 (sous le menu si un mot ne tient pas), puis tableau carré de 84 collé à droite. Déplié, son contenu est dessous sur `paper`, avec les mêmes lignes que la bande dépliée, en `ink`, filets `line`, décalé de 20 dès le premier niveau. La couleur du dossier ne sort pas de son tableau : l'en-tête reste le seul aplat de l'écran (`FolderRow`).

**Chemin** : « Dossiers / Semestre 1 / », les dossiers qui contiennent celui qui est ouvert, dont le nom est déjà le grand titre. Dans la ligne du haut de l'en-tête, à côté du retour ; texte 17 en 500, `onFlat`. Chaque partie est un bouton d'au moins 48 × 48. Trop long, il défile sur le côté et montre d'abord sa fin. S'il reste moins de 160 de large, ou si le texte est agrandi à plus de 130 %, il passe sur sa propre ligne, sous le retour (`PathBar`).

**Ligne à choisir** : pour choisir un seul élément d'un arbre. Fond `paper`, hauteur minimale 66, `strong`, filet en dessous, décalage de 20 par niveau, 4 fois au plus et moins si un mot ne tient pas. Choisie : fond `page` et coche de 24 à droite (`PickRow`).

**Choix d'un dossier** : gabarit C, ouvert par-dessus les onglets. Tout l'arbre en lignes à choisir ; en haut à droite, « Nouveau dossier » le crée dans celui qui est choisi. L'action principale valide. Le dossier qu'on déplace et son contenu ne sont pas proposés (`SubjectPickerScreen`).

**Ligne de lecture** : sur `paper` ou `page`, hauteur minimale 66, `strong` puis `small`, filet entre deux lignes. Une icône au début est centrée dans une colonne de 40, comme les cercles d'état. Si la ligne ouvre un autre écran, elle finit par un chevron, ou par le menu « Options » si elle en a un (`ReadingRow`).

**Reprendre** : le dernier cours ouvert, et lui seul, en haut des écrans de l'onglet Cours. Ligne de lecture sur `paper`, « Reprendre » en `small` au-dessus du titre, chevron à droite, filet en dessous. Absente s'il n'y en a pas ou s'il a été supprimé. Le retour ramène à l'écran d'où on l'a touchée (`ResumeRow`).

**Ligne à cocher** : ligne de lecture avec une case au début, pour choisir plusieurs éléments. Case carrée à angles droits, contour `ink` de 2 ; cochée : fond `ink`, coche `paper`. Toute la ligne se touche (`CheckRow`).

**Ligne d'état** : cercle de 40 à gauche. Erreur : disque `ink` et point d'exclamation. En cours : anneau de 4, `ink` à 15 %, un quart en `ink`, qui tourne en 1,2 seconde. Si un mot ne tient pas à côté du cercle (grande police), le cercle et la flèche passent au-dessus et le texte prend toute la largeur. C'est aussi l'indicateur de chargement de toute l'app.

**Champ de texte et liste déroulante** : sur `paper`. Pas de cadre : un trait `ink` de 2 en dessous seulement. Nom du champ au-dessus en `small`, à taille constante, valeur en `heading`, hauteur 64. Actif : trait `blue` de 4. Erreur : trait et message `error`, message dessous.

**Champ à choisir** : même dessin qu'un champ de texte, pour une valeur choisie sur un autre écran. Nom du champ, valeur en `heading`, précision éventuelle en `small`, chevron à droite. Tout le champ se touche (`PickField`).

**Menu** : fond `paper`, angles droits, lignes de 48, texte 16 en 500.

**Boîte de dialogue** : fond `paper`, angles droits, marge 24, titre en 26 graisse 500. Bouton de confirmation : rectangle `action`. Annuler : texte seul. Une suppression n'est pas rouge : c'est le titre qui prévient.

**Boîte de saisie** : boîte de dialogue avec un champ de texte. Même aspect. S'il reste moins de 420 de haut au-dessus du clavier (téléphone à l'horizontale), les boutons défilent avec le reste : fixes, ils prendraient toute la place. Quand le clavier s'ouvre, la boîte défile jusqu'à montrer le champ en entier, et les boutons s'il reste de la place. Toute boîte avec un champ de texte l'utilise (`TextFieldDialog`).

**Boîte de choix** : boîte de dialogue où l'on choisit une action parmi deux ou trois. Titre, puis une ligne de lecture par choix (icône, nom, explication), collées aux bords et séparées par un filet, puis Annuler en texte seul en bas à droite. Marge de 20 pour aligner le titre sur les lignes. Toucher une ligne suffit : pas de bouton de confirmation. Si un choix est déjà en place (type d'un document), une coche de 24 le montre à droite. Largeur maximale 680, comme la boîte de liste (`ChoiceDialog`).

**Boîte de liste** : boîte de dialogue qui montre une longue liste de noms, ouverte par une ligne de lecture qui en donne le nombre. Titre, noms en `small`, puis Fermer en texte seul en bas à droite. Tout défile ensemble (`NameListDialog`, ouverte par `NameListRow`).

**Boîte d'attente** : bloque toute l'app pendant un travail court qui remplace ce que les écrans montrent (import d'une sauvegarde). Une ligne d'état avec l'anneau, sans titre ni bouton, largeur maximale 680. Ni le retour du téléphone ni un appui à côté ne la ferment : seulement la fin du travail, réussi ou non. Un travail long ou qu'on peut annuler se montre dans l'écran, pas ici (`WaitingDialog`).

**Message temporaire** : rectangle `action` pleine largeur, texte `onAction` 16, action en `strong` et en `coral` (en mode sombre : `onAction`, graisse 600), au-dessus des blocs du bas. En révision, une fiche souvent oubliée est signalée ainsi, sans arrêter la session : « Fiche précédente souvent oubliée (8 fois) », action « Suspendre » (`showActionMessage`).

**Interrupteur** : piste `ink` et bouton `paper` quand il est actif ; piste `ink` à 25 % sinon.

**Étiquette** : `tag`, sans fond, en `ink`. Elle se distingue par ses majuscules.

**Fiche** : pas de carte. Étiquette et menu, contexte `small`, 20 d'espace, texte `reading`, consigne centrée en bas.

**Marque d'une fiche** : une icône de 24 et un ou deux mots en `label` 600, en `ink`, sans fond, à droite de l'étiquette ; elle passe dessous si la place manque. « Suspendue » (`pause_circle_outline`) ; « Souvent oubliée » (`flag_outlined`), à partir de 8 oublis. Les deux peuvent être là ensemble (`FlashCard`).

**Boutons de note** : quatre blocs égaux collés entre eux et aux bords, hauteur minimale 100, couleurs de la section 2. Nom 17 en 600, délai 16 dessous : « 10 min », « 6 j », « 1,5 mois », « 1,1 an » (`formatDelay`). Avec une grande police, deux rangées de deux (`GradeBlocks`).

**Encadré dans un cours** : barre verticale de 8 à gauche, pas de fond, marge 14, titre en `strong` avec icône. info et abstract `blue` ; important et warning `coral` ; tip et question `apricot` ; note et success `ink`. L'icône et le titre restent en `ink` : l'aplat seul ne serait pas assez contrasté.

**Encadré repliable** (`> [!type]-` fermé au départ, `> [!type]+` ouvert au départ) : le même encadré, avec une flèche `expand_more` de 24 en `ink` à droite du titre, qui fait un demi-tour à l'ouverture. Toute la ligne du titre est le bouton, hauteur minimale 48. Le corps se déplie en hauteur. Sans texte à déplier, pas de flèche : c'est un encadré simple. Dans une fiche, toucher le titre ouvre l'encadré, toucher ailleurs retourne la fiche (`Callout`).

**Image ou photo** : angles droits, collée au bord gauche ou alignée sur la marge, cadrée pour remplir. Miniature dans une liste : 72 × 96, collée au bord gauche. Une photo qui n'est pas encore envoyée se pivote : bouton d'icône de 48, `rotate_90_degrees_cw_outlined`, à gauche de la corbeille, « Pivoter la page 2 » pour le lecteur d'écran. Chaque appui fait un quart de tour vers la droite, visible tout de suite ; l'envoi est désactivé le temps de tourner l'image. Si la ligne est trop étroite, les boutons passent sous le nom de la page (`PhotoThumbnail`).

**Ligne qu'on déplace** : fond `paper`, trait `ink` de 2 en haut et en bas, sans ombre.

**Étapes d'un traitement** : une ligne d'état par étape. Faite : disque `ink` avec une coche. En cours : anneau. À venir : cercle vide, trait 2, `ink` à 30 %. Échec : disque `ink` avec point d'exclamation, texte `error` (`StepLine`).

**Onglet qui défile** : `TabScrollScaffold` gère le mot géant, la petite barre et le bloc d'action du bas. Tout nouvel onglet l'utilise.

**En-tête et contenu** : `HeaderLayout` pose l'en-tête coloré au-dessus d'un contenu qui défile seul, comme une fiche (gabarits B et D). Dans une fenêtre basse, l'en-tête défile d'abord ; sur grand écran, il devient la colonne de gauche.

**Bloc de question** : question de l'utilisateur dans une conversation. Bloc `question` collé au bord droit, retrait de 48 à gauche (20 en très grand texte), sans arrondi ni ombre, `body` en 500. Toutes les questions ont la même couleur : les aplats restent réservés aux dossiers et aux notes. Au-delà de 6 lignes, le texte est coupé et « Tout afficher » l'ouvre. Une photo jointe remplit le haut du bloc, d'un bord à l'autre, haute de 200 ; deux se partagent cette hauteur côte à côte ; à partir de trois, la première garde toute la largeur et les autres forment dessous une rangée de 96, séparées de 4. Le cadrage part du haut de la page. Ces hauteurs ne dépendent jamais des images : rien ne bouge quand elles arrivent. Sous le texte, une précision (« Avec la fiche et le cours « … » », photos perdues) est en `body` 400 (`QuestionBlock`, `QuestionPhotos`).

**Barre de message** : en bas d'une conversation et de l'onglet Tchat, fond `paper`, trait `ink` de 2 en haut (`blue` de 4 quand on écrit), hauteur 66 au moins. Le champ grandit avec le texte, jusqu'à 40 % de la hauteur de l'écran, puis défile. À droite, « Envoyer » en carré `action` ; vide, il est désactivé. Pendant une réponse, la barre ne change pas : seule la flèche devient un carré plein qui arrête (« Arrêter »), et on peut déjà écrire la question suivante. L'envoi ferme le clavier. À gauche, « + » (zone de 56) ouvre au-dessus la rangée de choix Photo et Galerie, et devient une croix pour la refermer (`MessageBar`).

**Modification d'une question** : un crayon `inkSoft` dans le retrait, en haut à gauche du bloc de question ; en très grand texte, en bas du bloc. Il reste en place pendant une réponse, désactivé. Le texte et les photos de la question reviennent dans la barre de message. Au-dessus, une bande `paper` avec un filet en bas dit ce qui sera supprimé, en `small`, avec une croix pour annuler (`EditingStrip`). Le retour du téléphone annule aussi. Le brouillon d'avant revient ensuite.

**Retour en bas** : carré de 48 en bas à droite de la conversation, fond `paper`, trait `ink` de 2, flèche vers le bas. Visible seulement quand la fin est à plus d'une demi-hauteur de liste. Jamais en `action` : le carré noir reste celui de l'envoi (`ReturnToEndButton`).

**Photos à envoyer** : bande `paper` au-dessus de la barre de message, avec un filet en bas. Miniatures de 72 × 96 (48 de haut si la fenêtre est basse), chacune suivie de « Pivoter » et de sa corbeille ; la bande défile sur le côté. Seule, une photo est accompagnée de « 1 photo ». Un anneau tient la place de celles qui se préparent (`PendingPhotos`).

**Photo en entier** : fond `paper`, barre « Photo » ou « Photo 2 sur 3 » avec le retour, photo entière au centre, agrandie avec deux doigts (`PhotoScreen`).

**Joints à votre question** : ce qui partira avec la première question, à la place du texte d'accueil. Titre `small` en `inkSoft`, puis la fiche (recto en 600, « Fiche » dessous) et le cours en ligne de lecture, entre des filets (`JoinedCard`).

**Repère de résumé** : là où l'IA repart d'un résumé, une phrase `small` en `inkSoft` entre deux filets, sans icône ni couleur. Les messages au-dessus restent lisibles (`ChatEntryView`).

**Avis d'essai** : seulement dans une version d'essai dont l'IA est simulée. Bande `page` sur toute la largeur, `small` en `ink`, au-dessus de la barre de message ; à la fin de la liste si la fenêtre est basse.

**Question sur une fiche** : dans une session de révision, une fois la réponse affichée, icône `chat_bubble_outline` à gauche de « ⋮ ». Jamais avant la réponse, ni quand on parcourt les fiches.

**Fin d'une réponse** : dans l'ordre, « Cours utilisés » (une ligne par document, un document supprimé reste écrit sans être touchable), puis la ligne d'état si la réponse est arrêtée, interrompue ou en échec, avec « Réessayer » sur la dernière réponse seulement, puis le coût en `inkSoft`. Un coût inconnu s'écrit « coût inconnu », jamais 0 ; un coût estimé commence par « environ ».

**Note d'en-tête** : texte court en `strong`, `onFlat`, dans la ligne du haut de l'en-tête (« 3 restantes »). Une seule ligne, qui rétrécit si la place manque (`HeaderNote`).

**Très grands titres** : si le mot le plus long ne tient pas, le titre rétrécit (`fitLongestWord`), il n'est jamais coupé au milieu d'un mot.

## 8. Les états

| État | Présentation |
|---|---|
| Chargement de l'écran | L'anneau, centré, sur le fond de l'écran |
| Travail en cours | Ligne d'état avec l'anneau et le texte |
| Vide | Gabarit F si tout l'écran est vide ; sinon le texte en `heading` sur la zone de lecture, aligné à gauche |
| Erreur plein écran | Gabarit F, texte en `poster` |
| Erreur sur une ligne | Ligne d'état, texte `error` |
| Désactivé | Même place, même taille, contenu atténué. Un élément ne disparaît pas parce qu'il est désactivé |
| Pressé | Voile `ink` à 8 % |
| Sélection clavier | Contour `ink` de 3, à l'intérieur du bloc |

## 9. Mouvement

Net et architectural : 220 ms, `Curves.easeOutCubic`. Les blocs glissent ou s'étendent, ils ne rebondissent pas. Une bande se déplie en hauteur, une fiche change de côté en fondu, le mot géant laisse place à la barre au défilement. Les tableaux ne bougent jamais.

## 10. Créer ou refaire un écran : la méthode

1. **Lister** tout ce que l'écran contient aujourd'hui (ou doit contenir) : textes exacts, actions, états (chargement, erreur, vide, en cours, désactivé). Rien ne doit disparaître.
2. **Choisir le gabarit** (section 6). Un écran = un seul gabarit. Si aucun ne convient, prendre le plus proche, ne pas en inventer un.
3. **Nommer l'action principale.** Il y en a une par écran, parfois zéro. Tout le reste est secondaire.
4. **Placer les composants** de la section 7, dans l'ordre du plus utile au moins utile.
5. **Distribuer la couleur en dernier**, en respectant le budget de la section 2.
6. **Dessiner tous les états**, pas seulement le cas idéal (section 8).
7. **Vérifier** avec la liste de contrôle, à la fin de ce document.

Il manque un composant ? Le construire avec les couleurs, les tailles et les formes d'ici, le ranger dans `lib/ui/core/design/`, puis **l'ajouter à la section 7**. Un écran ne contient jamais de couleur, de taille de texte ou de rayon écrits en dur.

## 11. Lisibilité et accessibilité

Ces règles passent avant l'esthétique.

- **Contraste** : 4,5 pour 1 au minimum pour tout texte et toute icône utile. Les couples autorisés sont dans la section 2. Aucun autre couple n'est permis sans le calculer.
- **Taille** : aucun texte sous 14. Le texte à lire (cours, fiches, explications) fait 16 au minimum.
- **Texte long** : interligne 1,5, lignes de 70 caractères au maximum (largeur limitée à 680), aligné à gauche, jamais sur un dessin.
- **Zones tactiles** : 48 × 48 au minimum, même quand l'icône est plus petite. 8 d'écart entre deux zones voisines.
- **Grande police du téléphone** : l'écran doit rester utilisable à 200 %. Les hauteurs données ici sont des **minimums**, jamais des hauteurs fixes autour d'un texte. Seuls les très grands titres limitent leur agrandissement à 1,3.
- **Petit écran et paysage** : pas de débordement à 320 × 568 ni à 740 × 360. Si la place manque, l'en-tête défile avec le contenu.
- **La couleur ne porte jamais seule une information** : toujours un mot ou une icône avec.
- **Lecteur d'écran** : les dessins décoratifs sont exclus (`ExcludeSemantics`) ; chaque bouton sans texte a un `tooltip` ; les titres sont marqués `Semantics(header: true)`.
- **Animations** : désactivées si `MediaQuery.disableAnimationsOf(context)` est vrai.

## 12. Les textes

- En français, avec les accents, sans émoji et sans point d'exclamation.
- **Refaire un écran ne change jamais ses textes.** On n'ajoute ni slogan, ni sous-titre, ni compteur, ni étiquette décorative.
- On n'affiche pas une donnée que le ViewModel ne fournit pas.
- Un bouton dit ce qu'il fait, avec un verbe ou un nom clair : « Envoyer », « Nouveau cours ».
- Majuscule au premier mot seulement. Exception : « PAR CŒUR », « COMPRÉHENSION » et « MÉTHODE ».
- Une erreur dit ce qui s'est passé, puis quoi faire. Un écran vide dit comment le remplir.
- Un nom de dossier peut être long : il passe sur 2 lignes, puis se termine par « … ».

## 13. Dans le code Flutter

**Organisation**

| Fichier | Contenu |
|---|---|
| `lib/ui/core/design/app_colors.dart` | Les couleurs de la section 2, en `ThemeExtension<AppColors>`, version claire et sombre |
| `lib/ui/core/design/app_text.dart` | Les styles de texte de la section 3 |
| `lib/ui/core/design/app_sizes.dart` | Espacements, rayons, hauteurs de la section 4 |
| `lib/ui/core/design/art_panel.dart` | Les huit tableaux de la section 5 et la frise |
| `lib/ui/core/design/shape_letters.dart` | L'alphabet de formes de la section 5 |
| `lib/ui/core/design/giant_word.dart` | Le mot géant des onglets |
| `lib/ui/core/design/` (un fichier par composant) | Les composants de la section 7 |
| `lib/ui/core/theme.dart` | `lightTheme` et `darkTheme`, construits uniquement à partir des fichiers ci-dessus |

Si un de ces fichiers n'existe pas encore, le créer à partir de ce document, avec seulement ce dont l'écran a besoin.

**Règles**

- La police est déjà dans `assets/fonts/` et déclarée dans `pubspec.yaml` sous le nom `Outfit`. Pas de paquet `google_fonts`, pas de téléchargement : l'app marche hors ligne.
- Aucune nouvelle dépendance pour le design.
- `theme.dart` règle les composants Material standards (boîtes de dialogue, champs, menus, interrupteurs, messages) pour qu'ils suivent ce document partout, y compris sur les écrans pas encore refaits.
- **On ne touche qu'à l'affichage** : jamais aux ViewModels, repositories, services, modèles, routes, ni aux actions appelées. Un `onPressed` garde exactement la même condition et le même appel.
- Garder les protections existantes (`PopScope`, `TapGuard`, `SafeArea`, clés `ValueKey` / `ObjectKey`, `Semantics`, `tooltip`).
- Garder les vrais composants Material sous l'habillage (`FilledButton`, `IconButton`, `NavigationBar`, `Badge`, `TextField`…) : ils apportent le clavier, le lecteur d'écran et l'état désactivé, et les tests les cherchent.
- Commentaires et noms en anglais, comme le reste du code.
- `flutter analyze` et `flutter test` sans erreur. Un test ne change jamais dans ce qu'il vérifie. Le mot géant est un dessin : un `Semantics(label: …, header: true)` porte le mot.

## 14. À ne jamais faire

- Du texte posé sur un tableau.
- Une petite composition centrée dans un carré, utilisée comme icône.
- Des cartes arrondies qui flottent, des marges autour des blocs de couleur.
- Des ombres, des dégradés, des contours autour des blocs.
- Une grille de cases identiques.
- Deux actions noires sur le même écran.
- Un mot géant sur un écran qui n'est pas un onglet.
- Plusieurs couleurs d'aplat sur un écran de lecture ou un formulaire.
- Une barre d'application Material avec son fond et son ombre par défaut.
- Un écran sans rien d'énorme.

## 15. Liste de contrôle

À relire avant de dire qu'un écran est terminé.

- [ ] Tous les textes, actions et états d'origine sont là, mot pour mot.
- [ ] Une seule action principale, visible sans chercher.
- [ ] Le budget de couleurs de la section 2 est respecté.
- [ ] Un élément est vraiment énorme, et il y a un tableau d'au moins 84 qui touche deux bords.
- [ ] Les blocs de couleur vont jusqu'aux bords et se touchent ; aucun coin arrondi.
- [ ] Aucun texte sur un dessin, aucun texte sous 14.
- [ ] Zones tactiles de 48 au minimum.
- [ ] Chargement, erreur, vide, désactivé : dessinés.
- [ ] Rien ne déborde à 320 × 568 avec la police à 200 %, ni en paysage 740 × 360.
- [ ] Mode clair et mode sombre vérifiés.
- [ ] Aucune couleur, taille ou rayon écrit en dur dans l'écran.
- [ ] Si on masque le titre, on reconnaît encore l'app.
