# Waystone : le but du jeu, notre personnage, les mods

*Synthèse de six propositions (deux angles par sujet), relue de façon critique contre le code du projet. Date : 20 décembre 2026. **Décision : options recommandées (★) retenues pour les trois sujets, et réponse recommandée à chaque décision fine ; feuille de route proposée adoptée (voir `docs/cadrage.md` §5 bis et §8).***

---

## Comment lire ce document

Pour chacun des trois sujets, on trouve :
1. **les notes** des deux propositions, sur quatre critères notés sur 10 ;
2. **2 ou 3 options** au choix, avec ce que ça change en jeu, le coût et le jalon. L'option recommandée est marquée ★ ;
3. **les décisions qui te reviennent**, sous forme de questions courtes avec les réponses possibles.

Viennent ensuite une partie commune aux trois sujets (comment tout s'emboîte, ce qu'il faut préparer pour les mods et **quand**, la feuille de route mise à jour) et un petit lexique.

**Les quatre critères** (sur 10) :
- **Piliers** : fidélité au chill, à la liberté de s'installer, au « voyage compte » et au « ensemble ou seul ».
- **Plaisir** : plaisir de jeu et envie d'y revenir (rejouabilité).
- **Cohérence** : est-ce que ça s'appuie sur ce qui existe déjà dans Waystone (code et systèmes) sans le tordre ?
- **Coût et risque** : 10 = peu coûteux et peu risqué.

**Ce qui frappe d'emblée** : les six propositions, écrites séparément, convergent. Le nom du jeu (*Waystone*, « pierre de chemin ») porte le but. Le joueur est un voyageur arrivé par la mer. Un **carnet de route** sert à la fois au but et au personnage. Tout le contenu nouveau est désigné par des **clés texte** (des noms comme `"lantern"` plutôt que des numéros), ce qui ouvre naturellement la porte aux mods. Le code s'y prête déjà : chaque bloc a une clé texte dans sa définition (`"key": "stone"`) et les recettes sont déjà désignées par leur clé. Il y a donc un projet cohérent à construire, pas trois chantiers séparés.

**Ce que la relecture a changé** (détail en fin de réponse) : les pierres de chemin sont **posées par le serveur** au lieu d'être générées avec le relief (plus simple, plus sûr pour les mondes existants, et le relief ne change pas) ; les reprises « mods » lourdes (atlas, cas spéciaux du rendu) sortent du jalon 7 ; deux règles du projet mal citées sont rétablies ; plusieurs pièges techniques sont ajoutés (fichiers Godot qui peuvent contenir du code, packs qui changent la génération du monde, apparence et souvenirs) ; la feuille de route est allégée.

---

# 1. Le but du jeu

## 1.1 Les deux propositions

**but-A, « Le fil des pierres ».** Une trentaine de pierres levées endormies sont réparties dans le monde par la seed. On réveille chacune sur place avec une petite offrande venue d'un **autre** biome (par exemple du sable de plage pour la pierre du marais), ce qui oblige à voyager. Chaque réveil donne un court fragment d'histoire sur les « Passeurs », un peuple de voyageurs disparu, et indique sur la carte une zone où dort une pierre voisine. Les pierres réveillées forment un **réseau de téléportation**. Quand une pierre de chacun des cinq biomes est réveillée, un rayon montre le centre du monde. Là se trouve l'**île du Milieu**, qu'on n'atteint qu'en radeau, avec le **Cœur**. Son réveil est un dénouement (aurore, épilogue). Ensuite, on peut fabriquer ses propres pierres pour relier ses bases. Coût annoncé : environ 2 semaines (sous-estimé, voir plus bas).

**but-B, « Un bac à sable aux objectifs doux ».** Pas d'histoire, mais quatre couches indépendantes :
- un **carnet de route** personnel (touche J) : contrées vues, matières, savoir-faire, pierres, voyages ;
- environ 30 **pierres de chemin** à rallumer avec la ressource de leur biome et une lanterne. Elles deviennent des repères lumineux la nuit, **sans téléportation** par défaut ;
- la **Pierre-Mère**, un grand ouvrage commun au point d'apparition. Elle grandit par paliers avec les offrandes du groupe et les pierres rallumées. Son dernier palier est une « fin douce » ;
- le **rang des camps** (bivouac, campement, hameau, village), selon la variété de ce qu'on a construit autour de son totem.

S'y ajoute un déroulé précis des 10 premières minutes, sans tutoriel envahissant. Coût : environ 5 semaines en tout, mais chaque couche peut se faire seule.

## 1.2 Notes

| | Piliers | Plaisir | Cohérence | Coût et risque | Total /40 |
|---|---|---|---|---|---|
| **but-A** Fil des pierres | 7 | 9 | 6 | 4 | **26** |
| **but-B** Objectifs doux | 9 | 7 | 9 | 5 | **30** |

**but-A.** C'est le plus **désirable** : une direction claire, un mystère, une vraie destination (l'île du Milieu en radeau, très « le voyage compte »), un dénouement mémorable. Mais :
- la **téléportation par défaut** entre pierres réveillées affaiblit le pilier du voyage, même avec ses garde-fous (premier trajet à pied, radeau laissé sur place) ;
- les pierres **éclairent alors qu'elles sont générées avec le relief**. La règle actuelle du projet dit qu'un bloc qui éclaire n'est jamais généré par le relief (le système de lumières ne les cherche que parmi les blocs posés). but-A propose un circuit d'éclairage à part : c'est une exception de plus ;
- l'**île du Milieu** oblige à modifier le relief (la « continentalité », c'est-à-dire ce qui décide terre ou mer). C'est le changement le plus risqué de tout le document : le relief **de tous les mondes existants** changerait (le jeu n'a qu'un seul générateur, il ne garde pas les anciens), le résultat peut paraître artificiel, et le point d'apparition doit rester loin de l'île ;
- générer les pierres avec le relief pose aussi un problème pour les **mondes déjà créés** : une pierre peut apparaître au milieu d'une maison (le relief ne connaît pas les constructions), et la génération ne peut pas savoir où sont les bases (elle ne dépend que de la seed). Ces deux défauts ont motivé la correction de l'option 2 ci-dessous.

Enfin, un fil narratif se rejoue moins bien : le texte est le même d'une seed à l'autre, seules les positions changent.

**but-B.** C'est le plus **solide**. Il règle proprement le problème de la lumière : rallumer une pierre, c'est le serveur qui **pose** un bloc « pierre allumée ». La pierre entre dans les modifications sauvegardées (ChunkEdits), où le système d'éclairage la trouve déjà. Il refuse la téléportation par défaut. Il pense au solo (quantités adaptées), au multi (« découvert d'abord par Léa ») et aux 10 premières minutes. En contrepartie, il a moins de souffle. La Pierre-Mère au point d'apparition fait **revenir** au départ au lieu d'emmener loin, et ses paliers de matériaux risquent de tourner à la corvée de collecte. Quant au carnet, il peut devenir une liste de cases à cocher. Ses parades sont bonnes : aucun pourcentage mis en avant, aucune récompense de puissance. Le **rang des camps** est la couche la plus fragile : il note ce qu'on construit, ce qui pousse à « remplir des cases » autour de son totem ; à garder pour plus tard, s'il manque quelque chose.

**Ce qu'elles partagent** (et qui est donc solide) : des pierres dont **l'emplacement** vient de la seed, au plus une par carré de 256 × 256 blocs (64 carrés), soit environ 30 sur terre. Elles sont **incassables**, apparaissent sur la carte et demandent une **petite offrande**. Leur réveil est **partagé** par tout le serveur, et une fin **ne ferme jamais le monde**.

## 1.3 Options

### Option 1 : « Le carnet seul », un but minimal sans toucher au monde
On ajoute le **carnet de route** (contrées, matières, savoir-faire, voyages, « découvert d'abord par… »), les **pistes** des 10 premières minutes (une seule ligne d'aide à l'écran, qui disparaît une fois faite) et un compteur « Jour N du monde » (l'heure du monde compte déjà les jours écoulés).
- **En jeu** : on sait quoi faire en arrivant, et le carnet donne envie d'aller voir le marais ou la montagne. Mais il n'y a ni destination ni moment fort.
- **Coût** : environ 1,5 semaine. Aucun changement du monde, donc aucun risque pour les mondes existants.
- **Jalon** : juste après le 7.
- **Risque** : un carnet qui ressemble à une liste de tâches. Parade : pas de pourcentage, pas de récompense, un ton de journal de voyage.

### Option 2 ★ : « Les pierres de chemin », un mélange de A et B
Le carnet de l'option 1, plus les pierres de chemin, avec la mécanique de but-B et le meilleur de but-A :
- environ 30 pierres. **Leur emplacement est calculé à partir de la seed** (un candidat par carré de 256 × 256, sur la terre ferme, sur un sol assez plat, hors de l'eau), **mais c'est le serveur qui les pose** dans le monde, comme des blocs posés, à la création du monde. Pour un monde existant, il les pose à la première ouverture avec la nouvelle version, **en sautant** les emplacements qui tombent dans une zone de base ou sur des constructions (il prend alors une autre place dans le même carré, ou renonce à cette pierre) ;
- pour rallumer une pierre, on lui offre **4 à 8 blocs de la ressource d'un autre biome** (l'idée de but-A, qui fait voyager davantage), choisie par la seed. Les ressources existent déjà par biome : sable (plage), argile (plaine), bois (forêt), mousse luisante (marais), charbon (montagne) ;
- une fois rallumée, la pierre luit (le serveur remplace la pierre endormie par une pierre allumée, comme dans but-B). Elle sert de **repère de nuit**, apparaît sur la carte de tous, et sur la carte une zone floue indique où dort une pierre voisine ;
- un **fragment** de 2 à 4 lignes, facultatif, s'ajoute au carnet. Le ton est doux, rien n'est obligatoire à lire ;
- **dénouement** : quand une pierre de chacun des cinq biomes terrestres est rallumée, la **Pierre-Mère** près du point d'apparition s'embrase (elle aussi posée par le serveur, dans la zone sans base qui entoure déjà le point d'apparition). On a droit à une nuit d'aurore, à un épilogue dans le carnet (jours écoulés, pierres, distance parcourue, qui a participé), puis **la partie continue**. En multi, un joueur absent ce soir-là peut relire l'épilogue et revoir l'aurore depuis son carnet. La Pierre-Mère ne demande **pas** de grosses quantités de matériaux : ce sont les pierres qui la nourrissent, donc pas de corvée en solo ;
- **pas de téléportation** entre pierres par défaut (c'est une option du monde) ;
- **après le dénouement**, une récompense de confort : par exemple la recette d'une « pierre de passage » qui relie ses propres totems (au choix, voir les décisions).
- **En jeu** : un fil qu'on suit si on veut, qui pousse vers tous les biomes (y compris les îlots, en radeau), qu'on se partage à plusieurs (« je prends le marais »), avec un moment fort. Sans le suivre, le jeu reste le bac à sable d'aujourd'hui.
- **Pourquoi « posées par le serveur » plutôt que « générées avec le relief »** :
  - le relief ne change pas : pas d'incrément de `WORLDGEN_VERSION`, pas d'avertissement « le relief a changé », aucune règle de génération à respecter (les fils de génération ne sont pas touchés) ;
  - les mondes existants reçoivent leurs pierres sans qu'aucune n'apparaisse dans une maison ou une base ;
  - la règle des lumières reste vraie : une lumière est toujours **posée**, jamais générée (il faut seulement préciser dans CLAUDE.md « posée par un joueur **ou par le serveur** ») ;
  - un futur pack de mods pourra ajouter des pierres sans toucher à la génération.
- **Points à régler** (inclus dans le coût) :
  - **les bases** : on ne peut pas poser un totem dont la zone contiendrait une pierre de chemin (nouveau refus à côté de « trop près du point de départ »). Une pierre reste donc accessible à tous ;
  - **incassable** : il faut un réglage « incassable » dans la définition du bloc (aujourd'hui, tout bloc solide se casse) ;
  - **une pierre par biome garantie** : la plage est une bande étroite, et un carré de 256 × 256 peut ne tomber dans aucun biome utile. Un test doit vérifier, sur de nombreuses seeds, qu'il y a au moins 2 pierres par biome terrestre à moins de 900 blocs du départ (la distance que le jeu garantit déjà pour chaque biome) ; sinon le serveur cherche un emplacement de secours ;
  - **repère de nuit vu de loin** : le jeu n'allume que les 12 lumières les plus proches, à moins de 48 blocs, et le terrain n'est affiché qu'à 160 blocs. Pour qu'une pierre allumée se voie de loin, il faut un **rayon lumineux** dessiné à part (un simple faisceau vertical), sinon elle n'est visible que de près.
- **Coût** : environ 4 semaines (carnet 1,5 ; pierres, Pierre-Mère et points ci-dessus 2,5).
- **Jalon** : le carnet dans un jalon « Le Passeur et son carnet », puis un jalon « Les pierres de chemin » avant les animaux (voir la feuille de route).
- **Risques** : la corvée si les offrandes sont trop grosses (garder 4 à 8 blocs, réglable) ; des pierres mal placées (falaise, bord de l'eau) : prévoir une série de captures sur plusieurs seeds avant de valider.

**Pourquoi la recommander** : elle garde ce qui rend but-A désirable (voyager pour une offrande d'ailleurs, un fil, un dénouement) en évitant ses points risqués : l'île qui modifie le relief, la téléportation par défaut, et les pierres générées qui tomberaient dans les constructions des mondes existants. Chaque morceau est jouable seul : si on s'arrête après le carnet, on a déjà l'option 1.

### Option 3 : « Le grand récit », but-A complet
L'option 2, plus l'**île du Milieu** et le **Cœur** atteints en radeau, le réseau de téléportation entre pierres réveillées et un récit complet des Passeurs (environ 40 fragments et un épilogue).
- **En jeu** : l'expérience la plus forte et la plus « aventure », avec une vraie expédition finale en radeau.
- **Coût** : environ 5 à 6 semaines. L'île demande des réglages et des tests sur de nombreuses seeds, elle **change le relief de tous les mondes existants** (avertissement à l'ouverture, constructions côtières qui peuvent se retrouver dans l'eau ou sous la terre), et le texte doit être écrit puis relu.
- **Jalon** : l'île et le Cœur trouveraient naturellement leur place dans les **transports avancés**, quand le radeau devient une base mobile. On peut donc faire l'option 2 d'abord, puis ajouter l'île plus tard. Variante moins risquée : une île **existante** choisie par le serveur (le plus grand îlot au large) plutôt qu'une île ajoutée au relief.

## 1.4 Décisions qui te reviennent

1. **Une fin ?** Un dénouement doux puis on continue (recommandé) / aucun point d'arrivée / une vraie fin avec générique.
2. **Téléportation entre pierres rallumées ?** Jamais / option du monde désactivée par défaut (recommandé) / toujours possible.
3. **Le retour gratuit à la base (touche H)** existe déjà : c'est déjà un voyage instantané, mais seulement vers chez soi. On le garde tel quel (recommandé : c'est un confort chill, et il ne mène jamais vers l'inconnu) / on ne l'autorise que depuis un feu de camp ou un totem / on en fait une règle du monde.
4. **Offrande pour rallumer une pierre :** ressource d'un autre biome (recommandé) / ressource du biome de la pierre et une lanterne / gratuit.
5. **Progression en multi :** partagée par tout le serveur, avec un carnet personnel (recommandé) / chacun rallume ses propres pierres.
6. **Du texte d'histoire ?** Courts fragments gravés (recommandé) / un vrai récit des Passeurs / aucun texte.
7. **Les mondes déjà créés** recevront-ils les pierres ? Oui, posées hors des bases et des constructions (recommandé) / non, seulement les nouveaux mondes (facile aussi, puisque rien ne change dans le relief : un simple réglage dans le monde).
8. **Une pierre dans la zone d'une base :** interdit, on ne peut pas poser un totem qui l'engloberait (recommandé) / permis, mais la pierre reste utilisable par tous.
9. **L'île du Milieu** (option 3) : plus tard avec les transports avancés / jamais / tout de suite.
10. **La carte (M)** montre aujourd'hui tout le monde dès le départ. On la garde ainsi (recommandé, avec seulement des zones floues pour les pierres non trouvées) / elle se dessine au fil de l'exploration / c'est une option du monde.

---

# 2. Notre personnage

## 2.1 Les deux propositions

**perso-A, « Le Passeur, un voyageur mid-poly ».** Qui on est et à quoi on ressemble :
- **Identité légère** : un Passeur ou une Passeuse arrivé par la mer. Une phrase d'accueil, pas de cinématique, le pseudo suffit comme nom.
- **Avatar mid-poly construit par code**, comme les décors du jalon 7 : facettes, couleurs chaudes. Il porte une **écharpe qui flotte au vent**, dont la couleur par défaut est celle du pseudo (le jeu donne déjà une couleur à chaque pseudo). Visage minimal : deux yeux, pas de bouche.
- **Animations générées par le code** (marche, course, saut, nage, à la barre du radeau, creuser, poser, fabriquer). Un geste n'est montré aux autres que si le serveur a **accepté** l'action.
- **Caméra** : première personne par défaut (plus précise pour construire) avec bras et objet en main, sa propre ombre, une troisième personne en option (touche V) qui s'active seule à la barre du radeau, et un mode photo.
- **Personnalisation simple** : 3 carrures neutres, 8 teints, quelques coupes et pièces de tenue, une palette fixe de 16 couleurs. Elle est gardée d'un monde à l'autre.
- **Souvenirs** : une petite pièce décorative à la première visite de chaque biome (collier de coquillages, chapeau de paille…).
- **Émotes** : saluer, s'asseoir, montrer du doigt, regarder les étoiles.
- Proposition aussi de renommer le totem en « pierre de passage » dans les textes.
- Coût : environ 3 semaines, découpables.

**perso-B, « Apprendre en voyageant, s'outiller sans s'user, s'évanouir plutôt que mourir ».** Ce que le personnage sait faire et comment il progresse :
- **Règles du monde** choisies à la création, en trois préréglages : *Balade* (le jeu actuel), *Voyage* (santé et appétit doux), *Aventure*.
- **Outils** (hache, pioche) qui ne s'usent jamais et qui accélèrent la récolte. En contrepartie, casser la pierre ou le bois à main nue devient plus lent (environ 1 s au lieu de 0,22 s).
- **Carnet de route** qui **débloque des recettes** au fil des biomes visités.
- **Santé** : les chutes blessent mais ne tuent jamais. **Appétit doux** qui ne blesse jamais. **Sommeil** qui fait passer la nuit.
- **Évanouissement** au lieu de la mort : on se réveille à sa base avec tout son inventaire.
- Plus tard, de l'équipement porté (lanterne de poche, bottes, longue-vue).
- Coût : environ 6 semaines, réparties sur les jalons 7 à 9.

## 2.2 Notes

| | Piliers | Plaisir | Cohérence | Coût et risque | Total /40 |
|---|---|---|---|---|---|
| **perso-A** Le Passeur (apparence) | 9 | 8 | 9 | 6 | **32** |
| **perso-B** Capacités et progression | 6 | 7 | 6 | 4 | **23** |

**perso-A.** C'est la réponse la plus directe à « notre personnage ». Elle comble aussi un vrai manque visuel : maintenant que le décor est mid-poly, les autres joueurs sont **les seuls éléments encore en « boîtes »** (un corps et une tête en cubes), et le joueur local n'a ni corps ni bras. Elle réutilise la technique des décors du jalon 7 (formes construites par code, vent sur la végétation qui fait aussi bouger l'écharpe) et respecte les règles réseau : l'apparence passe dans le dictionnaire envoyé en entrant dans la partie, sans changer la signature des messages. Les émotes servent le pilier « ensemble ». Réserves :
- la personnalisation peut prendre trop d'ampleur si on ne tient pas la palette fixe ;
- **apparence gardée d'un monde à l'autre** et **souvenirs gagnés en voyageant** se contredisent si on n'y prend pas garde : l'apparence est enregistrée chez le joueur (sur son ordinateur), alors que les voyages se passent dans un monde, chez le serveur. Il faut trancher où vivent les souvenirs (voir les décisions) ;
- le **renommage du totem en « pierre de passage »** entre en collision avec le but du jeu, où les *waystones* sont les pierres du monde. Il faut choisir un seul sens pour le mot (voir la partie commune).

**perso-B.** Sa grande idée est excellente et doit être retenue : des **règles du monde avec préréglages**. Le document de cadrage le demandait déjà (« faim et fatigue légères ou désactivables »). **S'évanouir plutôt que mourir**, des **chutes jamais mortelles** et un appétit qui **ne blesse jamais** sont aussi très bien. En revanche :
- **ralentir la main nue** pour donner un sens aux outils rend le début de partie moins fluide qu'aujourd'hui. C'est un pas vers la survie classique, discutable pour un jeu chill ;
- **verrouiller des recettes** derrière le carnet contredit but-B, qui veut un carnet qui « raconte sans faire progresser ». Le risque est qu'un joueur ne comprenne pas pourquoi il ne peut pas fabriquer quelque chose ;
- les **objets non-blocs avec des numéros à partir de 1000** entrent en conflit avec la plage de numéros que la proposition mods-A réserve aux mods. Il faut les enregistrer par **clé texte** ;
- les **chutes sont calculées à partir des positions envoyées par le client**, donc elles sont approximatives et faciles à tricher. C'est acceptable seulement parce qu'elles ne tuent jamais ;
- le **sommeil qui fait passer la nuit** est simple en solo, mais en multi il faut que tout le monde dorme (ou un vote) : décidé depuis, tout le monde (2.4, question 12) ;
- c'est un gros chantier (6 semaines) qui touche l'inventaire à beaucoup d'endroits : aujourd'hui, l'inventaire n'accepte **que des blocs posables** (il ignore tout le reste au chargement).

## 2.3 Options

### Option 1 : « Un corps, pas de fiche »
L'avatar mid-poly animé (repos, marche, course, saut, nage, barre du radeau, creuser, poser), sa propre ombre et l'objet tenu visible par les autres. Pas de personnalisation : l'allure est tirée du pseudo (comme la couleur aujourd'hui) avec l'écharpe à sa couleur. Pas de troisième personne.
- **En jeu** : on voit enfin les autres marcher, ramer, creuser, et on se voit à l'ombre du soir.
- **Comment, en restant léger sur Mac** :
  - un corps en **pièces rigides** (tronc, tête, bras, jambes, écharpe) que le code fait pivoter, **sans squelette ni peau qui se déforme** : c'est le moins coûteux ;
  - environ 1 000 à 1 500 triangles par personnage, une version simplifiée au-delà d'une quarantaine de blocs, et une ombre seulement pour les personnages proches (les réglages de qualité basse / moyenne / haute existent déjà et s'appliquent) ;
  - au plus 8 joueurs par partie : le coût reste négligeable à côté du terrain et de la végétation ;
  - les animations de déplacement sont **déduites du mouvement** sur chaque ordinateur (vitesse, au sol, dans l'eau, à la barre) : rien de plus à envoyer sur le réseau pour marcher ou nager. Seuls l'objet tenu et les gestes acceptés par le serveur s'ajoutent aux messages ;
  - les bras en vue subjective (option 2) se dessinent par-dessus le décor, pour ne pas traverser les blocs quand on colle un mur.
- **Coût** : environ 1,5 semaine.
- **Jalon** : fin du jalon 7 si le style est fini à temps, sinon début du suivant. Il ne doit pas retarder la fin du style.
- **Risques** : un personnage raide ou « poupée » si les animations sont bâclées. Le valider sur des captures et une courte vidéo avant de passer à la suite.

### Option 2 ★ : « Le Passeur », perso-A complet plus le socle chill de perso-B
- L'option 1 en fin de jalon 7 (ou au début du suivant).
- Puis, dans le jalon « Le Passeur et son carnet » : bras en vue subjective, troisième personne (touche V, automatique à la barre), mode photo, **personnalisation réduite** (palette fixe de 16 couleurs, 3 carrures neutres, 2 ou 3 coupes ; d'autres pièces plus tard), émotes, souvenirs par biome (qui s'inscrivent aussi dans le carnet).
- L'apparence est enregistrée **sur l'ordinateur du joueur** (son profil, gardé d'un monde à l'autre), envoyée en entrant dans la partie, **vérifiée par le serveur** (seulement des choix de la palette et des listes connues) puis montrée aux autres.
- Des **règles du monde** (lot A de perso-B), enregistrées avec le monde, avec *Balade* pour les mondes existants.
- Avec les animaux : santé et chutes non mortelles, **évanouissement avec tout l'inventaire gardé**, appétit doux, **seulement si la règle du monde les active**.
- Identité : **le Passeur**, voyageur arrivé par la mer, sans renommer le totem.
- **En jeu** : un personnage à soi, lisible et expressif, qui vit le voyage (souvenirs) et se montre aux autres (émotes), sans aucune contrainte de survie imposée.
- **Coût** : environ 1,5 semaine pour le corps, environ 1,5 semaine ensuite, environ 1 semaine pour la santé douce avec les animaux.
- **Pourquoi la recommander** : elle répond à « notre personnage » de la façon la plus visible, réutilise le travail du jalon 7, et ne prend de perso-B que ce qui est sans friction (règles du monde, évanouissement doux).

### Option 3 : « Le Passeur qui progresse », l'option 2 plus le reste de perso-B
On y ajoute les outils avec la dureté des blocs, les recettes à découvrir par le carnet, l'équipement porté (lanterne de poche, bottes, longue-vue) et le sommeil.
- **En jeu** : une progression du personnage plus sensible, plus proche de Minecraft ou Valheim.
- **Coût** : environ 3 semaines de plus, et une reprise de l'inventaire pour qu'il accepte autre chose que des blocs (objets désignés par clé texte).
- **Jalon** : outils et carnet-recettes avec les animaux, équipement avec les transports avancés.
- **Variante plus douce** si tu veux des outils : ne **pas** ralentir la main. Les outils servent à extraire des blocs nouveaux (par exemple un futur minerai qui demande une pioche) et donnent un petit bonus de vitesse.
- **Risque** : glisser vers la survie classique, contre le pilier chill.

## 2.4 Décisions qui te reviennent

1. **Identité :** le Passeur, voyageur arrivé par la mer (recommandé) / un personnage sans aucune identité.
2. **Le totem garde-t-il son nom ?** Oui, totem (recommandé, pour réserver « pierre de chemin » aux pierres du monde) / renommé « pierre de passage ».
3. **Caméra par défaut :** première personne et troisième en option (recommandé) / troisième personne par défaut.
4. **Personnalisation :** réduite avec palette fixe (recommandé) / seulement des couleurs / plus riche.
5. **Carrures neutres** (fine, moyenne, robuste) plutôt qu'homme ou femme : oui / non.
6. **Apparence :** la même dans tous les mondes (recommandé) / propre à chaque monde.
7. **Souvenirs par biome :**
   - gagnés en voyageant **et gardés dans le profil du joueur**, valables dans tous les mondes (recommandé : simple, purement décoratif ; un tricheur pourrait se les donner, mais ça n'a aucun effet en jeu) ;
   - gagnés **dans chaque monde** et contrôlés par le serveur (plus juste, mais on les reperd en changeant de monde) ;
   - tout disponible dès le départ.
8. **Préréglage par défaut d'un nouveau monde :** *Balade*, sans aucun besoin comme aujourd'hui (recommandé, *Voyage* proposé à la création) / *Voyage*, avec santé, chutes douces et appétit doux.
9. **Outils :** pas d'outils / outils qui accélèrent sans ralentir la main (recommandé si outils) / outils, avec une main nue plus lente (perso-B).
10. **Recettes :** toutes visibles comme aujourd'hui (recommandé), le carnet donnant des indices / certaines à découvrir en voyageant.
11. **Vol libre (touche F)**, aujourd'hui ouvert à tous, à 18 blocs par seconde : il annule le voyage s'il reste toujours disponible. On en fait une règle du monde, activée dans *Balade* (donc rien ne change pour les mondes existants) et désactivée dans *Voyage* (recommandé) / on le garde pour tous / il devient un mode créatif à part.
12. **Sommeil en multi** (si tu retiens l'option 3) : la nuit passe quand tout le monde dort / quand la moitié dort / pas de sommeil. **Décidé : quand tout le monde dort** (jalon 11, `docs/plan_jalon11.md` §4.1).

---

# 3. Les mods

## 3.1 Les deux propositions

**mods-A, « Packs de contenu par données, sans code ».** Un mod est un dossier de fichiers de données : textes structurés (JSON), images (PNG), plus tard modèles 3D et sons. Il ajoute des blocs, des recettes, des éléments générés (filons, arbres) et plus tard des animaux, **sans jamais exécuter de code**. Chaque mod a son **espace de noms**, par exemple `marbres:marbre_blanc`, pour éviter les collisions. Chaque monde garde sa **table de correspondance** entre noms et numéros de blocs. Le serveur annonce aux joueurs quels packs il faut. Si on ouvre un monde sans son pack, ses blocs deviennent des **caisses fantômes** intactes, qui redeviennent normales quand on réinstalle le pack. La proposition liste dix reprises du code (R1 à R10), dont plusieurs à faire **pendant le jalon 7**.

**mods-B, « Le serveur reçoit le code, les joueurs ne reçoivent que des données ».** Même socle de données que mods-A, mais elle va plus loin. Comme le serveur décide déjà de tout, un mod qui **change les règles** n'a besoin de tourner que sur le serveur. Elle propose des **mods serveur en GDScript** (le langage du jeu), installés par l'hôte en connaissance de cause, avec un avertissement, comme les plugins de serveurs Minecraft. Les joueurs qui rejoignent ne reçoivent **jamais de code**, seulement des données envoyées par le serveur, sans rien installer. Elle propose aussi un **bus d'événements** : des points d'accroche (« un bloc va être cassé », « un joueur arrive ») dont le premier utilisateur serait le jeu lui-même, avec la protection des bases. Le code côté joueur n'arriverait que beaucoup plus tard, et peut-être jamais.

## 3.2 Notes

| | Piliers | Plaisir | Cohérence | Coût et risque | Total /40 |
|---|---|---|---|---|---|
| **mods-A** Packs de données | 8 | 7 | 9 | 5 | **29** |
| **mods-B** Données, puis code serveur | 8 | 8 | 8 | 5 | **29** |

**mods-A.** C'est le diagnostic le plus précis du code actuel, et il est vérifié :
- à l'ouverture d'un monde, un morceau de terrain sauvegardé qui contient **un seul** numéro de bloc inconnu est **ignoré en entier**, et il sera écrasé à la prochaine modification de ce morceau. L'inventaire fait de même : il oublie sans rien dire les blocs qu'il ne connaît pas, qui disparaissent à la sauvegarde suivante. Aujourd'hui, retirer un mod détruirait donc des bases. Ce risque existe **même sans mods** : ouvrir un monde avec une version plus ancienne du jeu, une fois que des blocs auront été ajoutés (les pierres de chemin, par exemple), produirait la même perte ;
- l'image qui regroupe les textures des blocs (l'« atlas ») est **limitée à 64 blocs**, et 21 sont déjà pris. La position d'un bloc dans cette image est calculée à partir de son numéro, de même que ses réglages de style mid-poly ;
- plusieurs blocs ont un traitement spécial « codé en dur » dans le rendu (neige, boue, sable, tronc, totem, lanterne, établi, feu de camp…), alors que ces réglages pourraient être des données.

L'idée de **réserver les numéros 0 à 1023 au jeu de base** est simple et protège tout le code existant, qui désigne les blocs de base par des numéros fixes à plus de deux cents endroits. Mais elle a des conditions, oubliées par la proposition (voir 4.5). Le choix « données seulement » est le plus sûr. Sa limite : un mod ne peut pas inventer de nouvelle règle. La proposition sous-estime aussi le coût de certaines reprises, et elle les place pendant le jalon 7, au moment où ce même code est en train d'être modifié.

**mods-B.** Elle a la meilleure lecture de la sécurité : Godot n'offre **aucun bac à sable**, donc un script de mod peut tout faire sur l'ordinateur. Sa conclusion est juste : le code ne vient que de celui qui lance le serveur, jamais poussé vers les joueurs. Le bus d'événements, dont la protection des bases serait le premier utilisateur, est une idée élégante qui donnerait des mods de **règles** dans l'esprit chill (jardins communautaires, panneau de bienvenue, cadeaux de saison). Deux faiblesses : numéroter les blocs de mods « au prochain numéro libre » est moins robuste que les plages réservées de mods-A (un bloc ajouté plus tard au jeu de base peut tomber sur le numéro d'un bloc de mod déjà enregistré dans un monde) ; et les mods serveur en GDScript voient tout l'intérieur du jeu : sans une **petite interface stable et versionnée**, chaque changement interne casse les mods.

**Ce qu'elles partagent** (et qui est donc sûr) :
- d'abord des données, pas de code chez les joueurs ;
- des clés texte avec espace de noms (`waystone:stone`) ;
- une table de correspondance par monde, avec un format de sauvegarde qui passe à 2 ;
- des blocs inconnus **conservés** au lieu d'être jetés ;
- un registre de contenu construit une fois au démarrage puis figé (indispensable, car la génération du monde tourne en parallèle sur plusieurs fils d'exécution) ;
- les packs qui modifient la génération du monde se choisissent **seulement à la création** d'un monde ;
- les animaux du futur jalon sont décrits en données dès leur conception.

**Deux pièges que ni l'une ni l'autre ne signale :**
- **« Données » ne veut pas dire « tout fichier sauf les scripts ».** Les fichiers de scène et de ressource propres à Godot (`.tscn`, `.tres`, `.scn`, `.res`) peuvent **contenir un script**, qui s'exécute à l'ouverture. Un pack ne doit donc contenir que des formats « inertes » (JSON, PNG, plus tard glTF pour les modèles et OGG pour les sons), lus par des décodeurs explicites, avec des tailles plafonnées et chaque champ vérifié. Sinon, un pack « de données » envoyé par un hôte peut exécuter du code chez les invités ;
- **les packs qui modifient la génération doivent être identiques partout.** Dans Waystone, chaque joueur calcule lui-même le relief à partir de la seed (le serveur n'envoie pas le terrain). Un pack qui ajoute un filon doit donc être présent, à l'identique, **chez chaque invité avant qu'il génère quoi que ce soit**, et l'empreinte du relief (déjà comparée entre hôte et invité) doit en tenir compte. La règle du projet « la génération ne dépend que de la seed » devient alors « de la seed et des réglages de génération fixés à la création du monde (dont la liste des packs) ».

## 3.3 Options

### Option 1 : « La porte entrouverte », préparer sans ouvrir
On fait seulement les reprises qui empêchent de fermer la porte **et qui servent déjà le jeu** (R1, R3, R2, R4 : environ 2,5 jours, voir la partie commune) et on décrit tout le contenu **nouveau** du jeu (pierres, carnet, fragments, pièces de tenue, animaux) avec des clés texte. Aucun menu « mods » pour l'instant.
- **En jeu** : rien de visible, mais les sauvegardes deviennent plus robustes.
- **Coût** : environ 2,5 jours, juste après le jalon 7 et au début du suivant.
- **Risque** : quasi nul.

### Option 2 ★ : « Données d'abord, code serveur ensuite », mods-A pour le contenu et mods-B pour les règles
- L'option 1 maintenant.
- **Packs de contenu** (blocs, recettes, plus tard décor, animaux, sons) : un dossier déposé dans le jeu, coché à la création du monde, avec des caisses fantômes si un pack manque. Formats inertes seulement (voir plus haut). En multi, le serveur **envoie lui-même** les données aux invités, qui n'installent rien. Les tailles sont plafonnées.
- **Mods serveur en GDScript** avec le serveur dédié : installés par l'hôte seul, avec un avertissement clair, et une **petite interface stable** (événements et quelques fonctions, avec un numéro de version). Les commandes d'administration du serveur dédié sont écrites avec cette même interface, ce qui la teste.
- **Packs « monde »** (nouveaux filons, arbres) : choisis à la création seulement, envoyés aux invités avant la génération, inclus dans l'empreinte du relief.
- **Jamais de code poussé vers les joueurs.**
- **En jeu** : un créateur de mods ajoute un marbre ou une biche avec un éditeur de texte et un logiciel de dessin. Un hôte peut créer un « serveur jardin » avec ses propres règles douces. Les invités se connectent sans rien installer.
- **Coût** : préparation 2,5 jours ; reprises du rendu et du registre (R5 à R8) 1,5 à 2 semaines ; packs de contenu 1,5 à 2 semaines ; téléchargement depuis l'hôte 1 semaine ; mods serveur 1 à 2 semaines ; packs « monde » 1 à 2 semaines.
- **Jalons** : préparation juste après le jalon 7 ; mods serveur avec le serveur dédié ; reprises du rendu et packs dans un jalon « Packs » juste après.
- **Pourquoi la recommander** : c'est le modèle de Luanti (ex-Minetest), qui a presque exactement l'architecture de Waystone. Il donne de la place aux créateurs sans jamais exposer les joueurs à du code inconnu. (Différence : les mods Luanti sont écrits dans un langage isolé ; ici, le code serveur aurait tous les droits, d'où l'avertissement à l'hôte.)
- **Risques** : l'interface des mods serveur devient une promesse à tenir ; la sécurité des fichiers reçus d'un hôte ; le temps passé à soutenir les créateurs.

### Option 3 : « Tout ouvert », avec du code côté joueur
On ajoute des scripts qui tournent chez chaque joueur (interfaces, minicarte), dans un vrai bac à sable : un langage isolé comme Lua ou WebAssembly, intégré par une extension native.
- **Coût** : plusieurs semaines, et une dépendance native par plateforme (comme Voxel Tools). Risque de sécurité réel.
- **Jalon** : après la 1.0, et seulement si un besoin concret apparaît. **Déconseillé pour l'instant.**

## 3.4 Décisions qui te reviennent

1. **Ambition de départ :** du contenu seulement (blocs, recettes, animaux) / aussi des mods qui changent les règles côté serveur (recommandé, plus tard) / aussi du code chez les joueurs.
2. **Code de mod sur le serveur :** en confiance totale pour l'hôte, avec avertissement (recommandé) / seulement avec un vrai bac à sable (plusieurs semaines) / jamais de code.
3. **Faire les petites reprises de sauvegarde** (R1 à R4, 2,5 jours) juste après le jalon 7 : oui (recommandé) / plus tard. Les grosses reprises du rendu (R5, R6) attendent le jalon « Packs ».
4. **Packs qui modifient la génération** (choisis seulement à la création d'un monde, identiques chez tous les joueurs) : oui / non, seulement du contenu.
5. **En multi, l'hôte envoie ses packs** aux invités (recommandé, avec plafonds et formats inertes) / chaque joueur les installe lui-même.
6. **Monde ouvert sans un de ses packs :** caisses fantômes intactes (recommandé) / refuser d'ouvrir le monde.
7. **Distribution :** simple dossier / page itch.io / Steam Workshop / mod.io. Peut attendre le jalon « Packs ».
8. **Code source et licence :** le code du jeu et l'interface des mods seront-ils publics, et sous quelle licence ?
9. **Le contenu de base décrit lui-même comme un pack** (par exemple les recettes en JSON) pour servir d'exemple aux créateurs : oui (au jalon « Packs ») / non.

---

# 4. Comment les trois s'emboîtent

## 4.1 Le jeu en une phrase, avec les options recommandées

> *Tu es un Passeur, arrivé par la mer sur une île inconnue. Tu poses ton totem où tu veux, tu explores à pied et en radeau, et ton carnet de route se remplit. Dans chaque contrée dort une pierre de chemin : rallume-les avec ce que tu rapportes d'ailleurs, et la Pierre-Mère s'embrasera. Seul ou à plusieurs, à ton rythme, sans jamais rien perdre.*

## 4.2 Un seul vocabulaire

Les propositions utilisaient le même mot pour des choses différentes. On fixe :
- **Pierre de chemin** (*waystone*) : les pierres du monde, à rallumer. Elles donnent son nom au jeu.
- **Pierre-Mère** : la grande pierre près du point d'apparition, celle du dénouement.
- **Totem** : ta base. Il garde son nom (pas de renommage en « pierre de passage »).
- **Pierre de passage** (facultatif) : la recette débloquée après le dénouement, qui relie tes totems.
- **Passeur** : toi, le personnage.
- **Carnet de route** : un seul carnet, qui sert au but **et** au personnage.

## 4.3 Briques communes : on les construit une fois, elles servent partout

| Brique | Sert au but | Sert au personnage | Sert aux mods |
|---|---|---|---|
| **Carnet de route** (logique partagée, tenu par le serveur, enregistré par joueur et par monde ; les « premières découvertes » du monde dans `world.json`) | contrées, pierres, fragments, épilogue | savoir-faire ; plus tard l'onglet « Bêtes » | un pack ajoute des entrées par clé texte |
| **Relevé du biome de chaque joueur par le serveur** (une fois par seconde au plus ; aujourd'hui l'annonce du biome se fait seulement chez le joueur) | contrées découvertes, pistes | souvenirs par biome | — |
| **Règles du monde** (Balade / Voyage / Aventure, dans `world.json`) | pistes guidées ou discrètes, téléportation entre pierres oui ou non | santé, appétit, vol libre | un mod serveur peut ajouter ses réglages |
| **Formes mid-poly construites par code** (comme les décors du jalon 7) | habillage des pierres de chemin et de la Pierre-Mère (posées en blocs, habillées à l'affichage) | avatar, écharpe, pièces de tenue | un pack pourra fournir des modèles |
| **Clés texte avec espace de noms** (`waystone:…`, les clés des blocs existent déjà) | pierres, fragments, offrandes | pièces de tenue (`hat.straw`), émotes, souvenirs | la base de tout le système de mods |
| **Contenu en fichiers de données** (`data/` ou `content/waystone/`) | fragments, offrandes | garde-robe, palette | le contenu de base devient l'exemple des créateurs |
| **Profil du joueur sur son ordinateur** (pseudo, apparence, souvenirs) | — | apparence, souvenirs gardés d'un monde à l'autre | — |
| **État réseau du joueur enrichi** (objet tenu, geste accepté, émote ; les déplacements restent déduits du mouvement) | — | animations vues par les autres | — |

Note : les pierres de chemin sont de vrais **blocs** (le serveur doit pouvoir les toucher, les protéger et les changer), habillés d'une forme mid-poly à l'affichage, comme les boules de feuillage habillent les blocs de feuilles. Une forme purement décorative, sans bloc, ne serait connue que de l'affichage et pas du serveur.

## 4.4 Les contradictions tranchées

1. **Lumière des pierres** : le serveur **pose** les pierres (endormies puis allumées). La règle du projet reste vraie : une lumière est toujours posée, jamais générée par le relief. On précise seulement dans CLAUDE.md « posée par un joueur ou par le serveur ».
2. **Pierres générées ou posées** : posées par le serveur à un emplacement tiré de la seed. Le relief ne change pas, donc **pas d'incrément de `WORLDGEN_VERSION`** pour elles.
3. **Téléportation** : désactivée par défaut, option du monde. Le retour à la base (H) reste tel quel, sauf décision contraire (1.4-3).
4. **Totem** : pas renommé, pour ne pas mélanger avec les pierres de chemin.
5. **Carnet** : il raconte et donne des indices. Il ne verrouille pas les recettes par défaut, sauf si tu le décides (2.4-10).
6. **Numéros des objets** : les objets qui ne sont pas des blocs (outils, aliments) et les pièces de tenue s'enregistrent **par clé texte**, jamais par numéro, pour ne pas croiser la plage réservée aux blocs de mods.
7. **Apparence et souvenirs** : dans le profil du joueur, sur son ordinateur ; le serveur ne fait que vérifier qu'ils font partie des choix connus (2.4-7).
8. **Version du protocole réseau** : on suit la règle du projet, **un incrément à chaque changement de message**, pas un seul par jalon (incrémenter ne coûte rien, et deux versions intermédiaires ne doivent jamais pouvoir jouer ensemble). On n'ajoute que des champs dans les dictionnaires d'accueil, sans jamais changer leurs signatures.
9. **Changements de relief** (l'île du Milieu, un futur buisson à baies généré…) : on incrémente `WORLDGEN_VERSION` à chaque changement, comme le veut la règle. Inutile de les regrouper : un joueur ne voit de toute façon qu'**un seul** avertissement en ouvrant un ancien monde, quel que soit le nombre d'incréments.

## 4.5 Les reprises pour garder les mods possibles, et quand les faire

Les petites reprises servent le jeu même sans mods : des sauvegardes qui ne perdent plus rien. Les grosses ne servent qu'aux mods : il n'y a aucune urgence (21 blocs sur 64 possibles, et les pierres de chemin n'en ajouteront que 3 ou 4), et le jalon 7 est justement en train de modifier ce code.

| # | Reprise | En clair | Coût | Quand |
|---|---|---|---|---|
| R1 | Réserver les numéros de blocs 0 à 1023 au jeu de base, avec un test | « Le jeu de base ne dépassera jamais 1023. » Une simple promesse, gratuite aujourd'hui. Trois conditions pour s'en servir plus tard : vérifier par un test que le terrain accepte des numéros au-delà de 255 ; remplir les numéros inutilisés par des blocs vides dans la bibliothèque de blocs ; ne plus calculer la place d'un bloc dans l'atlas à partir de son numéro (R5) | 1 heure | **juste après le jalon 7** |
| R3 | Conserver les numéros de blocs inconnus au lieu d'ignorer le morceau de terrain entier ; idem dans l'inventaire et la barre | Corrige un vrai risque de perte de constructions, même sans mods (monde ouvert avec une version plus ancienne du jeu, fichier abîmé) | 1 jour | **juste après le jalon 7**, dans sa propre étape |
| R2 | Écrire une table « nom → numéro » dans `world.json` (format de sauvegarde 2) ; les anciens mondes la reçoivent automatiquement | Chaque monde sait quels blocs il contient. Les noms existent déjà dans la définition des blocs | ½ jour | **fait** (jalon 8, format de sauvegarde 2) |
| R4 | Enregistrer l'inventaire et la barre par clé texte (`"waystone:stone": 12`), en lisant toujours les anciens fichiers (et en additionnant la forme numérique et la forme texte d'un même bloc si les deux sont là ; la lecture des deux formes est déjà faite à l'étape « Sauvegardes sûres » : `Blocks.id_of_saved`) | Les sauvegardes de joueurs deviennent lisibles et indépendantes des numéros | ½ jour | **fait** (jalon 8, format de sauvegarde 2) |
| R5 | Séparer la case de l'atlas du numéro du bloc, et agrandir l'atlas | Lève le plafond de 64 blocs. Touche l'atlas, l'image des réglages du style, le shader du terrain et les icônes | 3 à 4 jours | jalon « Packs » |
| R6 | Remplacer les cas spéciaux « si c'est la neige, la boue, le tronc… » du rendu par des réglages dans la définition des blocs | Un bloc de mod pourra profiter du style mid-poly comme les blocs de base | 2 jours | jalon « Packs » |
| R7-R8 | Registre de contenu figé au démarrage (au lieu de listes fixes dans le code) ; drapeau « sert d'établi » dans la définition du bloc ; recettes par clés de blocs | Un bloc de mod peut être un établi ; le contenu s'étend sans toucher au code. Plus de 200 endroits du code lisent ces listes fixes | 3 à 4 jours | jalon « Packs » |
| — | Règles à ajouter dans CLAUDE.md : **tout contenu nouveau** (pierres, entrées du carnet, fragments, pièces de tenue, animaux) est désigné par une clé texte ; **tout nouveau cas spécial du rendu** au jalon 7 devient un réglage dans la définition du bloc plutôt qu'un « si c'est tel bloc » ; une lumière est posée « par un joueur ou par le serveur » | Les nouveaux chantiers naissent déjà compatibles avec les mods, sans gros travaux maintenant | 0 | **tout de suite** |

**Total de la préparation immédiate : environ 2,5 jours** (R1, R3, R2, R4), hors du jalon 7. Les reprises du rendu et du registre (R5 à R8, environ 1,5 à 2 semaines) et le bus d'événements serveur de mods-B (2 jours) attendent leur jalon.

## 4.6 Feuille de route proposée

Elle place le **but et le personnage avant les animaux** : les animaux trouvent alors leur place dans un jeu qui a déjà un sens (onglet « Bêtes » du carnet, évanouissement doux), au lieu d'arriver dans un bac à sable sans direction. Elle **ne charge pas** le jalon 7, en cours. Les anciens numéros sont indiqués entre parenthèses.

| Jalon | Contenu | Durée estimée |
|---|---|---|
| **7. Style mid-poly** (en cours) | Finir le style, sans y ajouter de reprises ; **avatar mid-poly animé** (option 1 du personnage) en dernière brique si le style est fini, sinon au début du 8 | inchangé, +1,5 semaine pour l'avatar |
| **Étape « Sauvegardes sûres »** (courte, entre le 7 et le 8) | R1 et R3 : blocs inconnus conservés, numéros 0 à 1023 réservés (**faite** ; restent pour R1, au jalon « Packs » : blocs vides dans la bibliothèque jusqu'aux ids des packs, et R5) | 1,5 jour |
| **8. Le Passeur et son carnet** (nouveau) | **Carnet de route** et **pistes** des 10 premières minutes ; compteur de jours ; **règles du monde** (Balade pour les mondes existants, vol libre comme règle) ; troisième personne, bras en vue subjective, mode photo ; **personnalisation réduite** et **émotes** ; R2 et R4 (table des blocs, inventaire par clé) (**fait** ; conception : `docs/plan_jalon8.md`) | 2 à 2,5 semaines |
| **9. Les pierres de chemin** (nouveau) | Pierres posées par le serveur (emplacements tirés de la seed, aussi dans les mondes existants), rallumage avec offrande d'un autre biome, repères, rayon visible de loin et carte, fragments courts, **souvenirs par biome**, **Pierre-Mère et dénouement doux** ; aucun changement du relief | 2,5 semaines |
| **10. Animaux, corps et combat léger** (ancien 8) | Animaux décrits en données (craintifs, curieux, neutres) ; onglet « Bêtes » du carnet ; selon les règles du monde : santé, chutes non mortelles, **évanouissement avec tout l'inventaire**, appétit doux et nourriture ; outils si tu le décides | 3 semaines environ |
| **11. Transports avancés** (ancien 9) | Radeau agrandissable, monture ou chariot, montgolfière ; équipement porté (option 3) ; **île du Milieu et Cœur en radeau** si tu retiens l'option 3 du but (changement de relief, avertissement aux mondes existants) | inchangé, plus 1 à 2 semaines pour l'île |
| **12. Ambiance sonore** (ancien 10) | Pas, blocs, eau, biomes ; le **chant des pierres**, de plus en plus fort au fil des pierres rallumées | inchangé |
| **13. Serveur dédié et mods serveur** (ancien 11) | Serveur sans affichage, administration écrite avec l'interface des mods serveur (petite, stable, versionnée), bus d'événements, envoi des données de contenu aux invités | inchangé, plus 1 à 2 semaines |
| **14. Packs** (nouveau) | Reprises R5 à R8 (atlas agrandi, réglages du rendu en données, registre) ; packs de contenu (blocs, recettes) avec caisses fantômes, formats inertes seulement, menu « Packs du monde », téléchargement depuis l'hôte ; puis packs « monde » (identiques chez tous, dans l'empreinte du relief) et packs d'apparence côté joueur | 3 à 4 semaines |
| **Ensuite** | Polish ; code côté joueur seulement si un besoin réel apparaît | — |

**Ce que coûte l'ajout** : environ 7 à 8 semaines de plus que la feuille de route actuelle (but et personnage environ 5 à 5,5, mods environ 3 à 4, dont la préparation), mais seulement **1,5 jour** avant le jalon 8. Chaque jalon reste jouable seul : on peut s'arrêter après le 8 (option 1 du but) sans rien laisser à moitié.

**Variante compacte**, si tu préfères ne pas décaler les animaux : on suit l'idée de but-B et on fond le carnet dans le jalon des animaux, puis les pierres de chemin dans celui des transports avancés. On garde alors la numérotation actuelle, mais le jeu reste sans but plus longtemps.

**Décision de feuille de route :** but et personnage **avant** les animaux (recommandé) / répartis dans les jalons existants (variante compacte) / après le serveur dédié.

---

## Petit lexique

- **Seed** : le nombre qui génère tout le monde. Même seed, même monde.
- **Serveur autoritaire** : seul le serveur décide (même en solo, où il tourne en local). Les joueurs envoient des demandes que le serveur accepte ou refuse.
- **RPC / protocole** : les messages échangés entre joueurs et serveur. Quand on les change, on incrémente `PROTOCOL_VERSION` pour que deux versions différentes du jeu ne se mélangent pas.
- **`WORLDGEN_VERSION`** : la version de la génération du monde. On l'incrémente quand le relief ou les éléments générés (arbres, charbon) changent ; un joueur qui ouvre un monde plus ancien est prévenu que le relief a changé autour de ses constructions. Le jeu ne garde qu'un seul générateur : un changement touche aussi les mondes existants.
- **ChunkEdits** : le fichier qui garde uniquement les blocs modifiés (par les joueurs ou par le serveur), morceau de terrain par morceau de terrain.
- **Empreinte du relief** : un résumé du relief que l'hôte et l'invité comparent, pour vérifier qu'ils voient bien le même monde.
- **Atlas** : une grande image qui regroupe les textures de tous les blocs. Aujourd'hui, elle est limitée à 64 blocs.
- **Mid-poly** : un style 3D à facettes visibles, entre le « tout cube » et le réaliste.
- **Animation procédurale** : des mouvements calculés par le code (balancement des bras selon la vitesse) au lieu d'être dessinés image par image.
- **Pièces rigides** : un personnage fait de morceaux qui pivotent (comme une marionnette articulée), sans peau qui se déforme. Peu coûteux à afficher.
- **Clé texte / espace de noms** : désigner une chose par un nom (`waystone:lantern`, `marbres:colonne`) plutôt que par un numéro. Le préfixe dit qui l'a créée et évite les collisions entre mods.
- **Pack de données** : un mod fait uniquement de fichiers inertes (textes structurés, images, plus tard modèles et sons), sans programme. Il est sans danger pour l'ordinateur du joueur **à condition** de refuser les fichiers de scène et de ressource de Godot, qui peuvent contenir un script.
- **Bac à sable (sécurité)** : un environnement où un programme ne peut rien toucher d'autre que ce qu'on lui permet. Godot n'en offre pas pour GDScript.
