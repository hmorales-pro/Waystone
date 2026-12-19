# Waystone

Jeu voxel chill : un monde de blocs fini, généré par seed, où l'on explore, récolte et construit à son rythme. Seul ou à plusieurs.

Cadrage complet : [`docs/cadrage.md`](docs/cadrage.md). Règles pour Claude Code : [`CLAUDE.md`](CLAUDE.md).

## État actuel

| Jalon | État |
|---|---|
| 0. Installation, terrain en blocs, joueur qui se déplace | fait |
| 1. Monde par seed, collines, océan, monde fini avec bords | fait |
| 2. Casser / poser, inventaire, sauvegarde des modifications | à faire |
| 3. Multijoueur (Héberger / Rejoindre) | base posée : la connexion et l'envoi de la seed marchent, les autres joueurs ne sont pas encore affichés |

Ce qui existe :

- Monde de 2 048 × 2 048 × 256 blocs, généré à partir d'une seed (même seed = même monde).
- Relief : océan profond sur les bords, plages, plaines, collines, montagnes, lacs.
- Blocs : pierre, terre, herbe, sable, eau. Style couleurs unies (atlas généré par code, facile à remplacer par des textures 16 × 16).
- Joueur à la première personne avec collisions, saut, course, vol libre.
- Menu : nom du monde, seed (vide = aléatoire, nombre, ou texte), Solo / Héberger / Rejoindre.
- `world.json` sauvegardé dans `user://saves/<monde>/` : on retrouve le même monde en relançant.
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
| F3 | infos de debug (position, seed, FPS) |
| Échap | libérer la souris (clic pour la reprendre) |

## Installation sur Mac

1. **Godot 4.8** (ou plus récent) :
   ```bash
   brew install --cask godot
   ```
2. **Cloner le projet** :
   ```bash
   git clone https://github.com/hmorales-pro/Waystone.git
   ```
3. **Voxel Tools (édition GDExtension)** : sur la page releases de [Zylann/godot_voxel](https://github.com/Zylann/godot_voxel/releases), prendre la dernière version dont le titre contient « GDExtension » (tags en `x`, par ex. `v1.7x`). Copier le dossier `addons/zylann.voxel` de l'archive dans `addons/` du projet. Ce dossier n'est pas versionné (binaires natifs).
4. **Si macOS bloque la bibliothèque** (« développeur non identifié ») :
   ```bash
   xattr -dr com.apple.quarantine addons/
   ```
5. **Ouvrir le projet** dans Godot, ou lancer directement :
   ```bash
   /Applications/Godot.app/Contents/MacOS/Godot --path .
   ```
6. **MCP Godot pour Claude Code** : le fichier `.mcp.json` du projet le déclare déjà (Claude Code demandera de l'approuver). Il faut Node.js. Si Godot n'est pas dans `/Applications`, corriger `GODOT_PATH` dans `.mcp.json`.

## Tests

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot tools/run_tests.sh
```

Les tests vérifient le déterminisme de la seed, les bords en océan, la part de terre, le point d'apparition, que le générateur de voxels produit exactement le relief attendu, la bibliothèque de blocs, la sauvegarde `world.json` (y compris une seed 64 bits), et lancent une vraie partie solo où le joueur doit atterrir et tenir sur le sol.

Captures d'écran automatiques (vue joueur, vue aérienne, bord du monde) :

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
