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
- Jouer : `godot --path .` (après `--` : `--qualite=basse|moyenne|haute`, `--style=blocs|midpoly`)
- Coût des maillages par réglage : `godot --headless --path . -s tools/mesh_cost.gd`

## Jalon en cours
Jalons 1 à 7 terminés (monde par seed ; casser/poser via RPC serveur, inventaire, sauvegarde des chunks modifiés ; multi : pseudos + jeton, autres joueurs affichés, empreinte du relief ; radeau : structure mobile `vehicles/`, simulée par le serveur dans `server/vehicle_manager.gd` ; bases : totem, zone protégée, invités, réapparition, carte — `server/base_manager.gd`, `core/base_zone.gd`, `client/map_view.gd` ; boucle de jeu : biomes `world/biomes.gd`, arbres et charbon `world/features.gd`, barre de 9 cases et sac `core/hotbar.gd` / `client/bag_panel.gd`, artisanat `core/recipes.gd`, cycle jour/nuit `core/day_cycle.gd` / `client/sky_controller.gd`, lumières des blocs `client/block_lights.gd` ; style visuel mid-poly : `client/midpoly/` (shaders du terrain et de l'eau, éléments décoratifs `surface_props.gd`, arêtes, halo), atlas du style `world/block_library.gd`, style et qualité au lancement `client/visual_settings.gd` / `WS.QUALITY_PRESETS`). Conception des jalons 6 et 7 : `docs/plan_jalon6.md`, `docs/plan_jalon7.md`.
Étape « sauvegardes sûres » terminée (R1 et R3 de `docs/but_personnage_mods.md` §4.5). Prochain : **Jalon 8 — le Passeur et son carnet** (feuille de route dans `docs/cadrage.md` §8 : 8 Passeur et carnet, 9 pierres de chemin, 10 animaux, corps et combat léger, 11 transports avancés, 12 ambiance sonore, 13 serveur dédié et mods serveur, 14 packs). But, personnage et mods : `docs/but_personnage_mods.md`.
Style visuel : il ne change aucune règle de jeu (blocs, collisions en cubes exacts, visée, serveur, génération, protocole). Les éléments décoratifs sont des fonctions pures de la seed et des coordonnées (comme les arbres), sans collision ni visée, et disparaissent quand le bloc sous eux change (`ChunkEdits` relu à chaque calcul). Tout réglage d'affichage coûteux va dans `WS.QUALITY_PRESETS` (les trois réglages, ordonnés en coût, testés) ; le style se lit par `VisualSettings.midpoly()`, jamais par `WS.MIDPOLY_STYLE` directement. Ce qui lit le tampon des normales (arêtes, SSAO) se saute hors Forward+, et le moteur Compatibility prend l'ancien style (`push_warning`, pas d'erreur).
Avatar (le Passeur, fin du jalon 7) : `client/avatar/` (maillage `passeur_mesh.gd`, animations `avatar_motion.gd`, nœud `passeur.gd`), apparence `core/appearance.gd` (fonction pure du pseudo, dictionnaire à clés texte). Les animations de déplacement sont déduites localement du mouvement, jamais envoyées ; seuls le bloc tenu (5e valeur de l'état d'un joueur, `request_hold`) et les gestes des actions acceptées par le serveur (`receive_player_gesture`) passent par le réseau.
Bases : toute action sur un bloc passe par `BaseManager.build_refusal` (zone d'un autre). Le totem (`Blocks.TOTEM`, dans `Blocks.UNLIMITED`) ne compte pas dans l'inventaire.
Structures mobiles : le serveur seul simule (position, cap, vitesse) ; les clients affichent un `AnimatableBody3D` lissé vers l'état reçu (10 Hz). Le barreur n'envoie que des consignes (gaz, barre), jamais de position.
Éléments générés (arbres, minerai…) : un élément tient dans sa cellule (une colonne ne dépend que d'une cellule de chaque sorte), c'est une fonction pure de la seed et des coordonnées entières (ni RNG ni cache partagé), et `WorldShape.block_at` le reproduit exactement (sinon des modifications apparaissent ou disparaissent sans message). Test : chunks générés = `block_at`.
Recettes : toujours désignées par leur clé texte (`Recipes.find("lantern")`, RPC `request_craft`), jamais par leur index dans `Recipes.LIST`.
Lumières : un bloc qui éclaire (`"light"` dans `Blocks.DEFS`) n'est jamais généré par le relief, il est toujours posé par un joueur ou par le serveur (pierres de chemin du jalon 9), donc dans `ChunkEdits`, où `BlockLights` le cherche (comme `Recipes.station_near` y cherche les établis et totems). Le jour et la nuit ne changent aucune règle de jeu (heure : serveur, `GameServer.world_time`, sauvegardée dans `world.json`).
Mods (préparer sans fermer la porte, voir `docs/but_personnage_mods.md` §4.5) : tout contenu nouveau (pierres, entrées du carnet, fragments, pièces de tenue, émotes, animaux, objets qui ne sont pas des blocs) est désigné et sauvegardé par une clé texte avec espace de noms (`waystone:…`), jamais par un index ou un numéro. Tout nouveau cas particulier de l'affichage d'un bloc devient un réglage dans sa définition (`Blocks.DEFS`), jamais un « si c'est tel bloc » dans le rendu (ex. réglages `frame` et `mark` du bloc inconnu). Ids de blocs 0 à 1023 réservés au jeu de base (`WS.BASE_BLOCK_IDS`, testé) ; le canal TYPE des voxels et les fichiers de chunks sont en 16 bits (ids jusqu'à `WS.BLOCK_ID_MAX` = 65535). Plus tard, pour des ids de packs au-delà de 1023 : remplir la `VoxelBlockyLibrary` de blocs vides jusque-là et séparer la case de l'atlas de l'id (R5).
Blocs et entrées inconnus (monde d'une version plus récente, pack absent) : JAMAIS perdus. `ChunkEdits` garde l'id d'origine (`get_raw_block`, sauvegarde, réseau) et montre `Blocks.UNKNOWN` (`get_block`, terrain : `Blocks.shown`) ; le serveur refuse de le casser ou de le remplacer. `Inventory` garde à part les clés qu'il ne sait pas lire (`to_dict()` pour la sauvegarde, `to_dict(false)` pour le joueur) ; la barre aussi (`Hotbar.unknown_entries` / `with_unknown`, `ServerPlayer.hotbar_unknown`). Tout nouveau format lu doit faire de même : garder tel quel ce qu'on ne comprend pas.
Tout RPC modifié : incrémenter `WS.PROTOCOL_VERSION`. Ne JAMAIS changer la signature de `request_hello`, `receive_hello` et `request_join` (un RPC au mauvais nombre d'arguments est ignoré sans message : le contrôle de version ne marcherait plus) ; ajouter des champs dans leur dictionnaire. Tests réseau : `tools/run_net_test.sh`.
