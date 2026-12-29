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
## Ingrédients et résultat sont des « entrées » (Items) : un id de bloc ou la
## clé texte d'un objet, mêlés comme on veut.
##
## - in : ingrédients {entrée: nombre} pour une fabrication
## - out, n : entrée obtenue et nombre par fabrication
## - station : clé du poste (STATIONS) près duquel elle se fait
##   (WS.CRAFT_STATION_REACH), "" si elle se fait n'importe où
## - needs : ce qu'il faut attendre dans le monde (clé de NEEDS), absent si rien

const STATION_NONE := ""
const STATION_BENCH := "bench"
const STATION_FIRE := "fire"

const LIST := [
	{"key": "planks", "in": {Blocks.LOG: 1}, "out": Blocks.PLANKS, "n": 4, "station": STATION_NONE},
	{"key": "workbench", "in": {Blocks.PLANKS: 4}, "out": Blocks.WORKBENCH, "n": 1, "station": STATION_NONE},
	{"key": "campfire", "in": {Blocks.LOG: 2, Blocks.STONE: 3}, "out": Blocks.CAMPFIRE, "n": 1, "station": STATION_NONE},
	{"key": "cut_stone", "in": {Blocks.STONE: 4}, "out": Blocks.CUT_STONE, "n": 4, "station": STATION_BENCH},
	{"key": "bricks", "in": {Blocks.CLAY: 3, Blocks.COAL_ORE: 1}, "out": Blocks.BRICKS, "n": 4, "station": STATION_BENCH},
	{"key": "glass", "in": {Blocks.SAND: 3, Blocks.COAL_ORE: 1}, "out": Blocks.GLASS, "n": 3, "station": STATION_BENCH},
	{"key": "lantern", "in": {Blocks.GLASS: 1, Blocks.GLOWMOSS: 1, Blocks.PLANKS: 1}, "out": Blocks.LANTERN,
		"n": 2, "station": STATION_BENCH},
	# Avec les présents des bêtes (jalon 10), à l'établi.
	{"key": "feather_cushion", "in": {"waystone:feather": 4, Blocks.PLANKS: 1}, "out": Blocks.FEATHER_CUSHION, "n": 2,
		"station": STATION_BENCH},
	{"key": "felt", "in": {"waystone:fleece": 2}, "out": Blocks.FELT, "n": 2, "station": STATION_BENCH},
	{"key": "shell_mosaic", "in": {"waystone:crab_shell": 2, Blocks.CUT_STONE: 2}, "out": Blocks.SHELL_MOSAIC, "n": 4,
		"station": STATION_BENCH},
	# Un lit, et de quoi mener son radeau (jalon 11), à l'établi.
	{"key": "bunk", "in": {Blocks.LEAVES: 2, Blocks.PLANKS: 4}, "out": Blocks.BUNK, "n": 1, "station": STATION_BENCH},
	{"key": "sail", "in": {"waystone:fleece": 3, Blocks.LOG: 3}, "out": Blocks.SAIL, "n": 1, "station": STATION_BENCH},
	# Deux d'un coup : il en faut une dans chaque base (jalon 11).
	{"key": "passage_stone", "in": {Blocks.CUT_STONE: 8, Blocks.GLOWMOSS: 4, Blocks.GLASS: 2, Blocks.CLAY: 4, Blocks.LOG: 2},
		"out": Blocks.PASSAGE_STONE, "n": 2, "station": STATION_BENCH, "needs": NEED_MOTHER_LIT},
	# Outils facultatifs (jalon 10), à l'établi : un bois de mue chacun.
	{"key": "axe", "in": {Blocks.PLANKS: 2, Blocks.CUT_STONE: 1, "waystone:shed_antler": 1}, "out": "waystone:axe", "n": 1,
		"station": STATION_BENCH},
	{"key": "pickaxe", "in": {Blocks.PLANKS: 2, Blocks.CUT_STONE: 2, "waystone:shed_antler": 1}, "out": "waystone:pickaxe",
		"n": 1, "station": STATION_BENCH},
	# Regarder au loin (jalon 11), à l'établi.
	{"key": "spyglass", "in": {Blocks.GLASS: 2, Blocks.PLANKS: 1}, "out": "waystone:spyglass", "n": 1, "station": STATION_BENCH},
	# Porter sur soi (jalon 11), à l'établi.
	{"key": "pocket_lantern", "in": {Blocks.LANTERN: 1, "waystone:shed_antler": 1}, "out": "waystone:pocket_lantern", "n": 1,
		"station": STATION_BENCH},
	{"key": "walking_boots", "in": {"waystone:fleece": 2}, "out": "waystone:walking_boots", "n": 1, "station": STATION_BENCH},
	# Cuisine (jalon 10), au feu de camp.
	{"key": "baked_egg", "in": {"waystone:egg": 1}, "out": "waystone:baked_egg", "n": 1, "station": STATION_FIRE},
	{"key": "berry_tart", "in": {"waystone:berries": 4, "waystone:egg": 1}, "out": "waystone:berry_tart", "n": 1,
		"station": STATION_FIRE},
	{"key": "seed_cake", "in": {"waystone:seeds": 4}, "out": "waystone:seed_cake", "n": 1, "station": STATION_FIRE},
]

## Postes : blocs qui en tiennent lieu (l'établi, ou le totem d'une base ; un
## feu de camp), par clé. Un pack ajoutera les siens de même.
const STATIONS := {
	STATION_BENCH: [Blocks.WORKBENCH, Blocks.TOTEM],
	STATION_FIRE: [Blocks.CAMPFIRE],
}
## Où se faire une recette de ce poste : « près d'un feu de camp » (sac,
## refus), « au feu de camp » (carnet).
const STATION_NEAR := {
	STATION_BENCH: "près d'un établi ou d'un totem",
	STATION_FIRE: "près d'un feu de camp",
}
const STATION_AT := {
	STATION_BENCH: "à l'établi ou au totem",
	STATION_FIRE: "au feu de camp",
}
## Poste inconnu de ce jeu (recette d'un pack absent).
const STATION_NEAR_UNKNOWN := "près d'un poste que ce jeu ne connaît pas"

## Ce qu'une recette peut attendre (champ « needs »), liste fermée : ce que le sac dit à côté
## d'elle, et le refus du serveur.
const NEED_MOTHER_LIT := "waystone:mother_lit"
const NEEDS := {
	NEED_MOTHER_LIT: {"short": "une fois la Pierre-Mère embrasée",
		"refusal": "une pierre de passage se fabrique une fois la Pierre-Mère embrasée"},
}
## Où en est cette attente (need_of) : remplie, ou rien à attendre ; pas encore ; on n'en sait
## rien, les pierres de chemin dorment ; elle vient d'une version plus récente du jeu.
enum Need { MET, WAITING, ASLEEP, UNKNOWN }

const REFUSAL_UNKNOWN := "recette inconnue"
const REFUSAL_ASLEEP := "les pierres de chemin dorment pour cette partie"
const REFUSAL_NEWER := "cette recette vient d'une version plus récente du jeu"
const REFUSAL_FULL := "inventaire plein"
## Objet qu'on ne porte qu'en un seul exemplaire (outil) : déjà possédé, ou
## demandé en plusieurs exemplaires.
const REFUSAL_OWNED := "tu as déjà %s"
const REFUSAL_SINGLE := "un seul exemplaire suffit"


## Recette de clé `key`, ou {} si elle n'existe pas.
static func find(key: String) -> Dictionary:
	for r: Dictionary in LIST:
		if r["key"] == key:
			return r
	return {}


## Nom affiché d'une recette : celui du bloc ou de l'objet obtenu.
static func get_display_name(r: Dictionary) -> String:
	return Items.entry_name(r["out"])


## Ingrédients qui manquent pour `times` fabrications : {entrée: nombre
## manquant}.
static func missing(inv: Inventory, r: Dictionary, times: int) -> Dictionary:
	var out := {}
	var ingredients: Dictionary = r["in"]
	for e: Variant in ingredients:
		var need: int = ingredients[e] * times
		var have := inv.count_of(e)
		if have < need:
			out[e] = need - have
	return out


## Nombre de l'entrée `entry` parmi les ingrédients de la recette `r` (0 : ce
## n'en est pas un).
static func ingredient_count(r: Dictionary, entry: Variant) -> int:
	var ingredients: Dictionary = r["in"]
	for e: Variant in ingredients:
		if Items.same_entry(e, entry):
			return ingredients[e]
	return 0


## Vrai si une recette produit l'entrée `entry` (bloc ou objet).
static func makes(entry: Variant) -> bool:
	for r: Dictionary in LIST:
		if Items.same_entry(r["out"], entry):
			return true
	return false


## Raison du refus loin du poste `station`.
static func station_refusal(station: String) -> String:
	return "il faut être %s" % STATION_NEAR.get(station, STATION_NEAR_UNKNOWN)


## Vrai si l'inventaire contient les ingrédients d'une fabrication (sans
## regarder le poste ni la place pour le résultat).
static func has_ingredients(inv: Inventory, r: Dictionary) -> bool:
	return missing(inv, r, 1).is_empty()


## Vrai si la recette donne un objet qu'on ne porte qu'en un exemplaire (un
## outil) et qu'on l'a déjà : le sien, ou un que ce jeu ne sait pas lire.
static func is_owned(inv: Inventory, r: Dictionary) -> bool:
	return _is_single(inv, r["out"]) and not inv.can_add_item(r["out"])


static func _is_single(inv: Inventory, entry: Variant) -> bool:
	return entry is String and Items.max_of(entry, inv.items_registry) == 1


## Où en est ce qu'attend la recette `r`, dans un monde aux règles `rules` et aux pierres de
## chemin `ws` (null : leur état manque). C'est la règle qui compte, pas l'état : elle peut
## être coupée dans un monde qui a des pierres, et l'on n'y attend rien.
static func need_of(r: Dictionary, rules: WorldRules, ws: Waystones) -> Need:
	if not r.has("needs"):
		return Need.MET
	if not NEEDS.has(r["needs"]):
		return Need.UNKNOWN
	if not rules.waystones_enabled():
		return Need.MET
	if ws == null or ws.mother == null:
		return Need.ASLEEP
	return Need.MET if ws.mother.lit else Need.WAITING


## Ce que le sac dit à côté de la recette `r` tant qu'elle attend.
static func need_text(r: Dictionary) -> String:
	return NEEDS[r["needs"]]["short"] if NEEDS.has(r["needs"]) else REFUSAL_NEWER


## Raison pour laquelle on ne peut pas fabriquer `times` fois la recette `r`,
## ou "" si c'est possible. `station_ok` : le poste de la recette est à portée ; `need` :
## où en est ce qu'elle attend (need_of).
## Contrôles, dans l'ordre : nombre de fabrications, attente, poste, objet unique déjà
## possédé, ingrédients, place dans l'inventaire.
static func refusal(inv: Inventory, r: Dictionary, times: int, station_ok: bool, need := Need.MET) -> String:
	if r.is_empty():
		return REFUSAL_UNKNOWN
	if times < 1 or times > WS.CRAFT_MAX_BATCH:
		return "nombre de fabrications invalide (1 à %d)" % WS.CRAFT_MAX_BATCH
	match need:
		Need.WAITING:
			return NEEDS[r["needs"]]["refusal"]
		Need.ASLEEP:
			return REFUSAL_ASLEEP
		Need.UNKNOWN:
			return REFUSAL_NEWER
	var station: String = r["station"]
	if station != STATION_NONE and not station_ok:
		return station_refusal(station)
	var out: Variant = r["out"]
	if is_owned(inv, r):
		return REFUSAL_OWNED % Items.one_of(out, inv.items_registry)
	if _is_single(inv, out) and r["n"] * times > 1:
		return REFUSAL_SINGLE
	var lacking := missing(inv, r, times)
	if not lacking.is_empty():
		var parts := PackedStringArray()
		for e: Variant in lacking:
			parts.append("%d %s" % [lacking[e], Items.entry_name(e)])
		return "il manque : %s" % ", ".join(parts)
	if not inv.can_add_entry(out, r["n"] * times):
		return REFUSAL_FULL
	return ""


## Fabrique `times` fois la recette `r` (poste déjà vérifié par l'appelant) :
## tout ou rien. Renvoie false, sans rien changer, si c'est impossible.
static func apply(inv: Inventory, r: Dictionary, times: int, need := Need.MET) -> bool:
	if refusal(inv, r, times, true, need) != "":
		return false
	var ingredients: Dictionary = r["in"]
	for e: Variant in ingredients:
		inv.remove_entry(e, ingredients[e] * times)
	inv.add_entry(r["out"], r["n"] * times)
	return true


## Vrai si le poste `station` est à portée des yeux `eye` (Tchebychev,
## WS.CRAFT_STATION_REACH autour du bloc des yeux) ; toujours vrai sans poste,
## jamais pour un poste inconnu. Les postes sont toujours des blocs posés par
## des joueurs (établi, totem, feu de camp) : on ne regarde que les
## modifications (`edits`). Ceux d'un radeau : station_aboard.
static func station_near(edits: ChunkEdits, eye: Vector3, station: String) -> bool:
	return station == STATION_NONE \
		or not edits.find_blocks_near(Vector3i(eye.floor()), WS.CRAFT_STATION_REACH, _station_blocks(station)).is_empty()


## De même pour un poste posé à bord du radeau de forme `shape`, les yeux `eye` dans
## son repère : on y fabrique du pont comme de la rive où il est amarré.
static func station_aboard(shape: RaftShape, eye: Vector3, station: String) -> bool:
	return station == STATION_NONE or shape.has_block_near(eye, WS.CRAFT_STATION_REACH, _station_blocks(station))


static func _station_blocks(station: String) -> Array[int]:
	var ids: Array[int] = []
	ids.assign(STATIONS.get(station, []))
	return ids


## Clés des recettes dont on a les ingrédients (au moins une fabrication), sans
## celles d'un outil qu'on a déjà.
static func keys_with_ingredients(inv: Inventory) -> Array[String]:
	var out: Array[String] = []
	for r: Dictionary in LIST:
		if has_ingredients(inv, r) and not is_owned(inv, r):
			out.append(r["key"])
	return out
