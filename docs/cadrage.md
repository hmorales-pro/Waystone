# Jeu voxel chill : document de cadrage

Nom du jeu : **Waystone**
Date : 19 décembre 2026

## 1. Le concept en une phrase

Un monde de blocs façon Minecraft, fini et généré par seed, où l'on explore, récolte et construit à son rythme, avec un moyen de transport et la liberté de créer une ou plusieurs bases. Jouable en solo ou à plusieurs, façon Project Zomboid.

## 2. Les piliers

- **Chill** : pas de pression, peu ou pas de combat, faim et fatigue légères ou désactivables.
- **Liberté de s'installer** : aucune base imposée. Le joueur pose un totem où il veut, autant de fois qu'il veut.
- **Le voyage compte** : les ressources sont réparties par biome, ce qui donne une vraie raison de bouger et de relier ses bases.
- **Ensemble ou seul** : le même monde, la même expérience, avec 1 ou plusieurs joueurs.

## 3. Le monde

- Monde **fini** (taille de départ : 2 048 × 2 048 blocs, hauteur 256, à ajuster après tests).
- Généré par une **seed** : même seed = même monde. En multi, le serveur envoie la seed, pas le terrain.
- Bords naturels : océan profond, brume, falaises.
- Biomes envisagés : plage et îlots, forêt, plaine, montagne, marais. Chaque biome a une ressource dominante.
- Terrain entièrement **creusable et constructible** (style Minecraft).
- Sauvegarde : seuls les chunks **modifiés** par les joueurs sont stockés.

## 4. Les bases

- Une base démarre avec un **totem** (ou feu de camp) posé par le joueur.
- Le totem revendique une petite zone (ex. 32 × 32 blocs) : point de réapparition, marqueur sur la carte, coffre partagé.
- Pas de limite au nombre de bases (ou une limite douce liée à une ressource rare).
- En multi : une base appartient à un joueur ou à un groupe, avec des droits simples (propriétaire, invités).

## 5. Les transports

Progression envisagée :

1. Barque ou radeau simple
2. Radeau agrandissable (on construit dessus, base mobile façon Raft)
3. Chariot ou monture pour la terre ferme
4. Montgolfière ou voilier pour les longues distances

**Point technique à prototyper tôt** : une structure de blocs qui se déplace (le radeau) est un cas différent du terrain fixe. C'est le chantier le plus risqué du projet, à tester dès le jalon 4.

## 6. Choix techniques

| Sujet | Choix | Pourquoi |
|---|---|---|
| Moteur | Godot 4 | Gratuit, open source, tourne bien sur Mac, fichiers texte faciles à éditer par Claude Code |
| Voxels | Voxel Tools (Zylann) | Terrain en blocs façon Minecraft, édition en temps réel, synchro multijoueur intégrée |
| Édition | GDExtension en priorité, module en secours | La GDExtension marche avec le Godot officiel (4.4.1+) et a des binaires macOS universels ; le module impose un Godot recompilé et des templates d'export personnalisés |
| Langage | GDScript | Proche de Python, bien connu de Claude Code, pas de build |
| Réseau | Multijoueur haut niveau de Godot (ENet) | Intégré, compatible avec le synchroniseur de Voxel Tools |
| Assistant | Claude Code + un MCP Godot | Claude lit, écrit, lance et vérifie le projet |
| Versionnement | Git dès le premier jour | Indispensable avec un agent qui modifie beaucoup de fichiers |

À noter : la version GDExtension de Voxel Tools n'inclut pas FastNoise2. On utilise donc le bruit intégré à Godot (FastNoiseLite), largement suffisant.

## 7. Architecture

### Règle d'or

**Le solo est un multi avec un seul joueur.** Le jeu lance toujours un serveur (local en solo) et le client s'y connecte.

### Trois modes

- **Solo** : serveur local invisible, un seul client.
- **Héberger** : un joueur ouvre sa partie, ses amis se connectent à son IP.
- **Serveur dédié** : export Godot sans affichage (headless), qui tourne sur un VPS Linux.

### Responsabilités

- **Serveur (autoritaire)** : seed, état des chunks modifiés, validation de chaque action (casser, poser, ouvrir un coffre, conduire), sauvegarde, bases et droits.
- **Client** : affichage, saisie, prédiction locale des actions pour que ça reste fluide, interface.

### Organisation du projet

```
projet/
  CLAUDE.md              règles pour Claude Code
  addons/                Voxel Tools (GDExtension)
  core/                  code partagé (ids de blocs, recettes, constantes)
  server/                logique serveur, sauvegarde, bases
  client/                joueur, caméra, interface
  world/                 génération, biomes, terrain
  vehicles/              transports
  scenes/                main, menu, partie
  saves/                 ignoré par Git
```

### Sauvegarde

- `world.json` : seed, taille, version, date
- `chunks/x_y_z.bin` : uniquement les chunks modifiés
- `bases.json` : liste des bases (position, propriétaire, droits)
- `players/<id>.json` : inventaire, position, base de réapparition

## 8. Feuille de route

Chaque jalon se termine par quelque chose de **jouable**.

### Jalon 0 : installation (1 soirée)
Godot + Voxel Tools + Claude Code + MCP sur le Mac, projet Git créé, une scène qui affiche un terrain plat en blocs.

### Jalon 1 : le monde (1 à 2 semaines)
Génération par seed, 3 types de blocs, collines et océan, monde fini avec bords, déplacement à la première personne.

### Jalon 2 : creuser et construire (1 semaine)
Casser et poser des blocs, inventaire minimal, sauvegarde et rechargement des modifications.

### Jalon 3 : le multi (1 à 2 semaines)
Serveur local, menu Solo / Héberger / Rejoindre, un 2e joueur voit le même monde et les modifications en direct.

### Jalon 4 : premier transport (1 à 2 semaines)
Radeau simple sur l'eau, montée et descente, synchronisé en multi. On valide ici l'approche « structure mobile ».

### Jalon 5 : les bases (1 semaine)
Totem, zone revendiquée, réapparition, marqueurs sur une carte simple.

### Jalon 6 : boucle de jeu (2 semaines)
Biomes, ressources réparties, craft de base, cycle jour/nuit.

### Jalon 7 : style visuel mid-poly
Sortir du look « Minecraft » : relief et blocs plus détaillés (arêtes adoucies, facettes, variations de couleur, végétation), sans changer les règles (on creuse et construit toujours en blocs). Prototypes comparés en captures avant de choisir.

### Jalon 8 : animaux et combat
Animaux par biome (simulés par le serveur), actions sur eux (frapper, chasser, ressources), combat simple.

### Jalon 9 : transports avancés
Radeau agrandissable (base mobile), puis chariot ou monture, puis montgolfière ou voilier.

### Jalon 10 : ambiance sonore
Sons des pas, des blocs, de l'eau, ambiance par biome, jour et nuit.

### Jalon 11 : serveur dédié
Serveur sans affichage sur un VPS, administration simple.

### Ensuite
Polish.

## 9. Installation sur Mac

### Prérequis
- Git, Node.js (pour le MCP), Claude Code

### Étapes

1. **Installer Godot 4 officiel** (4.4.1 ou plus) depuis godotengine.org, ou :
   ```bash
   brew install --cask godot
   ```

2. **Créer le projet** dans Godot (renderer Forward+), puis :
   ```bash
   cd ~/chemin/du/projet
   git init
   ```

3. **Ajouter Voxel Tools (GDExtension)** : télécharger l'édition GDExtension depuis la page releases de github.com/Zylann/godot_voxel, copier le dossier `addons` fourni à la racine du projet, relancer Godot.

4. **Si macOS bloque la bibliothèque** (message « développeur non identifié ») :
   ```bash
   xattr -dr com.apple.quarantine addons/
   ```

5. **Récupérer la démo de référence** (pour s'en inspirer, pas pour travailler dedans) :
   ```bash
   git clone https://github.com/Zylann/voxelgame
   ```
   La scène `blocky_game` montre un terrain façon Minecraft. Elle peut nécessiter l'édition module ; on l'utilise comme lecture de code.

6. **Brancher le MCP Godot dans Claude Code** :
   ```bash
   claude mcp add godot \
     -e GODOT_PATH=/Applications/Godot.app/Contents/MacOS/Godot \
     -- npx @coding-solo/godot-mcp
   ```

7. **Créer `CLAUDE.md`** à la racine (voir section 10).

### Plan B
Si la GDExtension pose problème : télécharger un build « Godot + Voxel Tools » (édition module) depuis les releases ou les artefacts GitHub Actions macOS du dépôt, et pointer `GODOT_PATH` dessus. Attention : il faudra alors des templates d'export personnalisés pour distribuer le jeu.

## 10. CLAUDE.md de départ

```markdown
# Projet jeu voxel

## Stack
- Godot 4 (GDScript), Voxel Tools en GDExtension
- Multijoueur haut niveau de Godot (ENet), serveur autoritaire

## Règles
- Le solo passe toujours par un serveur local. Jamais de logique de jeu côté client seul.
- Toute action qui modifie le monde passe par le serveur (RPC), qui valide puis diffuse.
- Code partagé dans core/, logique serveur dans server/, rendu et saisie dans client/.
- Pas de nombres magiques : ids de blocs et constantes dans core/.
- Après chaque modification, lancer le projet via le MCP et vérifier qu'il n'y a pas d'erreur.
- Un commit Git par étape fonctionnelle, message en français.

## Jalon en cours
Jalon 0 : terrain plat en blocs affiché, joueur qui se déplace.
```

## 11. Questions ouvertes

- Taille finale du monde et distance d'affichage sur un Mac moyen
- Style visuel : **mid-poly** (décidé), approche exacte choisie au jalon 7 sur prototypes
- Nombre de joueurs visé en multi (2 à 4 ? 8 ? plus ?)
- Combat : **oui** (décidé), au minimum les actions sur les animaux (jalon 8)
- ~~Nom du jeu~~ : **Waystone** (décidé)
