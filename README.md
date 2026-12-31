# Waystone

Jeu voxel chill : un monde de blocs fini, généré par seed, où l'on explore, récolte et construit à son rythme. Seul ou à plusieurs.

Cadrage complet : [`docs/cadrage.md`](docs/cadrage.md). Règles pour Claude Code : [`CLAUDE.md`](CLAUDE.md).

## État actuel

| Jalon | État |
|---|---|
| 0. Installation, terrain en blocs, joueur qui se déplace | fait |
| 1. Monde par seed, collines, océan, monde fini avec bords | fait |
| 2. Casser / poser, inventaire, sauvegarde des modifications | fait |
| 3. Multijoueur (Héberger / Rejoindre) | fait : pseudos, les autres joueurs sont affichés et se déplacent, modifications en direct, vérification du relief entre machines |
| 4. Premier transport : le radeau | fait : appeler son radeau sur l'eau, prendre la barre, naviguer, passagers, synchronisé en multi |
| 5. Les bases | fait : totem, zone protégée, invités, point de réapparition, carte avec les bases |
| 6. Boucle de jeu | fait : biomes et leurs ressources, arbres et charbon, barre de 9 cases et sac, artisanat, cycle jour/nuit et lumières |
| 7. Style visuel mid-poly | fait : terrain peint par shaders, végétation et cailloux décoratifs, arbres arrondis, eau à facettes, ambiance chaude, blocs fabriqués à motif, réglages de qualité ([`docs/plan_jalon7.md`](docs/plan_jalon7.md)) ; le Passeur, avatar mid-poly animé des joueurs |
| Sauvegardes sûres | fait : blocs et entrées inconnus gardés, fichiers écrits d'un coup, ids 0 à 1023 réservés au jeu de base |
| 8. Le Passeur et son carnet | fait : carnet de route (J) et pistes des premières minutes, compteur de jours, règles du monde (Balade / Voyage), troisième personne (V), bras en vue subjective, mode photo (P), « Mon Passeur » (apparence), émotes (G), blocs et inventaire sauvegardés par clé texte ([`docs/plan_jalon8.md`](docs/plan_jalon8.md)) |
| 9. Les pierres de chemin | fait : une trentaine de pierres posées par le serveur, offrandes, rayons la nuit, carte et onglet Pierres du carnet, fragments, Pierre-Mère et aurore, souvenirs par contrée ([`docs/plan_jalon9.md`](docs/plan_jalon9.md)) |
| 10. Animaux, corps et combat léger | fait : huit espèces de bêtes par contrée, à observer, approcher, nourrir ou faire fuir, présents et objets, cuisine, outils facultatifs ; en *Voyage*, forces, chutes, évanouissement sans rien perdre et appétit doux ; onglet Bêtes du carnet ([`docs/plan_jalon10.md`](docs/plan_jalon10.md)) |
| Relief sans cubes et « aventure peinte » | fait : pentes et falaises au lieu des marches, monde peint comme une illustration ; l'ancien affichage reste au choix (voir « Options de lancement ») |
| 11. Transports avancés | en cours ([`docs/plan_jalon11.md`](docs/plan_jalon11.md)) : le radeau devient une maison (construire, vivre et dormir à bord jusqu'au matin, voile de laine et vent) et la pierre de passage, qui mène d'une base à l'autre, faits, comme le voyage entre pierres de chemin rallumées (une option du monde) ; deux pierres à énigme, au marais et en forêt ([`docs/histoire.md`](docs/histoire.md)) ; l'arbre qui tombe et qui repousse, se hisser hors de l'eau et le souffle, faits d'après les parties jouées ; équipement, monture et montgolfière à venir |
| 12. Ambiance sonore | en cours ([`docs/plan_jalon12.md`](docs/plan_jalon12.md)) : première écoute faite de sons calculés par le jeu (pas, blocs, eau, contrées, pierres, bêtes), à régler selon l'avis de ceux qui jouent |

Ce qui existe :

- Monde de 2 048 × 2 048 × 256 blocs, généré à partir d'une seed (même seed = même monde).
- Relief : océan profond sur les bords (avec une brume qui s'épaissit en s'approchant), îlots au large, plages, collines, montagnes enneigées, lacs.
- Biomes, chacun avec sa ressource dominante (la carte et un message à l'entrée du biome le rappellent) :

  | Biome | On y trouve |
  |---|---|
  | Forêt | bois (beaucoup d'arbres) |
  | Plaine | argile (plaques grises, plaine plus plate) |
  | Marais | mousse luisante (autour des mares de boue ; elle brille la nuit) |
  | Montagne | charbon (affleure en grappes de pierres noires sur les pentes, jamais loin sous la surface), neige au sommet |
  | Plage et îlots | sable |

  Tout est à moins de 900 blocs du point de départ : il faut voyager, mais sans y passer la soirée. Arbres et gisements de charbon sont générés par la seed (même seed = mêmes arbres).
- Blocs : pierre, terre, herbe, sable, eau, planches, totem, tronc, feuillage, argile, boue, mousse luisante, charbon, neige, et les blocs fabriqués (établi, verre, briques, pierre taillée, lanterne, feu de camp, coussin de plumes, feutre, mosaïque de nacre). Atlas généré par code.
- Style visuel mid-poly (jalon 7, `client/midpoly/` ; c'est lui qu'on voit avec `--relief=0`) : les blocs restent des cubes (on creuse et construit bloc par bloc, collisions exactes), mais le terrain est peint par des shaders (couleurs variées, bordure d'herbe ondulée, strates, rides de sable, flaques de boue, arêtes adoucies), avec des herbes, fleurs, fougères, roseaux et cailloux, des arbres à boules de feuillage et troncs à pans, une eau à facettes avec écume, une lumière chaude, des blocs fabriqués à motif (planches, briques, pierre taillée…) et un halo la nuit autour des lanternes. Rien de tout cela ne change une règle : la végétation est calculée à partir de la seed (la même pour tous) et disparaît quand on casse le bloc dessous. L'ancien style cubique reste disponible (`--style=blocs`).
- **L'aventure peinte** (l'allure du jeu, `client/allure/peint/`) : le monde ressemble à une illustration peinte. Prairies d'herbe haute et de fleurs que le vent couche, arbres aux feuillages ronds, falaises et montagnes qu'on voit jusqu'à l'horizon, eau bordée d'écume, ciel de grands nuages, lumière dorée le soir ; la nuit reste claire, avec des lucioles et des fenêtres allumées. Un filon d'or affleure de roche en roche jusqu'à la pierre de chemin voisine. Autour de ce qu'on bâtit, la vie s'installe d'elle-même : pierres et fougères au pied des murs, porte et volets, tas de bûches, linge qui sèche, banc près du feu. Tout cela n'est que du décor : rien ne se ramasse, rien ne gêne le passage, et ce décor s'efface là où l'on creuse ou bâtit. Le Passeur y porte une cape courte et une longue écharpe. `--allure=base` rend l'allure d'avant.
- Relief sans cubes (affichage par défaut, `client/relief/`) : le sol naturel devient des pentes et des falaises, sur lesquelles on marche vraiment ; on creuse et construit toujours bloc par bloc, et les ouvrages gardent leurs cubes. **La terre qu'on creuse** a la même douceur : un trou est une cuvette dont l'herbe borde la lèvre, une fosse a des parois de terre brossée ou de roche taillée, la terre posée fait une butte ronde. On y passe et l'on y tombe comme avant : ce qui était un mur le reste, une galerie de deux blocs de haut laisse passer. `--relief=0` rend le sol en cubes.
- Joueur à la première personne avec collisions, saut, course, vol libre (selon les règles du monde), nage.
- **L'arbre tombe** : chaque coup sur le tronc donne un rondin et creuse l'encoche, du côté d'où l'on frappe ; au dernier, l'arbre bascule à l'opposé et laisse sa souche. Il évite les maisons, les gens, les bêtes et les radeaux. Un arbre où l'on a bâti ou pendu quelque chose, même une lanterne, ne tombe pas : il se prend bloc par bloc, et l'aide le dit quand on vise son tronc.
- **Il repousse** : laisse la souche, et des tiges en sortent le lendemain, un jeune arbre le jour d'après, l'arbre entier le troisième (trois nuits dormies suffisent). Prends-la, et la place est libre pour de bon. Rien de ce qu'on a bâti n'est jamais remplacé : il attend.
- **Dans l'eau** : on flotte. Pour sortir, nager contre le bord, ou **Espace** : le Passeur se hisse sur la rive, un ponton ou un radeau, même en route. Pour plonger, regarder franchement vers le fond en avançant, ou **C** ; Espace remonte. Sous l'eau, neuf bulles comptent le souffle (45 secondes ; il revient en 4 à l'air). À bout, on remonte tout seul. En *Balade*, il n'arrive rien d'autre ; en *Voyage*, si l'on reste coincé, les forces baissent doucement, et l'on se réveille chez soi, sac intact.
- **Sous la mer** : des herbiers, de grandes algues et des coraux, du sable nu entre eux, que l'on devine déjà depuis le pont ; des bancs d'argentins au large, de dorés et de rayés dans les jardins, que tous les joueurs voient au même endroit. Ils s'écartent de qui nage et se referment derrière ; qui reste immobile les voit revenir tout près. Rien à prendre ni à pêcher : c'est du décor, qui fait place à ce que l'on bâtit ou creuse. (Style « aventure peinte » seulement, jamais avec `--relief=0`.)
- Le Passeur (jalon 7, `client/avatar/`) : chaque joueur est un voyageur mid-poly construit par le code (manteau, écharpe, sacoche ; environ 1 300 triangles de près, 350 au loin), sans squelette (pièces rigides). Ses animations sont calculées sur chaque machine d'après son mouvement : repos (il respire), marche, course, saut et chute, nage (crawl ou surplace), assis à la barre du radeau, écharpe qui flotte. Seuls le bloc qu'il tient en main, ses gestes (creuser, poser), relayés par le serveur quand il accepte l'action, son apparence et ses émotes passent en plus par le réseau. En vue subjective, on voit son bras droit (et le bloc tenu) et son ombre. Même avatar dans le style blocs (ce n'est pas un style de terrain).
- **Mon Passeur** (bouton du menu, à côté du pseudo) : carrure (3), coupe (3), peau (6), cheveux (6), manteau, écharpe et pantalon (16 couleurs), souvenir porté (parmi ceux rapportés), avec un aperçu en 3D qui tourne (on le fait tourner à la souris). « Au hasard » ne tire que des tenues où l'écharpe se détache du manteau (sinon un simple avertissement le signale) ; « Allure de mon pseudo » revient à l'allure tirée du pseudo, celle de qui n'a rien choisi. L'apparence est gardée dans le profil (`user://profil.cfg`), envoyée en entrant dans un monde, vérifiée par le serveur (un choix inconnu reprend l'allure du pseudo) et jamais sauvegardée dans le monde : on a le même Passeur partout.
- **Pierres de chemin** (jalon 9) : une trentaine de pierres anciennes, endormies, posées une fois par le serveur aux endroits tirés de la seed (aussi dans les mondes d'avant, hors des bases et des constructions). Incassables, avec une petite zone protégée autour. On en trouve une en passant à 20 blocs : elle apparaît sur la carte de tous (**M**). Pour y mener, des **rochers veinés** affleurent autour d'elle : la carte montre où un filon commence, puis chaque rocher approché s'y note ; à qui cherche longtemps, elle se précise d'elle-même. **E** en la visant la rallume avec son offrande, tout ou rien : quelques blocs d'un autre biome (4 à 6 en *Balade*, 5 à 8 en *Voyage*), le message dit combien il en faut et où les trouver. Une au marais et une en forêt, au plus, préfèrent un geste à une offrande : leur gravure le suggère, et en dit un peu plus à qui revient ([`docs/histoire.md`](docs/histoire.md)). Allumée, elle luit, lance la nuit un rayon visible de loin, révèle la zone d'une voisine et ajoute au carnet (onglet Pierres) un fragment de récit, aussi pour ceux qui étaient tout près. Une pierre rallumée dans chacune des cinq contrées terrestres embrase la **Pierre-Mère**, près du départ : aurore, épilogue dans le carnet (lu au retour par les absents), puis la partie continue. Sauvegarde dans `waystones.json`.
- **Souvenirs** : chaque contrée terrestre notée au carnet rapporte une petite pièce — gland de bois (forêt), chapeau de paille (plaine), brin de mousse luisante (marais), plume de crête (montagne), collier de coquillages (plage). Ils sont gardés dans le profil, d'un monde à l'autre ; on en porte un au choix dans « Mon Passeur » (ceux qu'on n'a pas encore rapportés sont grisés), les autres le voient à la prochaine entrée dans un monde. Purement décoratif.
- **Émotes** (maintenir **G**) : une roue de cinq émotes, Saluer, Montrer, Applaudir, S'asseoir, Regarder les étoiles ; la souris choisit (la vue ne tourne pas), relâcher **G** la joue, le centre annule, les touches 1 à 5 aussi. Jouée tout de suite chez soi, vérifiée par le serveur (une à la fois, pas assis à la barre) puis montrée aux autres. S'asseoir et regarder les étoiles durent jusqu'au premier pas (la vue passe en troisième personne en attendant) ; un joueur qui arrive voit ceux qui sont déjà assis.
- **Carnet de route** (**J**) : tenu par le serveur, il note ce qu'on découvre (contrées traversées, matières ramassées, savoir-faire, pierres, bêtes, voyages), avec une page par entrée, des indices pour les recettes et « découvert d'abord par… » le premier joueur du monde. Pas de pourcentage ni de récompense : c'est un journal de voyage. Les textes sont des données (`content/waystone/carnet.json`). Une notification « Carnet : … » s'affiche à chaque entrée nouvelle.
- **Pistes des premières minutes** : une ligne discrète en haut à gauche propose la suite (prendre et poser, du bois, des planches, un établi, le totem, le radeau, la barre, un feu de camp le soir…), barrée quand c'est fait. Elles se masquent dans le menu pause et s'arrêtent d'elles-mêmes à la fin.
- **Compteur de jours** : « Jour N · moment » en haut à gauche ; à chaque lever du soleil, une carte « Jour N » au milieu de l'écran.
- **Règles du monde**, choisies à la création (menu) et gardées dans `world.json` : *Balade* (par défaut, et pour les mondes d'avant le jalon 8) permet le vol libre ; *Voyage* ne le permet pas (F refusé, et le serveur ne laisse pas filer plus vite qu'en courant) et ajoute les forces et l'appétit (voir plus bas). Un monde existant montre ses règles dans le menu sans pouvoir les changer ; seule exception, un monde *Voyage* d'avant le jalon 10 propose une seule fois de rester « Voyage sans forces ni appétit ».
- **Bêtes** (jalon 10) : huit espèces, chacune chez elle. Le serveur les simule autour des joueurs : tout le monde voit les mêmes au même endroit. Les troupeaux viennent de la seed, un vit près du départ ; rien n'en est sauvegardé.

  | Bête | Où | Caractère | Présent | Aime |
  |---|---|---|---|---|
  | Daguet moussu | forêt | craintif | bois de mue | baies |
  | Outarde des prés | plaine | curieuse | œuf | graines |
  | Rainette luisante | marais, la nuit | placide | — | champignons |
  | Chèvre des crêtes | montagne | curieuse | toison | graines |
  | Crabe des sables | plage | placide | mue de crabe | baies |
  | Sterne des îlots | îlots | craintive | plume | graines |
  | Lagopède | cimes et montagne | craintif | plume | graines |
  | Marsouin | large | curieux | — | — |

  On s'approche **au pas**. **E** en visant une bête : approcher la main (une caresse, et parfois son présent : chacun reçoit le sien, puis elle en refait un au bout d'un à trois jours selon l'espèce), ou lui donner ce qu'elle aime si on l'a dans le sac : elle suit alors un moment. **Clic gauche** : la faire fuir ; elle se méfie, et trois coups la font partir jusqu'au lendemain. Elle ne se blesse pas, ne meurt jamais et ne laisse rien. Les bêtes n'entrent ni dans une base ni dans la zone d'une pierre, et ne bloquent personne.
- **Trouvailles et cuisine** : en cassant un bloc que la nature a mis là, on trouve parfois des baies (feuillage), des graines (herbe) ou des champignons (boue). Ces objets, comme les présents des bêtes, vont dans le sac (section « Provisions et trouvailles »), pas dans la barre. Un feu de camp proche permet de cuisiner.
- **Outils facultatifs** : la **hache** abat un arbre d'un seul coup (sauf s'il porte quelque chose), la **pioche** prend aussi le bloc derrière, s'il est pareil (pierre ou charbon). Seulement sur ce que la nature a posé, jamais sur une construction. Dans le sac ou dans la barre, ils s'appliquent tout seuls et ne s'usent pas ; à main nue, tout reste faisable.
- **En main et sur soi** : la hache, la tourte ou la **longue-vue** se mettent dans la barre, et les autres voient ce que l'on tient. La **lanterne de poche** se porte à la ceinture et éclaire la nuit autour de soi ; les **bottes de marche** montent une marche d'un bloc sans sauter (une case du sac les arrête). Rien de tout cela n'est nécessaire pour jouer.
- **Forces et appétit** (mondes *Voyage*) : une chute de neuf blocs ou plus fait mal ; l'eau et le coussin de plumes l'amortissent entièrement, le feuillage, la neige et le feutre de moitié. À bout de forces, on s'évanouit : on se réveille à sa base (sinon au départ) **sans rien perdre**, et la carte montre l'endroit. L'appétit vient lentement (une cinquantaine de minutes) et ne blesse jamais : le ventre vide, on ne court plus et les forces ne reviennent plus. **R** mange ce qu'on a de mieux adapté (ou le bouton « Manger » du sac). Près d'un feu de camp ou de son totem, les forces reviennent trois fois plus vite. En *Balade*, rien de tout cela n'existe.
- **Vues** : première personne, troisième personne (**V**, la caméra au-dessus de l'épaule s'arrête devant les murs ; automatique à la barre du radeau). On vise toujours depuis l'œil, avec la même portée. **Mode photo** (**P**) : interface masquée, caméra libre autour du joueur (16 blocs au plus, sans traverser le terrain ; Z Q S D, souris, Espace / C, molette pour la focale), **N** montre ou masque les pseudos, clic ou Entrée enregistre l'image dans le dossier `photos/` des données du jeu (`user://photos`), P ou Échap pour sortir.
- Casser et poser des blocs (clic gauche / droit), contour du bloc visé. Le bloc cassé va dans l'inventaire ; on pose ce qu'on a.
- Barre de 9 places (touches 1 à 9, molette) : elle ne montre que ce que l'on porte. Chaque nouveau bloc ramassé va dans la première place libre, une place épuisée garde son bloc (sac ouvert, on la voit, pâle) ; la 9 est toujours le totem. Elle est sauvegardée avec le joueur.
- Sac (**Tab**) : tous ses blocs, avec au survol le biome où les trouver ; un clic met le bloc dans la barre, à la place choisie. Dessous, les provisions, les trouvailles et les outils. À côté, la fabrication.
- Tout passe par le serveur : il vérifie la portée, l'inventaire, que le bloc touche quelque chose et qu'aucun joueur n'est dedans, puis diffuse le changement.
- Sauvegarde : les blocs modifiés (écart par rapport à la seed) vont dans `chunks/x_y_z.bin`, l'inventaire, la barre, la position, le carnet de route, les forces et la mémoire des présents dans `players/` (blocs et objets par clé texte `waystone:…`), et `world.json` garde aussi les règles, la table des blocs et les découvertes. Sauvegarde auto toutes les 30 s et en quittant (Échap → « Sauvegarder et revenir au menu »).
- Menu : un clic reprend le dernier monde joué, ou en commence un (règles au choix, *Balade* ou *Voyage*) ; « Mes mondes… » les montre tous, le dernier joué d'abord : un clic en ouvre un, ou l'on en nomme un nouveau (sa graine, la seed : vide = au hasard, nombre, ou texte) ; « À plusieurs… » : héberger, ou rejoindre une adresse IP. Le pseudo et « Mon Passeur… » suivent d'une page à l'autre ; dans une petite fenêtre, le titre laisse sa place à la feuille, qui défile s'il le faut.
- **Ranger ses mondes** : dans « Mes mondes… », « ••• » (ou le clic droit) ouvre la fiche d'un monde. On peut le **renommer**, le **dupliquer**, **revenir en arrière** à l'une de ses copies (ce qu'on quitte devient une copie de plus), changer **ses options**, ou le **mettre à la corbeille**. La corbeille se montre en haut de la liste dès qu'il y a quelque chose dedans ; un monde s'y récupère d'un clic, et elle ne se vide que si on le demande, deux fois ; seuls s'effacent alors les mondes que la question nommait.
- **Plusieurs parties à la fois** : deux fenêtres du jeu peuvent ouvrir deux mondes différents (avec la version Mac téléchargée, la seconde s'ouvre depuis le Terminal : `open -n -a Waystone`). Le même monde ne s'ouvre qu'une fois, et le jeu dit pourquoi ; un jeu planté rend le sien tout de suite. S'il est figé, le menu propose « Réessayer » puis « L'ouvrir quand même » : ce que l'autre fenêtre n'avait pas enregistré ira dans une copie.
- **Copies de secours**, faites toutes seules : à l'ouverture, au début et à la fin de la toute première partie, avant une nouvelle version du jeu (« avant la mise à jour du jeu », dans la liste), puis toutes les 30 minutes de jeu. Restent les 5 dernières, une par jour joué (7) et une par semaine (4). Un fichier abîmé par une coupure de courant est repris tout seul de la dernière copie où il est bon. Un disque qui se remplit n'arrête pas la partie : le jeu le dit et réessaie ; si le monde ne peut pas s'enregistrer, partir se demande deux fois.
- **Où sont les mondes** : dans le dossier de données de Godot, un dossier par monde sous `saves/`, les copies (des `.zip` ordinaires) sous `copies/`, les mondes mis à la corbeille sous `corbeille/`.

  | Système | Dossier |
  |---|---|
  | macOS | `~/Library/Application Support/Godot/app_userdata/Waystone/` (dans le Finder : Aller, Aller au dossier…) |
  | Windows | `%APPDATA%\Godot\app_userdata\Waystone\` (à coller dans la barre de l'Explorateur) |
  | Linux | `~/.local/share/godot/app_userdata/Waystone/` |

  Pour emporter un monde du Mac au PC, ou l'inverse : quitter le jeu, puis copier son dossier de `saves/` dans `saves/` de l'autre ordinateur. Reprendre là-bas **le même pseudo** rend son sac et son carnet ; sous un autre pseudo, on commence avec un sac vide, et l'ancien attend. Si d'autres y ont joué, l'accueil demande d'abord : « C'est moi, reprendre son sac ».
- Multijoueur : chacun voit les autres (leur Passeur, tête qui suit le regard, pseudo au-dessus) et les blocs cassés ou posés en direct. Messages « X a rejoint / a quitté la partie ».
- Pseudos : un joueur retrouve son inventaire et sa position sur chaque monde grâce à son pseudo (sans tenir compte des majuscules). Un jeton secret, créé au premier lancement (`user://player_token.txt`), empêche quelqu'un d'autre de le reprendre : chaque monde ne reçoit qu'une preuve calculée à partir du jeton et de l'identifiant du monde, jamais le jeton lui-même. Un pseudo déjà en jeu ou appartenant à un autre joueur du monde est refusé avec un message. Revenir juste après un plantage remplace l'ancienne connexion. **Changer d'ordinateur** : ses propres mondes se copient seuls, le même pseudo y retrouve son sac (d'un « C'est moi, reprendre son sac » si d'autres y ont joué). Pour les mondes des autres qu'on a déjà visités, copier aussi `player_token.txt` (à côté de `saves/`), sinon le pseudo y sera refusé ; l'hôte peut aussi supprimer `players/j_<pseudo>.json` du monde (l'inventaire est alors perdu).
- Un client d'une autre version que l'hôte est refusé avec un message clair (ou, avec une des toutes premières versions du jalon 3, après 15 s sans réponse).
- Radeau : chaque joueur a son radeau (3 × 4 planches au départ). **B** l'appelle sur l'eau visée (à 10 blocs au plus), ou le déplace s'il existe déjà. De l'eau, **Espace** à côté du pont y fait monter. Près du radeau, **E** prend la barre : Z / S avancent et reculent, Q / D tournent, **E** lâche la barre : arrêté, on jette l'ancre ; en avançant, on se laisse porter par le courant, qui longe les côtes (l'aide dit lequel des deux). Il s'écarte des rives, des autres radeaux et des bases des autres, et l'ancre tombe d'elle-même s'il n'y a plus de place, si quelqu'un est à l'eau ou s'il n'y a plus personne à bord : un radeau vide ne bouge jamais. Les autres peuvent monter dessus et sont emportés, ou prendre la barre si elle est libre ; le propriétaire peut toujours la reprendre (ou rappeler son radeau). Un barreur qui s'éloigne du radeau lâche la barre. Le radeau s'arrête au bord de l'eau (il ne monte pas sur la terre) et devant un autre radeau, ne peut pas être appelé à moins de 5 blocs d'un autre, et s'arrête si le barreur ne donne plus de consigne (déconnexion). On ne peut pas poser de bloc dans l'eau sous un radeau. Position et cap sont sauvegardés dans `rafts.json` ; un monde rouvre toujours ses radeaux à l'ancre. Il monte et descend avec la houle, sans que l'horizon penche jamais (Échap : « Balancement du radeau : doux », « plus fort » ou « aucun » ; chacun choisit pour soi). En route, son écume montre où il va, même contre le vent.
- Bâtir à bord : on prend et on pose les blocs du radeau comme à terre, sur l'eau et même en route. Au bord du pont, le même repère à la craie qu'à terre, en pointillé, montre où une planche le prolonge. Le radeau peut grandir jusqu'à 9 × 12 blocs, 5 au-dessus du pont, 240 blocs en tout ; rien ne s'en détache jamais (un bloc qui en tient d'autres et les planches du pont d'origine ne se prennent pas, et le jeu dit pourquoi). Y bâtissent son propriétaire et les invités de ses bases ; les autres montent à bord et naviguent. Un radeau agrandi demande plus d'eau : appelé là où il ne tient pas, il attend un peu plus loin. Ses blocs sont sauvegardés dans `vehicles.json`.
- Vivre à bord : l'établi, le feu de camp et les lanternes y servent comme à terre. Une **couchette** en fait son chez-soi (**E**, puis **E** encore pour s'y allonger). **H** y ramène, même s'il navigue. Quitter la partie à bord, c'est y revenir à la suivante. Son radeau est sur la carte (**M**), où qu'il soit.
- Dormir : la **couchette** (2 feuillages, 4 planches, à l'établi) se pose comme un autre bloc, à terre comme à bord. **E** en la visant pour s'y allonger, un pas pour se relever. La nuit, y dormir mène au matin : seul, ou dès que tous les joueurs dorment en même temps, chacun dans son lit, où qu'il soit. À terre, elle ne change pas de chez-soi : **H** ramène toujours à son totem.
- La voile : 3 toisons (le présent des chèvres des crêtes) et 3 troncs, à l'établi. Elle se dresse sur le pont, trois cases libres au-dessus. Le vent tourne lentement, d'un tour en quelques jours ; à la barre, un petit radeau dessiné en haut à gauche dit d'où il vient. Dans le dos, une voile mène de 5 à 8,5 blocs/s, trois à 10 ; de travers ou de face, elle aide encore un peu. Il ne ralentit jamais.
- Bases : le **totem** (touche 9, en nombre illimité) se pose comme un bloc et fonde une base, autant de fois qu'on veut (16 par joueur au plus). Il revendique une zone de 33 × 33 blocs sur toute la hauteur : seuls le propriétaire et ses invités y cassent et posent. Deux zones ne se chevauchent pas, et aucune ne s'approche à moins de 16 blocs du point de départ du monde (les nouveaux venus n'apparaissent jamais chez quelqu'un). **E** en visant le totem ouvre le panneau de la base : la renommer, inviter ou retirer des joueurs (par pseudo), en faire son point de réapparition. La première base devient le point de réapparition ; **H** (ou le menu pause) y ramène, à côté du totem (sans base : au point de départ du monde). Retirer son totem supprime la base. Le nom de la base flotte au-dessus du totem et un message annonce l'entrée dans une zone. Sauvegarde dans `bases.json` (et la base de réapparition avec le joueur).
- **Pierre de passage** (jalon 11) : une fois la Pierre-Mère embrasée, l'établi en taille deux d'un coup, une pour chacune de deux bases. Une petite barque y flotte par lieu où elle mène. **E** devant elle, et l'on est à l'autre base ; s'il y en a plusieurs, on choisit dans « Où aller ? ». Elle mène aussi chez un ami qui vous a invité, dès qu'on y est allé une première fois. Rien à payer, rien à attendre. Sur la carte, une petite coupe marque ces bases.
- **Grandes créatures** : une option du monde, cochée d'avance pour un monde neuf (« Ses options… », sous les règles), éteinte dans ceux d'avant (sur leur fiche, « Ses options… »). De très grandes bêtes, rares et paisibles, vivent alors quelque part dans le pays ; l'une d'elles ne passe que la nuit, en forêt, une autre ne se trouve qu'au large. On décoche l'option quand on veut : chacune reprendra où elle en était.
- **Voyager entre les pierres de chemin** (jalon 11) : une option du monde, éteinte au départ. Pour l'allumer, monde fermé : « Mes mondes », « ••• » à côté du monde, « Ses options… ». Ensuite, **E** devant une pierre rallumée propose de la relire ou d'aller au pied d'une autre, rallumée elle aussi et que l'on a soi-même trouvée ; la Pierre-Mère en fait partie une fois embrasée. L'option vaut pour tous ceux qui jouent dans ce monde.
- **Le son** (jalon 12, première écoute) : les pas selon le sol, ce qu'on prend et pose, l'arbre du premier coup à la chute, l'eau, le vent et la mer selon la contrée, les feux, les bêtes, et les pierres de chemin, qui respirent endormies et tiennent une note une fois rallumées. Aucun fichier audio : le jeu calcule ses sons au premier lancement. Un volume pour chaque famille, et de quoi tout couper, dans l'écran « Son » (menu ou pause). Tout ce qui compte se voit aussi : on peut jouer sans.
- Artisanat (sac, **Tab**, colonne Fabrication, boutons ×1 et ×5). Chaque ingrédient s'affiche en possédé/requis, avec le biome où le trouver s'il manque. Le serveur vérifie tout et fabrique d'un coup (rien n'est retiré si quelque chose manque) ; « Nouvelle recette possible » s'affiche quand on a de quoi faire une recette.

  | Recette | Ingrédients | Donne | Où |
  |---|---|---|---|
  | Planches | 1 tronc | 4 | partout |
  | Établi | 4 planches | 1 | partout |
  | Feu de camp | 2 troncs, 3 pierres | 1 | partout |
  | Pierre taillée | 4 pierres | 4 | près d'un établi ou d'un totem (4 blocs au plus) |
  | Briques | 3 argiles, 1 charbon | 4 | idem |
  | Verre | 3 sables, 1 charbon | 3 | idem |
  | Lanterne | 1 verre, 1 mousse luisante, 1 planche | 2 | idem |
  | Coussin de plumes | 4 plumes, 1 planche | 2 | idem |
  | Feutre | 2 toisons | 2 | idem |
  | Mosaïque de nacre | 2 mues de crabe, 2 pierres taillées | 4 | idem |
  | Couchette | 2 feuillages, 4 planches | 1 | idem |
  | Voile | 3 toisons, 3 troncs | 1 | idem |
  | Pierre de passage | 8 pierres taillées, 4 mousses luisantes, 2 verres, 4 argiles, 2 troncs | 2 | idem, une fois la Pierre-Mère embrasée |
  | Hache | 2 planches, 1 pierre taillée, 1 bois de mue | 1 | idem |
  | Pioche | 2 planches, 2 pierres taillées, 1 bois de mue | 1 | idem |
  | Œuf cuit | 1 œuf | 1 | près d'un feu de camp (4 blocs au plus) |
  | Tourte aux baies | 4 baies, 1 œuf | 1 | idem |
  | Galette de graines | 4 graines d'herbes | 1 | idem |

  La lanterne est l'objectif du jalon 6 : elle demande la plage, la montagne, le marais et la forêt.
- Jour et nuit : un jour dure 20 minutes (l'heure est celle du serveur, sauvegardée avec le monde ; un monde neuf commence au matin). La nuit dure environ un tiers du cycle, reste claire (on voit où l'on marche) et ne menace personne : rien ne vous attaque (les bêtes, elles, ont leurs heures). On peut la passer en dormant : dans une couchette, seul ou quand tous les joueurs dorment. Le ciel passe par le crépuscule, la lune éclaire en bleu ; le feu de camp, la lanterne et le totem éclairent autour d'eux la nuit (les 12 plus proches), la mousse luisante brille. Messages « Le soleil se lève » et « La nuit tombe ».
- Carte (**M**) : le monde vu du dessus, calculé à partir de la seed (les blocs modifiés n'y apparaissent pas), peint à l'aquarelle aux couleurs des contrées, avec une légende (biome → ressource), avec les zones des bases (les siennes en jaune, celles où l'on est invité en vert), le joueur et les autres joueurs.
- Architecture serveur autoritaire dès le départ : en solo, un serveur local invisible envoie la seed au joueur par le même RPC qu'en réseau.

## Contrôles

L'essentiel : **viser un bloc, clic gauche pour le prendre, clic droit pour poser celui que l'on tient**. Tant qu'on apprend, le jeu le rappelle en bas de l'écran ; un bloc pris la main vide vient dans la main ; un clic qui ne peut rien faire dit pourquoi (viser trop loin : seulement le temps d'apprendre). Toutes les touches sont dans le jeu, avec les lettres de son clavier : **T**, ou le bouton « Touches » du menu et de la pause.

Sur le pavé tactile d'un Mac, le clic droit se fait à deux doigts (ou ctrl + clic), et le bloc tenu se choisit avec 1 à 9 (glisser deux doigts ne tourne pas la molette). Sur un écran Retina, l'interface grandit avec la fenêtre : agrandie ou en plein écran, les textes retrouvent leur taille normale.

| Touche | Action |
|---|---|
| Z Q S D (W A S D en QWERTY) | se déplacer |
| Souris | regarder |
| Espace | sauter ; dans l'eau, remonter, ou se hisser au bord ; en vol, monter |
| Maj | courir |
| C | descendre, sous l'eau et en vol |
| F | vol libre on/off (mondes en *Balade* seulement) |
| Clic gauche | prendre le bloc visé (maintenir pour enchaîner) ; sur une bête : la faire fuir |
| Clic droit | poser le bloc que l'on tient (maintenir pour enchaîner) ; manger ce que l'on tient (en *Voyage*) ; regarder au loin, longue-vue en main |
| 1 à 9, molette | choisir ce que l'on tient dans la barre (9 : totem) |
| Tab | sac : tous ses blocs, où les trouver ; un clic met un bloc ou un objet dans la barre ; « Sur moi » : la lanterne de poche et les bottes de marche ; fabrication (une fois, cinq fois) |
| E (en visant un totem) | gérer la base |
| E (en visant une pierre de chemin endormie) | faire son offrande |
| E (en visant une pierre de passage) | rejoindre une autre de ses bases, ou celle d'un ami où l'on est déjà venu |
| E (en visant une pierre de chemin rallumée) | la relire ; si le monde a cette option, la relire ou voyager vers une autre |
| E (en visant une bête) | approcher la main, ou lui donner à manger |
| R | manger (mondes en *Voyage*) |
| H | retourner à sa base |
| M | carte |
| J | carnet de route : contrées, matières, savoir-faire, pierres, bêtes, voyages (← → : onglet, ↑ ↓ : entrée) |
| V | vue : première ou troisième personne |
| G (maintenir) | roue des émotes : la souris choisit, relâcher joue l'émote (centre : annuler ; 1 à 5 aussi) |
| P | mode photo (Z Q S D, souris, Espace / C : déplacer la caméra ; molette : focale ; clic ou Entrée : photo ; N : pseudos ; P ou Échap : sortir) |
| B | appeler son radeau sur l'eau visée |
| E | prendre la barre du radeau (Z / S : avancer, reculer ; Q / D : tourner), puis jeter l'ancre, ou en avançant se laisser porter |
| T | page des touches (« Revoir l'aide » y remet l'aide sous le viseur) |
| F3 (fn + F3 sur Mac) | infos de debug (position, seed, biome, heure, bloc visé, FPS) |
| Échap | pause : reprendre, carnet, mode photo, touches, image, son, ou sauvegarder et revenir au menu |

## Options de lancement

Après `--` sur la ligne de commande (elles peuvent se combiner) :

| Option | Effet |
|---|---|
| `--mesure` | mesure cet ordinateur : refait l'essai de l'image, laisse jouer en notant une ligne toutes les dix secondes, puis refait l'essai au retour au menu. Le compte rendu s'écrit dans le terminal et dans `mesure.txt`, dans le dossier des données du jeu ; il dit si l'ordinateur chauffe ou si le jeu s'alourdit, et quoi faire. Rien n'est envoyé, rien de personnel n'y figure |
| `--qualite=basse` / `moyenne` / `haute` | réglage graphique, à la place de celui choisi dans le jeu (menu ou pause, « Image »). `basse` si le jeu saccade (Mac ancien, portable sur batterie) : herbe, fleurs et arbres détaillés moins loin, matières plus simples, pas de lucioles. `haute` : l'herbe jusqu'à 100 blocs, plus de fleurs et de décor autour des maisons |
| `--style=blocs` / `midpoly` | ancien style cubique en couleurs unies, ou style mid-poly (défaut) |
| `--allure=base` | l'allure d'avant l'aventure peinte, sur le même relief sans cubes (`--allure=nom` : une autre allure de `client/allure/`) |
| `--relief=0` | sol en cubes et style mid-poly, comme avant (repli ; avec le moteur Compatibility, le jeu prend de lui-même les cubes en couleurs unies) |
| `--son=non` / `oui` | jouer sans aucun son, ou avec (défaut) ; les volumes se règlent dans « Son », au menu ou dans la pause |
| `--profil=nom` | pseudo, jeton et apparence séparés (deux joueurs sur la même machine) |
| `--essai-filon` | essai des filons : ouvre tout de suite, sans menu, un monde neuf où un filon commence près de l'arrivée (un autre à chaque lancement), et note les recherches dans `essai_filon.txt`, dans le dossier des données du jeu, sur cet ordinateur seulement. `=foret`, `=plaine`, `=marais`, `=montagne` ou `=plage` : déposé près d'un filon de cette contrée ; `=1234` : cette graine. Souvenirs et gestes appris vont dans le profil, comme en jouant (avec `--profil=essai`, à part) |
| `--essai-passages` | essai des pierres de passage : ouvre tout de suite, sans menu, un monde neuf où la Pierre-Mère brûle déjà, avec dans le sac de quoi en faire deux. Commence par poser un totem (touche 9) : la recette est alors en haut du sac. Puis une seconde base, et une pierre dans chacune. `=1234` : cette graine |
| `--essai-dragon` | essai du dragon : ouvre tout de suite, sans menu, un monde neuf où il dort, et te dépose près de sa pierre avec l'offrande qu'elle demande. Donne-la, puis regarde le ciel. L'après-midi (à partir de 12 h 30), reste dehors : son ombre passe sur toi ; le soir, il vient dormir près d'une pierre rallumée. Toujours le même pays ; `=1234` : cette graine. Rouvert par le menu, ce monde n'a pas de dragon |
| `--essai-geant` | essai du géant de mousse : ouvre tout de suite, sans menu, un monde neuf, et te dépose en forêt à la tombée de la nuit. Attends une ou deux minutes, regarde entre les arbres, mets-toi sur son chemin, puis ne bouge plus. Toujours le même pays ; `=1234` : cette graine. Rouvert par le menu, ce monde n'a pas de géant |
| `--essai-tortue` | essai de la tortue-île : ouvre tout de suite, sans menu, un monde neuf, et te dépose le matin sur la rive la plus proche d'elle, ton radeau à côté. L'un des îlots devant toi n'est pas sur la carte : va te mettre contre lui, et pose le pied dessus. Toujours le même pays ; `=1234` : cette graine. Rouvert par le menu, ce monde n'a pas de tortue |

```bash
tools/jouer.sh --qualite=basse                 # plus léger
tools/jouer.sh --mesure                        # mesurer cet ordinateur, puis jouer
tools/jouer.sh --allure=base                   # l'allure d'avant
tools/jouer.sh --relief=0                      # les cubes d'avant
tools/jouer.sh --essai-filon                   # essayer les filons, dans un monde neuf
tools/jouer.sh --essai-passages                # essayer les pierres de passage, dans un monde neuf
tools/jouer.sh --essai-dragon                  # voir le dragon se réveiller, dans un monde neuf
tools/jouer.sh --essai-geant                   # attendre le géant de mousse, la nuit
tools/jouer.sh --essai-tortue                  # chercher la tortue-île, son radeau à côté
/Applications/Godot.app/Contents/MacOS/Godot --path . -- --qualite=basse   # la même chose, à la main
```

Au premier lancement, un essai (vingt secondes au plus) mesure l'ordinateur, choisit la qualité et la définition du monde (l'interface reste nette) et dit ce qu'il a trouvé ; s'il a dû alléger quelque chose, il se vérifie une fois au lancement suivant. En jeu, le nombre d'images par seconde est plafonné à 60 et la définition s'adapte si les images ralentissent ; si cela ne suffit pas, le jeu le dit et prend une qualité plus légère au prochain monde ouvert. Tout se règle aussi à la main : « Image », au menu et dans la pause. Ça ralentit au fil de la partie ? Dans le même écran, « Mesurer l'ordinateur » fait un essai, te laisse jouer quelques minutes, refait l'essai au retour au menu, puis donne un compte rendu à copier (gardé dans `mesure.txt`, dont un bouton ouvre le dossier) : c'est la mesure de `--mesure`, sans terminal. **Avec `--qualite=`, cet essai ne se fait pas** : lance `tools/jouer.sh` sans option pour que le jeu choisisse.

Le style et la qualité ne concernent que l'affichage : deux joueurs avec des réglages différents jouent ensemble normalement. Détail des réglages et coûts mesurés : [`docs/plan_jalon7.md`](docs/plan_jalon7.md) (`tools/mesh_cost.gd` mesure les triangles par réglage).

## Jouer sans rien installer

Une archive par système, `Waystone-<version>-mac.zip` et `Waystone-<version>-windows.zip` : on l'ouvre, on double-clique sur Waystone. Ni Godot, ni Git, ni terminal. Les mondes, le profil et l'image choisie sont les mêmes qu'avec `tools/jouer.sh`, et on peut passer de l'un à l'autre. La première fois qu'on ouvre une version, il faut dire oui (le jeu n'a pas de signature payante) :

- **Mac** : clique sur « Terminé » dans le message, puis, dans l'heure, Réglages Système → « Confidentialité et sécurité » → « Sécurité » → « Ouvrir quand même ».
- **Windows** : sors le jeu du `.zip` (clic droit, « Extraire tout »), ouvre Waystone, puis « Informations complémentaires » → « Exécuter quand même ». Le « Contrôle intelligent des applications » de Windows 11, s'il est allumé, refuse tout jeu sans signature, sans bouton pour passer.

Le `Lis-moi.txt` de chaque archive le redit, avec comment jouer à plusieurs et emporter ses mondes d'un ordinateur à l'autre ; `Licences.txt` remercie Godot, Voxel Tools et les polices, licences entières. Si un Mac refuse le réseau local à celui qui héberge, sa partie continue, le jeu lui dit quoi répondre, et ses amis entrent dès que c'est permis. Si l'ordinateur bloque un fichier du jeu, ou si sa carte graphique ne sait pas le dessiner comme il est, une page du jeu le dit, avec quoi faire. À plusieurs, tout le monde prend la même version ; Mac et Windows jouent ensemble. Les [options de lancement](#options-de-lancement) marchent aussi, dans un terminal : `open -n -a Waystone --args -- --qualite=basse` sur Mac, `Waystone.exe -- --qualite=basse` sur Windows.

### Les fabriquer

```bash
tools/fabriquer.sh --modeles   # la première fois : télécharge les modèles d'export de Godot (1,3 Go, vérifiés)
tools/fabriquer.sh             # ensuite ; ou seulement : tools/fabriquer.sh mac windows
```

Les archives sont dans `build/`, avec `VERSION.txt` (version, commit, date). Un Mac, un PC ou Linux les fabrique toutes. Le numéro de version se change à un seul endroit : `config/version` dans `project.godot`. Les réglages d'export sont dans `export_presets.cfg`, les textes joints dans `tools/paquet/`. Un fichier que le jeu lit lui-même et qui n'est pas une ressource Godot doit être nommé par `include_filter` (testé). L'icône est une image du jeu : `tools/icone_photo.gd` la prend, `tools/icone_jeu.gd` en tire celles de la fenêtre, de Windows et du Mac.

## Installation sur Mac

1. **Godot 4.8** (ou plus récent) :
   ```bash
   brew install --cask godot
   ```
2. **Cloner le projet** :
   ```bash
   git clone https://github.com/hmorales-pro/Waystone.git
   cd Waystone
   ```
3. **Jouer** :
   ```bash
   tools/jouer.sh
   ```
   La commande installe Voxel Tools s'il manque, importe le projet et lance le jeu. Après une mise à jour : `git pull`, puis la même commande. Les options se mettent à la suite : `tools/jouer.sh --qualite=basse`.

## Installation sur Windows

1. **Git**, avec Git Bash (le terminal où se lancent les commandes du projet), et **Godot 4.8** (ou plus récent), depuis PowerShell :
   ```powershell
   winget install Git.Git
   winget install GodotEngine.GodotEngine
   ```
   Ou à la main : [git-scm.com](https://git-scm.com) et [godotengine.org](https://godotengine.org) (l'édition standard, un `.zip` à ouvrir où l'on veut).
2. **Cloner le projet**, dans **Git Bash** (menu Démarrer) :
   ```bash
   git clone https://github.com/hmorales-pro/Waystone.git
   cd Waystone
   ```
3. **Jouer** :
   ```bash
   tools/jouer.sh
   ```
   Si Godot n'a pas été installé par `winget`, dis où il est, en entier, avec des `/` ou des `\` entre guillemets :
   ```bash
   GODOT="C:/Jeux/Godot_v4.8-stable_win64.exe" tools/jouer.sh
   ```

Tout le reste est comme sur Mac, options comprises ; seuls les chemins changent.

## À la main

Ce que fait `tools/jouer.sh`, pour qui préfère le faire à la main (chemins d'un Mac) :

- **Voxel Tools** (module natif, édition GDExtension, non versionné) : `tools/installer_voxel.sh` télécharge la version `v1.7x` depuis les [releases de Zylann/godot_voxel](https://github.com/Zylann/godot_voxel/releases) et la met dans `addons/zylann.voxel`. Il accepte aussi une archive déjà téléchargée, ou son dossier : `tools/installer_voxel.sh chemin/du.zip`. Sans ce module, le jeu affiche « Waystone ne peut pas démarrer ». S'il est copié à la main depuis un navigateur, macOS peut le bloquer (`tools/jouer.sh` s'en occupe) :
  ```bash
  xattr -dr com.apple.quarantine addons/
  ```
- **Import**, obligatoire après le clonage et après chaque mise à jour, sinon Godot ne connaît pas les nouveaux fichiers et le jeu affiche le même écran (ouvrir le projet dans l'éditeur fait la même chose) :
  ```bash
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
  ```
- **Lancement** :
  ```bash
  /Applications/Godot.app/Contents/MacOS/Godot --path .
  ```

**MCP Godot pour Claude Code** : le fichier `.mcp.json` du projet le déclare déjà (Claude Code demandera de l'approuver). Il faut Node.js. Si Godot n'est pas dans `/Applications`, corriger `GODOT_PATH` dans `.mcp.json`.

## Tests

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot tools/run_tests.sh
```

La suite se joue en deux parts à la fois, chacune avec son propre dossier de données (les mondes et le profil du joueur ne sont pas touchés), et finit par un total. `--une-part` joue tout d'un trait, `--parts=3` en trois (beaucoup de cœurs), `"--only=filons|carte"` quelques tests seulement.

Les tests vérifient le déterminisme de la seed, les bords en océan, la part de terre, le point d'apparition, que le générateur de voxels produit exactement le relief attendu, la bibliothèque de blocs, la sauvegarde `world.json` (y compris une seed 64 bits), les modifications de blocs (encodage, sauvegarde, application par le générateur), l'inventaire, et lancent une vraie partie solo : atterrir, nager, casser et poser via le serveur, refus du serveur (trop loin, pas dans l'inventaire…), viser et casser à la souris, puis recharger le monde et retrouver ses modifications. Pour le radeau : refus (terre, trop loin, autre radeau trop près), prendre la barre, naviguer au clavier, tourner, s'arrêter sans barreur, s'échouer au bord, passager emporté, et radeau retrouvé après rechargement ; bâtir à bord : droits, refus, inventaire, carnet, 3 000 gestes au hasard sans rien perdre ni détacher, `vehicles.json` absent, abîmé, plus récent ou d'un autre pack. Pour les bases : zones, droits (propriétaire, invités), refus expliqués, panneau, retour à la base (place libre près du totem), retrait du totem, carte (image du relief), sauvegarde et rechargement. Pour le jalon 6 : répartition des biomes et distance au point de départ, transitions sans falaise, arbres et charbon identiques entre le générateur et `block_at`, banc d'essai du générateur, barre de 9 cases et sac, recettes (refus, tout ou rien, établi à portée), cycle jour/nuit (durée de la nuit, continuité, soleil levé pour le plein jour et jamais sous l'horizon, relais du soleil et de la lune, horloge, heure sauvegardée, recalage du client, annonces) et lumières des blocs (posées, cassées, les plus proches, éteintes le jour, index des sources). Pour le jalon 7 : le Passeur (triangles par version, apparence tirée du pseudo et nettoyée, allure et poses déduites du mouvement, bloc tenu et gestes validés par le serveur, version simplifiée et ombre selon la distance, sa propre ombre seulement), matériaux du style, apparences des blocs, pierres de minerai et icônes, éléments décoratifs déterministes, posés seulement sur un sol intact et retirés quand on casse dessous (aussi en partie solo), eau et ambiance de jour et de nuit, réglages de qualité (complets, ordonnés du moins au plus coûteux, cohérents), arguments `--style` et `--qualite`, passe des arêtes sautée hors Forward+ et ancien style en Compatibility, ombres des éléments détaillées près du joueur seulement. Pour le jalon 10 : données des bêtes et des objets, troupeaux tirés de la seed (sol, pente, zones interdites, troupeau d'accueil en vue du départ), décisions et déplacements sans aléa, instantanés envoyés à chaque joueur, présents, méfiance, nourriture, maillages et animations ; objets dans l'inventaire et les recettes, glanage, outils ; corps (chutes, appui, évanouissement, repos, appétit) et absence complète de corps en *Balade* ; vocabulaire des textes affichés. Pour le jalon 11 : vivre à bord (établi, feu, lampes, couchette, retour à bord d'un radeau qui file, carte), états envoyés seulement quand ils changent, vent sans saut et le même partout, voile (place, vitesses, toile). Pour l'arbre et l'eau : la règle de l'arbre coup par coup, ce qui le retient, où il tombe, à deux, sous un réseau lent, d'une session à l'autre, son dessin taillé ; se hisser sur chaque sorte de bord et sur un radeau qui file, nager, plonger, le souffle dans les deux sortes de monde, en pause et en photo. Pour les mondes rangés : chaque geste (ouvrir, copier, revenir, renommer, dupliquer, jeter, récupérer, vider) coupé puis refusé à chacune de ses étapes, un seul jeu par monde, copies gardées, fichier abîmé repris d'une copie ; et leurs pages, à la souris et au clavier, dans quatre tailles de fenêtre. Les tests se lancent aussi avec un réglage : `godot --headless --path . -s tests/run_tests.gd -- --qualite=basse` (ou `--style=blocs`).

Test réseau à deux processus (un hôte et un client sur la même machine) :

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot tools/run_net_test.sh
```

Il vérifie que le client reçoit le monde et les modifications, que son relief est identique à celui de l'hôte, que chacun voit l'autre avec son pseudo et le voit bouger, que les blocs cassés sont partagés, que le radeau de l'hôte, agrandi, est visible à l'arrivée du client puis se déplace chez lui, que le client bâtit à bord là où il est invité et pas ailleurs, que les bases sont partagées (l'hôte invite le client, le client fonde la sienne et y rentre avec H), que la barre et l'artisanat passent par le serveur, que l'heure du monde arrive avec le monde puis recale l'horloge du client, qu'un joueur qui se reconnecte retrouve son inventaire, et que chacun voit l'autre creuser et le bloc qu'il tient (le Passeur). Il vérifie aussi que les deux voient les mêmes bêtes et que chacun reçoit son présent. Un second scénario, dans un monde *Voyage*, porte sur le corps : chute, évanouissement sans rien perdre, repas. Un autre commence par un arbre : l'hôte l'abat, l'invité voit l'encoche et la chute du même côté, puis la même grille, et la souche s'il revient plus tard. L'invité, dans l'eau, se hisse ensuite sur le radeau que l'hôte barre ; à la voile, il y marche et saute à 10 blocs/s, se déconnecte et se retrouve sur le pont. Trois autres montrent les grandes créatures à deux joueurs : le réveil et la ronde du dragon, une nuit du géant de mousse, puis la tortue-île, à deux sur son dos, vus au même endroit au même moment. Enfin, il fait se parler deux versions différentes du jeu (la seconde est une copie faite pour l'occasion), chacune étant l'hôte à son tour : l'invité doit lire « Version du jeu différente de celle de l'hôte », avec les deux numéros.

Mondes ouverts deux fois, jeu tué net ou gelé (plusieurs programmes, cinq à six minutes ; les mondes du joueur ne sont pas touchés) :

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot tools/run_verrou_test.sh
```

Il fait demander le même monde au même instant par deux programmes, tue ou gèle celui qui le tient, puis tue le jeu au milieu d'une copie, d'un retour à une copie, d'un renommage, d'un double, d'une mise à la corbeille, d'une récupération, d'un effacement et d'un changement d'options, à des instants tirés au hasard : après chaque coupure, le monde est l'ancien ou le nouveau, à l'octet, et se rouvre. À lancer sur chaque système si on touche aux sauvegardes.

**Deux joueurs sur la même machine** (pour essayer le multi seul) : lancer chaque copie avec un profil différent, sinon elles ont le même pseudo et le même jeton.

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path . -- --profil=deux
```

Captures d'écran automatiques (vue joueur, construction, autre joueur, radeau, à la barre, base, carte, sac, fabrication, crépuscule et nuit, vue aérienne, bord du monde, un biome par vue, arbres, charbon, marais de nuit, boue de près de jour, au crépuscule et de nuit ; le Passeur : marche, nage, barre, creuse, bloc en main, sa propre ombre au soir, trois joueurs) :

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path . -s tools/screenshot.gd -- --seed=123 --out=/tmp/captures
```

`--time=0.95` règle l'heure des captures de jour (en jours : 0 = minuit, 0,25 = lever, 0,5 = midi, 0,75 = coucher). `--only=1_sol_vue_joueur,1m_nuit` ne prend que ces captures (le monde est préparé de la même façon). `--qualite=…` et `--style=…` s'appliquent aussi aux captures.
Le script échoue (code 1) si la boue, le sol le plus sombre, passe sous le seuil du style (`WS.MIDPOLY_NIGHT_MIN_LUMINANCE` en mid-poly, `WS.NIGHT_MIN_LUMINANCE` en style blocs) au crépuscule ou de nuit : la nuit doit rester lisible.

Deux contrôles à part, pour les bêtes : `tools/animal_bench.gd` (temps de calcul du serveur, huit joueurs dispersés) et `tools/herd_sites_check.gd` (troupeaux sur 50 seeds). Ils se lancent comme les tests, avec `--headless --path . -s`, et sortent avec le code 0 si tout est dans les limites.

## Organisation

```
core/      constantes (WS), blocs, objets, recettes, barre, cycle jour/nuit,    partagé
           session, carnet, règles du monde, apparence, émotes, bêtes
           (espèces, décisions, instantanés), corps, glanage, outils
server/    serveur autoritaire, sauvegarde, radeaux, bases, heure, carnet,     serveur
           pierres de chemin, bêtes, glanage
client/    joueur, interface, carte, sac, carnet, caméras, ciel, lumières,      client
           style mid-poly (client/midpoly/), relief sans cubes
           (client/relief/), allures (client/allure/), avatar (client/avatar/),
           bêtes (client/animals/), jauges, Mon Passeur, roue des émotes,
           réglages
world/     forme du monde (seed), générateur voxel, blocs, pierres et           les deux
           troupeaux tirés de la seed
vehicles/  structures mobiles : blocs hors terrain, radeau         client (simulation dans server/)
scenes/    menu principal, partie
tests/     tests automatiques
tools/     scripts (jouer, tests, captures, coût des maillages, banc des bêtes)
content/   contenu du jeu en données (content/waystone/ : carnet.json, textes du
           carnet de route et pistes ; animals.json, bêtes ; items.json, objets)
docs/      cadrage, plans des jalons
```

## Points d'attention

- **Photos** : enregistrées dans le dossier `photos/` des données de Godot pour Waystone (`user://photos`, à côté de `saves/`), une image PNG datée par photo.
- **Exporter le jeu** : par `tools/fabriquer.sh` (voir « Les fabriquer »). Les fichiers `content/**/*.json` ne sont pas des ressources Godot : sans `include_filter`, le jeu tourne, mais le carnet de route n'a que des textes génériques et il n'y a ni bêtes ni objets. L'éditeur les fait aussi (Projet → Exporter), mais la version Mac n'y est pas signée comme il faut : voir `tools/fabriquer.sh`.

- **Déterminisme Mac / Linux** : en multi, le client recalcule le terrain à partir de la seed. Le bruit est en virgule flottante : un serveur Linux et un client Mac (ARM) pourraient différer d'un bloc à de rares endroits. L'hôte envoie une empreinte du relief (`WorldShape.fingerprint`, 2 304 colonnes réparties sur tout le monde) : si celle du client diffère, un message l'avertit. Pas encore vérifié sur un vrai couple Mac / PC. En cas d'écart, le secours prévu est l'envoi des chunks par le serveur (pas encore fait).
- **Mise à jour du relief** : changer `world/world_shape.gd` change tous les mondes existants. Incrémenter `WS.WORLDGEN_VERSION` (un avertissement s'affiche au chargement d'un ancien monde).
- **Mondes d'avant le jalon 6** : le relief a changé (biomes, arbres, charbon : générateur v2). Un ancien monde se charge, avec ses constructions, son inventaire et ses bases, mais le terrain change autour (un avertissement le dit). **Mieux vaut créer un nouveau monde** (autre nom) pour profiter des biomes ; l'ancien reste dans `user://saves/`. Un ancien `world.json` sans heure commence au matin.
