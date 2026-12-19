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
- Captures d'écran : `godot --path . -s tools/screenshot.gd -- --seed=123 --out=/tmp/captures`
- Jouer : `godot --path .`

## Jalon en cours
Jalons 1 à 5 terminés (monde par seed ; casser/poser via RPC serveur, inventaire, sauvegarde des chunks modifiés ; multi : pseudos + jeton, autres joueurs affichés, empreinte du relief ; radeau : structure mobile `vehicles/`, simulée par le serveur dans `server/vehicle_manager.gd` ; bases : totem, zone protégée, invités, réapparition, carte — `server/base_manager.gd`, `core/base_zone.gd`, `client/map_view.gd`).
Prochain : **Jalon 6** — boucle de jeu : biomes, ressources réparties, craft de base, cycle jour/nuit (voir `docs/cadrage.md`). Les biomes changent le relief : incrémenter `WS.WORLDGEN_VERSION`.
Bases : toute action sur un bloc passe par `BaseManager.build_refusal` (zone d'un autre). Le totem (`Blocks.TOTEM`, dans `Blocks.UNLIMITED`) ne compte pas dans l'inventaire.
Structures mobiles : le serveur seul simule (position, cap, vitesse) ; les clients affichent un `AnimatableBody3D` lissé vers l'état reçu (10 Hz). Le barreur n'envoie que des consignes (gaz, barre), jamais de position.
Tout RPC modifié : incrémenter `WS.PROTOCOL_VERSION`. Ne JAMAIS changer la signature de `request_hello`, `receive_hello` et `request_join` (un RPC au mauvais nombre d'arguments est ignoré sans message : le contrôle de version ne marcherait plus) ; ajouter des champs dans leur dictionnaire. Tests réseau : `tools/run_net_test.sh`.
