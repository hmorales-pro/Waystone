# Jeu voxel chill : document de cadrage

Nom du jeu : **Waystone**
Date : 19 décembre 2026

## 1. Le concept en une phrase

Un monde de blocs façon Minecraft, fini et généré par seed, où l'on explore, récolte et construit à son rythme, avec un moyen de transport et la liberté de créer une ou plusieurs bases. Jouable en solo ou à plusieurs, façon Project Zomboid.

> *Tu es un Passeur, arrivé par la mer sur une île inconnue. Tu poses ton totem où tu veux, tu explores à pied et en radeau, et ton carnet de route se remplit. Dans chaque contrée dort une pierre de chemin : rallume-les avec ce que tu rapportes d'ailleurs, et la Pierre-Mère s'embrasera. Seul ou à plusieurs, à ton rythme, sans jamais rien perdre.*

## 2. Les piliers

- **Chill** : pas de pression, peu ou pas de combat, faim et fatigue légères ou désactivables.
- **Liberté de s'installer** : aucune base imposée. Le joueur pose un totem où il veut, autant de fois qu'il veut.
- **Le voyage compte** : les ressources sont réparties par biome, ce qui donne une vraie raison de bouger et de relier ses bases.
- **Ensemble ou seul** : le même monde, la même expérience, avec 1 ou plusieurs joueurs.

## 3. Le monde

- Monde **fini** (taille de départ : 2 048 × 2 048 blocs, hauteur 256, à ajuster après tests).
- Généré par une **seed** : même seed = même monde. En multi, le serveur envoie la seed, pas le terrain.
- Bords naturels : océan profond, brume, falaises.
- Biomes envisagés : plage et îlots, forêt, plaine, montagne, marais. Chaque biome a une ressource dominante.
- Terrain entièrement **creusable et constructible** (style Minecraft).
- Sauvegarde : seuls les chunks **modifiés** par les joueurs sont stockés.

## 4. Les bases

- Une base démarre avec un **totem** (ou feu de camp) posé par le joueur.
- Le totem revendique une petite zone (ex. 32 × 32 blocs) : point de réapparition, marqueur sur la carte, coffre partagé.
- Pas de limite au nombre de bases (ou une limite douce liée à une ressource rare).
- En multi : une base appartient à un joueur ou à un groupe, avec des droits simples (propriétaire, invités).

## 5. Les transports

Progression envisagée :

1. Barque ou radeau simple
2. Radeau agrandissable (on construit dessus, base mobile façon Raft)
3. Chariot ou monture pour la terre ferme
4. Montgolfière ou voilier pour les longues distances

**Point technique à prototyper tôt** : une structure de blocs qui se déplace (le radeau) est un cas différent du terrain fixe. C'est le chantier le plus risqué du projet, à tester dès le jalon 4.

## 5 bis. But du jeu, personnage et mods (décidé le 20 décembre 2026)

Détail complet, options écartées et réponses aux décisions fines : `docs/but_personnage_mods.md` (options recommandées retenues partout).

**But du jeu : les pierres de chemin.** Un but doux et facultatif ; sans le suivre, le jeu reste un bac à sable.
- **Carnet de route** tenu par le serveur (contrées, matières, savoir-faire, voyages, « découvert d'abord par… ») et **pistes** discrètes pour les 10 premières minutes. Pas de pourcentage ni de récompense.
- Environ **30 pierres de chemin** (*waystones*), emplacements tirés de la seed (un candidat par carré de 256 × 256, sur la terre ferme), **posées par le serveur** et non générées avec le relief : pas de changement de `WORLDGEN_VERSION`, les mondes existants les reçoivent hors des bases et des constructions. Incassables ; un totem ne peut pas englober une pierre.
- **Le filon mène à la pierre.** Autour de chaque pierre endormie, des rochers rayés d'or terni percent le sol ; leur veine se ramifie comme une racine, et ses brins se rejoignent du côté de la pierre. La carte montre où un filon commence, pas où dort la pierre : on cherche, on lit, on repart. Chaque rocher lu laisse son trait sur la carte, commune à tous. Après cinq minutes sans nouveau rocher, la carte montre où dort la pierre ; trois minutes de plus, le cercle se resserre. Personne ne reste bloqué et rien n'est compté à l'écran. Rallumée, la pierre éveille ses rochers, qui fleurissent. On peut aussi s'en passer et tomber sur une pierre par hasard.
- On rallume une pierre avec une **offrande de 4 à 8 blocs d'un autre biome** (tirée de la seed). Allumée, elle luit, sert de repère de nuit (lueur ronde visible de loin) et apparaît sur la carte ; un court **fragment** de texte s'ajoute au carnet.
- **Dénouement doux** : une pierre rallumée dans chacun des cinq biomes terrestres embrase la **Pierre-Mère** près du point d'apparition (aurore, épilogue dans le carnet), puis la partie continue. Récompense : la recette d'une pierre de passage qui relie ses propres totems.
- Progression **partagée** par tout le serveur, carnet personnel. **Pas de téléportation** entre pierres par défaut (option du monde). Le retour à la base (H) reste tel quel. La carte reste entièrement visible, avec des zones floues pour les pierres non trouvées.

**Personnage : le Passeur**, voyageur arrivé par la mer (le totem garde son nom).
- **Avatar mid-poly** en pièces rigides animées par le code (sans squelette), léger pour le Mac : environ 1 000 à 1 500 triangles, version simplifiée au loin. Animations déduites du mouvement (rien de plus sur le réseau pour marcher ou nager).
- Première personne par défaut, **troisième personne** en option (touche V, automatique à la barre), bras en vue subjective, mode photo, émotes.
- **Personnalisation réduite** : palette fixe de 16 couleurs, 3 carrures neutres, quelques coupes. Apparence et **souvenirs par biome** gardés dans le profil du joueur (même apparence dans tous les mondes), vérifiés par le serveur.
- **Règles du monde** : *Balade* (défaut, aucun besoin, vol libre permis ; les mondes existants sont en Balade) et *Voyage* (santé, chutes non mortelles, appétit doux, pas de vol libre). On ne meurt pas : on **s'évanouit et on revient à sa base avec tout son inventaire**. Recettes toutes visibles ; outils facultatifs qui accélèrent sans ralentir la main.

**Mods : données d'abord, code serveur ensuite.**
- **Préparation** (juste après le jalon 7) : blocs inconnus conservés au lieu de perdre le chunk, ids 0 à 1023 réservés au jeu de base, table « nom → id » dans `world.json`, inventaire par clé texte.
- **Packs de contenu** (jalon Packs) : dossier de données à formats inertes seulement (JSON, PNG, plus tard glTF et OGG ; jamais de `.tscn`/`.tres`, qui peuvent contenir du code), ids avec espace de noms (`monmod:marbre`), choisis à la création du monde, envoyés par l'hôte aux invités, caisses fantômes si un pack manque. Packs « monde » identiques chez tous et inclus dans l'empreinte du relief.
- **Mods serveur en GDScript** avec le serveur dédié : installés par l'hôte seul, avec avertissement, via une petite interface stable et versionnée. **Jamais de code envoyé chez les joueurs.**

## 6. Choix techniques

| Sujet | Choix | Pourquoi |
|---|---|---|
| Moteur | Godot 4 | Gratuit, open source, tourne bien sur Mac, fichiers texte faciles à éditer par Claude Code |
| Voxels | Voxel Tools (Zylann) | Terrain en blocs façon Minecraft, édition en temps réel, synchro multijoueur intégrée |
| Édition | GDExtension en priorité, module en secours | La GDExtension marche avec le Godot officiel (4.4.1+) et a des binaires macOS universels ; le module impose un Godot recompilé et des templates d'export personnalisés |
| Langage | GDScript | Proche de Python, bien connu de Claude Code, pas de build |
| Réseau | Multijoueur haut niveau de Godot (ENet) | Intégré, compatible avec le synchroniseur de Voxel Tools |
| Assistant | Claude Code + un MCP Godot | Claude lit, écrit, lance et vérifie le projet |
| Versionnement | Git dès le premier jour | Indispensable avec un agent qui modifie beaucoup de fichiers |

À noter : la version GDExtension de Voxel Tools n'inclut pas FastNoise2. On utilise donc le bruit intégré à Godot (FastNoiseLite), largement suffisant.

## 7. Architecture

### Règle d'or

**Le solo est un multi avec un seul joueur.** Le jeu lance toujours un serveur (local en solo) et le client s'y connecte.

### Trois modes

- **Solo** : serveur local invisible, un seul client.
- **Héberger** : un joueur ouvre sa partie, ses amis se connectent à son IP.
- **Serveur dédié** : export Godot sans affichage (headless), qui tourne sur un VPS Linux.

### Responsabilités

- **Serveur (autoritaire)** : seed, état des chunks modifiés, validation de chaque action (casser, poser, ouvrir un coffre, conduire), sauvegarde, bases et droits.
- **Client** : affichage, saisie, prédiction locale des actions pour que ça reste fluide, interface.

### Organisation du projet

```
projet/
  CLAUDE.md              règles pour Claude Code
  addons/                Voxel Tools (GDExtension)
  core/                  code partagé (ids de blocs, recettes, constantes)
  server/                logique serveur, sauvegarde, bases
  client/                joueur, caméra, interface
  world/                 génération, biomes, terrain
  vehicles/              transports
  scenes/                main, menu, partie
  saves/                 ignoré par Git
```

### Sauvegarde

- `world.json` : seed, taille, version, date
- `chunks/x_y_z.bin` : uniquement les chunks modifiés
- `bases.json` : liste des bases (position, propriétaire, droits)
- `players/<id>.json` : inventaire, position, base de réapparition

## 8. Feuille de route

Chaque jalon se termine par quelque chose de **jouable**.

### Jalon 0 : installation (1 soirée)
Godot + Voxel Tools + Claude Code + MCP sur le Mac, projet Git créé, une scène qui affiche un terrain plat en blocs.

### Jalon 1 : le monde (1 à 2 semaines)
Génération par seed, 3 types de blocs, collines et océan, monde fini avec bords, déplacement à la première personne.

### Jalon 2 : creuser et construire (1 semaine)
Casser et poser des blocs, inventaire minimal, sauvegarde et rechargement des modifications.

### Jalon 3 : le multi (1 à 2 semaines)
Serveur local, menu Solo / Héberger / Rejoindre, un 2e joueur voit le même monde et les modifications en direct.

### Jalon 4 : premier transport (1 à 2 semaines)
Radeau simple sur l'eau, montée et descente, synchronisé en multi. On valide ici l'approche « structure mobile ».

### Jalon 5 : les bases (1 semaine)
Totem, zone revendiquée, réapparition, marqueurs sur une carte simple.

### Jalon 6 : boucle de jeu (2 semaines)
Biomes, ressources réparties, craft de base, cycle jour/nuit.

### Jalon 7 : style visuel mid-poly
Sortir du look « Minecraft » : relief et blocs plus détaillés (arêtes adoucies, facettes, variations de couleur, végétation), sans changer les règles (on creuse et construit toujours en blocs). Prototypes comparés en captures avant de choisir.

Plus, si le style est fini à temps : l'avatar mid-poly animé (sinon au début du jalon 8).

### Étape « relief sans cubes et allures »
On creuse et on construit toujours en blocs, mais le sol ne montre plus de cubes : la même surface, coins déplacés (`world/shown_ground.gd`), devient des pentes. C'est l'affichage par défaut ; les cubes restent en repli (`--relief=0`, et d'office avec le moteur Compatibility). Ce qui se voit est rangé dans des « allures » (`client/allure/`), qui ne changent aucune règle. L'allure du jeu est « l'aventure peinte » (`client/allure/peint/`, par défaut) ; celle d'avant reste (`--allure=base`).
Règle des collisions : le Passeur marche sur le sol qu'il voit ; blocs, serveur, zones, bêtes et sauvegardes restent sur la grille, à un demi-bloc près en terrain plat. Deux joueurs aux affichages différents jouent ensemble. Ni règle, ni bloc, ni génération, ni message, ni sauvegarde ne changent (`WORLDGEN_VERSION` et protocole inchangés par cette étape).
Retour de jeu, « la terre qu'on creuse » : fait. Un trou d'un bloc était encore une boîte. Le bord d'un trou s'arrondit et descend, le pied de ses parois remonte, la terre posée fait une butte ; l'herbe s'arrête sur la lèvre, dessous on voit la terre, le sable ou la roche taillée. Seul le dessin et ce que touche le Passeur changent, jamais une règle : il est arrêté, il passe et il tombe comme avant (`tools/passages.gd`). Ce qui est bâti garde ses cubes, le sol sous un toit posé garde la grille, et ce qui porte un arbre ou un feu ne s'affaisse pas. Ni bloc, ni génération, ni message, ni sauvegarde ne changent.

### Étape « sauvegardes sûres » (1,5 jour) — faite
Blocs inconnus conservés (chunks, inventaire, barre) au lieu d'être ignorés ; ids 0 à 1023 réservés au jeu de base, avec un test.
Fait : un id de bloc inconnu (monde d'une version plus récente, pack absent) est gardé tel quel dans les chunks modifiés, réécrit à l'identique et envoyé tel quel aux joueurs ; il est montré en « caisse fantôme » (`Blocks.UNKNOWN`, cadre lilas et « ? »), que le serveur refuse de casser ou de remplacer en disant pourquoi. Les entrées inconnues de l'inventaire et de la barre sont gardées dans la sauvegarde du joueur, sans être montrées. Un chunk vraiment illisible est copié en `.corrompu` avant de pouvoir être écrasé. Le canal des voxels et les fichiers de chunks sont en 16 bits (ids jusqu'à 65 535). Format de sauvegarde inchangé (1) ; protocole 12.

### Jalon 8 : le Passeur et son carnet (2 à 2,5 semaines) — fait
Carnet de route et pistes des 10 premières minutes, compteur de jours, règles du monde (Balade / Voyage, vol libre comme règle), troisième personne, bras en vue subjective, mode photo, personnalisation réduite, émotes ; table « nom → id » dans `world.json` et inventaire par clé texte.
Fait (conception : `docs/plan_jalon8.md`) : `world.json` passe au format de sauvegarde 2 (table `blocks` « clé texte → id », règles du monde, découvertes) et l'inventaire, la barre et le carnet des joueurs s'enregistrent par clé texte ; les règles *Balade* (vol libre, par défaut et pour les anciens mondes) et *Voyage* (sans vol libre, vitesse bridée par le serveur) se choisissent à la création. Le carnet de route (J), tenu par le serveur, note contrées, matières, savoir-faire et voyages, avec « découvert d'abord par… » ; ses textes sont des données (`content/waystone/carnet.json`) ; des pistes discrètes guident les premières minutes et un compteur « Jour N » rythme les journées. Vues : troisième personne (V, automatique à la barre), bras en vue subjective, mode photo (P, photos dans `user://photos`). « Mon Passeur » (menu) règle carrure, coupe, peau, cheveux et couleurs, gardés dans le profil et vérifiés par le serveur ; cinq émotes (roue sur G : saluer, montrer, applaudir, s'asseoir, regarder les étoiles), validées par le serveur avant d'être montrées aux autres. Protocole 16.

### Jalon 9 : les pierres de chemin (2,5 semaines) — fait
Pierres posées par le serveur, rallumage avec offrande d'un autre biome, repères et rayon visible de loin, carte, fragments, souvenirs par biome, Pierre-Mère et dénouement doux. Aucun changement du relief.
Fait (conception : `docs/plan_jalon9.md`) : une trentaine de pierres de chemin, emplacements tirés de la seed (un candidat par carré de 256 × 256, équilibrés entre les contrées) et posés une seule fois par le serveur, dans les nouveaux mondes comme dans les anciens (hors des bases, des constructions et des joueurs), état gardé dans `waystones.json` ; relief inchangé. Incassables, avec une petite zone protégée (3 × 3 ; 5 × 5 pour la Pierre-Mère, à quelques pas du départ). Une pierre se trouve en passant à 20 blocs (losange sur la carte de tous, « trouvée d'abord par… »), se rallume (E) avec une offrande d'un autre biome, tout ou rien (4 à 6 blocs en *Balade*, 5 à 8 en *Voyage*, un de moins pour la mousse luisante et le charbon, jamais moins de 4) ; allumée, elle lance la nuit un rayon visible de loin, révèle sur la carte la zone floue d'une voisine et ajoute un fragment de récit au carnet (onglet Pierres), aussi pour les témoins proches. Une pierre rallumée dans chacune des cinq contrées terrestres embrase la Pierre-Mère : carte de texte, aurore, épilogue dans le carnet (les absents le lisent à leur retour), puis la partie continue. Souvenirs par contrée : chaque contrée terrestre notée au carnet rapporte une petite pièce (gland de bois, chapeau de paille, brin de mousse luisante, plume de crête, collier de coquillages), gardée dans le profil du joueur et portée au choix dans « Mon Passeur », vue des autres à l'entrée suivante dans un monde. La pierre de passage (récompense prévue au §5 bis) et la téléportation entre pierres passent au jalon 11. Protocole 20.

### Jalon 10 : animaux, corps et combat léger (3 semaines environ) — fait
Animaux par biome décrits en données et simulés par le serveur, actions sur eux (frapper, chasser, ressources), onglet « Bêtes » du carnet ; selon les règles du monde : santé, chutes non mortelles, évanouissement avec tout l'inventaire, appétit doux, outils facultatifs.
Fait (conception : `docs/plan_jalon10.md`) : huit espèces de bêtes, chacune dans sa contrée (daguet moussu, outarde des prés, rainette luisante, chèvre des crêtes, crabe des sables, sterne des îlots, lagopède, marsouin), décrites en données et simulées par le serveur autour des joueurs ; troupeaux tirés de la seed, rien n'est sauvegardé dans le monde, relief inchangé ; un troupeau vit près du départ, visible à l'arrivée. Farouches, curieuses ou placides, elles ont leurs heures, n'entrent jamais dans une base ni dans la zone d'une pierre, et ne barrent la route à personne. E : approcher la main (une caresse, parfois un présent : bois de mue, œuf, toison, plume, mue de crabe) ou donner à manger ; une bête nourrie suit un moment. Clic gauche : la faire fuir ; elle se méfie, puis s'en va jusqu'au lendemain ; elle ne meurt jamais et ne laisse rien. Chacun reçoit son présent et a sa propre réputation auprès d'elles. Onglet « Bêtes » du carnet, sans total. Objets qui ne sont pas des blocs, glanés (baies, champignons, graines) ou offerts ; cuisine au feu de camp ; trois blocs nouveaux (coussin de plumes et feutre, qui amortissent les chutes, mosaïque de nacre). Outils facultatifs, jamais usés : la hache abat le tronc au-dessus, la pioche prend un bloc derrière. En *Voyage* seulement : forces, chutes qui font mal à partir de neuf blocs (l'eau et les blocs mous amortissent), évanouissement qui ramène à la base avec tout l'inventaire, appétit doux qui ne blesse jamais (le ventre vide, on ne court plus et les forces ne reviennent plus), repos au coin du feu. Un monde *Voyage* d'avant ce jalon peut, une seule fois, choisir de rester sans forces ni appétit. Protocole 29.
Reporté : apprivoiser et monter une bête, équipement porté, objets dans la barre et vus en main par les autres (jalon 11) ; élever des bêtes : plus tard, sans jalon (hors périmètre du jalon 11) ; voix et bruits des bêtes (jalon 12) ; cadence des actions vérifiée par le serveur (jalon 13) ; bêtes, objets et recettes ajoutés par un pack (jalon 14) ; chasse qui abat et bêtes qui bousculent : au plus tôt au jalon 15, en option (la règle `waystone:hunting` est une clé réservée, sans effet) ; buissons de baies générés : avec un jalon qui change le relief ; oiseaux qui volent vraiment, pêche, bêtes sur la carte : plus tard (dormir : fait au jalon 11).

### Jalon 11 : transports avancés
Radeau agrandissable (base mobile), puis chariot ou monture, puis montgolfière ou voilier ; pierre de passage qui relie ses propres totems, téléportation entre pierres de chemin (option du monde).
Lot 11a, « le radeau devient une maison », fait (conception : `docs/plan_jalon11.md` §4.1) : on bâtit sur son radeau comme à terre, jusqu'à 9 × 12 blocs et 240 en tout, avec les invités de ses bases ; rien ne se détache ni ne se perd. À bord, on fabrique, on s'éclaire, on se repose au feu ; une couchette en fait son chez-soi (H et le réveil y mènent, même en route), et qui quitte la partie à bord s'y retrouve. La couchette se pose aussi à terre, où le chez-soi reste le totem. La nuit, y dormir mène au matin : seul, ou quand tous les joueurs dorment en même temps, à terre ou à bord. Trois toisons et trois troncs font une voile : un vent, le même pour tous, tourne lentement au fil des jours ; dans le dos, il double la vitesse ou presque, et il ne ralentit jamais personne. Toile, herbe, fumée, vagues et nuages vont dans son sens. Radeaux sur la carte. `vehicles.json` garde les blocs, `rafts.json` reste lisible par les versions d'avant. Relief inchangé, protocole 37.
Lot 11b, « la pierre de passage », fait (conception : `docs/plan_jalon11.md` §4.2) : une fois la Pierre-Mère embrasée, l'établi taille deux vasques de pierre d'un coup, une pour chacune de deux bases. Devant elle, E mène à une autre de ses bases, ou à celle d'un ami qui nous a invités, à condition d'y être déjà venu ; à plusieurs, on choisit dans « Où aller ? ». Une petite barque flotte dans la vasque pour chaque lieu où elle mène celui qui la regarde ; elle accoste quand quelqu'un arrive. Rien à payer, rien à attendre ; on arrive debout, tourné vers la vasque, jamais à travers un mur (H non plus, désormais). Une petite coupe marque ces bases sur la carte. Le jeu l'annonce une fois, puis le conseille quand on a deux bases. Relief et formats inchangés, protocole 38. La seconde livraison du lot, « voyager entre les pierres de chemin rallumées », est faite aussi (version 0.15.0) : une option du monde, éteinte au départ, cochée sur sa fiche. D'une pierre rallumée qu'on a déjà trouvée, E mène à une autre ; on arrive debout, à quelques pas d'elle, tourné vers elle.
Retours de jeu, « l'arbre tombe, on sort de l'eau », fait (conception : `docs/plan_jalon11.md` §4.8) : un arbre qu'on coupe garde son dessin, son encoche se creuse du côté où l'on frappe, puis il tombe et laisse sa souche ; il ne tombe jamais sur ce qu'on a bâti, ni s'il porte quelque chose (un toit qui le touche ne le retient pas). De l'eau, on se hisse sur une rive, un ponton ou un radeau en route. Sous l'eau, neuf bulles disent le souffle ; à bout, on remonte seul, et seul *Voyage* y perd des forces, doucement. Relief inchangé, protocole 40.
Retours de jeu, « ce qui repousse », fait (version 0.15.0, conception : `docs/plan_jalon11.md` §4.8) : la souche laissée, un arbre abattu revient en trois jours, des tiges, un jeune arbre, puis l'arbre entier, qui grandit sous les yeux de qui est là, au matin pour qui a dormi. Prendre la souche, c'est dire non ; ce qu'on a posé à sa place le fait attendre. Les arbres abattus dans les mondes d'avant repoussent aussi. Relief et formats inchangés, protocole 44.
Retours de jeu, « la mer vivante », fait (version 0.16.0, conception : `docs/plan_jalon11.md` §4.9) : sous l'eau, des jardins et du sable nu, et des bancs de poissons, les mêmes pour tous, qui s'ouvrent devant un nageur et se referment. Le radeau monte et descend avec la houle, sans que l'horizon penche jamais (cela s'éteint dans la pause). En avançant, lâcher la barre, c'est se laisser porter par un courant qui longe les côtes ; à l'arrêt, c'est jeter l'ancre. Elle tombe aussi d'elle-même s'il n'y a plus de place ou si quelqu'un est à l'eau, et un radeau sans personne à bord ne bouge jamais. Relief et formats inchangés, protocole 45.
Lot 11c, « en main et sur soi », fait (version 0.18.0, conception : `docs/plan_jalon11.md` §4.3) : outils, provisions et longue-vue se mettent dans la barre, et chacun voit ce que tient l'autre ; le clic droit mange ou regarde au loin. Dans le sac, « Sur moi » : une lanterne de poche à la ceinture, qui éclaire autour de soi la nuit, et des bottes de marche, qui montent une marche d'un bloc sans sauter. Rien n'est nécessaire pour jouer, rien ne s'use. Relief et formats inchangés, protocole 47.
Histoire des Passeurs, premières énigmes, fait (version 0.15.0, conception : `docs/histoire.md`) : deux pierres de chemin par monde, au plus, ne demandent pas d'offrande. Celle du marais attend un chemin de mousse luisante, la nuit, de l'eau jusqu'à son pied ; celle de la forêt, un daguet moussu nourri, qui suit. Leur gravure les suggère, et en dit un peu plus à qui revient. Une énigme devenue impossible s'efface, l'offrande revient, et la Pierre-Mère n'en dépend jamais.

### Étape « grandes créatures » (après le jalon 11, sans numéro)
Trois créatures géantes et paisibles, une de chaque par monde : le dragon des cimes, endormi sous la mousse, que réveille la pierre de chemin la plus proche de lui quand on la rallume, et dont l'ombre passe ensuite sur l'île ; la tortue-île, un îlot qui se met en route quand on l'aborde ; le géant de mousse, qui traverse la forêt certaines nuits et s'arrête si on ne bouge plus près de lui. Elles donnent un moment et une page de carnet, jamais un objet, et ne changent jamais un bloc. Option du monde « Grandes créatures », cochée au départ.
Première livraison, « le dragon des cimes », faite (version 0.17.0) : il dort sous la mousse près d'une pierre de chemin ; la rallumer, puis être là de jour, le réveille, et il ouvre les yeux quand on le regarde. Ensuite il vole : son ombre passe sur chacun l'après-midi, le soir il se pose près d'une pierre rallumée. On marche sur son dos quand il est couché ; il ne se couche jamais dans ce qu'on a bâti. L'option est cochée d'avance dans un monde neuf, éteinte dans un monde d'avant, où elle s'allume sur sa fiche. Relief inchangé, protocole 46.
Deuxième livraison, « le géant de mousse », faite (version 0.19.0) : une nuit sur trois, et la première nuit que chacun passe en forêt, il traverse les arbres à grands pas lents ; qui ne bouge plus près de lui le voit s'arrêter, se pencher et ouvrir ses mains pleines de lucioles. À l'aube, il s'assied et devient une butte de mousse. Relief inchangé, protocole 48.
Troisième livraison, « la tortue-île », faite (version 0.20.0) : au large, un îlot et trois plus petits qui ne sont pas sur la carte. Quand on y pose le pied, il lève la tête et se met en route, ses petits derrière lui, tout autour de l'île. On marche sur son dos ; qui saute à l'eau, elle l'attend et lui tend une nageoire ; le radeau appelé vient à côté d'elle. Relief inchangé, protocole 49. Restent la confiance et le vol sur le dos du dragon : le jeu n'en dit rien tant qu'ils ne sont pas là.
Conception : `docs/plan_creatures.md`. Les jalons 11 à 15 gardent leur numéro et leur contenu.

### Jalon 12 : ambiance sonore
Sons des pas, des blocs, de l'eau, ambiance par biome, jour et nuit ; chant des pierres de chemin.
Première écoute faite (version 0.15.0, état et reste : `docs/plan_jalon12.md`) : tous ces sons, calculés par le jeu. L'avis de la personne règle la suite.

### Jalon 13 : serveur dédié et mods serveur
Serveur sans affichage sur un VPS, administration écrite avec l'interface des mods serveur (petite, stable, versionnée).

### Jalon 14 : packs
Atlas agrandi et réglages du rendu dans la définition des blocs, registre de contenu, packs de contenu (caisses fantômes, formats inertes, téléchargement depuis l'hôte), puis packs « monde ».

### Jalon 15 : modes de jeu et dangers (options du monde)
Idée retenue pour plus tard, à concevoir le moment venu. On ajoute des préréglages de monde plus exigeants, choisis à la création, en plus de *Balade* (aucun risque) et de *Voyage* (forces, chutes et évanouissement, jamais de mort) :
- *Aventure* : quelques risques. Des créatures hostiles peuvent apparaître pour voler un objet ou faire s'évanouir.
- *Hardcore* (nom à choisir) : on peut mourir, et la mort coûte vraiment.

Des options s'activent séparément :
- « Dragons farouches », décochée partout au départ : le dragon des cimes défend sa montagne (vent et gravier, jamais de feu) contre qui insiste ; s'arrêter ou partir suffit toujours ; il ne casse jamais une construction et ne fait jamais perdre un Passeur (`docs/plan_creatures.md` §7) ;
- bêtes qui peuvent mourir, la chasse qui abat (règle `waystone:hunting`, réservée sans code au jalon 10) ;
- ennemis qui apparaissent pour voler ou pour tuer.

Le pilier chill reste celui du défaut :
- *Balade* reste le préréglage par défaut et celui des mondes existants ;
- un monde ne devient jamais plus dur sans que l'hôte l'ait choisi.

Ce qui existe déjà et servira de socle :
- les règles du monde, stockées comme préréglage (jalon 8) ;
- le corps calculé par le serveur et l'évanouissement (jalon 10) ;
- les bêtes simulées par le serveur et envoyées à chaque joueur selon sa zone (jalon 10).

À trancher :
- ce que coûte une mort (objets laissés sur place et récupérables, ou partie finie pour ce Passeur en *Hardcore*) ;
- où et quand apparaissent les hostiles (la nuit, loin des bases et des pierres allumées ?) ;
- la protection des bases contre eux ;
- ce qu'ils peuvent voler ;
- le repeuplement des bêtes tuées : il faudra sauvegarder les bêtes mortes comme des écarts à la seed, ce que le jalon 10 ne fait pas encore.

### Ensuite
Polish ; code de mod côté joueur seulement si un besoin réel apparaît.

## 9. Installation sur Mac

### Prérequis
- Git, Node.js (pour le MCP), Claude Code

### Étapes

1. **Installer Godot 4 officiel** (4.4.1 ou plus) depuis godotengine.org, ou :
   ```bash
   brew install --cask godot
   ```

2. **Créer le projet** dans Godot (renderer Forward+), puis :
   ```bash
   cd ~/chemin/du/projet
   git init
   ```

3. **Ajouter Voxel Tools (GDExtension)** : télécharger l'édition GDExtension depuis la page releases de github.com/Zylann/godot_voxel, copier le dossier `addons` fourni à la racine du projet, relancer Godot.

4. **Si macOS bloque la bibliothèque** (message « développeur non identifié ») :
   ```bash
   xattr -dr com.apple.quarantine addons/
   ```

5. **Récupérer la démo de référence** (pour s'en inspirer, pas pour travailler dedans) :
   ```bash
   git clone https://github.com/Zylann/voxelgame
   ```
   La scène `blocky_game` montre un terrain façon Minecraft. Elle peut nécessiter l'édition module ; on l'utilise comme lecture de code.

6. **Brancher le MCP Godot dans Claude Code** :
   ```bash
   claude mcp add godot \
     -e GODOT_PATH=/Applications/Godot.app/Contents/MacOS/Godot \
     -- npx @coding-solo/godot-mcp
   ```

7. **Créer `CLAUDE.md`** à la racine (voir section 10).

### Plan B
Si la GDExtension pose problème : télécharger un build « Godot + Voxel Tools » (édition module) depuis les releases ou les artefacts GitHub Actions macOS du dépôt, et pointer `GODOT_PATH` dessus. Attention : il faudra alors des templates d'export personnalisés pour distribuer le jeu.

## 10. CLAUDE.md de départ

```markdown
# Projet jeu voxel

## Stack
- Godot 4 (GDScript), Voxel Tools en GDExtension
- Multijoueur haut niveau de Godot (ENet), serveur autoritaire

## Règles
- Le solo passe toujours par un serveur local. Jamais de logique de jeu côté client seul.
- Toute action qui modifie le monde passe par le serveur (RPC), qui valide puis diffuse.
- Code partagé dans core/, logique serveur dans server/, rendu et saisie dans client/.
- Pas de nombres magiques : ids de blocs et constantes dans core/.
- Après chaque modification, lancer le projet via le MCP et vérifier qu'il n'y a pas d'erreur.
- Un commit Git par étape fonctionnelle, message en français.

## Jalon en cours
Jalon 0 : terrain plat en blocs affiché, joueur qui se déplace.
```

## 11. Questions ouvertes

- Taille finale du monde et distance d'affichage sur un Mac moyen
- Style visuel : **mid-poly** (décidé), approche retenue au jalon 7 : prototype C « détails et végétation » avec l'eau de A et les blocs à motif de B
- Relief : **sans cubes visibles** (décidé) : pentes et falaises au lieu de marches, allure « aventure peinte » choisie. Voir « Étape relief sans cubes » au §8
- Nombre de joueurs visé en multi (2 à 4 ? 8 ? plus ?)
- Combat : **oui** (décidé), au minimum les actions sur les animaux (jalon 10)
- But du jeu, personnage et mods : **décidés** (§5 bis et `docs/but_personnage_mods.md`)
- Distribution des mods (dossier, itch.io, Steam Workshop, mod.io), code source et licence : à décider au jalon 14
- ~~Nom du jeu~~ : **Waystone** (décidé)
