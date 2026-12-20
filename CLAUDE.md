# Waystone — jeu voxel chill

Document de cadrage complet : `docs/cadrage.md`. Le lire avant toute décision de conception.

## Stack
- Godot 4.8 (GDScript), Voxel Tools en GDExtension (`addons/zylann.voxel/`, non versionné)
- Multijoueur haut niveau de Godot (ENet), serveur autoritaire
- Bruit : `FastNoiseLite` de Godot (FastNoise2 n'existe pas dans l'édition GDExtension)

## Règles
- Le solo passe toujours par un serveur local (`OfflineMultiplayerPeer`, peer 1). Jamais de logique de jeu côté client seul.
- Toute action qui modifie le monde passe par le serveur (RPC), qui valide puis diffuse.
- Code partagé dans `core/`, logique serveur dans `server/`, rendu et saisie dans `client/`, génération et terrain dans `world/`, transports dans `vehicles/`, scènes principales dans `scenes/`.
- Pas de nombres magiques : ids de blocs dans `core/blocks.gd`, constantes dans `core/constants.gd` (classe `WS`).
- Les ids de blocs sont stockés dans les sauvegardes : ne jamais réordonner `Blocks`, ajouter à la fin.
- La génération du monde ne dépend que de la seed (`world/world_shape.gd`). Si on change le relief, incrémenter `WS.WORLDGEN_VERSION`.
- `WorldGenerator._generate_block` tourne dans des threads : pas d'accès aux nœuds, pas d'état partagé modifiable.
- Les sauvegardes vont dans `user://saves/<monde>/` (jamais dans `res://`, en lecture seule une fois exporté).
- Les entiers 64 bits (seed) passent en texte dans le JSON et les RPC.
- Après chaque modification : lancer `tools/run_tests.sh` (ou le projet via le MCP) et vérifier qu'il n'y a ni erreur ni échec.
- Ajouter un test dans `tests/run_tests.gd` pour chaque règle de jeu ou de génération nouvelle.
- Un commit Git par étape fonctionnelle, message en français.

## Commandes
- Tests : `tools/run_tests.sh` (variable `GODOT` pour le chemin du binaire)
- Captures d'écran : `godot --path . -s tools/screenshot.gd -- --seed=123 --out=/tmp/captures` (`--only=1d_radeau,1m_nuit` : seulement ces captures, monde préparé pareil)
- Jouer : `godot --path .`

## Jalon en cours
Jalons 1 à 6 terminés (monde par seed ; casser/poser via RPC serveur, inventaire, sauvegarde des chunks modifiés ; multi : pseudos + jeton, autres joueurs affichés, empreinte du relief ; radeau : structure mobile `vehicles/`, simulée par le serveur dans `server/vehicle_manager.gd` ; bases : totem, zone protégée, invités, réapparition, carte — `server/base_manager.gd`, `core/base_zone.gd`, `client/map_view.gd` ; boucle de jeu : biomes `world/biomes.gd`, arbres et charbon `world/features.gd`, barre de 9 cases et sac `core/hotbar.gd` / `client/bag_panel.gd`, artisanat `core/recipes.gd`, cycle jour/nuit `core/day_cycle.gd` / `client/sky_controller.gd`, lumières des blocs `client/block_lights.gd`). Conception du jalon 6 : `docs/plan_jalon6.md`.
Prochain : **Jalon 7 — style visuel mid-poly** (feuille de route dans `docs/cadrage.md` §8 : 7 style mid-poly, 8 animaux et combat, 9 transports avancés, 10 ambiance sonore, 11 serveur dédié). Le style visuel ne change aucune règle de jeu (on creuse et construit en blocs).
Bases : toute action sur un bloc passe par `BaseManager.build_refusal` (zone d'un autre). Le totem (`Blocks.TOTEM`, dans `Blocks.UNLIMITED`) ne compte pas dans l'inventaire.
Structures mobiles : le serveur seul simule (position, cap, vitesse) ; les clients affichent un `AnimatableBody3D` lissé vers l'état reçu (10 Hz). Le barreur n'envoie que des consignes (gaz, barre), jamais de position.
Éléments générés (arbres, minerai…) : un élément tient dans sa cellule (une colonne ne dépend que d'une cellule de chaque sorte), c'est une fonction pure de la seed et des coordonnées entières (ni RNG ni cache partagé), et `WorldShape.block_at` le reproduit exactement (sinon des modifications apparaissent ou disparaissent sans message). Test : chunks générés = `block_at`.
Recettes : toujours désignées par leur clé texte (`Recipes.find("lantern")`, RPC `request_craft`), jamais par leur index dans `Recipes.LIST`.
Lumières : un bloc qui éclaire (`"light"` dans `Blocks.DEFS`) n'est jamais généré par le relief, il est toujours posé par un joueur (donc dans `ChunkEdits`, où `BlockLights` le cherche, comme `Recipes.station_near` y cherche les établis et totems). Le jour et la nuit ne changent aucune règle de jeu (heure : serveur, `GameServer.world_time`, sauvegardée dans `world.json`).
Tout RPC modifié : incrémenter `WS.PROTOCOL_VERSION`. Ne JAMAIS changer la signature de `request_hello`, `receive_hello` et `request_join` (un RPC au mauvais nombre d'arguments est ignoré sans message : le contrôle de version ne marcherait plus) ; ajouter des champs dans leur dictionnaire. Tests réseau : `tools/run_net_test.sh`.
