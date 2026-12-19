class_name WS
extends RefCounted
## Constantes partagées par le client et le serveur.
## Règle : aucun nombre magique ailleurs dans le code de jeu, tout vient d'ici.

# --- Version ---------------------------------------------------------------

## Version du format de sauvegarde. À incrémenter si le format change.
const SAVE_FORMAT_VERSION := 1
## Version du générateur de monde. Une même seed avec une autre version peut
## donner un autre monde : on la stocke dans world.json pour le détecter.
const WORLDGEN_VERSION := 1

# --- Monde ------------------------------------------------------------------

## Taille du monde en blocs (X et Z). Monde fini : de 0 à WORLD_SIZE - 1.
const WORLD_SIZE := 2048
## Hauteur du monde en blocs. Y va de 0 à WORLD_HEIGHT - 1.
const WORLD_HEIGHT := 256
## Taille d'un chunk (imposée par VoxelTerrain : blocs de 16³).
const CHUNK_SIZE := 16
## Niveau de la mer : les blocs d'eau remplissent tout ce qui est vide
## sous ce niveau (y < SEA_LEVEL).
const SEA_LEVEL := 64

# --- Relief -----------------------------------------------------------------

## Hauteur du fond de l'océan profond (bords du monde).
const OCEAN_FLOOR := 28
## Hauteur moyenne des plaines.
const LAND_BASE := 70
## Amplitude des collines au-dessus de LAND_BASE.
const HILLS_AMPLITUDE := 22
## Amplitude supplémentaire des montagnes.
const MOUNTAIN_AMPLITUDE := 70
## Largeur (en blocs) de la bande des bords où le relief plonge vers l'océan.
const EDGE_FALLOFF := 384
## Épaisseur de la couche de terre sous l'herbe.
const DIRT_DEPTH := 4
## Les plages : sable jusqu'à cette hauteur au-dessus de la mer.
const BEACH_HEIGHT := 1
## Plus haut point possible du terrain (sert à remplir l'air sans calcul).
const TERRAIN_MAX_Y := LAND_BASE + HILLS_AMPLITUDE + MOUNTAIN_AMPLITUDE + 4

# --- Affichage ---------------------------------------------------------------

## Distance d'affichage du joueur local (en blocs).
const VIEW_DISTANCE := 160

# --- Joueur ------------------------------------------------------------------

const PLAYER_WALK_SPEED := 4.5
const PLAYER_SPRINT_SPEED := 7.5
const PLAYER_FLY_SPEED := 18.0
const PLAYER_JUMP_VELOCITY := 7.5 # saute un peu plus d'un bloc
const PLAYER_GRAVITY := 22.0
const PLAYER_MOUSE_SENSITIVITY := 0.0025
## Hauteur des yeux au-dessus des pieds.
const PLAYER_EYE_HEIGHT := 1.6
## Le joueur ne peut pas sortir du monde : marge par rapport aux bords.
const PLAYER_BORDER_MARGIN := 0.5
## Délai max (s) d'attente du terrain sous le joueur avant de le lâcher.
const SPAWN_WAIT_TIMEOUT := 20.0

# --- Réseau ------------------------------------------------------------------

const DEFAULT_PORT := 24680
const MAX_PLAYERS := 8
## Identifiant réseau du serveur (convention Godot).
const SERVER_PEER_ID := 1

# --- Sauvegarde --------------------------------------------------------------

## Dossier des sauvegardes. user:// car res:// est en lecture seule une fois
## le jeu exporté. Sur Mac : ~/Library/Application Support/Godot/app_userdata/Waystone/saves
const SAVES_DIR := "user://saves"
const DEFAULT_WORLD_NAME := "monde"
