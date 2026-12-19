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

const COUNT := 6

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
