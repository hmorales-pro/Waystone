# Transports

Structures mobiles : des blocs qui ne font pas partie du terrain et se déplacent
(voir `docs/cadrage.md`, section 5). Premier cas : le radeau (jalon 4).

## Principe

- `block_structure.gd` (`BlockStructure`) : petite grille de blocs locale. Avec le
  relief sans cubes, l'allure la dessine en ouvrages, comme à terre
  (`OuvrageMesh.construire_a_bord`) ; le reste, et tout avec `--relief=0`, passe par
  le mesher et la bibliothèque du terrain. Collisions : une boîte par bloc plein, ou
  de grandes boîtes sans arête (`solid_boxes`). `raycast` : le bloc visé. Les ids
  sont ceux de `Blocks` ; un id inconnu est gardé et montré en caisse fantôme.
- `core/raft_shape.gd` (`RaftShape`) : ce que ces blocs permettent, logique pure et
  la même partout — où bâtir, la place du barreur, où l'on tient debout, le contour
  qui doit passer. Une forme ne change pas : un bloc de plus en donne une autre.
- `mobile_structure.gd` (`MobileStructure`) : un `AnimatableBody3D`
  (`sync_to_physics`) : les joueurs debout dessus sont emportés par la physique de
  Godot, celui qui saute par `Player` (`velocity_at`). La physique a un pas de retard,
  et l'on glisserait en virage : `Player` ajoute ce qui manque (`carry_lag_at`). Il va vers l'état reçu du
  serveur à vitesse constante. Quand ses blocs changent, les collisions changent tout
  de suite ; le dessin se calcule dans un thread et suit quelques images après.
- `raft.gd` (`Raft`) : un radeau, `MobileStructure` et sa forme.
- `server/vehicle_manager.gd` (`VehicleManager`) : la simulation, côté serveur
  uniquement. Position, cap, vitesse ; un radeau ne flotte que là où tout son pont
  est sur de l'eau à la surface, et où rien n'arrête ce qu'on y a bâti
  (`can_float_at`) : il s'arrête au bord au lieu de monter sur la terre, sous une
  arche trop basse et devant un autre radeau. Le serveur refuse de poser un bloc du
  monde là où est un radeau (`occupies_block`).
- `core/raft_waters.gd` (`RaftWaters`) : ce que le monde offre, colonne par
  colonne, gardé en mémoire ; le client y lit les refus du serveur avant de proposer. Banc : `tools/vehicle_bench.gd`.
- Placement d'un coup (`Raft.set_state(…, true)`) : `sync_to_physics` est coupé
  pendant deux pas de physique, sinon AnimatableBody3D ramène le radeau à son
  ancienne place et le fait glisser jusqu'à la nouvelle avec ses passagers.

## Réseau

- `request_summon_raft(point, cap)` : appeler son radeau (un par joueur ; le
  rappeler le déplace). Le serveur vérifie la portée, l'eau, l'écart avec les
  autres radeaux et les nageurs, puis diffuse `receive_vehicle_placed(état, {kind, owner_name,
  structure, revision})`. Pas la place, ou visé trop loin : posé au plus près.
  Refusé si un ami de l'équipage est à bord.
- `request_drive(id)` / `request_stop_driving(porté)` : prendre ou lâcher la barre
  (un seul barreur, qui doit être près du radeau, et le lâche s'il s'en éloigne
  de plus de `WS.RAFT_HELM_RELEASE_DISTANCE`). Le propriétaire peut reprendre
  la barre, ou rappeler son radeau : l'ancien barreur est prévenu. `porté` : ce que
  l'aide disait à l'instant (voir « L'ancre, le courant et la houle »).
- `request_raft_input(gaz, barre)` : consignes du barreur (valeurs entre -1 et 1),
  répétées 10 fois par seconde ; sans consigne pendant `WS.RAFT_INPUT_TIMEOUT`,
  le radeau ralentit jusqu'à l'arrêt.
- L'état des radeaux qui ont changé part avec celui des joueurs (`receive_rafts_state`,
  10 Hz), le dernier trois fois, plus un rappel de tous toutes les 5 s. Un état :
  `[id, position, cap, barreur, numéro de placement, allure]`.
- `request_raft_place(id, case, bloc, position)` / `request_raft_break(id, case,
  position)` : bâtir à bord (étape a2 du jalon 11). Le serveur décide seul, rien n'est
  prédit ; chaque joueur reçoit `receive_raft_block(id, case, bloc, révision)`. Une
  révision a sauté : `request_vehicle_structure(id)` rend le radeau entier.

## Bâtir à bord

- **Qui** : l'équipage, c'est-à-dire le propriétaire et les invités de ses bases
  (`BaseManager.is_crew`). Un visiteur monte, navigue, et lit pourquoi il ne bâtit pas.
- **Quoi** : réglage `aboard` de `Blocks.DEFS` (`Blocks.goes_aboard`, `goes_ashore`) ; au ras
  de l'eau, `deck` (les planches).
- **Où** : `RaftShape.place_refusal` et `break_refusal` pour la forme (rien ne se
  détache, les 12 planches d'origine restent), `VehicleManager.room_refusal` pour l'eau,
  le terrain et les autres radeaux, puis les zones des pierres et des bases.
- **Combien** : `ServerPlayer.takes_raft_turn`, plus qu'aucune main, assez peu pour que refaire
  la forme à chaque geste ne pèse pas sur les autres.
- **Viser** : `BlockInteraction` lance le rayon dans le repère du radeau ; debout au
  bord, l'eau juste devant est la case voisine du pont (repère à la craie en pointillé, `TargetMarker`, comme à terre).

## Vivre à bord

- **Poste, feu, lampes** : `RaftShape.has_block_near` et `lights` ; les recettes, le repos au
  coin du feu et `BlockLights` regardent les radeaux comme le terrain.
- **Couchette** (`request_home_aboard`) : le chez-soi d'un membre de l'équipage. H et le réveil
  mènent à celle qu'il a choisie, où que soit le radeau et même s'il file ; sinon à la base,
  sinon au départ. E sur la sienne : il s'y allonge, comme dans un lit à terre (`core/bed.gd`,
  la même définition pour les deux). Un lit, un dormeur. La nuit, quand tous les joueurs
  dorment, le matin vient (`core/night_rest.gd`, `server/night_keeper.gd`).
- **Parti à bord, on y revient** : le fichier du joueur garde la clé du propriétaire et la
  place sur le pont.
- **Carte** : `MapView.raft_layer`, le sien toujours, celui d'un autre s'il est tout près.

## Le vent et la voile

- `core/wind.gd` (`Wind.at`) : le vent, fonction de la seed et de l'heure ; chacun le calcule,
  rien ne l'envoie. Vitesse : `WS.RAFT_SPEED` + `Wind.sail_boost` (de 1,5 à 5 blocs/s), en avant
  seulement. Il ne ralentit jamais.
- Bloc `Blocks.SAIL` : son pied est un ouvrage, sa toile un maillage à part (`VoileMesh`), un
  nœud par voile, que `Raft.blow` gonfle et tourne par quatre valeurs de shader. Deux murs la
  bornent (`VoileMesh.largeurs`). Trois cases restent libres au-dessus de son pied.
- `client/wind_vane.gd` : ce que lit le barreur, « vent d'ouest, dans le dos ».

## L'ancre, le courant et la houle

- Un radeau que personne ne barre est à l'ancre, ou à la dérive (`Raft.Pace.DRIFT`), et
  sans personne à bord il ne bouge jamais. En avançant, lâcher la barre, c'est se laisser
  porter ; sinon, c'est jeter l'ancre. Le joueur envoie ce que l'aide lui disait
  (`Player.lets_drift`) ; le serveur l'accepte, ou jette l'ancre et dit pourquoi
  (`VehicleManager.stop_driving`, `_moor`, puis `GameServer._tell_moored`).
- `core/current.gd` (`Current`) : le courant, fonction de la seed, du lieu et de l'heure ; il
  longe les rives, 0,6 bloc/s au plus, et rien ne l'envoie. `VehicleManager._drift` y mène le
  radeau, l'écarte de ce qui le gêne, et mouille s'il n'a plus de place, plus personne à bord
  (`WS.DRIFT_ALONE`), si quelqu'un tombe à l'eau (`GameServer._see_overboard`) ou si la nuit
  passe en dormant (`moor_all`). Rien de cela ne se sauvegarde : un monde rouvre à l'ancre.
- `core/swell.gd` (`Swell`) : la houle, la même pour l'eau et pour ce qui flotte dessus.
  **Affichage seul** : `MobileStructure.sway` ne touche que le nœud `afloat` ; corps, visée et
  serveur restent à plat. `shown_at` : où se voit une place du bord.
- Son écume (`ra_ecume`, `peint/radeau.gdshaderinc`) se range selon sa vitesse, jamais selon
  sa proue ni le vent : à la dérive, c'est elle qui dit où il va.
- `tools/courant.gd` : où le courant mène quarante radeaux ; `tools/houle.gd` : images et films.

## Sauvegarde

`vehicles.json` (`server/vehicle_save.gd`) garde les blocs, par clé texte ; `rafts.json`
garde son format d'avant, que les versions plus anciennes lisent toujours : à
l'ouverture, les blocs viennent de l'un et la place de l'autre. Ce qui ne se lit pas
(fichier abîmé, entrée, bloc ou sorte de véhicule inconnus) est gardé et réécrit tel
quel ; un radeau dont l'entrée ne se lit pas n'a que son pont et ne se modifie pas. Le
tableau complet : `docs/plan_jalon11.md` §4.1 j, testé ligne par ligne
(`tests/raft_build_tests.gd`).

## Pour la suite

Montgolfière (lot 11e de `docs/plan_jalon11.md`) : hériter de `MobileStructure`, avec
d'autres règles de déplacement, et une autre bande de `Wind.at`.
