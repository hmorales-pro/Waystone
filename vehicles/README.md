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
- `server/raft_waters.gd` (`RaftWaters`) : ce que le monde offre, colonne par
  colonne, gardé en mémoire. Banc : `tools/vehicle_bench.gd`.
- Placement d'un coup (`Raft.set_state(…, true)`) : `sync_to_physics` est coupé
  pendant deux pas de physique, sinon AnimatableBody3D ramène le radeau à son
  ancienne place et le fait glisser jusqu'à la nouvelle avec ses passagers.

## Réseau

- `request_summon_raft(point, cap)` : appeler son radeau (un par joueur ; le
  rappeler le déplace). Le serveur vérifie la portée, l'eau, l'écart avec les
  autres radeaux, puis diffuse `receive_raft_placed`.
- `request_drive(id)` / `request_stop_driving()` : prendre ou lâcher la barre
  (un seul barreur, qui doit être près du radeau, et le lâche s'il s'en éloigne
  de plus de `WS.RAFT_HELM_RELEASE_DISTANCE`). Le propriétaire peut reprendre
  la barre, ou rappeler son radeau : l'ancien barreur est prévenu.
- `request_raft_input(gaz, barre)` : consignes du barreur (valeurs entre -1 et 1),
  répétées 10 fois par seconde ; sans consigne pendant `WS.RAFT_INPUT_TIMEOUT`,
  le radeau ralentit jusqu'à l'arrêt.
- L'état de tous les radeaux part avec celui des joueurs (`receive_rafts_state`,
  10 Hz). Les radeaux sont sauvegardés dans `rafts.json`.

## Pour la suite

Poser et prendre des blocs à bord : étape a2 du jalon 11 (`docs/plan_jalon11.md`) ;
le serveur donne ses blocs à un radeau par `VehicleManager.set_structure`, l'affichage
par `Raft.set_structure`. Montgolfière : hériter de `MobileStructure`, avec d'autres
règles de déplacement.
