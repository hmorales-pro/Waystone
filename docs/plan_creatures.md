# Les grandes créatures : dragon des cimes, tortue-île, géant de mousse

État : silhouettes choisies (§11, question 3) ; volumes d'essai dans `tools/creatures/`, images par `tools/silhouettes.gd`. Dans le jeu : le socle, le dragon qui dort, s'éveille et vole, et la case « Grandes créatures » d'un monde (cochée d'avance pour un monde neuf, éteinte pour un monde qui existait). L'avancement de chaque étape est au §9.
Étape **sans numéro**, « Grandes créatures », comme l'étape « sauvegardes sûres » : les jalons 11 à 15 gardent leur numéro et leur contenu.

Repères dans ce texte :
- **[LU]** : vu dans le code ou un plan du dépôt, avec fichier:ligne ;
- **[CALCULÉ]** : sorti d'un petit calcul en Python sur le relief recopié (30 à 200 seeds), hors du dépôt ; l'essai 5 refait ces calculs avec le vrai code ;
- `copies/…` et `peint/…` : fichiers des chantiers de style et du filon, pas encore dans la branche du jeu le 23 décembre 2026 ;
- le reste est **proposé** ou **supposé** : à régler ou à prouver.
- « j » est l'unité de charge des plans du projet. Elle sert à comparer les étapes, pas à donner une durée.
- **Un jour de jeu dure 20 minutes de vraie vie**, dont 463 s de nuit ([LU] `core/constants.gd:413`, `docs/plan_jalon15.md` §4.9). « Une fois par jour » veut donc dire « une fois toutes les 20 minutes ».

---

## 1. Résumé

### Ce que vit le joueur

- **Le dragon des cimes.** Dans la montagne, un gros rocher couvert de mousse. On marche dessus, on veut le creuser : « Ce rocher est tiède. » Quand la pierre de chemin la plus proche se rallume, il se lève derrière la crête, vient se poser devant nous, la mousse glisse, il ouvre les yeux et nous regarde. Puis il fait un tour au-dessus de la vallée. Son ombre passe ensuite une fois sur chacun, puis au-dessus de l'île un après-midi sur deux. Qui vient le voir calmement trois jours différents peut faire une promenade sur son dos.
- **La tortue-île.** Au large, un îlot avec de l'herbe et un arbre, que la carte ne montre pas. Le carnet dit de quel côté chercher. On l'aborde en radeau. Il se met à avancer.
- **Le géant de mousse.** Certaines nuits, une lueur de lucioles se déplace dans la forêt, plus haut que les arbres. Si on ne bouge plus près de lui, il s'arrête, se penche, et descend jusqu'à nous ses mains pleines de lucioles.

Elles donnent un lieu, un moment, une page de carnet. **Jamais un objet**, jamais une obligation : le jeu se finit sans les voir.

### Les options à cocher

| Case | Au départ | Effet |
|---|---|---|
| **Grandes créatures** | cochée, dans tous les mondes | les trois existent, toutes paisibles |
| **Dragons farouches** | décochée, dans tous les mondes | le dragon défend sa montagne : on s'arrête, on fuit, on se cache, ou on s'évanouit |

Même farouche, il ne casse **jamais** une construction, et la tortue et le géant restent paisibles.

### L'ordre

1. Le style « l'aventure peinte », puis le jalon 11 (radeau, déplacement par le serveur, monture).
2. **Lot G, paisible** : 15,5 j. Livrable seul.
3. Les jalons 13 et 15, inchangés.
4. **Lot F, farouche** : 5 j, à la fin du jalon 15, dont il emprunte les coups, les retours et la confirmation « durcir ».

---

## 2. Ce qui a été lu et calculé

### Ce qui aide

| Fait | Où [LU] |
|---|---|
| Une règle absente d'un préréglage prend la valeur de *Balade* ; une clé nouvelle est donc douce partout sans migration | `core/world_rules.gd:81-90` |
| Il n'y a que deux préréglages aujourd'hui, *Balade* au départ | `core/constants.gd:589-596` |
| « Une pierre se rallume » et « la Pierre-Mère s'embrase » sont déjà des signaux du serveur | `server/waystone_keeper.gd:76-78`, émis `:766` et `:847` |
| Un passager est `raft_id` + position locale ; il n'est jamais bridé en vitesse | `server/server_player.gd:28-29`, `:268` |
| Les radeaux sauvegardés ont un id positif ; **les ids négatifs sont libres** | `server/vehicle_manager.gd:271` |
| Un pont mobile de radeau marche déjà, avec lissage et déplacement du passager | `vehicles/raft.gd:99`, `client/player.gd:698-713` |
| Retour chez soi et évanouissement partagent une seule fonction, sac intact | `server/game_server.gd:1147`, `:1361` |
| Un totem dont la zone toucherait une pierre est déjà refusé, à partir d'une liste de rectangles | `server/base_manager.gd:40`, `:57` |
| Le menu lit les règles d'un monde sans le charger | `server/world_save.gd:100` |
| On cherche dans un monde sans lire un voxel : relief pur + modifications | `world/world_shape.gd`, `world/chunk_edits.gd` |

### Ce qui gêne, et ce que le plan en fait

| Fait | Où [LU] | Conséquence |
|---|---|---|
| Une bête fait au plus 3 blocs, tient dans une seule boîte et n'est envoyée qu'à 112 blocs | `core/constants.gd:1096`, `:1280`, `server/animal_ground.gd:50` | les grandes créatures ne passent **pas** par `AnimalKeeper` |
| « Toutes les bêtes » compte toutes les espèces du registre ; un test exige des textes « pour les espèces du jeu, et elles seules » ; l'onglet Bêtes lit `Animals.species` pour chaque entrée | `core/journal.gd:380`, `tests/run_tests.gd:5953`, `client/journal_panel.gd:541-590` | registre à part **et** catégorie de carnet à part (§5.6) |
| Toute première découverte est annoncée à tous, sauf les clés privées | `server/journal_keeper.gd:154-160`, `core/journal.gd:80` | leurs pages sont personnelles |
| L'heure du client saute au-delà de 12 s d'écart, et peut reculer | `client/sky_controller.gd:52`, `core/constants.gd:510` | une horloge à part (§5.3) |
| La visée ne voit que le terrain et les bêtes | `client/block_interaction.gd:360-386` | sans rien faire, le clic traverserait le dragon et creuserait le sol sous lui : l'ajouter à la visée |
| L'appui sous un joueur à pied ne se cherche que dans les blocs | `server/game_server.gd:1292`, `core/body.gd:199` | debout sur le dragon, on serait « en l'air » : ajouter leur dos |
| La garde du mouvement du jalon 15 renvoie celui qui reste 2 s sans appui ; tout nouveau transport doit s'y déclarer | `docs/plan_jalon15.md` §4.12 | déclaration `exempt` |
| Un radeau n'est arrêté que par un autre radeau | `server/vehicle_manager.gd:70`, `:211` | ajouter le corps de la tortue, pour la marche et pour B |
| Le fichier du joueur garde sa position dans le monde, pas ce sur quoi il est | `server/server_player.gd:330` | champ `aboard` du jalon 11, étendu (§5.7) |
| Une position `raft_id ≠ 0` compte comme trajet en radeau | `server/game_server.gd:482` | dos du dragon = « air », comme la montgolfière (`docs/plan_jalon11.md` §4.6) |
| La pose refuse « un radeau est là », et un refus n'est expliqué que si son début est connu | `server/game_server.gd:1531`, `:672` | ajouter le corps des créatures aux deux |
| Dans le menu, les règles d'un monde existant sont grisées | `scenes/main.gd:144-151`, `:175` | il faut le panneau d'options (§4) |
| Les bêtes voient un joueur comme une position et une vitesse ; les émotes ne changent aucune règle | `core/animal_brain.gd:11-12`, `core/constants.gd:2137-2140` | on détecte l'immobilité, pas « assis » |
| L'instantané des bêtes n'aura plus de code d'activité libre après le jalon 15 | `docs/plan_jalon15.md` §4.11 | codes propres aux grandes créatures |

### Dans les copies de style (lues, non modifiées)

- Le sol montré peut s'écarter du sol en blocs : `shown_floor(x, z, y_max)`, `copies/integration/world/world.gd:117`. Tout ce qui pose un pied ou un corps, chez le client, passe par elle.
- **La caméra coupe à 600 blocs** ([LU] `client/player.tscn:21`). Elle ne va à 4 000 que si le nouveau relief existe (`copies/allure-peint/scenes/game.gd:795-802`). En styles « blocs » et mid-poly, rien ne se voit donc au-delà de 600.
- **Le soleil du style peint est un peu décalé le matin** (`copies/allure-peint/client/allure/peint/allure.gd:380-383`). À 9 h, une ombre visée d'après `DayCycle` tomberait à 13,7 blocs du joueur. De 12 h 30 au soir, l'écart est nul [CALCULÉ] : les rondes ont donc lieu **l'après-midi**, et rien n'est à changer dans le style.
- Outils réutilisables : `fuseau()` et `boule()` (`peint/betes.gd:135`, `:195`), `bloc()` (`peint/roches.gd:76`). La matière de roche se peint d'après la position **dans le monde** : sur un corps qui bouge, elle glisserait. Il faut une variante dans le repère du corps.
- **Le sel 18 est pris** par le filon (`copies/filon/core/constants.gd:849`), et les rochers à veine d'or y veulent dire « une pierre est par là » : le dragon endormi n'a donc **aucune veine d'or**.

### Ce qui a été calculé

| Question | Réponse [CALCULÉ] |
|---|---|
| Un nid : replat de montagne, 4 blocs de dénivelé au plus sous le corps, aucun tronc à 9 blocs, à plus de 150 blocs de l'arrivée, à 72-160 de la pierre la plus proche (balayage au pas de 8) | **199 seeds sur 200** ; la dernière en a un à 224 blocs de sa pierre |
| Nid vu depuis cette pierre, relief et feuillages comptés | possible dans 168 sur 200 |
| Un replat libre et en vue à 14-40 blocs de la pierre, pour s'y poser | 167 sur 200 |
| Distances médianes (de 10 % à 90 % des mondes) | nid-pierre 111 (80 à 146) ; nid-arrivée 409 (227 à 695) ; pierre-arrivée 364 (198 à 674). La pierre est en montagne une fois sur quatre |
| Autres replats pour déménager, à 112 blocs les uns des autres | 2 au moins dans 50 mondes sur 51 ; dans 51 sur 51 avec 5 blocs de dénivelé |
| À 6 blocs au-dessus du nid, la tête du dragon est cachée par le relief | dans 64 % des directions ; encore 26 % à 20 blocs |
| Boucle de la tortue en eau de 10 blocs, balayage au pas de 16 puis contrôle au pas de 4 | 50 sur 50, environ 10 km, d'un seul tenant |
| Mouillage, pris **sur** cette boucle | à 648-795 blocs de l'arrivée, à 24-84 blocs d'une terre |
| Terres en forêt ; en forêt ou à 30 blocs d'elle | 41 % ; 69 % |
| Un carré 2 × 2 sans tronc dans chaque cellule d'arbres ? | toujours, au coin (256 cas sur 256) |

Limites : les pierres « de secours » sont approchées, et l'**accès à pied** au nid n'a pas été vérifié. L'essai 5 refait le calcul avec le vrai code sur 200 seeds.

---

## 3. Règles du jeu

### 3.0 Communes

- **Une de chaque par monde.** Une rencontre rare reste un événement ; deux dragons seraient un décor.
- **Être calme** = rester 4 s à 12 blocs ou moins sans dépasser la vitesse calme des bêtes (6 blocs/s, [LU] `core/constants.gd:1193`).
- **Être immobile** = moins d'un bloc par seconde, sans creuser ni frapper. Le géant marche : on l'arrête en s'arrêtant.
- **Le calme d'un seul suffit.** Un ami qui court ne gâche pas ta rencontre. Courir remet ton compte de 4 s à zéro.
- **Frapper.** Tant qu'une créature est **couchée**, le clic gauche n'est jamais un coup : il donne le message (« Ce rocher est tiède ») et une oreille bouge. C'est le geste de la découverte, il ne peut pas être puni. **Debout**, un coup ne lui fait rien et ferme ta rencontre jusqu'au lendemain.
- **Se reposer contre elle vaut un feu de camp** en *Voyage* (règle existante, [LU] `core/constants.gd:1406-1407`).
- **Une page de carnet par créature, trois faits au plus**, sans total ni pourcentage, et jamais annoncée aux autres.
- **Les bases gagnent toujours.** Aucune ne pose un pied ou un corps dans une zone de base, une zone de pierre ou sur une construction. Survoler est permis.
- **Elles ne changent jamais un bloc.**

### 3.1 Le dragon des cimes

| Moment | Règle |
|---|---|
| **Son nid** | un replat de montagne libre (§2), tiré de la seed et des pierres **réellement posées** dans ce monde. Ordre de choix : en vue de sa pierre d'abord, puis la pierre la plus proche de l'arrivée, puis le plus plat. |
| **Sa pierre** | la pierre de chemin **la plus proche du nid**, quelle que soit sa contrée. Celui qui a trouvé le rocher tiède et rallume la pierre d'à côté a donc toujours raison. |
| **Endormi** | rocher moussu qui se soulève toutes les 9 s, les anneaux du corps posés chacun à la hauteur du sol. On marche dessus. Poser ou creuser dans son corps, ou jusqu'à 3 blocs dessous, est refusé : « Ce rocher est tiède. » À moins de 48 blocs de sa pierre encore éteinte, l'aide dit une fois : « Quelque chose respire, tout près d'ici. » On peut donc attendre ses amis avant l'offrande. |
| **Le jour** | il dort dans son nid. Certains après-midi, il fait une ronde. |
| **Le soir** | il se pose près d'une pierre rallumée, celle qui est la plus proche d'un joueur, si un replat libre existe à 14-40 blocs ; sinon il reste au nid. On le retrouve ainsi sans regrimper. |
| **Confiance** | trois rencontres calmes, trois jours de jeu différents (une heure de vraie vie au moins). Jamais perdue, sans nourriture ni objet : c'est du temps, pas un prix. |

**Le réveil se joue devant le joueur.** Une seule condition : *sa pierre est allumée, il fait jour (6 h 30 à 17 h 30), un joueur est à 48 blocs ou moins d'elle.* Elle couvre l'offrande de jour, l'offrande de nuit et le monde existant.

| Temps | Ce qui se passe |
|---|---|
| 0 à 10 s | rien : la carte du fragment est à l'écran (9 s, [LU] `core/constants.gd:896-898`) |
| 10 s | « Quelque chose remue, tout près d'ici. » Il s'élève au-dessus de la crête, encore endormi, la mousse tombe en flocons |
| 18 s | il vient vers la pierre (160 blocs au plus : 13 s) |
| 31 s | il se pose en vue, à 14-40 blocs ; sans place libre, il plane à 12 blocs devant la pierre. La mousse glisse, **il ouvre les yeux** et regarde chacun, 12 s |
| 43 s | un tour de 25 s au-dessus de la vallée, puis il rentre |

La caméra reste libre : c'est un moment qu'on regarde, pas une scène imposée. Le modèle détaillé reste affiché tout du long, quelle que soit la distance. Offrande de nuit : « Quelque chose remue dans son sommeil. Reviens au jour. » Qui attend l'aube sur place le voit se réveiller ; sinon ce sera à la prochaine visite.

**L'ombre.** Une ronde l'après-midi, entre 12 h 30 et 15 h 30, 150 s au plus, à 12 blocs/s et 60 blocs au-dessus du sol.
- **Une première fois pour chacun**, garantie : après le réveil, la route passe d'abord par les joueurs qui n'ont pas encore eu l'ombre sur eux, chaque après-midi tant qu'il en reste. Huit joueurs dispersés sont servis en 3 rondes le plus souvent, 5 au pire [CALCULÉ]. À l'abri ce jour-là : on réessaie, trois fois au plus.
- **Ensuite, un après-midi sur deux** (toutes les 40 minutes de vraie vie), sur une route qui suit les crêtes et les rives, **pas les joueurs**. On lève les yeux quand on a la chance d'être dessous.
- L'ombre tombe à 30 blocs du corps à 12 h 30 et à 92 à 15 h 30 [CALCULÉ]. Le décalage se calcule pour chaque joueur **à l'heure où le dragon passe**, pas à l'heure du départ : 10 s d'erreur font 4 à 10 blocs.

**La promenade.** Là où il est posé, de jour, E. On ne l'appelle pas.
- Celui qui a la confiance s'assied devant ; il **montre une direction** en regardant et le dragon y va. Pas de gaz, pas de plongée : c'est un ami qu'on guide, pas un véhicule. Trois amis peuvent monter derrière lui, même sans confiance ; il attend 10 s, ailes basses.
- **2 minutes à 12 blocs/s, et il ramène où l'on est monté.** Il fait demi-tour de lui-même quand il le faut : on s'éloigne de 630 blocs au plus. C'est une boucle, pas un voyage : la montgolfière, la monture et le radeau gardent leur raison d'être.
- **Une promenade par jour de jeu et par personne**, passager compris. Avec l'attente, le vol et 30 s de repos, une promenade prend 160 s : 3 par jour de jeu s'il fait sa ronde, 4 sinon, à quatre personnes chacune [CALCULÉ]. Huit amis dont deux ont sa confiance volent donc tous en 5 à 6 minutes. Sinon il le dit : « Il se repose. Reviens demain. »
- On ne descend que posé ; H marche à tout moment. Si le meneur se déconnecte, il ramène les autres. Plafond : 45 blocs au-dessus du sol, comme la montgolfière du jalon 11, à cause du bord du terrain chargé.
- **Le carnet et la carte notent comme d'habitude**, avec le moyen « air ». Le vol libre note déjà ce qu'il survole ([LU] `server/waystone_keeper.gd:638`) et la montgolfière le fera : une exception muette passerait pour une panne.

**Cas à prévoir :**

| Cas | Choix |
|---|---|
| Sa pierre est déjà allumée (monde existant) | même condition : il se réveille à la prochaine visite de jour |
| Personne ne revient de jour pendant trois jours, ou la Pierre-Mère s'embrase avant lui | il se réveille seul, sans la scène ; chacun a quand même sa première ombre |
| Les pierres de chemin sont coupées dans ce monde | nid sur le replat libre le plus proche de l'arrivée ; il se réveille quand un joueur vient à 48 blocs du nid, de jour |
| Tout le monde s'en va avant qu'il ait ouvert les yeux | il rentre et se rendort ; la scène entière recommence à la prochaine visite de jour. Rien n'est noté |
| On a bâti à son nid (règle éteinte un temps, ou lui couché ailleurs) | il ne se couche jamais dans ce qu'on a posé, et n'y touche pas : il s'en trouve un autre. Ce qu'on a bâti tout contre lui ne le gêne pas |
| On bâtit là où il va se coucher | refusé tant qu'il est en l'air : « le dragon va se coucher là » |
| On quitte la partie dans son nid vide, et on la rouvre : il y dort | on se retrouve debout à côté de lui. Quittée sur son dos, on y est encore |
| Quelqu'un est debout sur lui quand il doit bouger | il s'étire 5 s, puis le pose doucement au sol, sans chute comptée |
| Un totem dont la zone toucherait le nid | refusé, comme près d'une pierre : « trop près d'un rocher qui respire ». Seulement là. |
| Une base à moins de 48 blocs du nid | permise. S'il dort encore, il reste. Éveillé, il **déménage en volant**, pendant une ronde : c'est beau à voir, rien à cacher |
| Plus aucun replat libre | dénivelé 5, puis il dort au large, posé sur la mer, là où il y a 10 blocs d'eau |

### 3.2 La tortue-île

| Moment | Règle |
|---|---|
| **La trouver** | dès que le large est au carnet, ou qu'on a pris la barre une fois, sa page au crayon dit : « On raconte qu'un îlot manque sur la carte, vers le nord-est. » La direction est la vraie. La carte montre de l'eau à cet endroit : elle est peinte d'après la seed seule ([LU] `client/map_view.gd:139`). |
| **Endormie** | un îlot, la tête rentrée, en eau de 10 blocs, d'abord à son mouillage (648 à 795 blocs de l'arrivée, souvent visible d'une rive). |
| **L'abord** | on pose le pied, l'eau frémit, une tête sort, elle se met en route. |
| **En route** | elle suit sa boucle autour de l'île à **1 bloc/s**, tant que quelqu'un est sur son dos ou à 160 blocs. **Quand plus personne n'est là, elle s'arrête et redevient un îlot endormi.** Elle ne court pas sans témoin, et chacun a son propre premier abord. |
| **La retrouver** | la page dit de quel côté de l'île elle s'est arrêtée : « Elle dort à l'ouest de l'île. » Quand un joueur qu'elle connaît approche à 48 blocs, elle lève la tête. |
| **Quand on approche** | à 24 blocs d'un radeau, elle ralentit et s'arrête, 2 min au plus par approche. Elle tend une nageoire : c'est le quai. |
| **Sur son dos** | on marche, on saute, on s'assied, on se laisse porter. On n'y bâtit **pas** : « Son dos n'est pas un sol. » Un bloc posé sur un corps mobile demanderait le système de radeau entier. |
| **Quitter** | on saute à l'eau, ou on remonte sur le radeau. Il reste où on l'a laissé ; B l'appelle, à côté d'elle, jamais sur elle. |

**Sa famille.** C'est une mère et ses trois petits, des îlots de 7, 5 et 4 blocs de long. Ils ne sont que du décor de la mère :
- ils la suivent en file, ou se serrent contre elle quand elle s'arrête ; leur place se déduit de la sienne (`GreatRoute`), jamais envoyée ni sauvegardée ;
- ils ne portent personne : ni appui, ni collision, ni quai, ni visée. Seule la mère a un corps dans `GreatShape`. Un joueur ou un radeau qui arrive sur l'un d'eux le fait s'écarter à l'image ;
- ils n'ont ni règle, ni page, ni nom, ni compte : on ne les nourrit pas, on ne peut pas les perdre. « Une de chaque par monde » reste vrai : la créature, c'est la famille.
- Endormis, ils forment un petit archipel : c'est ce qui la fait reconnaître de loin.

Elle ne plonge jamais. **Un radeau ne la traverse pas** : il s'arrête contre elle, et peut toujours s'éloigner. Un radeau vide en travers de sa route est écarté doucement, jamais renversé. Une jetée ou une base sur sa route : elle la contourne à 24 blocs ; si le passage est fermé, elle fait demi-tour. Une déconnexion sur son dos : on revient sur son dos, où qu'elle soit.

### 3.3 Le géant de mousse

| Moment | Règle |
|---|---|
| **Quand** | **une nuit sur trois** (une fois par heure de vraie vie), tirée de la seed et du numéro de la nuit, si un joueur est en forêt ou à 30 blocs d'elle. **La première nuit que chacun passe en forêt lui est garantie.** Sinon il n'y a pas de géant cette nuit-là, et il ne coûte rien. |
| **D'où il part** | d'un carré libre à 100-140 blocs d'un de ces joueurs, hors de sa vue, celui qui ne l'a jamais vu d'abord. Sa route passe à 30-60 blocs de lui : il y est en une à deux minutes. |
| **Où il va ensuite** | vers le centre de la zone floue de la carte la plus proche en forêt (cercle de 64 blocs, [LU] `core/constants.gd:856`), sinon vers une pierre de forêt rallumée. Le suivre aide donc à chercher, sans jamais montrer la pierre. |
| **Sa marche** | un pas de 6 blocs toutes les 6 s, soit **1 bloc/s** : 460 blocs dans une nuit. On le rattrape en marchant. |
| **On s'arrête près de lui** | immobile 4 s devant lui, à 12 blocs (1 s s'il allait nous passer : il repose son pied d'où il vient) : il s'arrête, se penche et descend ses mains jointes à hauteur d'homme. Les lucioles sortent et tournent autour de chacun, 2 min. Puis il reprend sa route. S'asseoir marche, puisque s'asseoir c'est ne plus bouger. |
| **À l'aube** | il s'assied, la mousse le recouvre : une butte. Elle reste tant que quelqu'un est à 200 blocs ou moins, la plus grande distance d'où on puisse la voir ; tout le monde parti, partie fermée comprise, il s'en va. |

Ses pieds se posent seulement sur les carrés libres au coin des cellules d'arbres, donc **jamais dans un tronc**, et ses hanches sont à 9 blocs, au-dessus des arbres (7 au plus, [LU] `world/features.gd`). Les feuillages qu'il traverse s'écartent à l'image. Il contourne ce qui monte de plus de 4 blocs, toute modification du terrain, toute base et toute zone de pierre. On lui ferme le passage juste devant lui : il finit son pas, attend debout le temps de chercher, et repart par ailleurs. S'il n'y a plus de passage, il s'arrête là et s'assied.

Il n'a **aucune collision**. Si quelqu'un est à 2 blocs du prochain pas, il garde le pied en l'air et attend qu'il s'écarte (30 s au plus ; 4 s si cette personne ne bouge pas, et il se penche d'abord vers elle s'il ne l'a pas encore fait). On ne ramasse pas les lucioles.

### 3.4 Seul et à plusieurs

- Le réveil, l'abord et la marche sont **les mêmes pour tous** au même instant ; la rencontre, la page, la confiance et la première ombre sont à chacun.
- Un joueur arrivé plus tard n'a pas le réveil du dragon : on ne rejoue pas un moment partagé. Il a sa page dès qu'il le voit éveillé, ou que son ombre lui passe dessus, son premier passage d'ombre et ses rencontres, l'îlot endormi, et sa première nuit avec le géant.

---

## 4. Options du monde

### 4.1 Clés

| Clé | *Balade* | *Voyage* | *Aventure* (15) | *Sans retour* (15) | Accesseur |
|---|---|---|---|---|---|
| `waystone:great_beasts` | vrai | vrai | vrai | vrai | `great_beasts_enabled()` |
| `waystone:fierce_dragons` | faux | faux | **faux** | **faux** | `fierce_dragons()` |

- `fierce_dragons()` exige `great_beasts_enabled()`. Il n'exige **pas** de corps : voir §7.
- « Farouches » est fausse même dans les préréglages durs : l'utilisateur a demandé une option à cocher, pas un effet caché d'une carte.
- Une valeur mal typée vaut faux pour `fierce_dragons`, vrai pour `great_beasts` : le plus doux des deux côtés.
- La seconde n'est écrite dans le code qu'avec le lot F : le projet interdit un réglage sans effet ([LU] `core/constants.gd:573`, `:587`).

### 4.2 Mondes existants

- **Changé en G2** : un monde existant ne change jamais de lui-même. La clé absente vaut « faux » ; la case s'y propose, éteinte, sur sa fiche ; un monde neuf l'écrit cochée (`WorldRules.NEW_WORLD`). Ce qui suit est la première idée.
- Rien à migrer : la clé absente vaut « vrai » pour les créatures et « faux » pour farouches ([LU] `core/world_rules.gd:81-90`). Un monde existant gagne donc trois créatures **paisibles**, et rien de dur.
- À la première ouverture, une carte : « De très grandes bêtes, rares et paisibles, vivent quelque part sur l'île. » L'hôte seul lit en plus : « Tu peux les retirer dans Options du monde. »
- Cocher « Dragons farouches » dans un monde existant demande la confirmation « durcir » du jalon 15.
- Décocher « Grandes créatures » : elles disparaissent, leur état est gardé tel quel et revient si on recoche.

### 4.3 L'écran

Nouveau monde, sous les cartes, une ligne **Options** repliée. La première case ne nomme aucune créature ; le mot « dragon » ne se lit que dans la seconde, pour l'hôte qui déplie la ligne :

```
 Options  v
   [x] Grandes créatures
       De très grandes bêtes, rares et paisibles, à découvrir.
       [ ] Dragons farouches                         (lot F)
           Un dragon éveillé défend sa montagne. Il ne casse jamais rien.
           Il dort encore : il gardera sa montagne une fois réveillé.
   [ ] Voyager entre les pierres rallumées           (jalon 11)
```

La dernière ligne sous « Dragons farouches » dit ce qui va se passer **dans ce monde**, d'après son `great_beasts.json`, lu comme les règles le sont déjà :

| État | Texte |
|---|---|
| monde neuf, ou dragon endormi | « Il dort encore : il gardera sa montagne une fois réveillé. » |
| dragon éveillé | « Il gardera sa montagne dès demain. Même ses amis devront regagner sa confiance. » |
| une base est trop près du nid | « Il s'éloignera d'abord de vos maisons. » |

Monde existant : un bouton **Options du monde…** ouvre le même panneau. La seconde case est grisée si la première est décochée. Changer de carte remet les options de la carte. Le résumé des règles ajoute « sans grandes créatures » ou « dragons farouches » quand ce n'est pas la valeur de départ, et rien sinon.

### 4.4 Ce qui est avancé depuis le jalon 15

| Pièce | Où elle est prévue [LU] | Où elle arrive |
|---|---|---|
| page `client/menu/world_options.gd`, `WorldRules.OPTIONS` et `option_refusal`, `WorldShelf.set_options` (monde fermé) ; à la création, `Session.start_*(…, options)`, `GameServer.start(…, options)` | premier de 11 (b2) ou 15 (étape 1) : `docs/ordonnancement.md` §3.4 | **jalon 11, b2** : inchangé |
| ligne « Options » repliée sous les cartes, à la création | `docs/plan_jalon15.md` §4.3 | **avancée au lot G** (étape G2) |
| bouton « Options du monde… » pour un monde existant | `docs/plan_jalon15.md` §4.3 | **avancé au lot G** (étape G2), sans confirmation : rien n'y durcit encore |
| `DayCycle.night_number` (une nuit = d'une aube à l'autre) | `docs/plan_jalon15.md` §4.9, étape 6 | **avancé au lot G** (étape G5), même définition |
| `is_harsher`, confirmation « durcir », Chasse, Rencontres, quatre cartes | `docs/plan_jalon15.md` §4.2-4.3 | **restent au jalon 15** |

Si b2 a été sacrifié au jalon 11 (il est quatrième dans son ordre de sacrifice, [LU] `docs/plan_jalon11.md:1140`), l'étape G2 crée le panneau et le chemin : +0,75 j. Le jalon 15 perd autant : c'est un déplacement, pas un ajout.

---

## 5. Architecture, réseau, sauvegarde

### 5.1 L'idée : un itinéraire, pas un flux

Le serveur décide d'un **itinéraire** (des points, une heure de départ, une vitesse, une durée d'arrêt à certains points) et l'envoie une fois. Chaque machine calcule la même position à la même seconde, par la même fonction pure. Un itinéraire de 12 points fait environ 110 octets [CALCULÉ], là où un flux de positions en enverrait des milliers **par seconde** pour toute la visite.

C'est aussi pourquoi elles ne sont pas des bêtes : `AnimalKeeper` simule pas à pas, à 112 blocs au plus, des corps de 3 blocs.

### 5.2 Fichiers

| Fichier | Rôle |
|---|---|
| `content/waystone/great_beasts.json` | les trois créatures : taille, vitesse, distances, textes. Noms seulement ici, donc faciles à changer |
| `core/great_beasts.gd` | registre lu une fois puis figé ; créature inconnue gardée telle quelle |
| `core/great_route.gd` | pur : position, cap et allure à une seconde donnée ; pas du géant ; virage du dragon |
| `core/great_shape.gd` | pur : **hauteur du corps** sous un point, selon la pose. Une seule fonction pour marcher dessus, viser, poser, creuser et arrêter un radeau |
| `world/great_sites.gd` | pur : nids, mouillage, boucle de la tortue, perchoirs, carrés libres |
| `server/great_keeper.gd` | décide, vérifie le monde, sauvegarde, valide les demandes |
| `client/great/` | une vue par créature, maillages, matière, ombre peinte |
| `tools/great_sites_check.gd`, `tools/great_bench.gd` | contrôle sur beaucoup de seeds ; coût du serveur |

*La seed propose, le serveur décide une fois, la sauvegarde fait foi* : même règle que les pierres de chemin.

### 5.3 L'horloge des grandes créatures

`great_clock` : des secondes, avancées par le serveur seul, sauvegardées, **indépendantes de l'heure du monde** : celle-ci peut être changée d'un coup et le client la rattrape en sautant (§2). Elle part avec chaque message, et toutes les 5 s. Chez le client elle ne recule jamais : elle va entre 0,9 et 1,1 fois sa vitesse pour se recaler ; au-delà de 5 s d'écart, elle saute, créature masquée une image.

### 5.4 Être dessus, viser, se heurter

`GreatShape` répond partout à la même question : « à quelle hauteur est le corps, ici, maintenant ? »

| Endroit du code | Ce qui s'ajoute |
|---|---|
| `BlockInteraction._update_target` (client) | les créatures dans la visée, comme `_beast_along` pour les bêtes : le clic ne part pas, le message s'affiche |
| `GameServer.handle_break`, `handle_place` | refus dans le corps et jusqu'à 3 blocs dessous, tant qu'il est posé là ; début du refus connu de `_EXPLAINED_PREFIXES` |
| `GameServer._support_at` | leur dos est un appui, même avec `raft_id` 0 (debout sur le dragon, saut sur la tortue) |
| garde du mouvement (jalon 15, §4.12) | `exempt` pour qui est sur une créature ou à moins de 2 blocs d'elle |
| `VehicleManager._move_blocked`, choix de place de B | le corps de la tortue arrête un radeau ; s'éloigner reste possible |

### 5.5 Réseau

| Message | Sens | Contenu |
|---|---|---|
| `receive_great` (nouveau, fiable) | serveur → tous | clé, activité, itinéraire, `great_clock`, passagers |
| `request_great` (nouveau, fiable) | client → serveur | `"greet"`, `"mount"`, `"point"` (un cap, une fois par seconde au plus), `"leave"` |
| `world_info["great"]` | à l'entrée | les trois états, même dictionnaire |
| `raft_id` **négatif** dans la position d'un joueur | les deux | assis sur le dragon (−1), à bord de la tortue (−2) |

- Un cap est la seule chose que le meneur envoie. Le serveur calcule le virage, le relief, le plafond, les bases et le retour. Un client modifié ne peut donc ni foncer ni traverser.
- `raft_position_valid` et `report_position` passent les ids négatifs à `GreatKeeper`. « À bord » va jusqu'à 1,6 bloc au-dessus du dos (un saut), comme sur un radeau du jalon 11 (`docs/plan_jalon11.md` §4.1 g).
- Activités : liste propre, `GreatRoute.Activity`, jamais réordonnée ; une valeur inconnue s'affiche « au repos ».
- Protocole : **+1** en G1 (messages et catégorie du carnet), **+1** en G6 (ids négatifs), **+1** au lot F. Le numéro s'écrit dans le commit de fusion (`docs/ordonnancement.md` §6). Rien ne s'ajoute à `Game/Welcome`.
- Jalon 13 : une ligne `RPC_LIMITS` pour `request_great`.

### 5.6 Carnet

Une **catégorie nouvelle**, `grandes`, à la fin de `Journal.CATEGORIES`, avec ses propres faits (approchée calmement, première ombre ou premier abord, promenade) et son onglet « Grandes créatures », avant « Voyages ». Elle naît en G1 et se remplit dès G3. L'onglet n'apparaît qu'avec une première page ou un premier indice. Toute la catégorie est personnelle, comme `Journal.PRIVATE_KEYS`. Une version plus ancienne garde une catégorie inconnue sans la comprendre ([LU] `core/journal.gd:30-39`). La catégorie `betes`, son onglet et « toutes les bêtes » ne changent pas.

### 5.7 Sauvegarde

`great_beasts.json`, dans le dossier du monde :

```
{ "format": 1, "clock": 5231.4,
  "beasts": {
    "waystone:peak_dragon":   {"nest": [x,y,z], "stone": "…", "lit_day": 11, "awake_day": 12},
    "waystone:island_turtle": {"mooring": [x,z], "met": true, "along": 3120.5, "way": 1},
    "waystone:moss_giant":    {} } }
```

- Écrit au changement d'état (réveil, abord, arrêt de la tortue, déménagement) et avec la sauvegarde ordinaire ; `.tmp` puis renommage ; illisible : `.corrompu`, **aucune** grande créature dans cette partie, rien réécrit.
- La position ne s'écrit pas : elle se recalcule. Un dragon en vol à l'arrêt du serveur est à son nid à la reprise ; un réveil interrompu recommence.
- Champs et créatures inconnus gardés tels quels. Absent dans un monde existant : créé à la première ouverture, comme les pierres du jalon 9.

Fichier du joueur, clés ajoutées à `KNOWN_KEYS` ([LU] `server/server_player.gd:103`) :

| Clé | Contenu |
|---|---|
| `great` | par créature : jours de rencontre paisible, jours de rencontre farouche, jour de la dernière promenade, première ombre et essais |
| `aboard` (jalon 11, étendue) | tortue : `{"kind": "waystone:island_turtle", "local": [x,y,z]}` ; dragon : `{"kind": "waystone:peak_dragon", "from": [x,y,z]}`, **l'endroit où l'on est monté** |

`aboard` s'écrit pour chaque passager **dès la montée**, tout de suite, et gagne sur la position au retour. Sans lui, un arrêt brutal en plein vol rendrait chacun à 45 blocs de haut, et en *Voyage* ce serait une chute.

### 5.8 À réserver

| Chose | Valeur |
|---|---|
| Sel | `GREAT_SALT` = **19**. Le 18 est pris par le filon (branche `chantier-filon`) ; le test « tous différents » garde les deux |
| Ids de blocs | **aucun** : elles ne sont jamais des blocs |
| `WORLDGEN_VERSION` | inchangée |
| Clés | `waystone:peak_dragon`, `waystone:island_turtle`, `waystone:moss_giant` ; règles `waystone:great_beasts`, `waystone:fierce_dragons` ; catégorie de carnet `grandes` |
| Constantes | préfixe `GREAT_` dans `core/constants.gd` |

### 5.9 Coût pour le serveur

| Recherche, **une fois par monde** | Pas | Colonnes lues (médiane, pire) | Temps, à 4,75 µs par colonne [CALCULÉ] |
|---|---|---|---|
| Nids, à 72-160 blocs des pierres | 8 | 35 000, 47 000 | 164 ms, 222 ms |
| Mouillage et boucle | 16, puis contrôle au pas de 4 | 30 000, 31 000 | 143 ms, 148 ms |

- Total : 0,37 s au pire, étalé par tranches de 4 ms par image, soit 1,5 s environ. C'est avec ces pas-là que les mondes servis du §2 ont été comptés. Le repli à 240 blocs ne sert qu'aux mondes sans nid.
- En jeu : évaluer trois itinéraires est négligeable. Cible : 0,05 ms par image en moyenne ; les recherches de chemin (géant, perchoir, ronde) sont étalées, 40 colonnes par image au plus.

---

## 6. Allure et budgets

### 6.1 Chacune se cache dans une image connue

| | Dragon | Tortue | Géant |
|---|---|---|---|
| **Silhouette choisie** | A, « l'éperon ailé » : quatre pattes, long cou, ailes en toit de lauzes | C, « la famille d'îlots » : une mère basse comme un galet, trois petits en file | A, « le voûté » : jambes en échasses, petit torse penché, longs bras |
| **Se cache dans** | un éperon de roche moussue, enroulé en spirale comme celle des pierres | un îlot, et trois petits à côté | les lucioles de la nuit |
| **Taille** | 26 blocs de long, 26 d'envergure, 4 au garrot ; enroulé : 13 de large, 3 de haut | la mère : 16 × 12, 2 à 3 blocs hors de l'eau ; les petits : 0,44, 0,34 et 0,26 fois sa taille | 12 de haut, voûté, hanches à 9 |
| **Matière** | lauzes de pierre et mousse fleurie, dessous des ailes couleur miel | dos de galet, grandes écailles rondes et herbe rase, un arbuste penché sur chacune | mousse et écorce, jamais de pierre |
| **Tête** | museau rond, deux lauzes en guise d'oreilles, œil sombre cerclé d'or | ronde, paupières lourdes | presque pas : deux creux d'ombre dans la mousse |
| **Accueille** | pose une aile au sol, comme une passerelle | tend une nageoire en quai | ouvre ses mains pleines de lucioles |
| **Jamais** | crocs, cornes, griffes sorties ou traces de griffes, feu | piquants, bec crochu | bois, transparence, plantes qui poussent sous ses pas |

- Chaque état se lit à la **silhouette** (repos, avance, regarde, accueille), jamais à la couleur seule.
- Le dragon endormi n'a pas de veine d'or, pour ne pas mentir au joueur qui lit le filon. Éveillé, une seule veine luit à son poitrail.
- Souffle, cou, queue, battements d'ailes et inclinaison sont déduits chez le client, jamais envoyés.
- Ressemblances à écarter à la relecture des images : dragon noir apprivoisé à tête ronde ; tortue géante à forêt sur le dos ; esprit de la forêt pâle et cornu ; géant qui offre une fleur. Nos parades : lauzes et mousse, famille d'îlots, géant sombre et opaque aux mains pleines de lumière ; pour la tortue, un galet presque nu avec un seul arbuste, jamais une forêt.

### 6.2 Budgets (à tenir, pas encore mesurés)

Une vue du style peint en qualité moyenne fait aujourd'hui 249 000 à 320 000 triangles et 199 à 346 dessins (relevé du chantier de style, 23 décembre 2026). Règle : **en qualité moyenne, une grande créature ne coûte jamais plus de 2,5 % des triangles d'une vue, et une seule est détaillée à la fois.**

| | Basse | Moyenne (Mac M1) | Haute |
|---|---|---|---|
| Dragon de près | 3 500 triangles, 14 dessins | 6 000, 20 | 9 000, 20 |
| Tortue de près | 2 200, 6 | 3 500, 7 | 5 000, 7 |
| Géant de près | 2 500, 10 | 4 000, 12 | 6 000, 12 |
| Mi-distance (chacune) | 900, 4 | 1 200, 8 | 1 800, 8 |
| Silhouette au loin | 160, 1 | 160, 3 | 160, 3 |
| Passage au modèle moyen (`great_lod_distance`) | 32 blocs | 48 | 64 |
| Dragon visible jusqu'à (`great_distance`) | 600 | 1 000 | 1 200 |
| Tortue, géant visibles jusqu'à | 300, 128 | 600, 160 | 800, 200 |
| Ombre du dragon en vol | tache peinte | vraie ombre, silhouette de 160 triangles | vraie ombre |
| Lucioles du géant | 24 | 60 | 120 |

- **La tortue garde ses budgets, famille comprise** : en moyenne, 2 600 triangles pour la mère et 300 par petit ; en basse, 1 600 et 200 ; en haute, 3 800 et 400. Le volume d'essai en fait 3 558, trop de 58, avec des petits bien trop fins pour leur taille : les alléger suffit, sans que cela se voie. Un seul maillage par créature et par distance ; les petits comptent dans les mêmes dessins.
- **La portée réelle est la plus petite des deux** : `great_distance` et la portée de la caméra du style en cours, donc 600 blocs en styles « blocs » et mid-poly.
- Pourquoi 1 000 à 1 200 : 26 blocs d'envergure font 28 pixels à 600 blocs, 17 à 1 000, 14 à 1 200, sur 1080 lignes, avec le champ de vision du jeu (80°, [LU] `client/player.tscn:19`). Dans la brume peinte, il reste 21 % de contraste à 1 000 blocs et 4 % à 1 500 : plus loin ne servirait à rien [CALCULÉ].
- La **tache peinte** est aussi le repli de toutes les qualités si la vraie ombre ne porte pas assez loin (96 blocs en moyenne, [LU] `core/constants.gd:1613-1651`).
- Les nouvelles clés vont dans `WS.QUALITY_PRESETS`, dans les trois réglages, ordonnées en coût et testées.
- Sons : aucun n'est nécessaire. Fait : le pas du géant (`waystone:giant.…`, §9). Restent trois sons, à déclarer dans `content/waystone/sons.json` : souffle du dragon, son grondement, eau contre la coque.
- Style « blocs » (moteur Compatibility) : 40 boîtes par créature, mêmes règles.

---

## 7. Version farouche (lot F)

### 7.1 Le principe

**Une seule règle, vraie à tout moment : seul celui qui insiste est en danger. S'arrêter ou s'en aller suffit toujours, même quand il est déjà en l'air.** Le farouche est une épreuve de sang-froid, pas un combat : on ne peut ni le blesser ni le vaincre.

*Insister* = dans la dernière seconde, s'être rapproché du nid d'un bloc, avoir creusé ou frappé. S'arrêter, reculer, courir pour partir, marcher de côté, poser un bloc ou manger n'est **jamais** insister.

Territoire : 64 blocs autour du nid, et de lui seul. Perché le soir, en ronde ou au large, il n'est farouche avec personne. Toute pierre est à plus de 72 blocs du nid, donc **toujours dehors**. Avant d'entrer, entre 70 et 96 blocs, des signes **présents et visibles** : l'herbe couchée en rond, des petits tas de lauzes tombées de son dos.

### 7.2 La séquence, pour chaque joueur

| Temps | Ce qu'il fait | Ce qu'on peut faire |
|---|---|---|
| 0 s | tourne la tête. À l'écran : « Le dragon t'a vu, au nord. » | reculer |
| 2 à 9 s | se dresse, ailes en tente, gronde. « Arrête-toi ou recule. » | s'arrêter **4 s** devant lui : il se calme, et cela compte comme une rencontre |
| 9 s | décolle, **seulement si l'on insiste encore**. Sinon il reste dressé et regarde | s'arrêter, partir, s'abriter |
| 2 s après | l'herbe s'aplatit **là où on va** : bande de 20 × 5 blocs | cesser, ou un écart de 3 blocs |
| 2,5 s après | souffle : **vent et gravier, jamais de feu**, seulement si l'on insiste **encore à ce moment**. Sinon il passe au-dessus sans souffler | |
| puis | au mieux un souffle toutes les 8 s, tant qu'on insiste | |
| 4 s sans insister | il se repose à son nid | |

**Le compte ne part que si on peut le voir.** En montagne, le relief cache sa tête dressée dans 64 % des directions [CALCULÉ]. Quand le joueur entre sans le voir, le dragon vient d'abord planer **en vue**, à 24 blocs au moins de lui, et le 0 s part de là. Le mot à l'écran donne toujours la direction, et le grondement est doublé d'un son si le jalon 12 est fait.

Vérifié par le calcul, sur sol plat [CALCULÉ] :

| Conduite | Résultat |
|---|---|
| s'arrêter, faire demi-tour en courant ou cesser de creuser, à n'importe quel instant (2 578 cas) | une seconde plus tard, plus jamais ni envol, ni annonce, ni souffle |
| repartir en courant pendant le grondement | aucun envol |
| marcher tout droit à travers le territoire | un souffle, 3 crans |
| le traverser en courant sans s'arrêter | rien : on est déjà en train de partir |
| creuser sans s'arrêter | forces à zéro 37,5 s après avoir été vu |
| creuser en faisant un écart de côté à chaque annonce (0,7 s de réaction) | jamais touché |

La pente et les arbres ne sont pas dans ce calcul.

**Se cacher** : sous un toit ou dans un trou, il ne nous voit plus et oublie en 6 s. On peut donc creuser sa montagne par un tunnel.

**Un souffle** retire 3 crans sur 10, au seul joueur visé. Il ne pousse jamais : dans la montagne, une poussée serait une chute. Il ne touche ni bloc, ni radeau, ni bête, ni compagnon de route.

**Jamais visés** : une seule fonction commune avec les Mal-dormants, `_can_be_targeted(p)`, à écrire au jalon 15 d'après sa liste ([LU] `docs/plan_jalon15.md:712-716`) : première nuit, dix secondes après un réveil ou une arrivée, à terre, perdu, à bord d'un radeau, muet. S'y ajoutent : dans une zone de base, en pause seul, et **en vol libre (F) ou en montgolfière** : il suit du regard et laisse passer. Personne ne rattrape un joueur à 18 blocs/s, et l'épreuve est pour qui monte à pied.

**En fuite**, deux refus du jalon 15 valent ici aussi ([LU] `docs/plan_jalon15.md` §4.4) : H, 6 s après un souffle, en *Aventure* et *Sans retour* ; et poser un totem tant qu'il vise le joueur ou l'a touché depuis moins de 6 s, dans tous les mondes : « Pas maintenant : on te cherche. » Un abri de 33 × 33 blocs gratuit, non.

### 7.3 À zéro

Tout passe par la porte commune du jalon 15, `GameServer._after_loss`.

| Monde | Ce qui arrive |
|---|---|
| **sans forces** (`body_enabled()` faux : *Balade*, ou un *Voyage* dont l'hôte les a coupées) | au 3e souffle reçu, il vous prend doucement dans ses pattes et vous pose au pied de la montagne. Rien d'autre |
| *Voyage* | on s'évanouit, on se réveille chez soi, sac complet |
| *Aventure* | un ami debout à 48 blocs ou moins : on est **à terre**, il peut nous relever ; sinon on s'évanouit. Le balluchon est posé **hors** du territoire |
| *Sans retour* | pareil ; **jamais** un Passeur perdu par le dragon, ni par une chute dans les 10 s qui suivent un souffle |

La case est donc permise en *Balade*, alors que les « dangers » du jalon 15 y sont grisés. Raison : *Balade* est le préréglage de départ ; une case grisée chez presque tout le monde passerait pour une panne, et la fin douce ne demande pas de forces.

### 7.4 Devenir ami

- **La confiance farouche se compte à part** : trois arrêts devant lui, trois jours différents, **même pour un ami de la version paisible**. Sinon la case ne ferait rien chez ceux qui ont déjà joué avec lui.
- Ensuite il n'est plus jamais farouche **avec ce joueur**, et les promenades reprennent. Le soir, il ne vient se poser que près d'un ami.
- Rien n'est perdu : l'ancienne confiance est gardée et revient si on décoche ; la confiance farouche vaut aussi en version paisible.

### 7.5 Ce qui ne change pas, et les maisons

- Le réveil et le premier tour sont paisibles. Il devient farouche le lendemain.
- **Aucune maison dans le territoire.** Farouche, il lui faut 80 blocs libres entre le nid et le bord de toute zone de base (un totem à 96 blocs environ) : 16 de plus que son territoire. S'il y en a une plus près, il déménage à sa prochaine ronde, vers un nid qui respecte cette distance, et **reste paisible tant que ce n'est pas fait**. En version paisible, la distance reste de 48 blocs : habiter à côté de lui est un cadeau, pas un danger.
- Avec les Mal-dormants du jalon 15 : aucun à moins de 24 blocs du géant, ni dans le territoire du dragon. Un danger à la fois.

---

## 8. Essais à faire d'abord

Dans une copie jetable, une fois la machine libre. Chacun a une **condition d'arrêt**, écrite avant.

| # | Essai | On continue si | Sinon |
|---|---|---|---|
| **0** | **Trois silhouettes noires** à 48, 160 et 400 blocs, sur les images peintes | on nomme chacune sans aide, et rien ne rappelle un jeu ou un film connu | redessiner avant tout code |
| **1** | **Marcher sur la tortue** : 5 min de marche et de sauts sur un dôme qui avance à 1 bloc/s ; horloge recalée ; 150 ms de retard ; un radeau lancé contre elle ; B depuis son dos | aucune glissade ni traversée visibles | elle reste au mouillage, immobile |
| **2** | **L'ombre et le lointain** : croix de 28 blocs à 60 blocs de haut, entre 12 h 30 et 15 h 30 ; vue à 100, 300 et 600 blocs ; trois qualités | l'ombre se remarque sans la chercher et passe sur le joueur visé, dans chaque style | tache peinte partout |
| **3** | **Le géant marche** : deux jambes sur les carrés libres, en pente, dans la forêt peinte (arbres élargis et penchés) | aucun tronc traversé, aucun pied qui flotte de plus de 0,3 bloc | jambes noyées dans une nappe de brume et de mousse |
| **4** | **Sur le dos** : 2 min à 12 blocs/s, 45 blocs de haut, sur un Mac M1 en moyenne | le terrain suit, sans trou devant soi | 9 blocs/s, puis 30 blocs de haut |
| **5** | **Les lieux**, au début de G1 car il faut le vrai code : `tools/great_sites_check.gd`, 200 seeds ; aucun tronc ni feuillage sur le nid ; pierre la plus proche ; vue ; accès à pied ; un monde très bâti | un nid accessible et un mouillage dans 200 seeds sur 200 ; la scène du réveil se voit depuis la pierre dans les 200 | 240 blocs de la pierre, puis dénivelé 5. **Jamais plus** : le corps fait 3 blocs de haut |

L'essai 0 passe avant tous les autres : sans silhouettes qui plaisent, le reste ne sert à rien.

### Résultats, 28 décembre 2026 (`tools/creatures/essais/`)

| # | Mesuré | Verdict | Pas mesuré |
|---|---|---|---|
| **0** | silhouettes choisies ; dragon et tortue reconnus à 400 blocs (`tools/dragon_endormi.gd`) | tenu, à l'œil | le géant à 400 blocs : il ne se montre jamais au-delà de 200 |
| **1** | 5 min, 166 sauts, horloge recalée, 150 à 250 ms de retard, virage de 60 blocs : glissade 0,03 bloc par minute, saut retombé à 0,01, jamais au travers (`dos.gd`) | tenu | le radeau lancé contre elle et B depuis son dos : il faut le code du serveur, donc G6 |
| **2** | vraie ombre à 0,7-6,8 blocs du joueur visé, sol plus sombre de 23 à 33 %, dans les trois qualités du style peint et en cubes (moyenne) ; dragon de 97 points à 600 blocs (`ombre.gd`) | tenu : la tache peinte n'est pas nécessaire | le moteur Compatibility |
| **3** | 36 forêts, une route de 120 blocs dans 35 ; aucun tronc touché ; pied à 0,27 bloc du sol au plus (`pas.gd`) | tenu, **de peu** : 0,03 bloc entre une jambe et un tronc | l'allure du pas à l'image |
| **4** | 90 s à 12 blocs/s, 45 blocs de haut : jamais un carré de sol manquant à moins de 160 blocs devant (`vol.gd`, sans écran) | tenu pour le terrain | **la fluidité sur un vrai Mac** : à essayer avant G7 |
| **5** | 200 mondes sur 200 : nid où l'on va à pied (128-140 blocs, 256 au plus), réveil en vue de la pierre (il s'y pose dans 181 mondes, il plane dans les autres), boucle et mouillage. Encore 200 sur 200 très bâtis : une base dans une case de 64 blocs sur quatre, et une sur le nid (`tools/great_sites_check.gd`) | tenu ; deux mondes vierges ou bâtis demandent la pierre à plus de 160 blocs, un seul le dénivelé 5 | des bases **en pleine mer** tout autour de l'île ferment la boucle (cas déjà prévu au §3.2 : demi-tour) |

Mesuré à l'essai 5, à la place de ce qui était calculé au §2 : la boucle fait 6,5 à 7 km (non 10), le mouillage est à 760-872 blocs de l'arrivée, à 88 blocs au plus d'une terre ; chaque recherche prend 0,7 à 1 s sur un serveur occupé : elles se font dans un fil, jamais par tranches sur le fil principal.

Ce que l'essai 3 impose à G5 : les pieds se posent à 0,3 bloc au plus de part et d'autre de la ligne des coins, les jambes avancent le long des lignes et tournent d'équerre, jamais en biais (le tronc est au milieu de la cellule).
Ce que l'essai 2 impose à G4 : à 15 h 30, une montagne couvre déjà les prés à son pied ; un joueur à l'ombre du relief n'a pas eu « son ombre », on réessaie.

---

## 9. Étapes

**Fait au 28 décembre 2026** : G0 et G1 (protocole 42, provisoire jusqu'à la fusion). Ce que G1 laisse à la suite :
- le corps de la tortue (`GreatShape`) suit son dessin à 0,6 bloc près sur la moitié des points, 1,3 sur neuf sur dix : resserré en G6 ;
- seuls le dragon endormi et la tortue ont un corps ; le dragon posé, en vol, et les pas du géant attendent leur étape ;
- `request_great` est lue et contrôlée, rien n'y est encore accepté ;
- l'onglet du carnet, le champ `great` du joueur et `tools/great_bench.gd` ne sont pas écrits (G3, G3, G8) ;
- (nid gardé contre une base nouvelle : fait en G3.)

**G3 fait au 28 décembre 2026, à montrer avant G4** :
- le corps articulé (`client/great/dragon_pose.gd`, `dragon_mesh.gd`, 3 600, 5 200 et 8 000 triangles environ, 1 530 au loin, yeux compris) ; endormi, une seule définition de son corps (`core/dragon_body.gd`) et un relevé de son dos (`core/dragon_nest.gd`) pour marcher, viser, refuser, à moins de 0,3 bloc du dessin sur neuf points sur dix ;
- la scène (`core/dragon_waking.gd`, pure, envoyée avec l'état de la créature) : il se pose là où **les présents** le voient, tête levée, pierre et arbres comptés, à 14 blocs d'eux au moins, et n'ouvre les yeux que lorsqu'on se tourne vers lui (9 s d'attente au plus) ;
- différences avec ce plan : en vol d'arrivée il monte plus haut que son nid si la vue de la pierre le demande (52 blocs au plus) ; deux finesses seulement (de près, au loin), pas de version à 160 triangles ; l'onglet « Créatures » n'apparaît qu'avec une première page, pas avec un indice ; éveillé, il reste couché à son nid (G4 le fera voler) ; le réveil quand la Pierre-Mère s'embrase la première suit la règle des trois jours, sans cas à part ;
- outils : `tools/creatures/dragon_banc.gd` (ses poses), `tools/creatures/reveil.gd` (la scène vue par un joueur, à pas fixe ; `--nid` : à son nid, et l'on y grimpe) ;
- non vérifié : la fluidité sur un vrai ordinateur, le moteur Compatibility, deux vrais joueurs reliés par le réseau.

**G4 fait au 29 décembre 2026** (`--essai-dragon` le montre tout de suite) :
- un vol, `core/dragon_flight.gd` (pur, envoyé dans `receive_great`, champ `flight`) ; où passer, dans quel ordre, à quelle hauteur, `core/dragon_round.gd` (pur, dans un fil : 0,2 s au plus) ; quand, `server/great_keeper.gd` (« Ses vols ») ; à regarder par `tools/creatures/ronde.gd` ; tests `tests/great_flight_tests.gd` ;
- **l'ombre à 4 blocs au plus** de chaque joueur immobile (24 mondes, huit joueurs dispersés servis en 4 rondes au plus). Qui marche : il infléchit son chemin en vol, au plus une fois par seconde, jusqu'à 2,5 s avant de passer. Un demi-tour juste à cet instant la fait manquer : il revient le lendemain, trois essais en tout ;
- **écart avec le §3.1** : 150 s et 15 h 30 valent pour le dernier passage d'ombre, pas pour son retour. Un joueur à plus de 800 blocs du nid n'aurait sinon jamais eu son ombre ; il rentre alors en 245 s au plus. Sa promenade à lui, elle, tient en 150 s ;
- la première ombre est gardée dans le champ `great` du joueur (`shadow`, ou `shadow_tries`) et se dit une fois : « Une grande ombre passe sur toi. Lève les yeux. » Elle donne la page du dragon à qui ne l'a pas, sans fait de plus dans le carnet ;
- le soir, entre 17 h 30 et 20 h, il va se coucher à 14-40 blocs de la pierre rallumée la plus proche d'un joueur, la tête vers elle, et rentre au matin. La place n'est pas sauvegardée : un monde rouvert la nuit le montre à son nid ;
- une base à 48 blocs ou moins du nid : à la ronde suivante, il finit dans un autre nid ; rien n'est écrit avant qu'il y soit couché. Aucun autre nid : il reste, et l'on cherche de nouveau le lendemain ;
- au-dessus de l'eau, qui ne reçoit pas les ombres, la sienne est peinte dans `eau.gdshader` (`Allure.ombre_en_vol`) : elle glisse sur les vagues et rejoint celle du sable ; vue d'un radeau, en `basse` aussi ;
- relu à trois le 29 décembre, corrigé : le chemin refait en vol n'arrivait pas chez les joueurs ; le relevé du sol quand il se couche se fait rang par rang (un rang par pas de physique), et la première image de lui se prépare derrière le voile de l'arrivée ; il ne se couche pas sur les rochers d'un filon ; un monde rouvert à midi et demi ou le soir l'attend tant que personne n'est arrivé ; à l'image, ses paupières ferment vraiment en `basse`, ses yeux se voient de loin, le jardin de son creux est dessiné tant qu'il est couché, et la caméra de dos s'arrête contre lui ;
- pas vérifié : à deux vrais ordinateurs, la fluidité sur un vrai Mac, le style blocs à l'écran (la direction du soleil y est testée).

**G2 fait au 29 décembre 2026** :

- à la création, sous les deux cartes, une ligne « Ses options… » repliée ; dépliée, « Grandes créatures » est cochée, « Voyager entre les pierres de chemin » ne l'est pas. Le choix s'écrit dans `rules.overrides` du monde neuf (`GameServer.start(…, options)`), et ne compte plus dès que le monde existe ;
- un monde existant garde ses règles : la même case l'attend, éteinte, sur sa fiche (« Ses options… »). Décochée, le gardien n'existe pas et `great_beasts.json` ne bouge pas d'un octet ; recochée, chacune retrouve sa place et ce qu'elle a vécu ;
- une carte d'annonce, une fois par joueur et par monde (`great.told` du fichier joueur), sans dire laquelle ; l'hôte y lit aussi où l'éteindre. Aucune demande d'un joueur ne parle des options ;
- les mots parlent de « très grandes bêtes » depuis que le géant se montre (0.19.0), sans dire lesquelles ni combien ; qui a déjà eu l'annonce ne l'a pas deux fois ;
- « Changer de carte remet les options de la carte » n'est pas fait : les deux cartes ont les mêmes.

**G5 fait au 29 décembre 2026, ouvert dans les vrais mondes le 30** (0.19.0, `MET_HERE`). Images et film : `tools/creatures/nuit_geant.gd` ; beaucoup de graines : `tools/creatures/nuits_geant.gd -- --graines=50` ; ses pieds et les troncs : `tools/creatures/essais/pas.gd`.

- sa marche (`core/giant_walk.gd`, pure, envoyée) : un pas de 6 blocs en 6 s, d'un coin de cellule d'arbre à l'autre ; haltes, pied retenu au-dessus de quelqu'un, assise à la fin ;
- ses pieds et ses nuits (`world/giant_sites.gd`, `world/giant_night.gd`, purs, dans un fil) : parmi plusieurs chemins, celui où on le voit et qu'on n'attend pas plus de deux minutes ;
- **s'écarte du plan** : là où les arbres le cacheraient à 30 blocs, il passe jusqu'à 16. Sur 50 forêts, on le voit passer sans bouger 44 fois au lieu de 30 ; sinon, la même promesse revient une autre nuit (trois au plus) ;
- arrivé à son but avant l'aube, il repart ailleurs ; à l'aube (penché, il se redresse d'abord), il s'assied dans ses seize prochains pas, là où c'est le mieux : rien de bâti, personne à 8 blocs, loin des troncs, dans l'herbe (`GiantKeeper.seat_cost`). Sur 176 assises de douze graines : toute la butte dans l'herbe 67 fois sur 100 (61 avant), hors de l'herbe 4,5 (12), un tronc à cinq blocs, au ras de la butte, ou moins 25 (39), à quatre ou moins 8,5 (22), à trois ou moins aucune ;
- **il ne s'arrête que pour qui est devant lui et à qui il se montre** (`GiantKeeper._stops_for`, `GiantNight.is_shown` : ses mains, ou ses pieds, sous les feuilles, murs bâtis compris ; la case où est l'œil ne compte pas : dans les feuilles d'un arbre, on voit au travers) : penché, son buste, sa tête et ses mains se tournent vers la personne, ses genoux s'écartent pour qu'on voie son visage. Qui l'attend sur son chemin l'arrête 95 fois sur 100 (forêts vierges) ; dans son dos ou derrière un mur, il passe et rien ne se dit ;
- **il ne passe pas quelqu'un qui l'attend, et ne reste pas figé devant lui** : un arrêt se décide au début ou au milieu d'un pas, pour le suivant ; si ce pas-là allait passer la personne, il se ravise, repose son pied d'où il vient et se penche là (`GiantWalk.backs`, envoyé avec sa marche : protocole 48). À huit blocs droit devant, il se penche en moins de dix secondes, à tout instant de son pas ; une exception : le pas qu'il fait juste après un arrêt ne se reprend pas (un seul arrêt par pas), et qui arrive de loin à cet instant-là peut le voir passer. Se ravisant, il oublie l'arrêt prévu au pas suivant : une révérence suffit ; quand tous s'éloignent, son attente avant de saluer de nouveau (90 s) part du moment où il se redresse vraiment ;
- **on bâtit devant lui** (une lanterne derrière soi pendant qu'il se penche, un feu à deux pas) : son chemin est coupé là, et il en cherche un autre (quelques secondes, dans un fil). Changer la suite ne se fait que là où rien de ce qui se voit n'en change : arrêté, ou au début d'un pas (`GiantWalk.EARLY`) ; sinon il finit ce pas et attend debout, sans se pencher (un arrêt au rang d'après son dernier pas, `GiantKeeper._wait_for_way`). Reparti, cet arrêt-là n'est pas une révérence : il n'a salué personne, et rien ne le dit (`_upright`). Une lanterne posée juste à côté de soi quand il est à deux pas l'envoie donc souvent ailleurs, sans un salut ; à quatre pas, il se penche. Trois recherches vaines de suite, il s'assied. Avant, il s'asseyait aussitôt, et sa nuit était faite ;
- **sa place de l'aube, choisie, se regarde encore** chaque seconde, jusqu'à deux pas d'elle : on y bâtit, quelqu'un s'y tient, il en prend une autre avant ;
- **ce qu'il évite** est dans `GreatKeeper.giant_avoids` : bases, zones des pierres, le dragon et son nid, les rochers des filons ; et le dragon ne se couche pas sur lui (`GiantKeeper.columns`). Un arbre abattu n'est pas une chose bâtie : une forêt où l'on vit reste la sienne ;
- la promesse de la première nuit vaut pour chacun : qui ne l'a jamais vu passe devant, même loin des autres ; entre ceux qui l'attendent, chacun son tour (`_turns`, en mémoire ; une nuit où il a été vu compte aussi, donc un ami qui ne l'a jamais vu passe devant même après une réouverture) : qui se promène et le manque ne prend pas toutes les nuits de l'autre ; parti pendant qu'il cherche son chemin, la nuit est au suivant ; trois recherches vaines au même endroit suffisent ; une nuit dormie ne compte pas. La recherche est une tâche **pressée**, sinon le dessin du pays la retient des minutes ;
- sa page s'écrit quand on le voit à 40 blocs ou moins, ou quand il s'éloigne après s'être montré ; sa nuit, une fois assis : la partie quittée avant, il revient, même pour qui l'a déjà rencontré cette nuit-là. Quittée après, il n'est plus là à la réouverture : sa butte s'en va dès que plus personne n'est près d'elle ;
- une base fondée tout près de lui assis (dix-huit blocs ou moins) : sa butte y reste jusqu'à ce qu'on s'en éloigne (64 blocs, sans la voir, si la base lui ferme le passage le soir), et il ne revient pas s'y asseoir ;
- la mousse le recouvre : une butte que rien ne distingue, qui prend la couleur de l'herbe où elle est ; dans le sable, la boue ou au bord de l'eau, où il n'y a pas d'herbe à prendre, sa mousse va jusqu'en bas (`carte`, dans `geant.gdshader`). **Elle arrête le joueur**, chez lui seulement, à flanc droit, comme un rocher de filon, et l'on n'y tient pas debout ; deux blocs plus bas, on creuse et l'on passe ; debout, il n'arrête personne ;
- ses lucioles (`essaim.gdshader`) tournent autour des quatre plus proches au plus.
- son pas s'entend (`client/sound/giant_sounds.gd`, chez chacun, sans message) : grave et mou, là où le pied se pose, jusqu'à 80 blocs, où il se devine à peine ; de près, les feuilles se referment derrière lui ; le bois ploie quand il se penche ou se relève, la mousse se tasse quand il s'assied. Aucune voix, et ses lucioles se taisent.

Reste : les feuilles ne s'écartent pas sur son passage. Pas vérifié : la fluidité sur un vrai ordinateur, deux vrais ordinateurs, le moteur Compatibility.

Vu par deux programmes (`tools/run_net_test.sh`, « 8 géant ») : une nuit, sa marche, son arrêt devant l'invité, son repos ; places, pose et horloges comparées. Sa butte arrête la visée et ne reçoit aucun bloc, chez le joueur seulement, comme un rocher de filon ; debout, il n'arrête que la caméra de dos (`GiantPose.volumes`).

**G6, le corps et l'image, faits au 30 décembre 2026.** Planche : `docs/images/tortue.jpg` ; images et films : `tools/creatures/tortue.gd`.

- `core/turtle_moment.gd` (`TurtleMoment`) est le contrat entre les deux : où elle est, éveillée ou non, son élan, sa nageoire. Tout ce qui se voit s'en déduit ; `client/great/turtle_actor.gd` (`play`) n'envoie rien ;
- **on marche sur ce que l'on voit** : le dessin (`turtle_mesh.gd`) part des nombres de `GreatShape` ; à 0,3 bloc ou moins sur neuf points sur dix, la nageoire en quai comprise (testé aux trois réglages). `GreatShape.turtle(side)` : avec ou sans quai ; `hulls` : ses formes de collision ; son dessous a sa propre hauteur, et ce qui flotte est gardé jusqu'au ventre ;
- son dos ne bouge jamais dans son repère, ni souffle ni houle : la mer passe autour. Sa tête, son cou, ses autres nageoires et l'arbuste n'arrêtent et ne portent personne ;
- monter à pied : `tools/creatures/essais/quai.gd` (le vrai corps du Passeur ; du pont d'un radeau arrêté contre `GreatShape.outline`, ou jusqu'à un bloc plus loin, des deux côtés, et retour, sans sauter ; debout 30 s sans glisser, 1 bloc/s compris) ;
- **la place qu'elle prend sur l'eau** : `GreatShape.outline`, convexe, tête et nageoires comprises, la même quand elle dort ; un radeau s'arrête là, à 5,6 bloc de son dos par le côté, et sa nageoire tendue passe juste au-dessus de ses planches ;
- ses petits (`turtle_brood.gd`, pur) : en file sur son sillage, serrés contre son flanc gauche au repos ; la place d'un radeau au bout de sa nageoire reste libre des deux côtés. `TurtleActor.rafts` : ce qu'ils évitent, en plus des joueurs ;
- un seul maillage pour la famille (2 200, 3 500 et 5 000 triangles au plus, 900 à mi-distance, 160 au loin : testé), et l'eau autour d'elle à part (`frange.gdshader` : écume, ombre, sillage, ronds quand elle s'éveille) : deux dessins, plus les ombres.

Pas vérifié : la fluidité sur un vrai ordinateur ; la mi-distance et le loin à l'œil, sauf une image à 200 blocs.

**G6 fait au 31 décembre 2026** (0.20.0, `--essai-tortue` la montre tout de suite ; protocole 49, relief et sels inchangés). Elle est dans `MET_HERE` : les trois créatures se montrent dans tout monde où l'option est cochée.

- sa route, `core/turtle_way.gd` (`TurtleWay`, pure, envoyée) : un tour de l'île en eau de dix blocs, à 24 blocs des bases, et des changements d'allure datés d'avance ; le gardien, `server/turtle_keeper.gd` ; ce qui se refuse près d'elle, `core/turtle_rules.gd` ; son dos sous les pieds, `client/great/turtle_body.gd`, une structure mobile de plus, et non un radeau (`WS.ABOARD_TURTLE`) ;
- un pied sur elle l'éveille, rien d'autre. Elle nage tant qu'un joueur est à 160 blocs ou moins, s'arrête sinon, puis se rendort. Qui nage ou navigue tout près d'elle l'arrête deux minutes au plus : elle tend une nageoire de son côté, et repart une fois qu'il est monté. Ces deux minutes ne lui reviennent qu'à 160 blocs d'elle, ou après une minute sur son dos : un ami qui l'escorte ne la retient plus. On lit qui elle attend (« Elle te tend une nageoire… », « Elle attend Ana. ») ;
- on y marche, on y saute, on y tombe de haut sans rien perdre ; on y revient en rouvrant la partie, où qu'elle soit allée ; B y appelle son radeau, si grand soit-il : il se pose contre elle, et elle l'attend ;
- **radeaux** : endormie, on vient contre sa carapace ; dès qu'elle frémit, elle les pousse doucement hors de sa place (`GreatShape.outline`), jamais dans une rive ni une base ; bord à bord, l'un pousse l'autre. Coincé, elle s'arrête dix secondes, fait demi-tour, une seule fois, puis s'en va par-dessus lui : elle tournait là sans fin. Sa tête attend que la place soit libre, dix secondes au plus ;
- **sa nageoire** se lève, puis s'ouvre ; quand elle rentre, elle porte jusqu'à mi-course (`TurtleMoment.bears`) et le dessin la montre là tant qu'elle porte (`TurtleActor.fin_shown`) : on redescend dessus jusqu'à trois secondes après l'avoir quittée ;
- **ses petits** plongent sous le radeau ou le nageur qui vient (`_dive`), attendent quand elle part, puis la suivent, sans nager à reculons ;
- de son dos, ses feuilles s'effacent dès qu'elles prendraient un bon quart de l'image (`hides_view`) : la vue de dos, assis, n'était que du vert.

Ce qui s'écarte du plan, ou s'y ajoute :

- son mouillage est tiré parmi huit côtés de l'île, et l'indice dit le bon ;
- elle cherche son tour dès qu'on est à 300 blocs d'elle, et le coupe avant un passage fermé : elle fait demi-tour plus tôt, plutôt que de s'y engager. « Le passage est fermé » peut donc se redire dans une même promenade ;
- « Quelque chose pousse ton radeau » se lit avant que sa tête soit sortie, et « l'îlot » pour qui n'a pas sa page : rien ne la nomme avant ;
- son arbre arrête et fait glisser : on ne tient pas dessus. Un corps au bord de son dos est encore porté, d'un rayon de plus ;
- à la dérive, un radeau qu'elle arrête jette l'ancre ; qui monte sur le radeau appelé n'est plus attendu ;
- **sous sa nageoire** : elle peut la poser sur qui nage là. Espace fait alors monter dessus (`Player._lifted_by`) ; sans rien toucher, on ressort au bout de 27 s mesurées quand elle est arrêtée, avant de manquer de souffle, et de 20 s au plus quand elle nage (le plan disait 20 s partout) ;
- la nageoire ne se retire pas à qui se hisse, sorti de l'eau et pas encore sur elle : elle le faisait, et il retombait à l'eau ;
- la caméra de dos s'arrête devant leurs têtes et devant ses petits (`GreatField._aim_family`) : ils cachaient le Passeur. La visée et les pas n'en savent rien.

Vu dans le vrai jeu, au clavier : de la rive au radeau, l'abord, l'éveil, sa marche, un saut dans l'eau et le retour par la nageoire, B, le carnet, la carte, le mode photo, le vol libre ; la partie quittée sur son dos et rouverte (l'option cochée sur la fiche du monde d'essai) ; elle vue du radeau. Tout le parcours en qualité moyenne ; son dos, la nage autour d'elle et la remontée, en haute et en basse aussi. Par deux programmes : « 9 tortue » de `tools/run_net_test.sh`, à deux sur son dos.

Pas vérifié : la fluidité sur un vrai ordinateur, deux vrais ordinateurs, le moteur Compatibility à l'écran, la longue-vue depuis son dos, un radeau bâti où quelqu'un dort et qu'elle pousse. Connu : un petit peut encore glisser en arrière d'un demi-bloc par seconde dans un virage serré ; un ami qui passe et repasse à soixante blocs d'elle la ralentit de moitié.


**Ordre retenu le 28 décembre 2026** : G0, G1, G3 et G4 d'abord, puis G2. G5 suit. G6 et G7 devaient attendre la fin des transports ; G6 est finalement passé avant eux, G7 attend.

Un commit par étape, en français. Après chacune : `tools/run_tests.sh` ; après chaque changement de protocole : `tools/run_net_test.sh`.

### Lot G, paisible (après le jalon 11) : 15,5 j

| # | Étape | Attend | j | Tests |
|---|---|---|---|---|
| **G0** | Essais 0 à 4 | style peint, 11a | 0,75 | conditions du §8, écrites et tenues |
| **G1** | Lieux et essai 5 d'abord (**pas de suite sans 200 sur 200**), puis socle : règle, sel, registre, `great_route`, `great_shape`, horloge, sauvegarde, deux messages, catégorie du carnet (protocole +1) | G0 | 2 | mêmes positions à la même seconde des deux côtés ; jamais plus vite que sa vitesse ; horloge jamais en arrière ; sites identiques deux fois de suite, 50 seeds ; nid sans tronc à 9 blocs, dénivelé 4 (5 en repli) ; sa pierre est la plus proche de lui ; fichier illisible jamais réécrit ; champs inconnus gardés ; sels tous différents ; catégorie privée, « toutes les bêtes » inchangé ; règle fausse : ni nœud, ni message |
| **G2** | Case « Grandes créatures » : ligne Options à la création, bouton pour un monde existant, carte d'annonce | G1, 11 b2 | 0,25 (1 sans b2) | un monde existant garde ses règles ; décocher puis recocher rend le même état ; un client ne peut rien changer ; « dragon » absent de la carte d'annonce ; page sans mot interdit |
| **G3** | Dragon endormi, visée, appui, réveil devant le joueur | G1 (G2 pour l'ouvrir aux joueurs) | 3 | nid jamais dans une base, une zone de pierre ou une construction ; aucun point du corps ne flotte de plus de 0,3 bloc ; clic sur lui : message, aucun bloc cassé, jamais un coup ; tunnel creusé depuis le côté : refusé sous lui ; 10 s debout dessus en *Voyage* : aucun cran perdu ; **depuis la pierre, il est en vue directe au moins 10 s, œil ouvert, 50 seeds** ; pas avant 10 s ; offrande de nuit : à l'aube si on reste ; monde existant, pierres coupées, trois jours sans témoin ; réveil une seule fois |
| **G4** | Rondes, ombre, perchoir du soir, déménagement | G3 | 1,5 | premier passage : ombre à 8 blocs ou moins de chaque joueur en plein air, 8 joueurs dispersés servis en 5 rondes ; ensuite un jour sur deux, route indépendante des joueurs ; 150 s au plus, finie à 15 h 30 ; direction du soleil **affiché** = celle de la route à ces heures, dans chaque style ; 60 blocs au-dessus du sol, 20 au moins au-dessus des constructions ; base à 40 blocs du nid : il déménage en volant ; reste dans le monde ; portée ≤ celle de la caméra, trois qualités et deux styles |
| **G5** | Géant | G1 | 2 | aucun pied dans un tronc, une base, une zone de pierre ou une modification, 50 seeds ; départ à 100-140 blocs, hors de vue, passage à 30-60 ; une nuit sur trois ; première nuit en forêt garantie ; attend si un joueur est sous le pied ; s'arrête à 4 s d'immobilité, pas à 3 (depuis, 1 s s'il allait passer la personne) ; absent le jour ; butte jamais effacée à 200 blocs ou moins d'un joueur |
| **G6** | Tortue (protocole +1, ids négatifs), `aboard` | G1, 11a | 2,75 | mouillage compris, toujours en eau de 10 blocs et à 24 blocs des bases ; ne bouge pas avant l'abord ; s'arrête quand plus personne n'est à 160 blocs ; indice et côté de l'île justes ; arrêt de 2 min au plus ; pose refusée ; saut sur son dos en *Voyage* : rien de perdu ; barreur plein gaz contre elle : arrêté ; B depuis son dos : radeau à côté ; déconnexion, elle bouge, retour sur son dos ; test réseau à deux |
| **G7** | Confiance et promenade | G4, G6, 11 b1 | 2,5 | trois jours différents exigés ; une promenade par jour, passager compris ; **revient à moins de 8 blocs du départ en 2 min**, quels que soient les caps ; cap bridé à un par seconde ; jamais plus de 12 blocs/s ni 45 blocs de haut ; compté « air », jamais radeau ; H, déconnexion du meneur ; **arrêt brutal en plein vol, 4 passagers, en *Voyage*** : chacun revient où il était monté, sans cran perdu |
| **G8** | Textes, captures, `tools/great_bench.gd`, documentation | tout | 0,75 | vocabulaire ; budgets du §6.2 en triangles et en dessins, trois qualités |

**Coupures livrables** : après G4 (le dragon seul), puis après G5, puis après G6. **En parallèle** : G3, G4 et G5 ne touchent pas aux véhicules ; seuls G6 et G7 attendent vraiment le jalon 11.

**Captures** : endormi le matin ; réveil en quatre images, prises **depuis la pierre** ; ombre sur une plaine ; dragon au loin ; aile en passerelle ; vue du dos ; tortue au mouillage, puis nageoire en quai ; géant dans les arbres ; mains ouvertes ; butte à l'aube ; panneau d'options.

### Lot F, farouche (à la fin du jalon 15, après son étape 11b) : 5 j

| # | Étape | Attend | j | Tests |
|---|---|---|---|---|
| **F1** | Territoire, vue, avertissement, séquence, abris, confiance à part ; cerveau pur `core/great_temper.gd` | G4, G7, 15 étapes 4 (`core/sight.gd`, à employer avec une portée de 100 blocs) et 10a (refus du totem) | 2 | les 2 578 cas du §7.2 rejoués ; compte jamais lancé sans vue du dragon ; base à 50, 60 et 90 blocs : jamais farouche avant d'avoir déménagé ; rien en base ni sous un toit ; pierre toujours dehors, 200 seeds ; liste entière de `_can_be_targeted`, vol libre compris ; totem refusé en fuyant ; ami paisible pas encore ami farouche |
| **F2** | Souffle et conséquences (protocole +1) | F1, 15 étapes 2, 3, 10a, 11b (balluchon, à terre, `Body.hurt`, `_after_loss`, *Sans retour*) | 1,5 | bande annoncée = bande touchée ; visé seul ; ne pousse pas ; aucun bloc changé ; chaque ligne du §7.3, *Voyage* sans forces compris ; ami à 40 blocs : à terre, puis plus visé ; rien dans les 10 s d'un réveil ; jamais de Passeur perdu, chute comprise |
| **F3** | Posture farouche, signes entre 70 et 96 blocs, case « Dragons farouches », textes selon l'état, confirmation | F2, 15 étape 1 (`is_harsher`) | 1 | fausse dans les quatre préréglages et dans tout monde existant ; *Balade* permise ; confirmation obligatoire dans un monde existant ; bon texte pour les trois états ; posture lisible en gris |
| **F4** | Équilibrage en vraie montagne, textes, captures, documentation | F3 | 0,5 | tenir le tableau du §7.2 sur pente ; vocabulaire |

Si *Sans retour* est coupé du jalon 15, F2 se fait après 10a, sans cette ligne du §7.3.

---

## 10. Risques et ordre de sacrifice

### Risques

| Risque | Force | Parade |
|---|---|---|
| Marcher sur un corps qui bouge glisse ou tremble | forte | essai 1 avant tout ; la tortue ne va qu'à 1 bloc/s ; repli : immobile |
| Une créature rappelle un film ou un jeu connu | forte | essai 0 ; liste du §6.1 ; relecture des images par l'utilisateur avant le code |
| Trop de triangles : le daguet peint en fait déjà environ 6 900 de près, alors que la limite de 600 n'est testée que sur l'ancien maillage | forte | le test du budget lit le maillage **du style en cours** ; signalé au chantier de style |
| Le grand moment se joue hors de vue | moyenne | le dragon vient devant la pierre ; test « en vue au moins 10 s » |
| Personne ne trouve la tortue ou ne croise le géant | moyenne | direction dans le carnet ; elle attend quand on part ; le géant part près d'un joueur, première nuit garantie |
| Le dragon ou la tortue bute sur un monde très bâti | moyenne | essai 5 ; replis écrits au §3 ; jamais de passage en force |
| Un joueur traverse le terrain pas encore chargé en vol | moyenne | essai 4 ; plafond de 45 blocs ; descente seulement posé |
| Le vol rend la voile, la monture et la marche inutiles | faible | une boucle qui ramène au départ, une fois par jour, là où il est posé |
| L'option farouche surprend un invité | faible | résumé des règles à l'arrivée ; 9 s d'avertissement en vue ; s'arrêter ou partir suffit ; aucune maison dans le territoire |
| Le farouche paraît trop doux | moyenne | question 4 ; seuls deux chiffres à changer : durée du grondement, crans par souffle |
| Conflit avec le filon (sel, zone floue, roches veinées) | faible | sel 19 ; le géant vise la zone, pas la pierre ; dragon endormi sans or |

### On coupe dans cet ordre

1. Le perchoir du soir : −0,25 j (la recherche de replat sert encore au réveil).
2. La boucle de la tortue : elle reste au mouillage, on l'aborde quand même : −0,75 j.
3. Les passagers du dragon (le meneur seul) : −0,5 j.
4. La promenade, reportée : −2 j.
5. Le géant, reporté : −2 j.
6. Le lot F, reporté après le jalon 15 : −5 j.

**Jamais coupés** : le dragon endormi, son réveil devant le joueur, son ombre ; la case à cocher ; « ne casse jamais rien ».

---

## 11. Questions à l'utilisateur

Décidé le 23 décembre 2026 : paisibles par défaut, dangereux en option ; après les transports ; farouches avec le jalon 15. Questions 1, 2 et 4 : **recommandations acceptées** le même jour (farouches permis en *Balade* avec la fin douce ; promenade de 2 minutes en boucle, une par jour de jeu ; s'arrêter ou partir suffit toujours, à durcir après essai si c'est trop doux). Question 3 : **réglée le 28 décembre 2026**, sur images : dragon A « l'éperon ailé », tortue C « la famille d'îlots », géant A « le voûté ». Aucune question ouverte.

1. **« Dragons farouches » doit-elle marcher aussi en *Balade* ?** Recommandation : **oui**, avec la fin douce (il vous repose au pied de la montagne). Sinon la case serait grisée dans le type de monde proposé par défaut. À savoir : en *Balade* on peut voler avec F, et il laisse passer ceux qui volent.
2. **Le vol sur son dos : une promenade de 2 minutes, qui ramène où l'on est monté, une fois par jour de jeu ?** Un jour de jeu dure **20 minutes de vraie vie**. On montre la direction, on ne pilote pas. Recommandation : **oui**. S'il dépose ailleurs, il devient le meilleur transport du jeu et efface la montgolfière.
3. **Les trois silhouettes te plaisent-elles ?** Posée avec les images de l'essai 0, deux ou trois propositions par créature (`tools/creatures/formes.gd` les garde toutes). Réponse : les trois recommandées.
4. **Farouche, est-ce assez dangereux ?** Il s'en prend seulement à qui insiste (avancer vers lui, creuser, frapper) : s'arrêter ou partir suffit toujours ; creuser sans l'écouter fait s'évanouir en 40 secondes. Recommandation : **oui**, et durcir ensuite si c'est trop doux en jouant.

---

## 12. Lignes à ajouter

### `docs/cadrage.md` §8, entre le jalon 11 et le jalon 12

```
### Étape « grandes créatures » (après le jalon 11, sans numéro)
Trois créatures géantes et paisibles, une de chaque par monde : le dragon des cimes, endormi sous la mousse, que réveille la pierre de chemin la plus proche de lui quand on la rallume, et dont l'ombre passe ensuite sur l'île ; la tortue-île, un îlot qui se met en route quand on l'aborde ; le géant de mousse, qui traverse la forêt certaines nuits et s'arrête si on ne bouge plus près de lui. Elles donnent un moment et une page de carnet, jamais un objet, et ne changent jamais un bloc. Option du monde « Grandes créatures », cochée au départ.
Conception : `docs/plan_creatures.md`. Les jalons 11 à 15 gardent leur numéro et leur contenu.
```

### `docs/cadrage.md` §8, jalon 15, sous « Des options s'activent séparément »

```
- « Dragons farouches », décochée partout au départ : le dragon des cimes défend sa montagne (vent et gravier, jamais de feu) contre qui insiste ; s'arrêter ou partir suffit toujours ; il ne casse jamais une construction et ne fait jamais perdre un Passeur (`docs/plan_creatures.md` §7).
```

### `docs/ordonnancement.md`

§3.1, dernière phrase, « 12, 13 et 15 n'ajoutent aucun bloc » devient :

```
12, 13, 15 et l'étape « grandes créatures » n'ajoutent aucun bloc.
```

§3.2, à la suite du paragraphe :

```
Réservés ensuite : `VEIN_SALT` **18** (filon), `GREAT_SALT` **19** (grandes créatures). Ni l'un ni l'autre ne place de bloc.
```

§3.4, nouvelle puce :

```
- La ligne « Options » sous les cartes et le bouton « Options du monde… » arrivent avec l'étape « grandes créatures » (G2), avant le 15. Restent au 15 : `is_harsher`, la confirmation « durcir », Chasse, Rencontres et les deux nouvelles cartes.
```

§3.5, deux lignes de tableau :

```
| `DayCycle.night_number(t)` | une nuit = d'une aube à l'autre | grandes créatures (G5) | grandes créatures, 15 |
| `_can_be_targeted(p)` | qui n'est jamais visé (plan du 15, §4.9) | 15 (étape 7) | 15, dragon farouche |
```

§6, point 3, fin de la liste :

```
+2 (grandes créatures, lot G), +1 (lot F).
```

§8.1, nouvelle ligne entre les phases 4 et 5, puis fin de la phase 7 :

```
| 4 bis | grandes créatures, lot G (`docs/plan_creatures.md`) | suite du 14 : étapes 1 à 4 |
| 7 | 15, seconde moitié, puis grandes créatures, lot F | 14 : étapes 10 à 12 |
```

### `CLAUDE.md`, au dernier commit du lot G

```
Grandes créatures (étape sans numéro, après le jalon 11) : une de chaque par monde, décrites dans `content/waystone/great_beasts.json` (`core/great_beasts.gd`), jamais dans `animals.json` ni dans `AnimalKeeper`. *La seed propose* (`world/great_sites.gd`, pur, sel `WS.GREAT_SALT`), *le serveur décide une fois* (`server/great_keeper.gd`), *la sauvegarde fait foi* (`great_beasts.json` ; illisible : aucune créature, rien réécrit). Relief et `WORLDGEN_VERSION` inchangés. La pierre du dragon est la plus proche de son nid, quelle que soit sa contrée ; son réveil se joue en vue de cette pierre, de jour, devant un témoin (seul au bout de trois jours sans personne).
Grandes créatures, mouvement : un itinéraire envoyé une fois (`receive_great`), évalué partout par `core/great_route.gd` (pur) d'après `great_clock`, horloge du serveur indépendante de `world_time` et qui ne recule jamais chez le client. Jamais un flux de positions. Le client n'envoie qu'un cap (`request_great`). Les rondes du dragon ont lieu l'après-midi : le soleil du style peint est décalé le matin.
Grandes créatures, corps : une seule fonction de hauteur (`core/great_shape.gd`) pour l'appui (`_support_at`), la visée, les refus de pose et de casse (3 blocs dessous compris) et l'arrêt des radeaux. `raft_id` négatif à bord (−1 dragon, −2 tortue), jamais compté comme radeau ; `aboard` s'écrit dès la montée. On ne bâtit pas dessus ; on ne descend du dragon que posé, ou par H ; il ramène toujours où l'on est monté.
Grandes créatures, limites : elles ne changent jamais un bloc et n'entrent jamais dans une base, une zone de pierre ou une construction (survol permis). Elles ne donnent jamais d'objet. Catégorie de carnet `grandes`, jamais annoncée aux autres. Leur calme se juge sur la position et la vitesse, jamais sur une émote. Couchée, un clic gauche n'est jamais un coup. Endormi, le dragon ne porte aucune veine d'or (signe du filon).
Règle du monde `waystone:great_beasts` : vraie dans tous les préréglages, accesseur `great_beasts_enabled()` ; décochée, l'état est gardé tel quel. Le texte de cette case et la carte d'annonce ne nomment aucune créature.
```

### `CLAUDE.md`, au dernier commit du lot F

```
Dragons farouches (`waystone:fierce_dragons`, accesseur `fierce_dragons()`) : fausse dans **tous** les préréglages, permise en *Balade* (fin douce dès que `body_enabled()` est faux). Décision pure dans `core/great_temper.gd`. Une seule règle, vraie à tout moment : seul celui qui insiste (se rapprocher du nid, creuser, frapper) est en danger ; s'arrêter ou partir suffit, même quand il est en l'air. Le compte ne part jamais tant que le joueur ne peut pas voir le dragon. Territoire autour du nid seulement ; toute pierre est dehors ; il reste paisible tant qu'une base est à moins de 80 blocs du nid. Un souffle ne pousse jamais, ne change jamais un bloc et ne touche que le joueur visé ; il ne fait jamais perdre un Passeur (`GameServer._after_loss`). Confiance farouche comptée à part de la paisible.
```
