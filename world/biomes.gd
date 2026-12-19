class_name Biomes
extends RefCounted
## Les biomes du monde. Leurs ids ne sont pas sauvegardés, mais ils entrent
## dans l'empreinte du relief (WorldShape.fingerprint) : on les garde stables
## et on ajoute les nouveaux à la fin.
##
## Chaque biome terrestre a une ressource dominante : le voyage compte, il faut
## parcourir plusieurs biomes pour tout fabriquer.

const OCEAN := 0
const BEACH := 1
const PLAINS := 2
const FOREST := 3
const MARSH := 4
const MOUNTAINS := 5

const COUNT := 6

## - name : nom affiché
## - map_color : teinte sur la carte
## - resource : bloc caractéristique (-1 : aucun)
## - resource_name : ce qu'on y trouve, pour la légende et les annonces
## - tree_per_mille : arbres pour mille cellules (jalon 6, arbres générés)
const DEFS := [
	{"key": "ocean", "name": "Océan", "map_color": Color("1d4f91"), "resource": -1, "resource_name": "",
		"tree_per_mille": 0},
	{"key": "beach", "name": "Plage et îlots", "map_color": Color("e3d29a"), "resource": Blocks.SAND,
		"resource_name": "sable", "tree_per_mille": 60},
	{"key": "plains", "name": "Plaine", "map_color": Color("9cc96b"), "resource": Blocks.CLAY,
		"resource_name": "argile", "tree_per_mille": 40},
	{"key": "forest", "name": "Forêt", "map_color": Color("3f7d3a"), "resource": Blocks.LOG,
		"resource_name": "bois", "tree_per_mille": 800},
	{"key": "marsh", "name": "Marais", "map_color": Color("5f6b3a"), "resource": Blocks.GLOWMOSS,
		"resource_name": "mousse luisante", "tree_per_mille": 120},
	{"key": "mountains", "name": "Montagne", "map_color": Color("9a9da1"), "resource": Blocks.COAL_ORE,
		"resource_name": "charbon", "tree_per_mille": 120},
]

## Biomes terrestres, dans l'ordre de la légende de la carte.
const LAND: Array[int] = [FOREST, PLAINS, MARSH, MOUNTAINS, BEACH]


static func is_valid(id: int) -> bool:
	return id >= 0 and id < COUNT


static func get_display_name(id: int) -> String:
	return DEFS[id]["name"] if is_valid(id) else ""


static func get_map_color(id: int) -> Color:
	return DEFS[id]["map_color"]


static func tree_per_mille(id: int) -> int:
	return DEFS[id]["tree_per_mille"] if is_valid(id) else 0


## Ressource dominante du biome (id de bloc), -1 s'il n'y en a pas.
static func resource_of(id: int) -> int:
	return DEFS[id]["resource"] if is_valid(id) else -1


## Biome dont `block_id` est la ressource dominante (« se trouve : … »), -1 sinon.
static func biome_of_resource(block_id: int) -> int:
	for id in COUNT:
		if DEFS[id]["resource"] == block_id:
			return id
	return -1


## Texte court : « Marais — mousse luisante ».
static func legend_text(id: int) -> String:
	var res: String = DEFS[id]["resource_name"]
	return get_display_name(id) if res.is_empty() else "%s — %s" % [get_display_name(id), res]


## Texte de l'annonce à l'entrée dans un biome.
static func announce_text(id: int) -> String:
	var res: String = DEFS[id]["resource_name"]
	return get_display_name(id) if res.is_empty() \
		else "%s — on y trouve : %s" % [get_display_name(id), res]
