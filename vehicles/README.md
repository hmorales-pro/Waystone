# Transports

Structures mobiles : des blocs qui ne font pas partie du terrain et se déplacent
(voir `docs/cadrage.md`, section 5). Premier cas : le radeau (jalon 4).

## Principe

- `block_structure.gd` (`BlockStructure`) : petite grille de blocs locale. Elle
  se dessine avec le mesher et la bibliothèque du terrain (même atlas) et fournit
  une boîte de collision par bloc solide. Les ids de blocs sont ceux de `Blocks`.
- `raft.gd` (`Raft`) : l'affichage d'un radeau, un `AnimatableBody3D`
  (`sync_to_physics`) : les joueurs debout dessus sont emportés par la physique
  de Godot. Il suit en douceur l'état reçu du serveur.
- `server/vehicle_manager.gd` (`VehicleManager`) : la simulation, côté serveur
  uniquement. Position, cap, vitesse ; un radeau ne flotte que là où toute son
  emprise est sur de l'eau à la surface (`can_float_at`) : il s'arrête au bord
  au lieu de monter sur la terre, et devant un autre radeau. Le serveur refuse
  de poser un bloc dans l'eau sous un radeau (`occupies_block`).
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

Radeau agrandissable (poser des blocs dessus), chariot sur rails, montgolfière :
réutiliser `BlockStructure` et étendre `VehicleManager` avec d'autres règles de
déplacement.
