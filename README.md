# Waystone

Jeu voxel chill : un monde de blocs fini, généré par seed, où l'on explore, récolte et construit à son rythme. Seul ou à plusieurs.

Cadrage complet : [`docs/cadrage.md`](docs/cadrage.md). Règles pour Claude Code : [`CLAUDE.md`](CLAUDE.md).

## État actuel

| Jalon | État |
|---|---|
| 0. Installation, terrain en blocs, joueur qui se déplace | fait |
| 1. Monde par seed, collines, océan, monde fini avec bords | fait |
| 2. Casser / poser, inventaire, sauvegarde des modifications | fait |
| 3. Multijoueur (Héberger / Rejoindre) | base posée : connexion, seed et modifications envoyées, blocs cassés/posés partagés ; les autres joueurs ne sont pas encore affichés |

Ce qui existe :

- Monde de 2 048 × 2 048 × 256 blocs, généré à partir d'une seed (même seed = même monde).
- Relief : océan profond sur les bords (avec une brume qui s'épaissit en s'approchant), plages, plaines, collines, montagnes, lacs. Pas de falaises pour l'instant.
- Blocs : pierre, terre, herbe, sable, eau. Style couleurs unies (atlas généré par code, facile à remplacer par des textures 16 × 16).
- Joueur à la première personne avec collisions, saut, course, vol libre, nage.
- Casser et poser des blocs (clic gauche / droit), contour du bloc visé, barre de 4 blocs (pierre, terre, herbe, sable). Le bloc cassé va dans l'inventaire ; on pose ce qu'on a.
- Tout passe par le serveur : il vérifie la portée, l'inventaire, que le bloc touche quelque chose et qu'aucun joueur n'est dedans, puis diffuse le changement.
- Sauvegarde : les blocs modifiés (écart par rapport à la seed) vont dans `chunks/x_y_z.bin`, l'inventaire et la position dans `players/`. Sauvegarde auto toutes les 30 s et en quittant (Échap → « Sauvegarder et revenir au menu »).
- Menu : nom du monde, seed (vide = aléatoire, nombre, ou texte), Solo / Héberger / Rejoindre.
- `world.json` sauvegardé dans `user://saves/<monde>/` : on retrouve le même monde en relançant.
- Identité des joueurs provisoire : l'hôte est « hote » ; chaque autre joueur garde un jeton aléatoire (`user://player_token.txt`) qui lui fait retrouver inventaire et position en revenant, même juste après un plantage (la nouvelle connexion remplace l'ancienne). Deux clients lancés sur la même machine partagent ce jeton : le second remplace le premier. Les pseudos arrivent au jalon 3.
- Architecture serveur autoritaire dès le départ : en solo, un serveur local invisible envoie la seed au joueur par le même RPC qu'en réseau.

## Contrôles

| Touche | Action |
|---|---|
| Z Q S D (W A S D en QWERTY) | se déplacer |
| Souris | regarder |
| Espace | sauter (monter en vol) |
| Maj | courir |
| Ctrl | descendre en vol |
| F | vol libre on/off |
| Clic gauche | casser un bloc (maintenir pour enchaîner) |
| Clic droit | poser le bloc choisi |
| 1 à 4, molette | choisir le bloc |
| F3 (fn + F3 sur Mac) | infos de debug (position, seed, bloc visé, FPS) |
| Échap | pause : reprendre, ou sauvegarder et revenir au menu |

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
3. **Voxel Tools (édition GDExtension)** : sur la page releases de [Zylann/godot_voxel](https://github.com/Zylann/godot_voxel/releases), prendre la dernière version dont le titre contient « GDExtension » (tags en `x`, par ex. `v1.7x`). Copier le dossier `addons/zylann.voxel` de l'archive dans `addons/` du projet. Ce dossier n'est pas versionné (binaires natifs).
4. **Si macOS bloque la bibliothèque** (« développeur non identifié ») :
   ```bash
   xattr -dr com.apple.quarantine addons/
   ```
5. **Importer une première fois** (obligatoire avant de lancer en ligne de commande, sinon les ressources ne sont pas trouvées ; ouvrir le projet dans l'éditeur fait la même chose) :
   ```bash
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
   ```
   Puis ouvrir le projet dans Godot, ou lancer directement :
   ```bash
   /Applications/Godot.app/Contents/MacOS/Godot --path .
   ```
6. **MCP Godot pour Claude Code** : le fichier `.mcp.json` du projet le déclare déjà (Claude Code demandera de l'approuver). Il faut Node.js. Si Godot n'est pas dans `/Applications`, corriger `GODOT_PATH` dans `.mcp.json`.

## Tests

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot tools/run_tests.sh
```

Les tests vérifient le déterminisme de la seed, les bords en océan, la part de terre, le point d'apparition, que le générateur de voxels produit exactement le relief attendu, la bibliothèque de blocs, la sauvegarde `world.json` (y compris une seed 64 bits), les modifications de blocs (encodage, sauvegarde, application par le générateur), l'inventaire, et lancent une vraie partie solo : atterrir, nager, casser et poser via le serveur, refus du serveur (trop loin, pas dans l'inventaire…), viser et casser à la souris, puis recharger le monde et retrouver ses modifications.

Test réseau à deux processus (un hôte et un client sur la même machine) :

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot tools/run_net_test.sh
```

Captures d'écran automatiques (vue joueur, construction, vue aérienne, bord du monde) :

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path . -s tools/screenshot.gd -- --seed=123 --out=/tmp/captures
```

## Organisation

```
core/      constantes (WS), blocs, session réseau, seeds        partagé
server/    serveur autoritaire, sauvegarde du monde            serveur
client/    joueur, interface                                   client
world/     forme du monde (seed), générateur voxel, blocs      les deux
vehicles/  transports (jalon 4)
scenes/    menu principal, partie
tests/     tests automatiques
tools/     scripts (tests, captures)
docs/      cadrage
```

## Points d'attention

- **Déterminisme Mac / Linux** : en multi, le client recalcule le terrain à partir de la seed. Le bruit est en virgule flottante : un serveur Linux et un client Mac (ARM) pourraient différer d'un bloc à de rares endroits. À vérifier au jalon 3 (comparer un hash de chunks), avec en secours l'envoi des chunks par le serveur.
- **Mise à jour du relief** : changer `world/world_shape.gd` change tous les mondes existants. Incrémenter `WS.WORLDGEN_VERSION` (un avertissement s'affiche au chargement d'un ancien monde).
