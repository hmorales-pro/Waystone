class_name Recipes
extends RefCounted
## Recettes d'artisanat (jalon 6). Logique pure, partagée par le serveur (qui
## valide et applique) et le client (qui affiche ce qu'il manque).
##
## Une recette se désigne toujours par sa clé texte (« planks »), jamais par
## son rang dans la liste : on peut en ajouter ou en réordonner sans casser le
## protocole. Une fabrication est « tout ou rien » : on vérifie tout, puis on
## retire les ingrédients et on ajoute le résultat.
##
## - in : ingrédients {id de bloc: nombre} pour une fabrication
## - out, n : bloc obtenu et nombre par fabrication
## - station : vrai si la recette se fait près d'un établi ou d'un totem
##   (WS.CRAFT_STATION_REACH), faux si elle se fait n'importe où

const LIST := [
	{"key": "planks", "in": {Blocks.LOG: 1}, "out": Blocks.PLANKS, "n": 4, "station": false},
	{"key": "workbench", "in": {Blocks.PLANKS: 4}, "out": Blocks.WORKBENCH, "n": 1, "station": false},
	{"key": "campfire", "in": {Blocks.LOG: 2, Blocks.STONE: 3}, "out": Blocks.CAMPFIRE, "n": 1, "station": false},
	{"key": "cut_stone", "in": {Blocks.STONE: 4}, "out": Blocks.CUT_STONE, "n": 4, "station": true},
	{"key": "bricks", "in": {Blocks.CLAY: 3, Blocks.COAL_ORE: 1}, "out": Blocks.BRICKS, "n": 4, "station": true},
	{"key": "glass", "in": {Blocks.SAND: 3, Blocks.COAL_ORE: 1}, "out": Blocks.GLASS, "n": 3, "station": true},
	{"key": "lantern", "in": {Blocks.GLASS: 1, Blocks.GLOWMOSS: 1, Blocks.PLANKS: 1}, "out": Blocks.LANTERN,
		"n": 2, "station": true},
]

## Blocs qui servent d'établi : l'établi, et le totem d'une base.
const STATIONS: Array[int] = [Blocks.WORKBENCH, Blocks.TOTEM]

const REFUSAL_UNKNOWN := "recette inconnue"
const REFUSAL_STATION := "il faut être près d'un établi ou d'un totem"
const REFUSAL_FULL := "inventaire plein"


## Recette de clé `key`, ou {} si elle n'existe pas.
static func find(key: String) -> Dictionary:
	for r: Dictionary in LIST:
		if r["key"] == key:
			return r
	return {}


## Nom affiché d'une recette : celui du bloc obtenu.
static func get_display_name(r: Dictionary) -> String:
	return Blocks.get_display_name(r["out"])


## Ingrédients qui manquent pour `times` fabrications : {id: nombre manquant}.
static func missing(inv: Inventory, r: Dictionary, times: int) -> Dictionary:
	var out := {}
	var ingredients: Dictionary = r["in"]
	for id: int in ingredients:
		var need: int = ingredients[id] * times
		var have := inv.get_count(id)
		if have < need:
			out[id] = need - have
	return out


## Vrai si l'inventaire contient les ingrédients d'une fabrication (sans
## regarder l'établi ni la place pour le résultat).
static func has_ingredients(inv: Inventory, r: Dictionary) -> bool:
	return missing(inv, r, 1).is_empty()


## Raison pour laquelle on ne peut pas fabriquer `times` fois la recette `r`,
## ou "" si c'est possible. `station_ok` : un établi ou un totem est à portée.
## Contrôles, dans l'ordre : nombre de fabrications, établi, ingrédients,
## place dans l'inventaire.
static func refusal(inv: Inventory, r: Dictionary, times: int, station_ok: bool) -> String:
	if r.is_empty():
		return REFUSAL_UNKNOWN
	if times < 1 or times > WS.CRAFT_MAX_BATCH:
		return "nombre de fabrications invalide (1 à %d)" % WS.CRAFT_MAX_BATCH
	if r["station"] and not station_ok:
		return REFUSAL_STATION
	var lacking := missing(inv, r, times)
	if not lacking.is_empty():
		var parts := PackedStringArray()
		for id: int in lacking:
			parts.append("%d %s" % [lacking[id], Blocks.get_display_name(id)])
		return "il manque : %s" % ", ".join(parts)
	if not inv.can_add(r["out"], r["n"] * times):
		return REFUSAL_FULL
	return ""


## Fabrique `times` fois la recette `r` (établi déjà vérifié par l'appelant) :
## tout ou rien. Renvoie false, sans rien changer, si c'est impossible.
static func apply(inv: Inventory, r: Dictionary, times: int) -> bool:
	if refusal(inv, r, times, true) != "":
		return false
	var ingredients: Dictionary = r["in"]
	for id: int in ingredients:
		inv.remove(id, ingredients[id] * times)
	inv.add(r["out"], r["n"] * times)
	return true


## Vrai si un établi ou un totem posé est à portée des yeux `eye` (Tchebychev,
## WS.CRAFT_STATION_REACH autour du bloc des yeux). Ce sont toujours des blocs
## posés par des joueurs : on ne regarde que les modifications (`edits`).
static func station_near(edits: ChunkEdits, eye: Vector3) -> bool:
	return not edits.find_blocks_near(Vector3i(eye.floor()), WS.CRAFT_STATION_REACH, STATIONS).is_empty()


## Clés des recettes dont on a les ingrédients (au moins une fabrication).
static func keys_with_ingredients(inv: Inventory) -> Array[String]:
	var out: Array[String] = []
	for r: Dictionary in LIST:
		if has_ingredients(inv, r):
			out.append(r["key"])
	return out
