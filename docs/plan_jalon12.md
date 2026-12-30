# Jalon 12 « Ambiance sonore » : plan de construction

But du jalon (cadrage §8) : « Sons des pas, des blocs, de l'eau, ambiance par
biome, jour et nuit ; chant des pierres de chemin. » L'île est muette
aujourd'hui. On lui donne une voix **douce**, fabriquée par le jeu lui-même, qui
n'est jamais une règle et jamais la seule façon d'apprendre quelque chose.

En une phrase : **un catalogue de sons en données, des sons calculés par du code
au premier lancement, un seul nœud côté client qui les joue d'après ce que le jeu
sait déjà, et rien de nouveau sur le réseau.**

## État : le socle est fait, première écoute en cours

Ce qui suit l'emporte sur le reste du plan, écrit avant le radeau habité, les pierres de
passage, l'arbre qui tombe, la nage et la terre ronde.

- **Fait** : 105 sons calculés (`content/waystone/sons.json`, `client/sound/`), banque
  gardée dans `user://cache/sons.bin`, bus, écran « Son » (menu et pause), pas, nage,
  plongée, se hisser, prendre et poser à terre comme à bord, l'arbre du premier coup à la
  chute, vent, feuillage, mer, nuit, sous l'eau, sous terre, feux, radeaux, pierres
  endormies, rallumées et leur allumage, voix des bêtes, pas du géant de mousse, carnet, sac,
  photo.
- **Autrement que prévu** : les sons se calculent dans un fil à eux (`SoundKeeper`), pas dans
  la file du moteur (§4.3) : elle retiendrait le jeu, à l'entrée d'un monde comme à la
  fermeture ; aucun son n'est envoyé ni décidé par le serveur (protocole
  inchangé) ; un pas sur deux de ceux des jambes (`WS.SOUND_STEP_WALK`), sinon plus de
  quatre par seconde ; les bêtes n'appellent que dans leurs heures ; `tools/ecoute.gd` remplace
  `tools/sound_sheet.gd` et enregistre le vrai jeu, sans carte son.
- **Pas fait** : occlusion par les murs (§3.4), écho des grottes, sous-titres des sons
  (§4.10), lucioles des pierres endormies (§4.11), musique (§4.12), essai réseau propre au
  son (§6.5). Le coût n'est pas mesuré sur un vrai Mac.
- **Reste à la personne** : deux écoutes. Les niveaux ont été réglés sur des mesures ;
  seul son avis dit si c'est doux.

Décisions déjà prises que ce plan respecte :

- le serveur décide des règles, le client affiche ; un son est de l'affichage ;
- bêtes : « des chants et des appels, **jamais un cri de douleur ou de
  détresse**, même frappées » (`docs/plan_jalon10.md` l. 555-557) ;
- chant des pierres « plus fort au fil des rallumages » et lucioles des pierres
  endormies, reportés ici (`docs/plan_jalon9.md` l. 1482,
  `docs/but_personnage_mods.md` l. 363) ;
- packs : formats inertes seulement (JSON, PNG, plus tard glTF et OGG ;
  `docs/cadrage.md` l. 65), jamais `.tres` ni `.tscn` ;
- un état ne se lit jamais par un seul sens (l'équivalent, pour le son, de
  « jamais par la couleur seule ») ;
- jeu original : aucun son, motif ou thème repris d'un jeu existant.

Conventions de ce document :

- **Protocole : +0.** Quand une option le changerait, c'est écrit « +1 », jamais
  un numéro : l'ordre des jalons peut bouger.
- **« j »** est l'unité de taille des plans 8 à 10. Elle sert à comparer les
  étapes et les jalons entre eux ; ce n'est pas une promesse de délai.
- Les lignes citées sont celles de la copie figée (jalon 10 aux étapes 1 et 2).
  Le code bougera d'ici là : chercher d'abord le nom, la ligne ensuite.
- « à mesurer » : non vérifié ici, avec l'étape qui le vérifie.
- « Socle commun » : la courte étape faite juste après le jalon 10, décrite avec
  tout ce que plusieurs jalons partagent dans `ordonnancement.md` (§3 et §4).

---

## 1. But, et ce que vit le joueur

### 1.1 Seul

1. **Au menu.** Le bouton « Son… » ouvre les volumes. Pendant ce temps, au
   premier lancement seulement, le jeu calcule ses sons en arrière-plan. Rien
   n'attend : un son pas encore prêt n'est simplement pas joué.
2. **À l'arrivée, sur la plage.** Un ressac lent, du côté de l'eau : on tourne la
   tête, il passe d'une oreille à l'autre. Les pas crissent sur le sable, puis
   deviennent sourds sur l'herbe.
3. **En montant.** Le vent prend de la place, les feuillages s'effacent. Sous un
   toit, tout s'adoucit. Dans une galerie, le vent disparaît, les pas résonnent un
   peu, une goutte tombe de temps en temps.
4. **En creusant.** La pierre claque, la terre s'effrite, le feuillage froisse, le
   verre tinte. Poser rend un son plus court et plus plein que casser. Casser vingt
   blocs de suite ne donne jamais vingt fois le même son.
5. **Près d'une pierre endormie.** Un souffle à peine audible, au moment où le jeu
   annonce la pierre. On la rallume : une montée de 1,5 s avec la spirale, une
   gerbe claire de 2 s avec le rayon, puis elle **chante** : une note tenue, propre
   à son biome.
6. **Près de la Pierre-Mère.** Elle chante les notes des biomes déjà rallumés,
   ensemble. Avec les cinq, c'est un accord complet. On *entend* son voyage se
   remplir.
7. **La nuit.** Les oiseaux se taisent, les insectes prennent le relais, le feu de
   camp crépite. Le chant des pierres porte plus loin.
8. **En *Voyage*.** Tomber fait un choc sourd du sol, pas un cri. S'évanouir éteint
   le son avec l'écran, puis le monde revient doucement.

### 1.2 À plusieurs

- On entend les pas des autres jusqu'à 15 blocs environ, leurs blocs cassés et posés
  jusqu'à 29, leur radeau, leurs mains quand ils applaudissent, leur repas.
- Une pierre rallumée par un ami s'entend jusqu'à 90 blocs environ ; plus loin, le rayon
  et le carnet le disent comme aujourd'hui.
- Tout le monde n'entend pas **exactement** la même chose : chacun calcule ses sons
  d'après ce qu'il voit. Les appels des bêtes sont calés sur l'heure du monde : deux
  amis côte à côte entendent le même daguet à peu près au même instant.
- Personne ne peut faire de bruit chez les autres autrement qu'en agissant : il n'y
  a **aucun message « joue ce son »**.
- Un joueur sans son, ou d'une version sans ce jalon, joue normalement avec les autres.

### 1.3 Ce que le jalon ne fait pas

- Pas de voix parlée ni de discussion vocale.
- Pas de musique d'ambiance continue. Au plus, de très courtes phrases rares
  (étape 10, facultative).
- Pas de bruit qui attire ou fait fuir une bête : elles réagissent à la distance et
  à l'allure, calculées par le serveur, comme au jalon 10.
- Pas de météo (pluie, orage) : elle n'existe pas dans le jeu.
- Pas de sons ajoutés par un pack (jalon 14) ; le format est prêt pour eux.

---

## 2. Ce que j'ai vérifié

### 2.1 Dans le code du jeu (copie figée)

**Rien n'existe encore pour le son**
- Recherche de `AudioStream|AudioServer|AudioListener|AudioEffect|.ogg|.wav|.mp3`
  dans tout le dépôt : **aucun résultat**, aucun fichier son, pas de section
  `[audio]` dans `project.godot`.
- Un seul autoload, `Session` (`project.godot`, section `[autoload]`).

**Ce que le client sait déjà, et qui suffit pour le son**

| Son | Donnée existante | Où |
|---|---|---|
| Bloc cassé ou posé | signal `block_changed(pos, block_id)` : émis en solo, chez l'hôte, à la prédiction et à la réception ; **ne donne pas l'ancien bloc** | `world/world.gd:9`, `:89-101` |
| Prédiction, refus | `_predict` (client distant seulement) ; `_reject` renvoie le vrai bloc | `client/block_interaction.gd:325` ; `server/game_server.gd:1346` |
| Mes pas | `velocity` (sans la vitesse du radeau), `is_on_floor()`, `in_water`, `flying`, `waiting_for_terrain` | `client/player.gd:129-178`, `:520-569` |
| Pas des autres | vitesse propre lissée (le radeau qui les porte n'y est pas), sol et eau sondés | `client/remote_player.gd:189`, `:257-297`, `:360-383` |
| Moment où le pied touche | phase du pas, 0 à 1 ; contact à **0,25 et 0,75** (corps au plus bas quand `sin` = ±1) | `client/avatar/passeur.gd:468`, `avatar_motion.gd:521-534` |
| Gestes des autres | `receive_player_gesture` (actions acceptées seulement) | `scenes/game.gd:287` |
| Émotes | `receive_player_emote` ; claquements à `CLAP_RATE` 2,5 par seconde | `scenes/game.gd:297` ; `avatar_motion.gd:170` |
| Contrée | `Journal.region_of(biome, continentalité, pieds, sol)`, `""` près des côtes | `core/journal.gd:298` |
| Jour et nuit | `SkyController.daylight` (0 à 1), `time`, signaux `announced` et `dawn` | `client/sky_controller.gd:13-30` |
| Eau proche | toute l'eau du relief est sous `SEA_LEVEL` (64) : une colonne se lit en un bloc | `world/world_shape.gd:262-264` |
| Toit | `Player.is_covered()` | `client/player.gd:219` |
| Rayon voxel natif | `get_voxel_tool().raycast` ; l'eau n'a pas de boîte, le rayon la traverse | `client/camera_rig.gd:367-372` ; `world/block_library.gd:303-308` |
| Feux, lanternes | `ChunkEdits.find_lights_near` (index des seules sources) | `world/chunk_edits.gd:275` ; modèle `client/block_lights.gd` |
| Pierres | copie complète chez chaque client : `stones`, `lit`, `biome`, `top()`, `mother.heart()` | `core/waystones.gd:41-140` |
| Allumage | `receive_waystone(…, "lit")`, `receive_mother(…, "lit")` ; 1,5 s puis 2 s | `scenes/game.gd:472`, `:495` ; `core/constants.gd:720-721` |
| Radeaux | nœuds `Raft` lissés, `driver_peer` | `vehicles/raft.gd:15`, `:143-155` |
| Corps | `receive_body` (cause `fall`…), `receive_fainted` | `scenes/game.gd:513`, `:530` |
| Bêtes | activité de chaque bête dans l'instantané (étape 4 du jalon 10, pas encore construite) | `docs/plan_jalon10.md` §3.4 |

**Contraintes trouvées**
- `RemotePlayer` n'est **pas animé** hors de l'écran sans ombre
  (`client/remote_player.gd:303-321`) : le son des pas ne doit pas dépendre de
  l'animation.
- La cadence des pas est élevée : cycle de 2,0 blocs à 4,5 blocs/s, soit **4,5
  contacts par seconde** en marchant et 5,2 en courant (cycle de 2,9 à 7,5 blocs/s).
  Les pas doivent être courts et discrets.
- Casser se répète toutes les 0,22 s (`WS.BLOCK_ACTION_REPEAT`, l. 278) et la hache
  du jalon 10 fait tomber toute une colonne dans la même image.
- `ConfigFile` garde les sections et clés qu'il ne connaît pas ; un profil illisible
  n'est jamais réécrit (`core/session.gd:182-216`). `set_option` relit et réécrit
  tout le profil à chaque appel (`:101-107`) : à ne pas faire à chaque pixel d'un
  curseur.
- La Pierre-Mère parle « en mots, jamais un compte », et le nombre de pierres du
  monde n'est jamais dit (`client/journal_panel.gd:17-29`) : le son ne doit pas le
  trahir non plus.
- Les réglages de qualité sont testés complets et ordonnés
  (`tests/run_tests.gd:3666-3692`) ; les clés de `Blocks.DEFS` ne sont pas limitées
  par un test : ajouter `sound` ne casse rien.
- `tools/run_tests.sh` échoue sur toute ligne commençant par `ERROR:`. Une lecture
  audio encore active à la fermeture peut laisser des ressources en usage : le nœud
  du son doit tout arrêter en quittant (risque 4).
- `World.apply_block_change` est aussi appelé par le serveur à la pose des pierres
  (`server/waystone_keeper.gd:342`), avant l'arrivée du joueur : pas de son sans
  joueur local.

### 2.2 Dans Godot 4.8 (sources publiques de l'étiquette `4.8-stable`, lues)

Rien n'a été exécuté : la machine mesurait le jalon 10. Ces points viennent des
sources du moteur ; l'étape 1 les confirme en marche.

| Fait | Conséquence |
|---|---|
| `--headless` prend le pilote audio **Dummy** (`main/main.cpp`). Ce pilote **mélange vraiment**, en temps réel, dans un fil (`servers/audio/audio_driver_dummy.cpp`) | Sans carte son, on peut lire les crêtes des bus et **enregistrer le mélange** (`AudioEffectRecord` sur Master) |
| `--write-movie x.png` écrit les images **et un `.wav`**, à pas fixe (`servers/movie_writer/`) | Deuxième moyen, indépendant de la vitesse de la machine ; demande un rendu (`xvfb-run`) |
| L'auditeur est la **caméra courante** de la vue, sauf si un `AudioListener3D` est actif (`audio_stream_player_3d.cpp`, `camera_3d.cpp`) | Un `AudioListener3D` évite que V (troisième personne) change le volume de ses propres pas |
| Avec `area_mask` ≠ 0, chaque lecteur 3D fait une requête physique à chaque pas de physique | `area_mask = 0` sur toutes nos voix |
| Le filtre par voix (`attenuation_filter_*`) ne s'applique que si le son est affaibli par la distance | Il ne peut pas servir à étouffer un son proche : on passe par un **bus étouffé** |
| Changer de bus en cours de lecture est fondu par le serveur audio | L'occlusion d'une boucle ne claque pas |
| Atténuation = `20·log10(unité/distance)`, plafonnée, puis × `(1 − distance/max)` | On peut calculer **avant** de jouer si un son serait audible |
| `AudioStreamWAV` accepte des données calculées, `loop_end` exclusif ; `save_to_wav` existe | Synthèse, boucles et export pour écoute, sans outil externe |
| `AudioEffectStereoEnhance.pan_pullout = 0` : mono (documentation) | Option mono en un effet |

### 2.3 Petits calculs faits

- **Budget de sons** : environ 207 sons courts (83 s à 22 050 Hz, 3,7 Mo) et 16
  boucles (140 s à 16 000 Hz, 4,5 Mo) : **4,1 millions d'échantillons, 8,1 Mo**.
- **Temps de calcul en GDScript** : inconnu. À 2 µs par échantillon, 8 s sur un fil
  et 2,7 s sur trois ; à 5 µs, 20 s et 7 s. D'où une **porte de décision** à
  l'étape 1.
- **Couture d'une boucle** : fondu à puissance constante de la queue sur la tête
  (0,5 s) sur un bruit filtré. Le saut à la jonction passe de 0,117 à 0,003 (saut
  interne courant : jusqu'à 0,25) et le niveau reste égal (0,185 contre 0,180).
- **Portées** (formule du moteur) : l'atténuation seule vaut −34 dB pour un pas à 16
  blocs, −26 dB pour un bloc à 24, −30 dB pour une bête à 40, −28 dB pour un allumage
  à 80. **Il faut y ajouter la crête du son** (−20, −14, −20 et −12 dB) : le total est
  de −51 à −53, −40, −50 et −40 dB. Avec le seuil de −50 dB (§4.9), on entend donc
  vraiment un pas jusqu'à **15** blocs, un bloc jusqu'à **29**, une bête jusqu'à **40**,
  un allumage jusqu'à **90**. La portée du catalogue (18, 32, 48, 96) est une coupure,
  pas la distance où l'on entend.

---

## 3. Les approches comparées, puis le choix

### 3.1 D'où viennent les sons ?

| | A. Synthèse par code ★ | B. Banques libres | C. Génération payante |
|---|---|---|---|
| Principe | une « recette » en JSON (bruit filtré, modes de résonance, grains, enveloppes), calculée par le jeu | fichiers enregistrés par d'autres, choisis et retouchés | un service fabrique le son à partir d'une phrase |
| Fichiers à fournir | aucun (un JSON lisible) | 150 à 220 fichiers | 150 à 220 fichiers |
| Licence | aucune : le son est à nous | à vérifier et **citer fichier par fichier** | selon l'abonnement et ses conditions, à relire à chaque changement |
| Compte, coût | aucun | parfois un compte gratuit | compte et crédits ; **ni l'un ni l'autre n'est supposé acquis** |
| Réalisme | bon pour pas, chocs, vent, eau, feu, insectes, cristaux ; moyen pour les bêtes | le meilleur | bon, inégal d'un son à l'autre |
| Cohérence | très bonne : même « grain » partout, accordé au style facetté | faible sans long travail de mixage | moyenne |
| Variations | gratuites | un fichier par variation | des crédits par variation |
| Originalité | certaine | un même son peut se trouver dans d'autres jeux | difficile à prouver |
| Réglage par quelqu'un qui n'entend pas (le constructeur) | on règle des nombres, on mesure, on fait écouter | impossible de choisir à l'oreille | impossible de choisir à l'oreille |
| Faisable dans le conteneur | oui | non aujourd'hui : les sites essayés sont bloqués par le réseau de la session | non sans compte |
| Taille du dépôt | quelques dizaines de Ko | 5 à 15 Mo | 5 à 15 Mo |
| Risque principal | un son « électronique » | licence oubliée ou incompatible | coût, conditions, ton générique |

**Choix : A ★**, avec une porte de sortie son par son. Chaque entrée du catalogue
donne **soit** une recette, **soit** un fichier. Si l'écoute (étape 11) rejette un
son que la synthèse n'arrive pas à rendre, on le remplace par un fichier libre sans
toucher au code. Les bêtes sont les candidates les plus probables.

**Règles si un fichier de banque entre un jour (B)**

- licences acceptées : **CC0** (sans crédit obligatoire, cité quand même) et
  **CC-BY** (crédit obligatoire) ; refusées : toute variante **NC** (pas d'usage
  commercial) ou **ND** (pas de modification), et tout fichier sans licence claire ;
- une ligne par fichier dans `content/waystone/sons/LICENCES.json` : fichier, titre,
  auteur, adresse, licence, date, retouches ; un test refuse un fichier sans ligne ;
- un écran « Crédits » dans le menu dès le premier fichier CC-BY.

| Banque | Licence annoncée | À savoir |
|---|---|---|
| [Kenney](https://kenney.nl/assets/interface-sounds) (interface, chocs) | CC0 | crédit facultatif ; sons très courants dans les petits jeux |
| [Freesound](https://freesound.org/help/faq) | au choix de l'auteur : CC0, CC-BY, CC-BY-NC | à filtrer sur CC0 et CC-BY ; compte gratuit pour télécharger |
| [Lots Sonniss GDC](https://sonniss.com) | libre de droits, usage commercial, sans crédit ; interdiction rapportée d'entraîner une IA avec | licence propre à chaque année ; redistribution des fichiers bruts à vérifier avant de les mettre dans un dépôt public |

Ces trois lignes viennent d'une recherche web, pas des pages de licence elles-mêmes
(inaccessibles d'ici). **À relire sur chaque fichier retenu.**

**C** n'est pas écarté pour toujours : c'est la question 2. Aucun service n'a été
appelé et aucun tarif n'est avancé ici.

### 3.2 Quand calculer les sons ?

| | A1. Au premier lancement, puis cache ★ | A2. À l'avance, fichiers dans le dépôt | A3. En direct, note à note |
|---|---|---|---|
| Principe | des fils calculent tout pendant le menu ; résultat gardé dans `user://cache/` | `tools/` calcule et on range les `.wav` dans le dépôt | `AudioStreamGenerator` rempli à chaque image |
| Coût en jeu | nul une fois prêt | nul | un calcul GDScript permanent : exclu |
| Dépôt | JSON seul, différences lisibles | ~8 Mo de plus à **chaque** réglage | JSON seul |
| Faiblesse | attente la première fois | historique Git lourd | coupures au moindre ralentissement |

**Choix : A1 ★.** A3 est exclu. **A2 est le repli** si la porte de décision échoue :
le catalogue sait déjà lire un fichier, le passage coûte environ ½ j.

**Porte de décision (étape 1).** On garde A1 si, sur la machine de développement :
les sons de pas et de blocs sont prêts en **2 s** ou moins, tout en **10 s** ou moins,
sans image de plus de 33 ms au menu. Sinon : réduire d'abord la fréquence des boucles
(16 000 → 11 025 Hz) et le nombre de variantes (4 → 3), puis A2.

### 3.3 Qui décide qu'un son se joue ?

| | Message réseau « joue ce son » | Le client déduit de ce qu'il voit ★ |
|---|---|---|
| Réseau | +1, un message par son | **+0** |
| Triche, abus | un client peut inonder les autres | impossible |
| Écart entre joueurs | aucun | quelques dixièmes de seconde |
| Versions mêlées | exclues | un hôte d'avant ce jalon convient |

**Choix : le client déduit ★.** C'est la règle des animations du projet
(« déduites localement, jamais envoyées »).

### 3.4 Occlusion

| | Rien | Deux rayons voxels ★ | Propagation dans les blocs |
|---|---|---|---|
| Effet | un mur ne change rien | le son derrière un mur est plus sourd | le son contourne, passe par la porte |
| Coût | nul | deux appels natifs par contrôle | un parcours de volume par source |
| Défaut | on entend à travers la montagne | une porte ouverte sur le côté est ignorée | gros chantier |

**Choix : deux rayons ★.** Un rayon de l'oreille vers la source, un autre en sens
inverse. Les deux points touchés donnent l'**épaisseur** de l'obstacle ; aucun point,
le son est libre. Pour ne pas étouffer une bête derrière une bosse, on refait l'essai
en visant 1,5 bloc plus haut, et on garde le plus clair des deux.

---
## 4. Architecture, règles et données

### 4.1 Vue d'ensemble

```
content/waystone/sons.json      le catalogue : recettes, ambiances, appels
        |
client/sound/sound_catalog.gd   lecture, défauts, avertissements (pur)
        |
client/sound/sound_synth.gd     recette -> échantillons 16 bits (pur, sans nœud)
        |
client/sound/sound_bank.gd      fils de calcul, cache user://, flux prêts
        |
client/sound/sound_field.gd     LE nœud : voix, priorités, occlusion, journal
   ^        ^         ^        ^        ^
steps   blocks   ambience   stones   voices   ui        (petits « écouteurs »)
        |
client/sound/sound_mixer.gd     bus, volumes, effets
```

| Fichier (nouveau) | Rôle | Pur |
|---|---|---|
| `content/waystone/sons.json` | recettes et tables, clés `waystone:…` | données |
| `client/sound/sound_catalog.gd` (`SoundCatalog`) | lit, borne, avertit, fige (modèle : `core/animals.gd`) | oui |
| `client/sound/sound_synth.gd` (`SoundSynth`) | `render(recette, variante) -> PackedByteArray` | oui |
| `client/sound/sound_bank.gd` (`SoundBank`) | calcul en fils, cache, `stream(clé, variante)` | non |
| `client/sound/sound_mixer.gd` (`SoundMixer`) | crée les bus, applique volumes et effets | non |
| `client/sound/sound_settings.gd` (`SoundSettings`) | `--son=`, valeurs du profil bornées | oui |
| `client/sound/sound_field.gd` (`SoundField`) | seul à démarrer une voix ; journal des sons | non |
| `client/sound/step_tracker.gd` (`StepTracker`) | distance parcourue → pas, atterrissage, plouf | oui |
| `client/sound/block_sounds.gd` (`BlockSounds`) | (avant, après) → casser, poser ou rien | oui |
| `client/sound/ambience.gd` (`Ambience`) | contrée, jour, abri, eau → niveaux des nappes | oui, plus un relevé |
| `client/sound/stone_chant.gd` (`StoneChant`) | état des pierres → notes et niveaux | oui |
| `client/sound/beast_voices.gd` (`BeastVoices`) | activité, heure du monde → appels | oui |
| `client/sound/ui_sounds.gd` (`UiSounds`) | boutons, panneaux, notes du carnet | non |
| `client/sound_panel.gd` (`SoundPanel`) | panneau « Son » (menu et pause) | non |
| `client/sound_captions.gd` (`SoundCaptions`) | légendes à l'écran | non |
| `tools/sound_sheet.gd` | planche d'écoute (WAV, spectrogrammes), scènes sonores | outil |
| `tests/sound_tests.gd` | tests du son, appelés par `run_tests.gd` | tests |

**Tout est dans `client/`.** Le serveur dédié (jalon 13) n'en charge rien. Un test
lit les sources de `server/`, `core/`, `world/` et `vehicles/` et échoue s'il y
trouve `SoundField`, `SoundBank`, `AudioServer` ou `AudioStream`.

**Un seul point d'entrée** : `SoundField` est le seul à créer des lecteurs. Le reste
du jeu appelle deux fonctions, ou rien du tout s'il émet déjà un signal :

```gdscript
## Son placé dans le monde. Rend faux s'il n'est pas joué (trop loin, muet,
## pas prêt, plus de voix).
func play_at(key: String, at: Vector3, opts := {}) -> bool
## Son sans position (soi, interface).
func play_self(key: String, opts := {}) -> bool
## Boucle entretenue par son propriétaire à chaque relevé ; s'éteint en fondu
## si elle n'est pas réclamée pendant WS.SOUND_LOOP_STALE secondes.
func hold_loop(id: StringName, key: String, at: Variant, gain_db: float) -> void
## Chaque son joué ou écarté : {key, at, bus, gain_db, cause, played}.
signal sounded(event: Dictionary)
```

### 4.2 Le catalogue (`content/waystone/sons.json`)

Clés texte avec espace de noms, comme tout contenu. Une clé inconnue donne le
**silence**, avec un seul avertissement, jamais une erreur. Une valeur hors bornes est
ramenée dans ses bornes avec un avertissement. Un champ inconnu est ignoré sans
bruit : le fichier n'est jamais réécrit par le jeu.

```json
{
  "version": 1,
  "sounds": {
    "waystone:step.grass": {
      "bus": "effets", "variants": 4, "dur": 0.16, "peak": -20,
      "layers": [
        {"kind": "grains", "n": 7, "hz": [1800, 3600], "len": 0.012, "amp": 1.0},
        {"kind": "noise", "band": [500, 2400], "attack": 0.004, "decay": 0.09, "amp": 0.6}
      ]
    },
    "waystone:break.stone": {
      "bus": "effets", "variants": 2, "dur": 0.30, "peak": -14, "range": 32, "unit": 5,
      "legend": "bloc cassé",
      "layers": [
        {"kind": "modes", "hz": [310, 742, 1290], "decay": [0.09, 0.06, 0.04], "amp": 0.9},
        {"kind": "grains", "n": 14, "hz": [900, 2600], "len": 0.018, "spread": 0.22, "amp": 0.7}
      ]
    },
    "waystone:bed.shore": {
      "bus": "ambiance", "loop": 10.0, "rate": 16000, "peak": -30,
      "layers": [{"kind": "noise", "band": [120, 1400], "swell": [0.1, 0.3], "amp": 1.0}]
    }
  },
  "ambiences": { "waystone:forest": { "day": ["waystone:bed.leaves"], "…": "…" } },
  "movers":    { "waystone:raft": { "…": "…" } },
  "chants":    { "waystone:forest": { "note": 220.0 }, "…": "…" }
}
```

**Champs d'un son**

| Champ | Sens | Défaut, bornes |
|---|---|---|
| `bus` | `effets`, `ambiance`, `betes`, `pierres`, `interface`, `musique` | `effets` |
| `variants` | versions calculées | 1, de 1 à 6 |
| `dur` ou `loop` | durée d'un son court, ou d'une boucle | 4 s et 12 s au plus |
| `rate` | échantillons par seconde | 22 050 ; 11 025 à 32 000 |
| `peak` | crête en dB, après mise à niveau | −20 ; plafond par bus (§4.9) |
| `range`, `unit` | portée maximale et distance de référence, en blocs | 24 et 4 ; 128 au plus |
| `priority` | départage quand les voix manquent | selon le bus |
| `cooldown` | délai minimal entre deux départs de cette clé | 0,03 s |
| `legend` | mots de la légende à l'écran | `""` |
| `seen` | ce qui dit la même chose à l'écran (§4.10) | `""` = pur décor |
| `layers` ou `file` | une recette **ou** un fichier `.wav` ou `.ogg` du dossier du catalogue | obligatoire |

**Couches de synthèse** (petite liste codée ; l'originalité vient des réglages)

| `kind` | Ce que c'est | Sert à |
|---|---|---|
| `noise` | bruit filtré entre deux fréquences, enveloppe, houle lente | vent, eau, herbe, souffle |
| `grains` | petits éclats répartis au hasard | sable, gravier, feuilles, feu, cailloux |
| `modes` | quelques résonances qui s'éteignent | pierre, bois, verre, coquille |
| `tone` | note avec partiels et glissement de hauteur | chants, appels, interface |
| `reed` | note riche filtrée comme par un bec ou un museau | appels des bêtes |
| `drip` | bulle : note brève qui monte | gouttes, plouf, rame |

**Le hasard est réglé, pas tiré du monde.** Chaque variante part d'un hachage de sa
clé et de son numéro (`SeedUtil.hash_text`, déjà là). Le son ne dépend ni de la
seed du monde, ni du serveur, ni de l'heure.

**Hygiène imposée à chaque rendu**, quelle que soit la recette : moyenne retirée,
crête mise à niveau, 1 ms de montée et 5 ms de descente aux extrémités, couture de
0,5 s pour les boucles, valeurs bornées. Un son mal réglé reste doux.

### 4.3 La banque (`SoundBank`)

- Commun à tout le processus (statique, comme `BlockLibrary.get_shared_library()`) :
  une partie quittée puis relancée ne recalcule rien.
- Commence au menu, sinon à l'entrée en partie. Ordre : pas et blocs, interface, eau,
  pierres, ambiances, bêtes, musique.
- `WorkerThreadPool.add_group_task`, priorité basse, un son par tâche ; aucun nœud ni
  état partagé modifiable dans un fil. Les flux sont créés sur le fil principal, au
  plus deux par image. À la fermeture, on attend la tâche en cours.
- **Cache** : `user://cache/sons.bin`, en-tête JSON (version du calcul, empreinte
  SHA-256 du catalogue, fréquences, tailles) puis les échantillons. Écrit dans un
  `.tmp` au nom du processus, puis renommé : deux jeux ouverts ensemble ne
  s'abîment pas. Empreinte différente, fichier coupé ou illisible : on recalcule sans
  message d'erreur. Le cache peut être supprimé à tout moment ; ce n'est **pas** une
  sauvegarde.
- `stream(clé, variante)` rend `null` tant que le son n'est pas prêt.

### 4.4 Les bus

```
Master            limiteur (-1 dB), mono si demandé, volume général
├─ Monde          passe-bas sous l'eau, réverbération sous terre, fondu d'évanouissement
│   ├─ Effets
│   ├─ Etouffes     passe-bas 900 Hz : tout son derrière un mur
│   ├─ Ambiance
│   ├─ Betes
│   └─ Pierres
├─ Interface
└─ Musique
```

- Créés par code (`SoundMixer.ensure()`), une seule fois, par le menu puis par la
  partie. **Pas d'autoload, pas de `default_bus_layout.tres`, pas de section dans
  `project.godot`** : moins de fichiers partagés, et rien de magique dans l'éditeur.
- `Etouffes` sert à toutes les catégories (blocs, bêtes, pierres, pas). Le volume de
  la catégorie est alors appliqué à la voix, puisqu'elle quitte son bus.
- **Sous l'eau** (œil de la caméra dans un bloc d'eau) : passe-bas à 700 Hz sur
  `Monde`, en 0,2 s.
- **Sous terre** : réverbération légère, dosée par l'**enfermement** (part de huit
  directions et du plafond où un mur est à moins de 12 blocs ; un rayon par image, à
  tour de rôle). À zéro, l'effet est désactivé, pas seulement baissé.

### 4.5 Les réglages

**Profil local** (`user://profil.cfg`), nouvelle section `[son]` :

| Clé | Valeurs | Défaut ★ |
|---|---|---|
| `general` | 0 à 100 | 80 |
| `effets`, `ambiance`, `betes`, `pierres`, `interface`, `musique` | 0 à 100 | 100, 80, 80, 90, 60, 50 |
| `muet` | oui, non | non |
| `mono` | oui, non | non |
| `legendes` | oui, non | non |
| `arriere_plan` | `garder`, `baisser`, `couper` quand la fenêtre n'est plus devant | `baisser` (−12 dB) |

- `Session.get_sound_settings()` et `Session.set_sound_setting(clé, valeur)` suivent
  les règles du profil : valeur illisible → défaut avec un avertissement, clés
  inconnues gardées, profil illisible jamais écrasé.
- Le volume perçu suit le carré du curseur (`gain = v²`) ; 0 coupe le bus.
- Le curseur agit **tout de suite** à l'oreille, mais n'écrit le profil **qu'au
  relâchement** (`set_option` réécrit tout le fichier).
- Chaque curseur joue un exemple de sa catégorie au relâchement.
- **Au lancement** : `--son=oui|non|journal` (lu comme `--qualite=`, fonction pure
  `SoundSettings.parse_args`). `non` : aucun nœud, aucun calcul. `journal` : tout le
  chemin sauf les lecteurs et la synthèse ; c'est le mode des tests, des captures
  d'images et du test réseau.

**Panneau « Son »** (`client/sound_panel.gd`), le même au menu (bouton « Son… », à
côté de « Mon Passeur… ») et dans la pause (bouton « Son… », sous « Bras visibles »).
Construit par code comme `bag_panel.gd`. Au clavier : flèches pour régler, Échap pour
fermer. Pas de touche nouvelle.

### 4.6 Les pas (`StepTracker`)

- Entrées : vitesse propre, au sol, dans l'eau, en vol, temps écoulé. Sorties : `PAS`,
  `SAUT`, `ATTERRIT(force)`, `PLOUF(force)`, `BRASSE`.
- La phase avance de `vitesse × temps / cycle` avec les cycles existants
  (`AvatarMotion.stride_of`) ; un pas à **0,25 et 0,75**. Quand le Passeur est animé à
  cette image, on recopie sa phase (`Passeur.step_phase()`, un accesseur) : le son
  tombe quand le pied tombe. Sinon le calcul continue seul.
- Allure lente (moins de `AVATAR_WALK_MIN_SPEED`), vol, chargement, barre, assis :
  silence. Un déplacement de plus de 3 blocs en une image (retour à la base,
  évanouissement) remet tout à zéro, sans son.
- Un pas sur deux est 2 dB plus bas ; variante jamais identique à la précédente ;
  hauteur ±5 %, niveau ±1,5 dB.
- **Quel sol ?** Le bloc sous les pieds (`Blocks.sound_of`), ou `wood` sur un radeau
  (après le jalon 11 : le bloc de bord sous les pieds, lu dans la structure du radeau).
  Dans l'eau peu profonde : pas mouillés. Bloc inconnu : son neutre.
- Mes pas n'ont pas de position (`play_self`) : ils ne sautent pas d'une oreille à
  l'autre. Ceux des autres en ont une, coupée à 18 blocs, et coûtent une voix par
  joueur.

### 4.7 Les blocs

**Réglage `sound` dans `Blocks.DEFS`** (une matière, pas une clé de son) :

| Matière | Blocs | Caractère |
|---|---|---|
| `stone` | pierre, charbon, pierre taillée, briques, socle et pierres de chemin ; pierre de passage (jalon 11) | sec, clair |
| `earth` | terre, argile | mat, s'effrite |
| `grass` | herbe | froissement court |
| `sand` | sable | crissement fin |
| `mud` | boue | succion basse |
| `moss` | mousse luisante | sourd, moelleux |
| `snow` | neige | craquement étouffé |
| `leaves` | feuillage | bruissement |
| `wood` | tronc, planches, établi, totem, feu de camp | creux, chaleureux |
| `glass` | verre, lanterne | tintement doux, pas de bris aigu |
| `cloth` | coussin de plumes, feutre (jalon 10) ; voile, couchette (jalon 11) | presque muet |
| `shell` | mosaïque de nacre (jalon 10) | petits éclats clairs |
| `neutral` | bloc inconnu, matière absente ou inconnue | sourd |

L'air et l'eau n'ont pas de matière : l'eau a ses propres sons (§4.8).

- `Blocks.sound_of(id)` rend la matière (`neutral` par défaut). Les clés jouées sont
  `waystone:step.<matière>`, `waystone:break.<matière>`, `waystone:place.<matière>`.
  Une matière de pack (`monmod:resine`) sans son retombe sur `neutral`.
- Réglage `hum` (facultatif) : boucle d'un bloc posé (`campfire` →
  `waystone:hum.fire`). Un bloc à boucle doit être une source de lumière (testé) : on
  le trouve alors par `find_lights_near`, sans nouvel index.

**Nouveau signal, une ligne d'ancien bloc.** `World.apply_block_change` lit le bloc
montré avant de le changer, et émet `block_replaced(pos, avant, après)` **seulement
s'il a changé**, et **avant** `block_changed`, qui reste tel quel. C'est le seul changement
dans `world/`.

**`BlockSounds.decide(avant, après, contexte)`** (pur) :

| Cas | Son |
|---|---|
| solide → air ou eau | casser (matière d'avant) |
| air ou eau → solide | poser (matière d'après) |
| solide → solide (pierre qui s'allume, réconciliation) | rien : l'allumage a son propre son |
| confirmation d'une prédiction | rien : le bloc ne change pas, pas de signal |
| retour à l'ancien bloc d'une case que j'ai prédite, **pas encore confirmée** (refus) | rien : le serveur explique déjà le refus à l'écran |
| pas encore de joueur local, ou terrain en attente | rien |
| plus de 3 sons de la même matière en 0,25 s à moins de 8 blocs (colonne abattue) | les trois premiers, puis un seul « feuillage qui tombe » |

Pour reconnaître un refus, `BlockInteraction` signale chaque prédiction
(`predicted(pos)`), et la case est oubliée à sa confirmation (`block_changed` part même
si rien ne change). **L'ordre compte** : `_predict` appelle lui-même
`World.apply_block_change`, donc `block_changed` part dès la prédiction. `predicted(pos)`
s'émet **après** `_predict` (sinon la case est oubliée aussitôt et chaque refus fait un
son), et `block_replaced` **avant** `block_changed` (sinon le refus arrive sur une case
déjà oubliée). Chez l'hôte et en solo, rien n'est prédit : `predicted` ne part pas. Un
simple délai ne suffirait pas : poser puis casser au même endroit en une seconde doit
faire deux sons ; on compte donc les prédictions en attente par case.

### 4.8 Ce que chaque « écouteur » entend

**Eau.** Deux fois par seconde, 24 colonnes sur trois anneaux (3, 8 et 16 blocs) lues
à la hauteur de la mer. Le ressac est placé vers le barycentre des colonnes d'eau les
plus proches, son niveau suit leur nombre. Au large : une nappe plus grave, sans
position. Mare du marais : eau calme. Entrer dans l'eau : plouf selon la vitesse ;
nager : une brasse par demi-cycle.

**Vent.** Niveau = altitude au-dessus de la mer (0 à `SNOW_Y`, puis plein), plus
l'exposition des îlots, des cimes et du large, moins l'abri (`is_covered()` et
enfermement). Deux nappes (doux, altitude) en fondu. Rafales : lente variation du
niveau et de la hauteur calculée par le nœud, pour qu'une boucle de 10 s ne se
remarque pas.

**Contrées.** Relevées une fois par seconde par `Journal.region_of`, confirmées après
2 s, fondu de 4 s.

| Contrée | Le jour | La nuit |
|---|---|---|
| Plage | ressac, vent doux | ressac plus lent |
| Plaine | vent dans l'herbe, petits oiseaux espacés | insectes doux |
| Forêt | feuillage, oiseaux dans les branches | feuillage bas, un craquement de bois rare |
| Marais | eau calme, roseaux, bulles | insectes doux, gouttes |
| Montagne | vent, un caillou qui roule rarement | vent plus sourd |
| Îlots, large | vent, vagues | vagues |
| Cimes | vent d'altitude | vent d'altitude, presque seul |
| Côte (`""`) | la dernière contrée entendue, ressac en plus | idem |

- **Jour et nuit** : `SkyController.daylight` dose les deux colonnes, sans coupure. Une
  heure autour de l'aube, les oiseaux sont un peu plus nombreux.
- **Événements épars** (oiseau, goutte, caillou) : un tirage par tranche de temps du
  monde, haché ; jamais plus d'un toutes les 6 s ; placé au hasard entre 10 et 24
  blocs, jamais dans un bloc plein.
- **Une ambiance ne fait jamais entendre une bête du jeu qui n'est pas là** (pas de
  coassement dans un marais sans rainette) : oiseaux et insectes du décor ont un timbre
  à part.

**Pierres de chemin (`StoneChant`).** Cinq notes d'une même gamme (pentatonique de
ré), qui vont toujours bien ensemble :

| Biome de la pierre | Montagne | Forêt | Marais | Plaine | Plage |
|---|---|---|---|---|---|
| Note (Hz) | 146,8 | 220,0 | 246,9 | 329,6 | 370,0 |

- **Endormie** : un souffle sans note, à **20 blocs** au plus
  (`WAYSTONE_FOUND_DISTANCE`), la distance où le jeu l'annonce déjà. Le son ne révèle
  donc rien que l'écran ne dise.
- **Rallumée** : sa note et deux partiels, battement très lent (0,2 Hz). Portée 28
  blocs, 40 la nuit.
- **De plus en plus fort au fil des rallumages** : `+4 dB × (1 − exp(−n / 8))`, `n`
  étant le nombre de pierres rallumées du monde. La courbe se tasse toute seule : elle
  n'approche jamais un « total » et n'en trahit aucun.
- **Pierre-Mère** : les notes des biomes déjà rallumés, ensemble. Endormie, très bas
  (un simple souffle tant qu'aucun biome n'est rallumé) ;
  embrasée, l'accord entier, une octave en plus, 48 blocs.
- **Allumage**, lancé par `receive_waystone(…, "lit")` : montée de 1,5 s calée sur la
  spirale, gerbe de 2 s calée sur le rayon, puis la boucle entre en fondu. Pas de
  boucle avant la fin : on n'entend pas deux fois la note. La Mère : même forme, plus
  ample, puis l'accord.
- **Relire une pierre** (E) : une courte phrase sur sa note, chez soi seulement.
- **Aurore** : une nappe très basse qui suit `Aurora.strength`, comprise dans « Revoir
  l'aurore ».
- Au plus **trois** pierres sonnent à la fois, les plus proches.

**Radeau** (`movers`). Clapot dont le niveau suit la vitesse mesurée du nœud ; rame à
intervalle de distance quand quelqu'un est à la barre ; craquement de bois rare. Le
clapot d'un transport du jalon 11 n'a qu'une entrée à ajouter à la table. **Le reste
demande un peu de code**, à faire par le jalon qui passe en second :

- les blocs cassés et posés à bord ne passent pas par `World.apply_block_change` : leur
  message (`receive_raft_block`) doit appeler `BlockSounds` avec la position du bloc
  dans le monde ;
- un feu de camp à bord n'est pas dans `ChunkEdits` : `find_lights_near` ne le trouve
  pas, sa boucle suit la structure du radeau ;
- les murs d'une cabane de radeau n'étouffent rien (l'occlusion ne lit que le monde) :
  accepté ;
- monté, on entend les pas de la bête, pas les siens ; la montgolfière a son brûleur.

**Corps.** `fall` : choc sourd de la matière du sol, plus grave et plus fort que
l'atterrissage normal. Évanouissement : `Monde` descend à −60 dB en 0,3 s, reste muet
`BODY_FAINT_SCREEN_SECONDS` (2,5 s), remonte pendant le fondu de l'écran. Manger :
deux croquements doux. Aucun son de faim, aucun battement de cœur, aucune voix.

**Gestes et émotes.** Applaudir : deux mains, calées sur `CLAP_RATE`. Soigner ou
caresser : un froissement. Les autres émotes sont muettes.

**Interface.** Bouton, ouverture et fermeture d'un panneau, page tournée, trait de
crayon (entrée du carnet), case de la barre, fabrication réussie, photo, action
impossible chez soi. `UiSounds` écoute les signaux existants et relie les boutons à
leur apparition. Un message du serveur ne joue **pas** de son : il s'affiche.

**Bêtes (`BeastVoices`, après l'étape 4 du jalon 10).** Un champ facultatif `voice`
par espèce dans `animals.json` :

```json
"voice": {"call": "waystone:voice.moss_deer", "every": [25, 70], "when": "twilight",
          "content": "waystone:voice.moss_deer.content", "startle": "waystone:rustle.moss_deer"}
```

| Bête | Appel | Contente | Sursaut |
|---|---|---|---|
| Daguet moussu | souffle flûté, court, grave | deux souffles montants | froissement de feuilles |
| Outarde des prés | « oump » très bas | roulé doux | battement d'ailes |
| Rainette luisante | deux gouttes chantées | trois gouttes | petit plouf |
| Chèvre des crêtes | bêlement bref et rond | bêlement montant | cailloux qui roulent |
| Crabe des sables | cliquetis de pinces | cliquetis rapide | sable gratté |
| Sterne des îlots | deux notes hautes adoucies | trille court | battement d'ailes |
| Lagopède | roulement de gorge | gloussement | neige qui s'envole |
| Marsouin | souffle à la surface | souffle et clapot | plongeon |

- **Jamais un cri** : `startle` doit désigner une clé `…:rustle.…` (un bruit de
  corps), jamais une clé `…:voice.…`. Une donnée contraire est refusée avec un
  avertissement, et un test le vérifie pour chaque espèce.
- Un appel se décide par tranche de temps du monde et numéro de la bête (haché) :
  mêmes appels chez deux joueurs voisins, à la synchronisation de l'heure près.
- Une bête n'appelle que réveillée et tranquille, à moins de 48 blocs. Au plus un
  appel toutes les 2,5 s, toutes bêtes confondues.
- Chaque bête a sa hauteur propre (±6 %, hachée) : un troupeau n'est pas un écho.
- Espèce inconnue ou sans `voice` : muette. `core/animals.gd` lit et borne ce champ
  comme les autres ; il ignore déjà ce qu'il ne connaît pas.

### 4.9 Voix, priorités et niveaux

**Avant de jouer**, `SoundField` calcule le niveau à l'arrivée avec la formule du
moteur, **crête du son comprise**. Sous −50 dB, le son n'est pas joué et n'occupe
aucune voix.

| Priorité | Sons |
|---|---|
| 100 | allumage d'une pierre, chute, interface |
| 80 | mes pas, mes blocs |
| 60 | blocs des autres, radeau, plouf |
| 50 | bêtes |
| 40 | pas des autres |
| 20 | événements d'ambiance, musique |

Quand les voix manquent, un nouveau son remplace la voix de priorité plus basse ou, à
priorité égale, la plus faible. Sinon il est écarté. Les boucles ont leur réserve : 10
au plus (4 nappes, 1 ressac, 2 feux, 3 pierres ou radeaux, les plus proches).

**Niveaux visés** (crête à la source ; plafonds vérifiés par un test)

| Famille | Crête | Plafond |
|---|---|---|
| Nappes d'ambiance | −30 dB | −26 |
| Événements d'ambiance | −26 dB | −20 |
| Mes pas | −20 dB | −17 |
| Casser, poser | −14 dB | −11 |
| Bêtes | −20 dB | −16 |
| Chant d'une pierre | −24 dB | −20 |
| Allumage | −12 dB | −9 |
| Chute, plouf | −13 dB | −10 |
| Interface | −22 dB | −18 |

Aucun son ne surgit. Le limiteur de Master est une sécurité : il ne travaille pas en jeu normal.

**L'oreille.** Un `AudioListener3D` posé à la tête du Passeur, tourné comme la caméra.
En mode photo, il suit la caméra. Passer en troisième personne ne change donc pas le
volume du monde.

**Qualité** : deux clés de plus dans `WS.QUALITY_PRESETS` (complètes, ordonnées,
testées) :

| Clé | Basse | Moyenne | Haute |
|---|---|---|---|
| `sound_voices` (sons courts à la fois) | 14 | 22 | 32 |
| `sound_rays` (contrôles d'occlusion par seconde ; 0 : aucune occlusion) | 0 | 12 | 24 |

### 4.10 Accessibilité

**Rien ne passe uniquement par le son.**

- Chaque entrée du catalogue qui apprend quelque chose porte `seen` : ce qui le dit à
  l'écran. Un son sans `seen` est du pur décor. Un test lit une liste fermée de valeurs
  et vérifie les sons des familles « informatives ».

| Le son dit | L'écran le dit déjà par |
|---|---|
| une pierre est près d'ici | la pierre, le message à 20 blocs, la carte |
| une pierre s'allume | spirale, rayon, message, carnet |
| je suis tombé | voile, jauge, message |
| une bête est proche, alerte, contente | sa posture |
| quelqu'un arrive | son pseudo |
| la nuit tombe | le message, le ciel, la ligne du jour |
| action refusée | le message du serveur |
| la barre du radeau est tenue | le barreur, assis, la rame |

- **Légendes des sons** (option, coupées par défaut) : « un daguet appelle, à gauche »,
  en bas à gauche, trois lignes au plus, 3 s chacune, mêmes mots regroupés (« ×3 »).
  Direction en quatre mots (devant, derrière, à gauche, à droite), calculée d'après la
  caméra. Affichées aussi quand le volume est à zéro, et masquées en mode photo.
- **Mono** : pour qui n'entend que d'une oreille.
- **Confort** : pas de son pur et continu au-dessus de 1 500 Hz, très peu d'énergie
  au-delà de 6 000 Hz dans les boucles (acouphènes, hyperacousie), pas de pulsation
  régulière insistante.
- Chaque catégorie se règle ou se coupe seule.

### 4.11 Lucioles des pierres endormies (étape 9, facultative)

Reportées ici par le plan du jalon 9. C'est le **pendant visible** du souffle : trois
à cinq points de lumière lents autour d'une pierre endormie, la nuit, à 40 blocs au
plus. Un `MultiMesh`, position = fonction pure de l'heure et de la pierre, aucune
lumière réelle, dans les deux styles. Elles s'éteignent quand la pierre s'allume.

### 4.12 Musique très discrète (étape 10, facultative)

- Pas de morceau enregistré : des **phrases** de 4 à 9 notes, jouées par une « lame »
  synthétique (bois frappé, longue extinction), dans la gamme des pierres.
- Quatre occasions : l'aube, le soir, l'entrée dans une contrée **jamais vue**,
  l'embrasement de la Mère. Jamais deux phrases en moins de **6 minutes**.
- Écrite par règles (pas de grand saut, finit sur la note de la contrée), tirage
  haché : aucune mélodie connue recopiée. Un test compare la phrase aux règles.
- Curseur à part ; « Musique : 0 » la coupe sans rien enlever d'autre.

### 4.13 Sauvegardes, réseau, mondes existants

- **Monde** : aucun fichier nouveau, aucun champ nouveau, `SAVE_FORMAT_VERSION` et
  `WORLDGEN_VERSION` inchangés. Un monde d'avant sonne comme un monde neuf.
- **Profil** : section `[son]` (§4.5). Un profil d'avant prend les défauts. Un profil
  de ce jalon ouvert par un jeu plus ancien garde sa section.
- **Réseau : +0.** Aucun RPC ajouté ni modifié. Joueur avec son et hôte sans son, ou
  l'inverse, jouent ensemble.
- **Blocs inconnus** : matière `neutral`. **Bêtes inconnues** : muettes. **Pierres d'un
  pack absent** : elles ne sont pas envoyées aux clients, donc muettes.
- **Règle de jeu** : aucune ne lit un son ; un client qui change ses sons ne gagne rien.
- **Ce qui serait « +1 »** (hors du jalon) : une émote « siffler », un message qui
  pousserait un son chez les autres.

### 4.14 Constantes

Un seul bloc à la suite dans `core/constants.gd`, sous le titre « Son (jalon 12) » :
chemins, noms des bus, volumes par défaut, distances, durées des fondus, seuils
d'occlusion (0,2, 1,2 et 3 blocs → −3, −6 et −10 dB), cadences des relevés, plafonds
de crête, `SOUND_SYNTH_VERSION` (à augmenter quand le calcul change : le cache se
refait).

---
## 5. Performances

**Règle** : tout dépassement réduit le son, pas le jeu.

| Poste | Budget | Comment on le tient |
|---|---|---|
| `SoundField`, écouteurs, fil principal | 0,3 ms en moyenne, 0,8 ms au pire (8 joueurs, 40 bêtes) | relevés espacés (eau 2 Hz, contrée 1 Hz, bêtes 5 Hz, feux 2 Hz), jamais tous à la même image |
| Occlusion | 2 contrôles par image au plus, 4 rayons natifs chacun | `raycast` de Voxel Tools, pas de boucle GDScript ; une fois par son court, 4 Hz pour une boucle |
| Mélange (fil audio du moteur) | 3 % d'un cœur avec 32 voix | `area_mask = 0`, voix inaudibles jamais lancées, deux effets seulement sur `Monde` |
| Premier calcul des sons | pas et blocs en 2 s, tout en 10 s | fils, table de bruit partagée, sinus par récurrence, priorité basse |
| Lancements suivants | 150 ms, sans bloquer | un seul fichier lu dans un fil |
| Mémoire | 12 Mo | 22 050 et 16 000 Hz, mono, 16 bits |
| Cache sur disque | 10 Mo | un fichier, remplacé, jamais empilé |

- **Mesure** : `tools/sound_sheet.gd --banc` donne le temps de calcul par son, le total,
  et le coût du nœud dans une scène chargée (8 joueurs et 40 bêtes simulés). Le même
  banc, en plus court et avec des plafonds larges, est dans les tests.
- **8 joueurs** (`WS.MAX_PLAYERS`) est la référence. Les 16 d'un serveur dédié sont rejoués par
  l'étape 12 du jalon 13 ; les voix étant plafonnées, seuls les relevés augmentent.
- **Chez l'hôte**, le son s'ajoute à la simulation : c'est là qu'on mesure le pire cas.
- F3 gagne une ligne : « Sons : 9/22 voix · 6 boucles · forêt, jour · abri 40 % ».

**Ce qui se dégrade en premier**, sans réglage du joueur : si le nœud dépasse 1 ms
pendant 60 images de suite, l'occlusion s'arrête, puis les événements d'ambiance. Un
seul avertissement dans la sortie.

---

## 6. Tests

Les tests du son vont dans un fichier à part, `tests/sound_tests.gd`, appelé par une
seule ligne de `run_tests.gd` (13 582 lignes aujourd'hui, partagé par tous les
jalons). Ils tournent sans carte son : `--headless` choisit le pilote Dummy.

### 6.1 Catalogue et synthèse (purs)

- `sons.json` se lit sans aucun avertissement ; chaque clé a un espace de noms ;
  chaque son a une recette **ou** un fichier, jamais les deux.
- Valeurs fausses (texte à la place d'un nombre, bornes, couche inconnue, JSON coupé) :
  défaut et avertissement, jamais d'erreur ; fichier absent : le jeu reste muet et
  continue.
- **Même recette, même variante : mêmes octets**, sur le fil principal et dans un fil.
- Chaque son rendu est contrôlé sur ses échantillons :
  - durée à 2 % près, crête égale à `peak` à 0,5 dB près, sous le plafond de sa famille ;
  - moyenne sous 0,1 % de la pleine échelle ; aucun échantillon à la valeur maximale ;
  - premier et dernier échantillons proches de zéro (sons courts) ;
  - boucles : saut à la couture sous le 99,9e centile des sauts internes ; niveau des
    0,5 s de part et d'autre à 1,5 dB près ;
  - énergie au-dessus de 6 000 Hz sous 5 % pour les boucles.
- Les variantes d'un même son diffèrent (corrélation sous 0,9).
- **Les matières se distinguent** : pour les pas et les casses, deux matières diffèrent
  d'au moins un seuil sur la durée utile, la fréquence moyenne ou la brillance. C'est
  l'équivalent sonore de `SWATCH_CLOSE_GAP`. Un test ne dit pas « c'est beau », il dit
  « ce n'est pas le même ».
- Accord des pierres : cinq notes dans la gamme, toutes différentes ; un biome
  terrestre a sa note, sans exception.
- Tout fichier du dossier `sons/` a une ligne dans `LICENCES.json`, avec une licence
  de la liste.

### 6.2 Banque et réglages

- Cache : écrit puis relu à l'identique ; empreinte différente, fichier coupé, dossier
  non inscriptible : recalcul ou poursuite sans cache, aucune ligne `ERROR:`.
- Réglages : défauts, bornes, valeur illisible, clé inconnue gardée, profil illisible
  **jamais** réécrit, 0 = bus coupé ; un curseur glissé n'écrit qu'une fois.
- `SoundSettings.parse_args` : `oui`, `non`, `journal`, valeur inconnue signalée.
- Bus : créés une seule fois après deux appels, dans le bon ordre, envois corrects.

### 6.3 Règles de lecture (purs, puis en partie en mode `journal`)

- `StepTracker` : 45 blocs à la marche = 45 pas (±1) ; course, nage ; aucun pas à
  l'arrêt, en vol, à la barre, assis, porté par un radeau ; saut de position : aucun
  son ; atterrissage selon la hauteur ; contact à 0,25 et 0,75.
- `BlockSounds` : chaque ligne du tableau §4.7, dont prédiction confirmée (un son, pas
  deux), prédiction refusée (aucun son de plus, signaux émis dans l'ordre réel), poser
  puis casser aussitôt (deux sons), pierre allumée,
  colonne de 8 troncs (4 sons au plus).
- `Blocks.DEFS` : chaque bloc solide a une matière connue ; chaque matière a ses
  trois sons ; un bloc à `hum` est une source de lumière.
- `World` : `block_replaced` donne l'ancien et le nouveau bloc, et se tait quand rien
  ne change ; blocs chargés et non chargés ; id inconnu.
- Ambiance : chaque contrée de `Journal` a son entrée ; jour et nuit ; toit ; galerie ;
  large ; deux allers-retours sur une frontière ne font pas clignoter les nappes ;
  aucune clé `voice.` dans une ambiance.
- Pierres : rien au-delà de 20 blocs pour une endormie ; rallumée ; trois à la fois ;
  niveau croissant avec `n` et borné ; la Mère avec 0, 3 et 5 biomes ; pas de boucle
  avant la fin de l'allumage.
- Bêtes : chaque espèce du jeu a une voix valide ; **`startle` jamais une clé
  `voice.`** ; intervalles ; mêmes appels pour deux horloges décalées de 0,2 s ;
  inconnue muette.
- Voix : jamais plus que `sound_voices` ; un allumage passe devant un pas ; un son
  inaudible n'est pas lancé.
- Distances audibles, crête comprise : un pas s'entend à 12 blocs et plus à 18, un bloc à
  24, une bête à 36, un allumage à 80 (sinon le catalogue est mal réglé).
- Occlusion : libre, mur d'un bloc, colline, bosse devant la source.
- **Rien par le son seul** : chaque clé informative a un `seen` de la liste fermée.
- Légendes : direction (quatre quadrants, caméra tournée), regroupement, trois lignes.
- Aucun fichier de `server/`, `core/`, `world/`, `vehicles/` n'emploie une classe audio.
- Fermeture : après une partie avec boucles, plus aucun lecteur actif, et aucune ligne
  `ERROR:` à la sortie.

### 6.4 Le mélange, sans carte son

Un seul test complet, en `--headless`, avec le vrai lecteur (`--son=oui`) :

1. `AudioServer.get_driver_name()` vaut `Dummy` ;
2. un bloc cassé fait monter la crête du bus `Effets` ; volume à 0, elle ne bouge plus ;
3. un mur entre la source et l'oreille fait passer le son par `Etouffes` ;
4. `AudioEffectRecord` sur Master pendant 3 s : le fichier n'est ni silencieux ni saturé.

### 6.5 Test réseau (`tests/net_peer.gd`, scénarios existants, `--son=journal`)

- L'hôte casse, pose, marche, applaudit, prend la barre : le client note les bons
  sons, aux bons endroits (1 bloc près), une seule fois chacun.
- Le client casse un bloc : un son chez lui à la prédiction, un seul ; un chez l'hôte.
- Une prédiction refusée ne fait pas de second son.
- Une pierre rallumée par l'hôte : montée, gerbe, puis boucle chez le client.
- *Voyage* : chute puis évanouissement du client, chez lui seul.
- Bêtes : un appel noté par les deux pour la même bête, à moins de 1 s.
- **`PROTOCOL_VERSION` est la même avant et après le jalon.**

---

## 7. Captures et écoute

### 7.1 Images (`tools/screenshot.gd`, avec `--son=journal`)

| Capture | Ce qu'on y voit |
|---|---|
| `12a_menu_son` | le panneau « Son » au menu |
| `12b_pause_son` | le même dans la pause ; bouton « Son… » lisible, rien ne déborde en 1280 × 720 |
| `12c_legendes` | trois légendes, jour, au-dessus d'un fond clair |
| `12c_legendes_nuit` | idem, nuit, avec les jauges de *Voyage* |
| `12d_lucioles`, `12d_lucioles_blocs` | la nuit, les deux styles (étape 9) |

### 7.2 Scènes sonores (`tools/sound_sheet.gd`)

Le constructeur n'entend pas. On remplace ses oreilles par des mesures, puis par
celles de la personne qui demande le jeu.

- **Planche** : tous les sons d'une famille à la suite, séparés d'un silence, en un
  `.wav` par famille, avec la liste des instants.
- **Scènes** de 20 s, jouées dans le vrai jeu et enregistrées par `AudioEffectRecord`
  (temps réel, `--headless`). Secours : `--write-movie`, à pas fixe, sous `xvfb-run`.

| Scène | Contenu |
|---|---|
| `s1_plage` | arrivée, dix pas sur le sable, on tourne la tête |
| `s2_foret_jour_nuit` | midi, puis minuit |
| `s3_galerie` | on entre sous terre, on casse, on pose |
| `s4_pierre` | endormie, allumage, chant ; puis la Mère avec trois et cinq biomes |
| `s5_radeau` | monter, ramer, large |
| `s6_deux_joueurs` | l'autre marche, construit derrière un mur, applaudit |
| `s7_betes` | un troupeau tranquille, une approche, un sursaut |
| `s8_chute` | chute, évanouissement, réveil (*Voyage*) |

- À côté de chaque `.wav` : un **spectrogramme** en PNG et trois nombres (crête,
  niveau moyen, part au-dessus de 6 000 Hz). Le constructeur vérifie qu'un pas ne
  ressemble pas à un claquement, qu'une boucle n'a pas de trait vertical à sa couture,
  que la nuit est moins remplie que le jour.
- **Écoute humaine** : la planche et les scènes sont remises en deux fois, après
  l'étape 5 et après l'étape 8. La construction **n'attend pas** la réponse : les
  retours sont des nombres à changer dans `sons.json`, regroupés à l'étape 11.
- Fiche d'écoute, une ligne par scène : « trop fort, trop faible, électronique,
  agaçant, bien ».

---

## 8. Étapes

Ordre : le moteur et sa porte de décision d'abord ; **les volumes avant le premier son
du monde** (on doit pouvoir le couper) ; puis ce qu'on entend le plus ; les bêtes
quand le jalon 10 les a ; le facultatif à la fin.

| # | Commit | Fichiers principaux | Réseau | Taille |
|---|---|---|---|---|
| 1 | « Jalon 12 : moteur de sons calculés (catalogue, synthèse, banque, bus) » | `content/waystone/sons.json` (6 sons d'essai), `client/sound/` (`sound_catalog`, `sound_synth`, `sound_bank`, `sound_mixer`, `sound_settings`), `tools/sound_sheet.gd`, `core/constants.gd`, `tests/sound_tests.gd`, une ligne dans `tests/run_tests.gd` | +0 | 2 j |
| 2 | « Jalon 12 : panneau Son, sons de l'interface » | `client/sound_panel.gd`, `client/sound/ui_sounds.gd`, `client/sound/sound_field.gd` (sans position), `core/session.gd`, `scenes/main.gd` et `.tscn`, `client/hud.gd` (un bouton), `scenes/game.gd` (création du nœud) | +0 | 1,25 j |
| 3 | « Jalon 12 : pas, sauts et plongeons selon le sol » | `client/sound/step_tracker.gd`, `sound_field.gd` (voix 3D, oreille, priorités, journal), `core/blocks.gd` (`sound`), `client/avatar/passeur.gd` (accesseur), `sons.json` | +0 | 1,5 j |
| 4 | « Jalon 12 : casser, poser, gestes ; murs qui étouffent » | `world/world.gd` (`block_replaced`), `client/block_interaction.gd` (`predicted`), `client/sound/block_sounds.gd`, `sound_field.gd` (occlusion), `WS.QUALITY_PRESETS`, `sons.json`, `tests/net_peer.gd` | +0 | 1,5 j |
| 5 | « Jalon 12 : eau, vent, contrées, jour et nuit, feu de camp » | `client/sound/ambience.gd`, `core/blocks.gd` (`hum`), `sound_mixer.gd` (sous l'eau, sous terre), `sons.json` | +0 | 2 j |
| 6 | « Jalon 12 : le chant des pierres de chemin » | `client/sound/stone_chant.gd`, `scenes/game.gd` (deux appels), `client/player.gd` (relecture), `sons.json` | +0 | 1,25 j |
| 7 | « Jalon 12 : radeau, chute et évanouissement ; légendes des sons » | `sons.json` (`movers`), `client/sound_captions.gd`, `scenes/game.gd` (`receive_body`, `receive_fainted`), `client/hud.gd` | +0 | 1,25 j |
| 8 | « Jalon 12 : voix des bêtes, repas et soins » | `client/sound/beast_voices.gd`, `content/waystone/animals.json` (`voice`), `core/animals.gd`, `sons.json`, `tests/net_peer.gd` | +0 | 1,25 j |
| 9 | « Jalon 12 : lucioles des pierres endormies » (facultative) | `client/stone_fireflies.gd`, `scenes/game.gd`, `tools/screenshot.gd` | +0 | 0,5 j |
| 10 | « Jalon 12 : phrases de musique rares » (facultative) | `client/sound/sparse_music.gd`, `sons.json` | +0 | 1 j |
| 11 | « Jalon 12 : mixage après écoute, captures et documentation » | `sons.json`, `tools/screenshot.gd`, `CLAUDE.md`, `docs/cadrage.md` §8, `README.md` | +0 | 1 j |

**Taille totale : 14,5 j**, dont 1,5 j facultatif, à comparer aux 20,5 j du plan du
jalon 10. Prévoir 1,5 j de plus si la porte de décision mène au repli A2 (½ j) et si
des sons de bêtes passent à des fichiers libres (1 j).

**Ce qui reste jouable après chaque étape**

| Étape | Ce qu'on a en plus |
|---|---|
| 1 | rien en jeu ; une planche de six sons à écouter |
| 2 | un menu et un sac qui répondent, des volumes qui marchent |
| 3 | l'île s'entend sous les pieds, seul et à plusieurs |
| 4 | construire a du corps |
| 5 | chaque contrée a son air, le jour et la nuit |
| 6 | les pierres chantent |
| 7 | radeau, chute, légendes |
| 8 | les bêtes ont une voix |

**Détail de l'étape 1** (la plus risquée)

1. Confirmer en marche les points du §2.2 : pilote Dummy, crête d'un bus,
   enregistrement, bus créés par code, sortie sans ligne `ERROR:`.
2. Écrire `SoundSynth` avec `noise`, `grains`, `modes`, `tone` ; rendre six sons : pas
   sur l'herbe, pas sur la pierre, pierre cassée, ressac, note de forêt, bouton.
3. Mesurer le temps par échantillon, en déduire le total, **passer la porte**.
4. Remettre la première planche.

**Tests figés à mettre à jour**

| Où (copie figée) | Pourquoi | Étape |
|---|---|---|
| `tests/run_tests.gd:3666-3692` | deux clés de qualité de plus, par `WS.QUALITY_KEYS` : à compléter, pas à contourner | 4 |
| ordre des boutons de la pause, s'il est comparé | un bouton « Son… » de plus | 2 |
| `Blocks.DEFS` | aucun test ne limite les clés aujourd'hui ; ajouter celui des matières | 3 |
| tests des bêtes | `voice` devient un champ lu : vérifier qu'une donnée fausse n'avertit qu'une fois | 8 |

---

## 9. Critères d'acceptation

1. Aucun fichier son, aucune licence tierce, aucun compte : le jeu sonne à partir du
   seul dépôt. (Ou, si un fichier est entré : sa ligne de licence existe, et le test
   le prouve.)
2. Premier lancement : pas et blocs prêts en 2 s, tout en 10 s, sans image de plus de
   33 ms au menu. Deuxième lancement : moins de 150 ms.
3. `tools/run_tests.sh` et `tools/run_net_test.sh` passent sans carte son et sans
   ligne `ERROR:`.
4. `PROTOCOL_VERSION`, `SAVE_FORMAT_VERSION` et `WORLDGEN_VERSION` sont inchangées ; avec
   `--son=oui` et `--son=non`, le dossier d'un monde a les mêmes fichiers et les mêmes
   clés, et aucune ne parle de son. (« Identique octet pour octet » ne se vérifie pas :
   `world.json` contient `last_played_at`, l'heure réelle, et `world_time`.)
5. Marcher 45 blocs donne 45 pas (±1) ; chaque bloc solide a une matière ; les treize
   matières se distinguent par la mesure.
6. Casser un bloc chez un client distant fait **un** son chez lui et **un** chez
   l'hôte ; un refus n'en ajoute pas.
7. Un mur de trois blocs entre une source et l'oreille retire au moins 6 dB, et le son
   passe par `Etouffes`.
8. Chaque contrée a une ambiance de jour et une de nuit ; passer une frontière met
   environ 4 s ; aller et venir dessus ne fait rien clignoter.
9. Une pierre endormie ne s'entend jamais au-delà de 20 blocs.
10. L'allumage suit l'image : la gerbe commence 1,5 s après la montée, à 50 ms près.
11. La Mère chante exactement les biomes rallumés, et aucun son ne permet de déduire
    le nombre total de pierres.
12. Aucune bête ne crie : toutes les clés `startle` sont des bruits de corps.
13. Coupé du son, on ne perd aucune information : le test des `seen` passe, et une
    partie complète (arrivée, base, une pierre, une chute) se joue avec `--son=non`.
14. Chaque volume agit tout de suite, se retrouve au lancement suivant, et 0 coupe
    vraiment (crête du bus à zéro).
15. Jamais plus de voix que le réglage de qualité ; coût du nœud sous 0,3 ms en
    moyenne et 0,8 ms au pire sur la scène du banc.
16. Aucune ligne de `server/`, `core/`, `world/` ou `vehicles/` ne joue ni ne lit un
    son.
17. Retour au menu pendant qu'une pierre chante : silence en moins de 0,3 s, aucune
    ressource en usage à la fermeture.
18. **À l'oreille** (la personne qui demande le jeu) : aucune scène notée « agaçant »
    et au plus une notée « électronique » après l'étape 11.

---

## 10. Ordre de sacrifice

Du premier abandonné au dernier. Rien de tout cela ne casse une étape précédente.

1. Musique (étape 10) : 1 j.
2. Lucioles (étape 9) : ½ j.
3. Aurore sonore et phrase de relecture d'une pierre : ¼ j.
4. Réverbération sous terre (garder l'absence de vent) : ¼ j.
5. Légendes des sons : ½ j. **À condition** que le test des `seen` reste : sans
   légendes, l'écran doit déjà tout dire.
6. Occlusion (garder la distance seule) : ½ j.
7. Voix « contente » et sursauts des bêtes (garder les appels) : ½ j.
8. Événements épars des ambiances (garder les nappes) : ½ j.

**Jamais sacrifiés** : les volumes et la coupure, « rien par le son seul », aucun cri,
aucun message réseau, les pas et les blocs, le chant des pierres (le jeu porte leur
nom), les tests.

---

## 11. Risques et parades

| # | Risque | Parade |
|---|---|---|
| 1 | Les sons calculés sonnent « électroniques » | bruit et résonances plutôt que notes pures ; variantes ; écoute après les étapes 5 et 8 ; remplacement son par son par un fichier libre |
| 2 | Le constructeur règle à l'aveugle | mesures (§6.1), spectrogrammes, scènes remises en `.wav` ; la fiche d'écoute décide, pas le constructeur |
| 3 | Calcul trop lent en GDScript | porte de décision chiffrée à l'étape 1 ; repli A2 prêt |
| 4 | Ressources encore en usage à la fermeture : `run_tests.sh` échoue | `SoundField._exit_tree` arrête et vide tous les lecteurs ; test dédié dès l'étape 2 |
| 5 | Pas trop présents (4,5 par seconde) | −20 dB, un sur deux plus bas, courts ; premier réglage à écouter |
| 6 | Double son à la prédiction | `block_replaced` ne part que si le bloc change ; test réseau |
| 7 | Rafale de sons (hache, reprise d'un chunk, arrivée en partie) | plafond par matière et par zone, délai par clé, silence avant l'arrivée du joueur |
| 8 | On entend la boucle recommencer | couture mesurée, boucles de 8 à 12 s de longueurs différentes, lente variation du niveau et de la hauteur |
| 9 | Fatigue : trop de choses à la fois | réserve de boucles, un appel de bête par 2,5 s, un événement par 6 s, silence laissé volontairement |
| 10 | Un son révèle ce que le jeu cache (pierre, bête derrière un mur, nombre de pierres) | portée d'une endormie = distance d'annonce ; niveau sans total ; les bêtes proches sont déjà visibles du client |
| 11 | Un joueur sourd ou sans casque est désavantagé | `seen` testé, légendes, mono |
| 12 | Machine sans carte son : erreurs au lancement | Godot se rabat sur Dummy ; `--audio-driver Dummy` dans les scripts de captures ; à vérifier à l'étape 1 |
| 13 | Deux copies du jeu écrivent le cache ensemble | fichier temporaire au nom du processus, renommage |
| 14 | Conflits avec le jalon 10 en cours | §14 : nouveaux fichiers d'abord, une seule passe sur les fichiers partagés |
| 15 | Un transport du jalon 11 arrive avant ou après | table `movers` pour le clapot ; blocs, pas et feu à bord : quelques lignes, listées au §4.8, au jalon qui passe en second |
| 16 | Un motif ressemble à une œuvre connue | aucune mélodie écrite à la main ; règles testées ; notes tenues plutôt que thèmes |
| 17 | Le son devient une règle par accident (bête attirée, porte sonore) | test sur les sources ; règle dans `CLAUDE.md` |

---

## 12. Questions à trancher

**Tranché le 22 décembre 2026 : les choix ★ sont retenus**
(`docs/ordonnancement.md` §9).

Le choix ★ permet de construire sans attendre la réponse.

| # | Question | Choix | Poids |
|---|---|---|---|
| 1 | D'où viennent les sons ? | **★ calculés par le jeu**, avec remplacement possible son par son / banques libres dès le départ / service payant | haute |
| 2 | As-tu déjà un compte chez un service de génération de sons, avec le droit d'utiliser le résultat dans un jeu, et veux-tu payer pour ça ? | **★ non, on s'en passe** ; à reconsidérer seulement si l'écoute rejette plusieurs sons / oui, pour les bêtes seulement | haute |
| 3 | Qui écoute, et quand ? Le constructeur n'entend pas | **★ toi, deux fois** (après les étapes 5 et 8), sur des `.wav` de 20 s, sans bloquer la suite / une fois à la fin / personne, mesures seules | haute |
| 4 | Musique ? | **★ de très courtes phrases rares**, volume à 50, coupables / aucune / un vrai fond musical (autre chantier, autre origine) | moyenne |
| 5 | Une pierre endormie s'entend-elle ? | **★ un souffle, à 20 blocs au plus**, là où le jeu l'annonce déjà / muette jusqu'au rallumage / de plus loin, comme un guide (ce serait un indice que l'écran ne donne pas) | moyenne |
| 6 | Légendes des sons affichées par défaut ? | **★ non, en option** (l'écran dit déjà tout) / oui | moyenne |
| 7 | Lucioles des pierres endormies, promises au jalon 9 ? | **★ oui, en étape facultative** / les retirer pour de bon / les garder pour le polish | basse |
| 8 | Son quand la fenêtre n'est plus devant ? | **★ baissé** / gardé / coupé | basse |
| 9 | Une émote « siffler » que les autres entendent ? | **★ pas dans ce jalon** (elle demanderait +1 et une limite contre l'abus) / oui | basse |
| 10 | Une touche pour tout couper ? | **★ non**, le panneau suffit / oui (K, libre) | basse |

---

## 13. Règles à ajouter dans `CLAUDE.md`

> **Son (jalon 12)** : client seul (`client/sound/`), affichage pur. Aucune règle de
> jeu ne lit un son ; aucun RPC ne demande d'en jouer un : chaque client les déduit de
> ce qu'il voit. `server/`, `core/`, `world/` et `vehicles/` n'emploient aucune classe
> audio (testé).
>
> **Un seul nœud joue** : `SoundField` (`play_at`, `play_self`, `hold_loop`). Jamais
> d'`AudioStreamPlayer` créé ailleurs. Tout son passe par une clé `waystone:…` du
> catalogue `content/waystone/sons.json` ; clé inconnue : silence et un avertissement.
> Un son est une recette calculée par `SoundSynth`, ou un fichier `.wav` ou `.ogg` avec
> sa ligne dans `sons/LICENCES.json` (CC0 ou CC-BY seulement). Changer le calcul :
> augmenter `WS.SOUND_SYNTH_VERSION`.
>
> **Rien par le son seul** : un son qui apprend quelque chose déclare dans `seen` ce qui
> le dit à l'écran (testé). Jamais de cri de bête : `startle` est un bruit de corps
> (`…:rustle.…`). Un son ne révèle rien que l'écran cache (pierre endormie : 20 blocs ;
> jamais un compte de pierres).
>
> **Nouveau bloc** : donner sa matière (`sound` dans `Blocks.DEFS`), et `hum` s'il fait
> un bruit continu (il doit alors être une source de lumière). **Nouvelle bête** : son
> champ `voice`. **Nouveau transport** : une entrée dans `movers`, et les blocs de bord (§4.8). **Nouvelle contrée** :
> une entrée dans `ambiences`.
>
> **Réglages** : section `[son]` du profil, clés inconnues gardées, écrits au
> relâchement du curseur. `--son=oui|non|journal` ; les tests, les captures d'images et
> le test réseau utilisent `journal`. Le nombre de voix et l'occlusion sont dans
> `WS.QUALITY_PRESETS`. Bus créés par `SoundMixer.ensure()`, jamais par un `.tres`.
>
> **Sans carte son** : `--headless` mélange avec le pilote Dummy. Écoute :
> `tools/sound_sheet.gd` (planche, scènes, spectrogrammes). Tests : `tests/sound_tests.gd`.

---

## 14. Construire en parallèle

### 14.1 Fichiers partagés

| Fichier | Ce que le jalon 12 y change | Étape | Conflit probable | Parade |
|---|---|---|---|---|
| `core/constants.gd` | un bloc « Son » à la suite ; deux clés de qualité | 1, 4 | moyen : le jalon 10 (étape 8) ajoute quatre clés de qualité | bloc à part, placé après la section de l'aurore, pas en fin de fichier ; clés de qualité après l'étape 8 |
| `core/blocks.gd` | `sound` sur 28 blocs solides après le jalon 10 (25 aujourd'hui, 31 après le socle commun, qui pose les trois blocs du jalon 11), `hum`, `sound_of`, `hum_of` | 3, 5 | **fort** : le jalon 10 touche `DEFS` aux étapes 5, 6 et 10 | une ligne à part par bloc (`"sound": "stone",`) ; un seul commit, de préférence après l'étape 10 |
| `core/animals.gd`, `animals.json` | champ `voice` | 8 | fort pendant le jalon 10 | après la fin du jalon 10 |
| `core/session.gd` | deux fonctions, section `[son]` | 2 | faible (le jalon 10 touche les réglages de session) | fonctions ajoutées à la suite de `set_option` |
| `server/game_server.gd` | **rien** | — | aucun | — |
| `scenes/game.gd` | création du nœud, 4 à 6 appels d'une ligne | 2, 6, 7 | moyen : les jalons 11 et 13 y ajoutent des réceptions (les annotations `@rpc` n'y sont plus : le socle commun les a mises dans `core/game_link.gd`) | un appel par ligne, le code dans `client/sound/` ; jamais de `@rpc` ici (testé) |
| `world/world.gd` | signal `block_replaced` | 4 | faible avec le 10 ; **moyen avec le 13**, qui récrit la lecture et l'écriture des blocs pour le serveur sans terrain | garder `block_replaced` émis avant `block_changed` dans la version récrite |
| `client/block_interaction.gd`, `client/player.gd` | un signal ; une ligne (relecture) ; `remote_player.gd` : rien, on lit | 4, 6 | faible (le jalon 10 y ajoute la visée des bêtes) | — |
| `client/avatar/passeur.gd` | un accesseur de phase | 3 | faible | — |
| `client/hud.gd` | un bouton de pause, le calque des légendes, une ligne F3 | 2, 7 | moyen | code dans `sound_panel.gd` et `sound_captions.gd` |
| `scenes/main.gd`, `main.tscn` | un bouton « Son… » | 2 | faible | bouton créé par code : `main.tscn` peut ne pas changer |
| `project.godot` | **rien** (ni touche, ni autoload, ni bus) | — | aucun | — |
| `content/waystone/carnet.json` | **rien** | — | aucun | — |
| `tests/run_tests.gd` | une ligne d'appel | 1 | faible | `tests/sound_tests.gd` à part |
| `tests/net_peer.gd` | contrôles en mode `journal` | 4, 8 | moyen | un bloc à la fin de chaque scénario |
| `tools/screenshot.gd` | cinq captures, `--son=journal` | 7, 9, 11 | moyen | regroupées à l'étape 11 |
| `CLAUDE.md`, `docs/cadrage.md`, `README.md` | documentation | 11 | moyen | en dernier |

### 14.2 Ce qui dépend d'un autre jalon

| Partie | Dépend de | Sans lui |
|---|---|---|
| Voix des bêtes (8) | jalon 10, étapes 4 (instantané et activités) et 6 (contente, sursaut) | l'étape 8 attend ; tout le reste se livre |
| Manger, soigner (8) | jalon 10, étapes 6 et 7 (gestes) | idem |
| Coussin, feutre, mosaïque | jalon 10, étape 6 (blocs) | matières prêtes, blocs ajoutés ensuite |
| Colonne abattue à la hache | jalon 10, étape 10 | le plafond existe déjà, testé avec une colonne simulée |
| Légendes et jauges au même écran | jalon 10, étape 7 | placement revérifié ensuite |
| Transports nouveaux | jalon 11 | le radeau suffit ; ensuite une entrée `movers` par transport, et les blocs, pas et feu à bord (§4.8) |
| Serveur sans son | jalon 13 | rien à faire : tout est dans `client/` |
| Sons ajoutés par un pack | jalon 14 | clés, champ `file` et bornes sont prêts ; il restera la taille maximale d'un fichier et l'envoi par l'hôte |
| Créatures hostiles | jalon 15 | elles devront suivre « rien par le son seul » |

### 14.3 Ce qui n'en dépend pas

Le catalogue, la synthèse, la banque, les bus, les volumes, l'interface, les pas, les
blocs, l'occlusion, l'eau, le vent, les contrées, le jour et la nuit, le feu, les
pierres, le radeau, la chute (déjà dans la copie figée), les légendes, les lucioles et
la musique.

### 14.4 Faisable avant la fin du jalon 10

| Moment | Étapes | Pourquoi c'est sûr |
|---|---|---|
| Tout de suite, dans un arbre de travail séparé | **1** | presque que des fichiers nouveaux |
| Tout de suite, à fusionner vite | **2**, **6** | peu de lignes partagées |
| Tout de suite, mais **sans** `Blocks.DEFS` | **3** et **4** : `StepTracker`, `BlockSounds`, voix 3D, occlusion | `Blocks.sound_of` rend `neutral` en attendant ; les 28 lignes `sound` arrivent en un petit commit après l'étape 10 du jalon 10, mieux encore après le socle commun (les trois blocs du 11 ont alors déjà leur ligne) |
| Tout de suite, sauf `hum` | **5** | relevés et mélange dans `client/sound/` |
| Après l'étape 7 du jalon 10 | **7** | les jauges et les légendes partagent le bas de l'écran |
| Après la fin du jalon 10 | **8**, **11** | bêtes et documentation |
| N'importe quand | **9**, **10** | fichiers nouveaux |

**Précautions**

- **Une seule mesure à la fois.** Les tests, le banc et les captures de ce jalon
  faussent les mesures de performance du jalon 10, et inversement. Les lancer à tour
  de rôle, jamais ensemble.
- Rebaser avant chaque étape. Le protocole ne bougeant pas, aucun ordre de fusion n'est
  imposé par le réseau. Deux ordres restent à soigner : avec le 11 (§4.8) et avec l'étape 3
  du 13 (`World` récrit).
- Les deux clés de qualité entrent après l'étape 8 du jalon 10 (même table) ; d'ici là,
  l'étape 4 emploie les valeurs du réglage moyen en constantes.
- Le chemin critique tient en trois étapes : 1, puis 3, puis 4. Les étapes 5, 6 et 7
  peuvent ensuite avancer séparément, chacune avec ses propres clés dans `sons.json`.

---

**Reporté** : émote « siffler » (+1, polish) ; sons de pack (jalon 14) ; pluie et orage
(avec une météo, s'il y en a une un jour) ; son qui passe par les ouvertures (si
l'occlusion simple déçoit) ; carillon à poser et à jouer (une règle de serveur à
concevoir, pas seulement un son).
