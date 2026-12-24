extends RefCounted
## La suite de tests en parts (tests/run_tests.gd, --part=i/n). Fonctions pures :
## chaque part se calcule de son côté et toutes tombent d'accord.
##
## Un test est {title, lot, …}. Un lot est une suite de tests qui s'appuient les uns
## sur les autres : il ne se coupe pas. Un test seul est son propre lot.


## « 1/2 » : (1, 2) ; Vector2i.ZERO si ce n'est pas une part.
static func read_part(text: String) -> Vector2i:
	var words := text.split("/")
	if words.size() != 2 or not words[0].is_valid_int() or not words[1].is_valid_int():
		return Vector2i.ZERO
	var part := Vector2i(words[0].to_int(), words[1].to_int())
	return part if part.x >= 1 and part.x <= part.y else Vector2i.ZERO


## Les lots du plan, dans l'ordre où ils commencent : {lot, seconds}. `known` : durée
## de chaque titre ; un titre inconnu compte `unknown`.
static func lots_of(plan: Array[Dictionary], known: Dictionary, unknown: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at := {}
	for t in plan:
		if not at.has(t["lot"]):
			at[t["lot"]] = out.size()
			out.append({"lot": t["lot"], "seconds": 0.0})
		out[at[t["lot"]]]["seconds"] += float(known.get(t["title"], unknown))
	return out


## `n` parts de durées voisines, chacune {nom d'un lot: true} : le plus long d'abord,
## toujours dans la part la plus légère (la première à égalité).
static func split(lots: Array[Dictionary], n: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var loads := PackedFloat64Array()
	for i in n:
		out.append({})
		loads.append(0.0)
	var ranks := range(lots.size())
	ranks.sort_custom(func(a: int, b: int) -> bool:
		return a < b if lots[a]["seconds"] == lots[b]["seconds"] else lots[a]["seconds"] > lots[b]["seconds"])
	for r: int in ranks:
		var light := 0
		for i in n:
			if loads[i] < loads[light]:
				light = i
		out[light][lots[r]["lot"]] = true
		loads[light] += lots[r]["seconds"]
	return out


## Les tests du plan qui sont dans `part`, dans l'ordre du plan ; `upside_down` : les
## lots du dernier au premier, chacun dans son ordre.
static func in_order(plan: Array[Dictionary], part: Dictionary, upside_down := false) -> Array[Dictionary]:
	var mine := plan.filter(func(t: Dictionary) -> bool: return part.has(t["lot"]))
	if not upside_down:
		return mine
	var lots: Array[String] = []
	for t in mine:
		if not lots.has(t["lot"]):
			lots.push_front(t["lot"])
	var out: Array[Dictionary] = []
	for lot in lots:
		out.append_array(mine.filter(func(t: Dictionary) -> bool: return t["lot"] == lot))
	return out


static func read_durations(path: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return d if d is Dictionary else {}


## Les durées `known`, celles de `took` à la place des anciennes ; sous `least`
## secondes, un test ne se garde pas.
static func with_durations(known: Dictionary, took: Dictionary, least: float) -> Dictionary:
	var out := known.duplicate()
	for title: String in took:
		if took[title] >= least:
			out[title] = snappedf(took[title], 0.1)
		else:
			out.erase(title)
	return out


static func write_durations(path: String, durations: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(durations, "\t") + "\n")
