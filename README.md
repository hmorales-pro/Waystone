# Waystone

Jeu voxel chill : un monde de blocs fini, généré par seed, où l'on explore, récolte et construit à son rythme. Seul ou à plusieurs.

Cadrage complet : [`docs/cadrage.md`](docs/cadrage.md). Règles pour Claude Code : [`CLAUDE.md`](CLAUDE.md).

## État actuel

| Jalon | État |
|---|---|
| 0. Installation, terrain en blocs, joueur qui se déplace | fait |
| 1. Monde par seed, collines, océan, monde fini avec bords | fait |
| 2. Casser / poser, inventaire, sauvegarde des modifications | fait |
| 3. Multijoueur (Héberger / Rejoindre) | fait : pseudos, les autres joueurs sont affichés et se déplacent, modifications en direct, vérification du relief entre machines |
| 4. Premier transport : le radeau | fait : appeler son radeau sur l'eau, prendre la barre, naviguer, passagers, synchronisé en multi |
| 5. Les bases | fait : totem, zone protégée, invités, point de réapparition, carte avec les bases |

Ce qui existe :

- Monde de 2 048 × 2 048 × 256 blocs, généré à partir d'une seed (même seed = même monde).
- Relief : océan profond sur les bords (avec une brume qui s'épaissit en s'approchant), plages, plaines, collines, montagnes, lacs. Pas de falaises pour l'instant.
- Blocs : pierre, terre, herbe, sable, eau, planches (pour l'instant seulement sur les radeaux), totem. Style couleurs unies (atlas généré par code, facile à remplacer par des textures 16 × 16).
- Joueur à la première personne avec collisions, saut, course, vol libre, nage.
- Casser et poser des blocs (clic gauche / droit), contour du bloc visé, barre de 4 blocs (pierre, terre, herbe, sable). Le bloc cassé va dans l'inventaire ; on pose ce qu'on a.
- Tout passe par le serveur : il vérifie la portée, l'inventaire, que le bloc touche quelque chose et qu'aucun joueur n'est dedans, puis diffuse le changement.
- Sauvegarde : les blocs modifiés (écart par rapport à la seed) vont dans `chunks/x_y_z.bin`, l'inventaire et la position dans `players/`. Sauvegarde auto toutes les 30 s et en quittant (Échap → « Sauvegarder et revenir au menu »).
- Menu : pseudo, nom du monde, seed (vide = aléatoire, nombre, ou texte), Solo / Héberger / Rejoindre.
- `world.json` sauvegardé dans `user://saves/<monde>/` : on retrouve le même monde en relançant.
- Multijoueur : chacun voit les autres (personnage en blocs à sa couleur, tête qui suit le regard, pseudo au-dessus) et les blocs cassés ou posés en direct. Messages « X a rejoint / a quitté la partie ».
- Pseudos : un joueur retrouve son inventaire et sa position sur chaque monde grâce à son pseudo (sans tenir compte des majuscules). Un jeton secret, créé au premier lancement (`user://player_token.txt`), empêche quelqu'un d'autre de le reprendre : chaque monde ne reçoit qu'une preuve calculée à partir du jeton et de l'identifiant du monde, jamais le jeton lui-même. Un pseudo déjà en jeu ou appartenant à un autre joueur du monde est refusé avec un message. Revenir juste après un plantage remplace l'ancienne connexion. **Changer d'ordinateur** : copier `player_token.txt` (dans le dossier de données de Godot pour Waystone) sur le nouveau, sinon le pseudo y sera refusé sur les mondes déjà visités ; l'hôte peut aussi supprimer `players/j_<pseudo>.json` du monde (l'inventaire est alors perdu).
- Un client d'une autre version que l'hôte est refusé avec un message clair (ou, avec une des toutes premières versions du jalon 3, après 15 s sans réponse).
- Radeau : chaque joueur a son radeau (3 × 4 planches). **B** l'appelle sur l'eau visée (à 10 blocs au plus), ou le déplace s'il existe déjà. Près du radeau, **E** prend la barre : Z / S avancent et reculent, Q / D tournent, **E** lâche la barre. Les autres peuvent monter dessus et sont emportés, ou prendre la barre si elle est libre ; le propriétaire peut toujours la reprendre (ou rappeler son radeau). Un barreur qui s'éloigne du radeau lâche la barre. Le radeau s'arrête au bord de l'eau (il ne monte pas sur la terre) et devant un autre radeau, ne peut pas être appelé à moins de 5 blocs d'un autre, et s'arrête si le barreur ne donne plus de consigne (déconnexion). On ne peut pas poser de bloc dans l'eau sous un radeau. Position et cap sont sauvegardés dans `rafts.json`.
- Bases : le **totem** (touche 5, en nombre illimité) se pose comme un bloc et fonde une base, autant de fois qu'on veut (16 par joueur au plus). Il revendique une zone de 33 × 33 blocs sur toute la hauteur : seuls le propriétaire et ses invités y cassent et posent. Deux zones ne se chevauchent pas, et aucune ne s'approche à moins de 16 blocs du point de départ du monde (les nouveaux venus n'apparaissent jamais chez quelqu'un). **E** en visant le totem ouvre le panneau de la base : la renommer, inviter ou retirer des joueurs (par pseudo), en faire son point de réapparition. La première base devient le point de réapparition ; **H** (ou le menu pause) y ramène, à côté du totem (sans base : au point de départ du monde). Retirer son totem supprime la base. Le nom de la base flotte au-dessus du totem et un message annonce l'entrée dans une zone. Sauvegarde dans `bases.json` (et la base de réapparition avec le joueur).
- Artisanat (sac, **Tab**, colonne Fabrication) : planches (1 tronc), établi (4 planches) et feu de camp (2 troncs, 3 pierres) se font partout ; pierre taillée, briques (argile, charbon), verre (sable, charbon) et lanterne (verre, mousse luisante, planches) demandent un **établi ou un totem** posé à 4 blocs au plus. Chaque ingrédient s'affiche en possédé/requis, avec le biome où le trouver s'il manque. Le serveur vérifie tout et fabrique d'un coup (rien n'est retiré si quelque chose manque) ; « Nouvelle recette possible » s'affiche quand on a de quoi faire une recette.
- Carte (**M**) : le monde vu du dessus, calculé à partir de la seed (les blocs modifiés n'y apparaissent pas), avec les zones des bases (les siennes en jaune, celles où l'on est invité en vert), le joueur et les autres joueurs.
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
| 1 à 9, molette | choisir la case de la barre de blocs (9 : totem) |
| Tab | sac : tous ses blocs, où les trouver ; un clic met le bloc dans la case choisie ; fabrication (×1, ×5) |
| E (en visant un totem) | gérer la base |
| H | retourner à sa base |
| M | carte |
| B | appeler son radeau sur l'eau visée |
| E | prendre ou lâcher la barre du radeau (Z / S : avancer, reculer ; Q / D : tourner) |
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

Les tests vérifient le déterminisme de la seed, les bords en océan, la part de terre, le point d'apparition, que le générateur de voxels produit exactement le relief attendu, la bibliothèque de blocs, la sauvegarde `world.json` (y compris une seed 64 bits), les modifications de blocs (encodage, sauvegarde, application par le générateur), l'inventaire, et lancent une vraie partie solo : atterrir, nager, casser et poser via le serveur, refus du serveur (trop loin, pas dans l'inventaire…), viser et casser à la souris, puis recharger le monde et retrouver ses modifications. Pour le radeau : refus (terre, trop loin, autre radeau trop près), prendre la barre, naviguer au clavier, tourner, s'arrêter sans barreur, s'échouer au bord, passager emporté, et radeau retrouvé après rechargement. Pour les bases : zones, droits (propriétaire, invités), refus expliqués, panneau, retour à la base (place libre près du totem), retrait du totem, carte (image du relief), sauvegarde et rechargement.

Test réseau à deux processus (un hôte et un client sur la même machine) :

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot tools/run_net_test.sh
```

Il vérifie que le client reçoit le monde et les modifications, que son relief est identique à celui de l'hôte, que chacun voit l'autre avec son pseudo et le voit bouger, que les blocs cassés sont partagés, que le radeau de l'hôte est visible à l'arrivée du client puis se déplace chez lui, que les bases sont partagées (l'hôte invite le client, le client fonde la sienne et y rentre avec H), et qu'un joueur qui se reconnecte retrouve son inventaire.

**Deux joueurs sur la même machine** (pour essayer le multi seul) : lancer chaque copie avec un profil différent, sinon elles ont le même pseudo et le même jeton.

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path . -- --profil=deux
```

Captures d'écran automatiques (vue joueur, construction, autre joueur, radeau, à la barre, base, carte, vue aérienne, bord du monde) :

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path . -s tools/screenshot.gd -- --seed=123 --out=/tmp/captures
```

## Organisation

```
core/      constantes (WS), blocs, session réseau, seeds        partagé
server/    serveur autoritaire, sauvegarde, radeaux, bases      serveur
client/    joueur, interface, carte, panneau de base             client
world/     forme du monde (seed), générateur voxel, blocs      les deux
vehicles/  structures mobiles : blocs hors terrain, radeau         client (simulation dans server/)
scenes/    menu principal, partie
tests/     tests automatiques
tools/     scripts (tests, captures)
docs/      cadrage
```

## Points d'attention

- **Déterminisme Mac / Linux** : en multi, le client recalcule le terrain à partir de la seed. Le bruit est en virgule flottante : un serveur Linux et un client Mac (ARM) pourraient différer d'un bloc à de rares endroits. L'hôte envoie une empreinte du relief (`WorldShape.fingerprint`, 2 304 colonnes réparties sur tout le monde) : si celle du client diffère, un message l'avertit. Pas encore vérifié sur un vrai couple Mac / PC. En cas d'écart, le secours prévu est l'envoi des chunks par le serveur (pas encore fait).
- **Mise à jour du relief** : changer `world/world_shape.gd` change tous les mondes existants. Incrémenter `WS.WORLDGEN_VERSION` (un avertissement s'affiche au chargement d'un ancien monde).
