# Les mondes : sauvegardes, copies, corbeille

Pourquoi c'est bâti ainsi, et ce qu'il ne faut pas défaire. Le mode d'emploi est dans le
`README.md`, les règles de code dans `CLAUDE.md`, le détail en tête de chaque fichier.

La demande : jouer plusieurs parties, parfois plusieurs fenêtres à la fois, sans en perdre
une. Trois réponses :
1. un monde ouvert dans une fenêtre du jeu ne s'ouvre pas dans une autre, et le jeu dit pourquoi ;
2. le jeu garde tout seul quelques copies de chaque monde, et on revient à l'une d'elles d'un bouton ;
3. la liste des mondes dit quand on y a joué, et permet de renommer, dupliquer, supprimer ; un
   monde supprimé attend dans une corbeille.

## 1. Cinq règles

1. **Rien ne se perd sans que le joueur l'ait demandé deux fois.** Mettre à la corbeille se fait
   d'un geste, avec « Récupérer » juste après ; vider la corbeille se confirme. Revenir en arrière
   garde d'abord ce qu'on quitte. Seuls la corbeille qu'on vide et la rotation des copies effacent.
2. **Une coupure à n'importe quel instant laisse l'ancien état ou le nouveau**, et le lancement
   suivant s'y retrouve. Chaque geste qui a plus d'un pas se prépare à part, puis se pose d'un
   seul renommage.
3. **Un jeu mort ne bloque pas son monde** : la prise est un port local, que le système rend
   aussitôt. Un jeu qui ne répond pas, lui, se dit, et le joueur peut passer outre.
4. **Une copie impossible n'empêche jamais de jouer.** Elle se dit, une fois.
5. **Ce qu'on ne comprend pas se garde** : fichiers inconnus, formats plus récents, notes d'une
   version plus récente. Ils sont copiés aussi.

Le format des sauvegardes, le protocole et le relief n'ont pas changé.

## 2. Sur le disque

```
user://saves/<monde>/        comme avant, plus :
    .verrou/prise_<n>/fiche.json   qui tient ce monde (port, clé, ordinateur)
    copies.json                    quel dossier de copies est le sien
user://copies/<nom>~<8 signes>/<numéro>_<date>_<raison>_<4 signes>.zip
user://corbeille/<nom>~<8 signes>/ le monde entier, avec corbeille.json (nom, date)
user://chantier/                   un geste en cours : note.json et ce qu'il prépare
```

- Les signes sont tirés au hasard, pour qu'un nom de dossier ne revienne jamais : une note
  oubliée désignerait sinon le monde suivant du même nom, et l'effacerait.
- `saves/` ne contient que des mondes entiers : une version plus ancienne du jeu s'y retrouve.
- Les mondes « __… » (outils, tests) n'ont ni prise ni copies.

| Fichier | Rôle |
|---|---|
| `core/safe_file.gd` | écrire, relire, déplacer, effacer ; `probe` coupe ou refuse un geste, pour les tests |
| `server/world_hold.gd` | un seul jeu par monde |
| `server/world_guard.gd` | un monde ouvert : prise, copies pendant la partie, monde repris ailleurs |
| `server/world_backups.gd`, `server/zip_fast.gd` | les copies, et lesquelles restent |
| `server/world_mend.gd` | un fichier abîmé repris d'une copie |
| `server/world_shelf.gd` | la liste, et les gestes du menu |
| `client/menu/` | les pages, leurs textes (`world_texts.gd`), les dates (`world_dates.gd`) |

## 3. Les écrans

Le menu reste calme : l'accueil propose de continuer, la liste montre les mondes, et tout ce qui
sert rarement est un cran plus loin, dans la même feuille.

- **La liste** : un clic ouvre. Dessous, la dernière partie et les règles ; un état prend cette
  place, en toutes lettres et en italique, jamais par la couleur seule. « ••• » (ou le clic
  droit) mène à la fiche.
- **La fiche** (`WorldCard`) : reprendre, renommer, dupliquer, revenir en arrière, mettre à la
  corbeille. Une question à la fois ; le clavier se pose toujours sur ce qui ne change rien.
- **La corbeille** (`TrashPage`) ne se montre que s'il y a quelque chose dedans. Elle ne se vide
  jamais seule. Un monde dont le dossier a disparu y laisse ses copies : le récupérer le refait.
- **Rien n'est éteint parce qu'un monde est « ouvert ailleurs ».** L'état montré a pu changer :
  c'est le clic qui regarde. Pas de minuterie non plus : on relit en revenant à la fenêtre, ou à
  la page. Fermer l'autre fenêtre, c'est toujours revenir à celle-ci.
- **Deux refus différents.** Un jeu qui répond : la phrase, et c'est tout, sinon deux jeux
  écriraient dans le même monde. Un jeu muet, ou un autre ordinateur (disque partagé) :
  « Réessayer » d'abord, « L'ouvrir quand même » plus discret. L'autre, s'il se réveille, voit
  qu'il n'a plus le monde, n'y écrit plus rien et range sa partie dans une copie.
- **Un travail se fait dans un fil** (`main.gd`, `work`) et ne se dit qu'au bout de 0,4 s.
- **Une page neuve ignore les clics 350 ms** : le second clic d'un double-clic tomberait sur un
  bouton qu'on n'a pas lu.
- **Une petite fenêtre** : la liste se raccourcit d'abord, puis la devise et le titre du jeu
  laissent leur place. Deux barres de défilement l'une contre l'autre ne se comprennent pas.
- **Entre deux boutons côte à côte**, droite et gauche sont dites (`MenuPage.beside`) : Godot
  choisirait un bouton de la ligne d'en dessous, donc un autre monde.
- **Partir sans que rien ne s'enregistre** se demande deux fois, à la pause comme à la fermeture
  de la fenêtre (`Hud.ask_leave`), avec l'heure de la dernière sauvegarde réussie. Le reste de la
  pause se tait tant que la question attend.
- **« C'est moi, reprendre son sac »** : pour le joueur de cet ordinateur seulement, quand le
  pseudo est connu du monde mais pas depuis cette machine.

Écarté : une ligne pleine de boutons par monde (clic malheureux, menu chargé), une confirmation
avant la corbeille (le geste se défait), une corbeille qui se vide seule, la taille des copies à
l'écran (un nombre qui n'aide à rien décider tant que le disque n'est pas plein).

## 4. Ce qui reste ouvert

- À lancer sur Mac et sur Windows : `tools/run_verrou_test.sh` et `tools/run_tests.sh
  "--only=mondes"`. À regarder là-bas : antivirus ou Explorateur qui tient un dossier, réveil
  d'un Mac, fenêtre ralentie en arrière-plan (l'autre lirait « ne répond pas »).
- Coupure de courant : GDScript ne sait pas forcer l'écriture physique. Un morceau abîmé revient
  à l'état de la dernière copie, 30 minutes de jeu au plus.
- Un jeu tué au milieu d'une sauvegarde (quelques millisecondes toutes les 30 s) peut laisser des
  blocs neufs et un sac d'avant.
- Sur un autre ordinateur, le pseudo proposé est neuf : l'ancien sac attend sous l'ancien pseudo.
  Proposer cet ancien pseudo à l'accueil serait mieux.
- `saves/` posé sur un autre disque par un lien : renommer vers la corbeille échoue proprement,
  donc ce geste n'y marche pas.
- Jalon 13 (serveur dédié) : les copies à la demande passent par `WorldBackups` (`docs/plan_jalon13.md` §4.7).
