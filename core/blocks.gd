class_name Blocks
extends RefCounted
## Registre des types de blocs. L'id d'un bloc est aussi son id dans les
## données voxel (canal TYPE de Voxel Tools) et son index dans la
## VoxelBlockyLibrary : l'ordre ci-dessous ne doit donc jamais changer une fois
## des mondes sauvegardés. On ajoute les nouveaux blocs à la fin.

const AIR := 0
const STONE := 1
const DIRT := 2
const GRASS := 3
const SAND := 4
const WATER := 5
const PLANKS := 6
const TOTEM := 7

const COUNT := 8

## Description de chaque bloc, indexée par id.
## - name : nom affiché
## - color : couleur de base (style « couleurs unies » en attendant les textures)
## - top_color : couleur de la face du dessus si différente (ex. herbe)
## - solid : on entre en collision avec
## - transparent : laisse voir les faces derrière lui
const DEFS := [
	{"key": "air", "name": "Air", "color": Color(0, 0, 0, 0), "solid": false, "transparent": true},
	{"key": "stone", "name": "Pierre", "color": Color("8a8d91"), "solid": true, "transparent": false},
	{"key": "dirt", "name": "Terre", "color": Color("7a5533"), "solid": true, "transparent": false},
	{"key": "grass", "name": "Herbe", "color": Color("7a5533"), "top_color": Color("6aa84f"), "solid": true, "transparent": false},
	{"key": "sand", "name": "Sable", "color": Color("d8c58a"), "solid": true, "transparent": false},
	{"key": "water", "name": "Eau", "color": Color(0.22, 0.45, 0.85, 0.6), "solid": false, "transparent": true},
	{"key": "planks", "name": "Planches", "color": Color("a7773f"), "solid": true, "transparent": false},
	{"key": "totem", "name": "Totem", "color": Color("f2a33a"), "solid": true, "transparent": false},
]


static func is_valid(id: int) -> bool:
	return id >= 0 and id < COUNT


static func get_def(id: int) -> Dictionary:
	assert(is_valid(id), "Id de bloc inconnu : %d" % id)
	return DEFS[id]


static func get_display_name(id: int) -> String:
	return get_def(id)["name"]


static func is_solid(id: int) -> bool:
	return is_valid(id) and get_def(id)["solid"]


## Blocs que le joueur peut avoir dans l'inventaire et poser (ordre de la barre).
const PLACEABLE: Array[int] = [STONE, DIRT, GRASS, SAND]


static func is_placeable(id: int) -> bool:
	return PLACEABLE.has(id)


## Blocs que l'on pose sans les avoir dans l'inventaire (on en a toujours) :
## le totem, qui fonde une base (jalon 5).
const UNLIMITED: Array[int] = [TOTEM]


static func is_unlimited(id: int) -> bool:
	return UNLIMITED.has(id)


## Barre de blocs : ce que l'on peut choisir de poser (touches 1 à 5).
const HOTBAR: Array[int] = [STONE, DIRT, GRASS, SAND, TOTEM]


## Vrai si on peut casser ce bloc (ni l'air, ni l'eau).
static func is_breakable(id: int) -> bool:
	return is_solid(id)


## Ce que l'on récupère en cassant un bloc. Pour l'instant le bloc lui-même
## (jeu chill : on récupère l'herbe telle quelle pour décorer).
static func drop_of(id: int) -> int:
	return id


## Blocs que l'on peut remplacer en posant (on pose dans l'air ou dans l'eau).
static func is_replaceable(id: int) -> bool:
	return id == AIR or id == WATER
