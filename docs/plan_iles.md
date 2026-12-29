# Les îles du large

Proposition du 29 décembre 2026, à relire avant de construire. Étape sans numéro, comme les
grandes créatures : les jalons 11 à 15 ne sont pas renumérotés.

## Demande

Plusieurs autres îles, à la manière de Raft : on part en radeau, on en découvre une, puis une
autre. Elles paraissent tirées au hasard, chacune a ses contrées, et les pierres n'y sont pas
disposées comme sur la première.

## Le principe

**Aléatoire en apparence, fixé par la graine.** Les îles ne sont pas créées pendant qu'on
navigue : elles sont une fonction pure de la graine, comme le relief. Chaque monde a son archipel,
et deux joueurs, ou une partie rouverte, voient le même. L'impression de hasard vient de ce qu'on
ne les voit pas d'avance :

- la carte ne montre le large qu'une fois qu'on y est passé ;
- la brume cache les îles lointaines, qui sortent peu à peu à l'approche ;
- ni grille visible, ni nombre d'îles annoncé.

## La mer

- L'île d'origine reste en (0, 0) à (2 048, 2 048), **sans un bloc de changé** : constructions,
  pierres et sauvegardes sont conservées.
- Le monde s'étend tout autour, jusqu'à 8 192 × 8 192 (coordonnées de −3 072 à 5 120). Le bord
  reste dans la brume. Pas d'océan sans fin : la carte, le paysage lointain et les pierres
  supposent un monde fini.
- La mer du large est découpée en cases de 1 024 blocs. La graine décide, pour chacune : île ou
  non, place dans la case, taille (200 à 700 blocs), forme et genre. Une trentaine d'îles.
- D'une île à l'autre : environ 700 à 900 blocs, soit une à trois minutes (rame : 5 blocs/s ; à
  la voile, vent dans le dos, près du double). À régler en jouant.

## Les genres d'île

Une contrée dominante, ses plages, parfois une seconde. La première île garde les cinq.

| Genre | Contrées | Ce qui la distingue |
|---|---|---|
| Grand bois | forêt, plage | couvert dense, clairières |
| Tourbière | marais, forêt | mares, mousse luisante |
| Pic | montagne, plage | une seule cime, neige, charbon |
| Prairie | plaine, forêt | collines basses, argile |
| Atoll | plage, îlots | un anneau de sable autour d'un lagon |

Deux îles voisines n'ont pas le même genre, et chaque genre a au moins une île près de la
première.

## Les pierres au large

- La première île ne change pas. La Pierre-Mère n'attend jamais rien du large.
- Une à trois pierres par île, selon sa taille.
- La place suit le genre et non la grille de la première île : au sommet d'un pic, au milieu
  d'une tourbière, sur un îlot du lagon, au fond d'une clairière, au bout d'une pointe.
- L'offrande d'une pierre du large vient d'une contrée que son île n'a pas : c'est ce qui fait
  reprendre la mer.
- Ajoutées aux mondes existants sans déplacer une pierre (`waystones.json` ne fait qu'ajouter).
- Les filons, les troupeaux et les souvenirs suivent.

## Quand le large s'ouvre

Quand la Pierre-Mère s'embrase : la brume se lève, des lueurs répondent au loin. Avant, le radeau
fait demi-tour dans la brume. Un monde sans pierres (règle) a le large ouvert d'emblée ; un monde
où la Pierre-Mère brûle déjà l'a tout de suite.

## Ce que le code impose

| Sujet | Aujourd'hui | À faire |
|---|---|---|
| Limites | 0 à `WS.WORLD_SIZE` (générateur, relief, bêtes, radeaux, bases) | un rectangle qui admet les coordonnées négatives, défini à un seul endroit |
| Relief | `WorldShape.column_f` | hors de la première île, la forme de l'île de la case ; `WORLDGEN_VERSION` augmente |
| Instantanés des bêtes | x et z non signés sur 2 octets | positions relatives au joueur ; protocole augmenté |
| Carte | une image de tout le pays | une image par case, à la découverte |
| Paysage lointain | tout le monde à l'ouverture | les îles à portée seulement |
| Pierres, filons, troupeaux | parcours de tout le monde | par île |
| Sauvegardes | chunks nommés par leurs coordonnées | vérifier les négatives |

## Ordre de construction

1. **La mer et les îles** : limites, relief du large, un outil qui dessine l'archipel de
   plusieurs graines. On y va en radeau. Contrôle : la première île est identique, bloc à bloc.
2. **La découverte** : brume, carte qui se remplit, silhouettes au loin, ouverture par la
   Pierre-Mère.
3. **La vie au large** : pierres, offrandes, filons, troupeaux.
4. **Ce qui rend une île unique** (à concevoir ensuite) : vestiges des Passeurs, énigmes,
   matières propres à un genre. Sans cela, la dixième île ressemble à la troisième.

## À décider

1. Le large s'ouvre à la Pierre-Mère (proposé) ou dès le départ ?
2. Une trentaine d'îles dans un monde fini (proposé), ou une mer sans fin, bien plus coûteuse
   (carte, pierres et sauvegardes à revoir) ?
