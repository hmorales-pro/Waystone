class_name Waystones
extends RefCounted
## État des pierres de chemin d'un monde (jalon 9) : logique pure, ni nœud,
## ni fichier, ni réseau. Le serveur le tient (server/waystone_keeper.gd) et
## le sauvegarde dans waystones.json ; chaque joueur en reçoit une copie
## (world_info["waystones"], from_network), qui ne sert qu'à l'affichage et à
## ne pas prédire une action que le serveur refusera.
##
## La seed propose (world/waystone_sites.gd), le serveur décide une fois, la
## sauvegarde fait foi : une pierre posée n'est jamais déplacée.
##
## Tout ce que ce jeu ne comprend pas est gardé tel quel et réécrit :
## champs inconnus du fichier, d'une pierre ou de la Mère (KNOWN_KEYS,
## SaveData.unknown_fields), pierres d'un autre espace de noms (pack absent),
## valeurs illisibles de « stones », « skipped », « mother » et de la
## position de la Mère.
## Une pierre d'un autre espace de noms dont la position se lit garde sa zone
## protégée (le serveur la protège), mais n'est pas envoyée aux joueurs.

## Catégorie du carnet et des découvertes du monde (« trouvée d'abord
## par… ») des pierres.
const JOURNAL_CATEGORY := Journal.PIERRES

## Champs du fichier, d'une pierre et de la Mère lus par cette version (les
## autres sont gardés tels quels).
const KNOWN_KEYS: Array[String] = ["version", "layout_version", "placed_day", "stones", "skipped", "mother",
	"next_fragment"]
const STONE_KNOWN_KEYS: Array[String] = ["pos", "biome", "region", "offering", "amount", "revealed", "found",
	"found_by", "found_day", "lit", "lit_by", "lit_day", "fragment", "lead", "known", "help", "searched", "seen", "riddle"]
const MOTHER_KNOWN_KEYS: Array[String] = ["pos", "ground", "lit", "lit_day", "lit_time", "participants",
	"absent_keys"]

## Ce que la carte montre d'une pierre pas encore trouvée (hint_of ; déduit,
## jamais sauvegardé ; passe par le réseau : ne pas réordonner) : rien, « un
## filon commence par ici » (cercle autour de son premier rocher), « une pierre
## dort par ici » (cercle autour d'elle), le même resserré de moitié.
enum Hint { NONE, VEIN, STONE, STONE_TIGHT }


## Une pierre de chemin : colonne de WS.WAYSTONE_HEIGHT blocs, le socle en
## `pos`, le haut (endormi ou rallumé) au-dessus.
class Stone:
	var key := ""
	## Socle (le haut est au-dessus : top()).
	var pos := Vector3i.ZERO
	## Clé du biome terrestre (pour le dénouement) et de la contrée.
	var biome := ""
	var region := ""
	## Offrande : clé texte du bloc demandé (inconnue : pack absent) et quantité.
	var offering := ""
	var amount := 0
	## Zone floue montrée sur la carte (étape 5).
	var revealed := false
	## Trouvée (partagé par le monde : losange sur la carte de chacun).
	var found := false
	var found_by := ""
	var found_day := 0
	var lit := false
	var lit_by := ""
	var lit_day := 0
	## Fragment du carnet gravé à son rallumage (étape 4).
	var fragment := ""
	## Énigme qui remplace l'offrande (core/stone_riddles.gd), "" sinon.
	var riddle := ""
	## Vrai si cette partie ne permet pas son énigme (pas de bêtes) : elle prend son
	## offrande. Posé par le serveur (WaystoneKeeper._review_riddle), jamais sauvegardé.
	var riddle_off := false
	## Rocher par où commence son filon (Vector3i), que le cercle entoure à la
	## révélation ; null : cercle autour de la pierre (mondes d'avant les
	## filons, filon sans rocher visible).
	var lead: Variant = null
	## Rochers déjà notés au moment où ce cercle a été montré (lus par hasard,
	## avant la révélation) : le signe a servi au premier de plus.
	var known := 0
	## Faux si ce monde ne montre pas de rochers (règle « pierres » fausse) ou si
	## la pierre n'en a aucun : son cercle est alors autour d'elle. Posé par le
	## serveur à l'ouverture, jamais sauvegardé.
	var veined := true
	## Coups de pouce reçus (0 à 2 : WS.VEIN_PATIENCE).
	var help := 0
	## Secondes de recherche depuis le dernier rocher noté de ce filon.
	var searched := 0.0
	## Rochers notés de ce filon, partagés par le monde : [x, z, cap de la
	## veine, aspect (VeinSites.Form), …], tels que lus. Une position, pas un
	## numéro : un réglage futur ne fausse pas une vieille carte.
	var seen: Array[Array] = []
	## Champs du filon illisibles (clé -> valeur lue) : ils comptent comme
	## absents, et sont réécrits tels quels tant que rien ne les remplace.
	## `seen_odd` : entrées illisibles de « seen », gardées de même.
	var unread := {}
	var seen_odd: Array = []
	## Centre et rayon du cercle de la carte (calculés par le serveur, reçus
	## par le client), et signe reçu (Waystones.Hint ; -1 : à déduire).
	var zone := Vector2.ZERO
	var radius := WS.WAYSTONE_HINT_RADIUS
	var hint := -1
	## Champs inconnus lus : réécrits tels quels.
	var extra := {}

	func top() -> Vector3i:
		return pos + Vector3i(0, WS.WAYSTONE_HEIGHT - 1, 0)

	## Bloc du haut selon son état.
	func top_block() -> int:
		return Blocks.WAYSTONE_LIT if lit else Blocks.WAYSTONE_DORMANT

	func to_save() -> Dictionary:
		var d := extra.duplicate(true)
		d.merge({
			"pos": [pos.x, pos.y, pos.z], "biome": biome, "region": region,
			"offering": offering, "amount": amount, "revealed": revealed,
			"found": found, "found_by": found_by, "found_day": found_day,
			"lit": lit, "lit_by": lit_by, "lit_day": lit_day, "fragment": fragment,
		}, true)
		if not riddle.is_empty():
			d["riddle"] = riddle
		# Champs du filon : facultatifs, écrits seulement s'ils disent quelque
		# chose (un monde sans filon garde le fichier d'avant).
		d.merge(unread.duplicate(true), true)
		if lead != null:
			d["lead"] = [lead.x, lead.y, lead.z]
		if known > 0:
			d["known"] = known
		if help > 0:
			d["help"] = help
		if searched >= 1.0:
			d["searched"] = floori(searched)
		if not seen.is_empty() or not seen_odd.is_empty():
			d["seen"] = seen.duplicate(true) + seen_odd.duplicate(true)
		return d

	## Le filon commence en `at` (null : aucun rocher à montrer).
	func start_at(at: Variant) -> void:
		lead = at
		known = seen.size()
		unread.erase("lead")
		unread.erase("known")

	## Vrai si l'on sait où commence son filon, et que ce monde le montre.
	func has_start() -> bool:
		return lead != null and veined

	## Le temps de recherche repart de zéro ; `new_help` : coup de pouce reçu.
	func restart_search(new_help := help) -> void:
		searched = 0.0
		unread.erase("searched")
		if new_help != help:
			help = new_help
			unread.erase("help")

	## Vrai si le rocher de la colonne (x, z) est déjà noté.
	func has_seen(x: int, z: int) -> bool:
		return seen.any(func(e: Array) -> bool: return e[0] == x and e[1] == z)

	## Entrée envoyée aux joueurs (offrande par id ; Blocks.UNKNOWN si ce jeu
	## ne la connaît pas).
	func to_network() -> Dictionary:
		var offering_id := Blocks.id_of(offering)
		return {
			"key": key, "pos": pos, "top": top(), "region": region, "biome": biome,
			"offering": offering_id if offering_id >= 0 else Blocks.UNKNOWN, "amount": amount,
			"zone": zone, "revealed": revealed, "found": found, "found_by": found_by,
			"found_day": found_day, "lit": lit, "lit_by": lit_by, "lit_day": lit_day,
			"fragment": fragment, "riddle": "" if riddle_off else riddle, "hint": Waystones.hint_of(self), "radius": radius,
			"seen": _seen_to_network(),
		}

	## Quatre nombres par rocher noté : x, z, cap, aspect.
	func _seen_to_network() -> PackedInt32Array:
		var out := PackedInt32Array()
		for e: Array in seen:
			for i in VeinRocks.SEEN_SIZE:
				out.append(e[i])
		return out


## La Pierre-Mère : socle 3 × 3 centré sur `pos`, colonne et cœur
## (WS.MOTHER_SHAPE). Sans place libre près de l'arrivée, elle n'a pas de
## bloc (`placed` faux) : le dénouement se fera par l'aurore et l'épilogue.
class Mother:
	var placed := false
	## Centre du socle (si placed).
	var pos := Vector3i.ZERO
	## y du sol sous la colonne la plus basse du socle (fondation comprise) :
	## bas de sa zone protégée.
	var ground := 0
	var lit := false
	var lit_day := 0
	var lit_time := 0.0
	var participants: Array[String] = []
	var absent_keys: Array[String] = []
	var extra := {}
	## « pos » lue mais illisible (version plus récente ?) : réécrite telle
	## quelle tant que la Mère n'a pas de bloc connu (jamais reposée).
	var unread_pos: Variant = null

	## Cœur (le bloc qui s'embrase).
	func heart() -> Vector3i:
		return pos + WS.MOTHER_SHAPE[WS.MOTHER_SHAPE.size() - 1]

	func heart_block() -> int:
		return Blocks.MOTHER_LIT if lit else Blocks.MOTHER_DORMANT

	func to_save() -> Dictionary:
		var d := extra.duplicate(true)
		d.merge({
			"pos": [pos.x, pos.y, pos.z] if placed else unread_pos, "ground": ground, "lit": lit,
			"lit_day": lit_day, "lit_time": lit_time, "participants": participants.duplicate(),
			"absent_keys": absent_keys.duplicate(),
		}, true)
		return d

	## Envoyé aux joueurs : jamais absent_keys (clés des fichiers des joueurs).
	func to_network() -> Dictionary:
		return {"pos": pos if placed else null, "ground": ground, "lit": lit, "lit_day": lit_day,
			"lit_time": lit_time, "participants": participants.duplicate()}


## Version du fichier lu (jamais rabaissée) et de l'algorithme de pose.
var version := WS.WAYSTONES_FILE_VERSION
var layout_version := WS.WAYSTONE_LAYOUT_VERSION
## Jour du monde de la pose.
var placed_day := 0
## Pierres de ce jeu : clé -> Stone.
var stones := {}
## Pierres gardées telles quelles (autre espace de noms, ou illisibles) :
## clé -> valeur lue.
var foreign := {}
## Pierres proposées qui n'ont pas trouvé de place libre (jamais retentées).
var skipped: Array[String] = []
## La Pierre-Mère (null : aucune, état reçu sans Mère).
var mother: Mother = Mother.new()
## Rochers des filons : clé de la pierre -> [{"pos", "heading", "rank"}, …]
## (VeinRocks). Calculés par le serveur à l'ouverture et envoyés aux joueurs,
## qui ne les calculent jamais ; jamais sauvegardés.
## Toujours remplacé en entier, jamais complété : is_by_vein s'y fie.
var veins := {}:
	set(value):
		veins = value
		_vein_columns = VeinRocks.columns_of(value)
var _vein_columns := {} # VeinRocks.columns_of
## Numéro du prochain fragment (le k-ième rallumage du monde reçoit le k-ième).
var next_fragment_index := 1
## Champs inconnus du fichier : réécrits tels quels.
var _extra := {}
## Valeur de « stones » qui n'est pas un dictionnaire : réécrite telle quelle.
var _stones_unreadable: Variant = null
## Valeurs de « skipped » (pas un tableau) et de « mother » (pas un
## dictionnaire) illisibles : réécrites telles quelles. Une Mère illisible
## n'a pas de bloc connu : elle n'est jamais reposée.
var _skipped_unreadable: Variant = null
var _mother_unreadable: Variant = null


# --- Lecture et écriture -----------------------------------------------------------

## État lu de waystones.json (un dictionnaire : sinon, illisible, voir
## WaystoneKeeper).
static func from_save(d: Dictionary) -> Waystones:
	var w := Waystones.new()
	w._extra = SaveData.unknown_fields(d, KNOWN_KEYS)
	w.version = maxi(_int(d.get("version"), WS.WAYSTONES_FILE_VERSION), 1)
	w.layout_version = maxi(_int(d.get("layout_version"), WS.WAYSTONE_LAYOUT_VERSION), 1)
	w.placed_day = _int(d.get("placed_day"), 0)
	w.next_fragment_index = maxi(_int(d.get("next_fragment"), 1), 1)
	var raw: Variant = d.get("stones", {})
	if raw is Dictionary:
		for key: Variant in raw:
			var s := _stone_from(key, raw[key])
			if s != null:
				w.stones[s.key] = s
			else:
				w.foreign[key] = SaveData.as_read(raw[key])
	else:
		w._stones_unreadable = SaveData.as_read(raw)
	var sk: Variant = d.get("skipped", [])
	if sk is Array:
		for k: Variant in sk:
			w.skipped.append(str(k))
	else:
		w._skipped_unreadable = SaveData.as_read(sk)
	var md: Variant = d.get("mother")
	w.mother = _mother_from(md)
	if md != null and not md is Dictionary:
		w._mother_unreadable = SaveData.as_read(md)
	return w


## Pierre de ce jeu lue de la sauvegarde, ou null (autre espace de noms,
## position illisible : gardée telle quelle).
static func _stone_from(key: Variant, v: Variant) -> Stone:
	if not key is String or not (key as String).begins_with(WS.BASE_NAMESPACE) or not v is Dictionary:
		return null
	var d: Dictionary = v
	var p: Variant = vec3i_of(d.get("pos"))
	if p == null:
		return null
	var s := Stone.new()
	s.key = key
	s.pos = p
	s.biome = str(d.get("biome", ""))
	s.region = str(d.get("region", ""))
	s.offering = str(d.get("offering", ""))
	s.amount = _int(d.get("amount"), WS.WAYSTONE_OFFERING_FLOOR)
	s.revealed = d.get("revealed") == true
	s.found = d.get("found") == true
	s.found_by = str(d.get("found_by", ""))
	s.found_day = _int(d.get("found_day"), 0)
	s.lit = d.get("lit") == true
	s.lit_by = str(d.get("lit_by", ""))
	s.lit_day = _int(d.get("lit_day"), 0)
	s.fragment = str(d.get("fragment", ""))
	if d.get("riddle", "") is String:
		s.riddle = d.get("riddle", "")
	else: # d'une forme inconnue : l'offrande, et le champ reste tel quel
		s.unread["riddle"] = SaveData.as_read(d["riddle"])
	_read_vein(s, d)
	s.extra = SaveData.unknown_fields(d, STONE_KNOWN_KEYS)
	return s


## Champs du filon d'une pierre lue (absents dans un monde d'avant : cercle
## autour de la pierre, aucune aide, aucun rocher noté). Un champ d'une forme
## inconnue compte comme absent et reste dans `unread`.
static func _read_vein(s: Stone, d: Dictionary) -> void:
	s.lead = vec3i_of(d.get("lead"))
	if d.has("lead") and s.lead == null:
		s.unread["lead"] = SaveData.as_read(d["lead"])
	s.known = _vein_count(s, d, "known")
	s.help = _vein_count(s, d, "help")
	s.searched = _vein_count(s, d, "searched")
	var list: Variant = d.get("seen", [])
	if not list is Array:
		s.unread["seen"] = SaveData.as_read(list)
		return
	for raw: Variant in list:
		var e: Variant = SaveData.as_read(raw)
		if e is Array and (e as Array).size() >= VeinRocks.SEEN_SIZE \
				and (e as Array).slice(0, VeinRocks.SEEN_SIZE).all(func(n: Variant) -> bool: return n is int):
			s.seen.append(e)
		else:
			s.seen_odd.append(e)


## Nombre entier, positif et raisonnable du champ `field` d'une pierre lue ; 0
## s'il est absent, ou d'une autre forme (gardée).
static func _vein_count(s: Stone, d: Dictionary, field: String) -> int:
	if not d.has(field):
		return 0
	var v: Variant = d[field]
	if (v is int or (v is float and is_finite(v) and v == floorf(v))) and v >= 0 and v < 1e9:
		return int(v)
	s.unread[field] = SaveData.as_read(v)
	return 0


static func _mother_from(v: Variant) -> Mother:
	var m := Mother.new()
	if not v is Dictionary:
		return m
	var d: Dictionary = v
	m.extra = SaveData.unknown_fields(d, MOTHER_KNOWN_KEYS)
	var p: Variant = vec3i_of(d.get("pos"))
	m.placed = p != null
	if m.placed:
		m.pos = p
	elif d.get("pos") != null:
		m.unread_pos = SaveData.as_read(d["pos"])
	m.ground = _int(d.get("ground"), m.pos.y - 1)
	m.lit = d.get("lit") == true
	m.lit_day = _int(d.get("lit_day"), 0)
	var t: Variant = d.get("lit_time", 0.0)
	m.lit_time = float(t) if (t is float or t is int) and is_finite(float(t)) else 0.0
	for key: String in ["participants", "absent_keys"]:
		var list: Variant = d.get(key, [])
		if list is Array:
			for item: Variant in list:
				(m.participants if key == "participants" else m.absent_keys).append(str(item))
	return m


## Contenu de waystones.json : les champs inconnus lus, puis les champs
## connus ; les pierres gardées telles quelles avec celles de ce jeu.
func to_save() -> Dictionary:
	var d := _extra.duplicate(true)
	var out_stones: Variant
	if _stones_unreadable != null and stones.is_empty():
		out_stones = _stones_unreadable
	else:
		var all := foreign.duplicate(true)
		for key: String in stones:
			all[key] = (stones[key] as Stone).to_save()
		out_stones = all
	d.merge({
		"version": maxi(version, WS.WAYSTONES_FILE_VERSION),
		"layout_version": maxi(layout_version, WS.WAYSTONE_LAYOUT_VERSION),
		"placed_day": placed_day,
		"stones": out_stones,
		"skipped": _skipped_unreadable if _skipped_unreadable != null and skipped.is_empty() else skipped.duplicate(),
		"mother": _mother_to_save(),
		"next_fragment": next_fragment_index,
	}, true)
	return d


## « mother » écrite : la valeur illisible lue telle quelle tant que rien ne
## l'a remplacée (Mère toujours vide), sinon la Mère.
func _mother_to_save() -> Variant:
	if mother == null:
		return _mother_unreadable
	var d := mother.to_save()
	if _mother_unreadable != null and d == Mother.new().to_save():
		return _mother_unreadable
	return d


## Ce que reçoivent les joueurs : les pierres de ce jeu (ni celles d'un autre
## espace de noms, ni les « skipped »), triées par clé, et la Mère.
func to_network() -> Dictionary:
	var list: Array = []
	var keys := stones.keys()
	keys.sort()
	var out_veins := {}
	for key: String in keys:
		list.append((stones[key] as Stone).to_network())
		if veins.has(key):
			out_veins[key] = VeinRocks.pack(veins[key])
	return {"stones": list, "mother": mother.to_network() if mother != null else null, "veins": out_veins}


## État reçu du serveur (world_info["waystones"]) : vide (ni pierres ni Mère)
## s'il est absent ou mal formé. Les entrées mal formées sont ignorées.
static func from_network(v: Variant) -> Waystones:
	var w := Waystones.new()
	w.mother = null
	if not v is Dictionary:
		return w
	var list: Variant = (v as Dictionary).get("stones", [])
	if list is Array:
		for e: Variant in list:
			var s := _stone_from_network(e)
			if s != null:
				w.stones[s.key] = s
	var md: Variant = (v as Dictionary).get("mother")
	if md is Dictionary:
		w.mother = _mother_from_network(md)
	var vd: Variant = (v as Dictionary).get("veins")
	if vd is Dictionary:
		var veins_read := {}
		for key: Variant in vd:
			var rocks := VeinRocks.unpack(vd[key])
			if w.stones.has(key) and not rocks.is_empty():
				veins_read[key] = rocks
		w.veins = veins_read
	return w


## Pierre-Mère reçue du serveur (Mother.to_network : jamais absent_keys).
static func _mother_from_network(md: Dictionary) -> Mother:
	var m := Mother.new()
	var mp: Variant = md.get("pos")
	m.placed = mp is Vector3i
	if m.placed:
		m.pos = mp
	m.ground = _int(md.get("ground"), m.pos.y - 1)
	m.lit = md.get("lit") == true
	m.lit_day = _int(md.get("lit_day"), 0)
	var t: Variant = md.get("lit_time", 0.0)
	m.lit_time = DayCycle.sanitize(t, 0.0)
	var parts: Variant = md.get("participants", [])
	if parts is Array:
		for item: Variant in parts:
			m.participants.append(str(item))
	return m


## La Pierre-Mère reçue du serveur (receive_mother, protocole 19) remplace sa
## copie, sur place (le joueur, le HUD et l'aurore gardent la référence).
## Faux si elle est mal formée (ignorée).
func apply_network_mother(v: Variant) -> bool:
	if not v is Dictionary:
		return false
	var m := _mother_from_network(v)
	if mother == null:
		mother = m
		return true
	mother.placed = m.placed
	mother.pos = m.pos
	mother.ground = m.ground
	mother.lit = m.lit
	mother.lit_day = m.lit_day
	mother.lit_time = m.lit_time
	mother.participants = m.participants
	return true


## Pierre d'une entrée reçue du serveur (Stone.to_network), ou null si
## elle est mal formée (ignorée).
static func _stone_from_network(e: Variant) -> Stone:
	if not e is Dictionary:
		return null
	var d: Dictionary = e
	var key: Variant = d.get("key")
	var p: Variant = d.get("pos")
	if not key is String or (key as String).is_empty() or not p is Vector3i:
		return null
	var s := Stone.new()
	s.key = key
	s.pos = p
	s.biome = str(d.get("biome", ""))
	s.region = str(d.get("region", ""))
	var off: Variant = d.get("offering", Blocks.UNKNOWN)
	s.offering = Blocks.text_key(Blocks.shown(off) if off is int else Blocks.UNKNOWN)
	s.amount = _int(d.get("amount"), 0)
	var z: Variant = d.get("zone")
	s.zone = z if z is Vector2 and (z as Vector2).is_finite() else Vector2(s.pos.x + 0.5, s.pos.z + 0.5)
	s.revealed = d.get("revealed") == true
	s.found = d.get("found") == true
	s.found_by = str(d.get("found_by", ""))
	s.found_day = _int(d.get("found_day"), 0)
	s.lit = d.get("lit") == true
	s.lit_by = str(d.get("lit_by", ""))
	s.lit_day = _int(d.get("lit_day"), 0)
	s.fragment = str(d.get("fragment", ""))
	s.riddle = str(d.get("riddle", ""))
	var h: Variant = d.get("hint")
	s.hint = h if h is int and Hint.values().has(h) else -1
	var r: Variant = d.get("radius")
	s.radius = r if r is float and is_finite(r) and r > 0.0 else WS.WAYSTONE_HINT_RADIUS
	var seen_list: Variant = d.get("seen")
	if seen_list is PackedInt32Array:
		for i in range(0, seen_list.size() - VeinRocks.SEEN_SIZE + 1, VeinRocks.SEEN_SIZE):
			s.seen.append(Array(seen_list.slice(i, i + VeinRocks.SEEN_SIZE)))
	return s


## Signe de la carte d'une pierre (Hint). Trouvée ou rallumée : rien de flou.
## Chez le serveur, déduit de son état : le filon tant qu'aucun rocher n'est
## noté depuis que le cercle est montré (ensuite, le signe a servi) ; la pierre
## dès le premier coup de pouce, ou sans début de filon ; resserrée au second.
## Chez le client, celui reçu.
static func hint_of(s: Stone) -> Hint:
	if s.found or s.lit or not s.revealed:
		return Hint.NONE
	if s.hint >= 0:
		return s.hint as Hint
	if s.help >= WS.VEIN_PATIENCE.size():
		return Hint.STONE_TIGHT
	if s.help > 0 or not s.has_start():
		return Hint.STONE
	return Hint.VEIN if s.seen.size() <= s.known else Hint.NONE


## Coup de pouce suivant de la pierre `s` : 1, le cercle passe à la pierre ;
## 2, il se resserre (d'emblée, s'il l'entoure déjà sans aide).
static func next_help(s: Stone) -> int:
	return maxi(s.help, 1 if not s.has_start() and s.revealed else 0) + 1


## Secondes de recherche avant ce coup de pouce, INF s'il n'y en a plus.
static func patience_of(s: Stone) -> float:
	var step := next_help(s) - 1
	return WS.VEIN_PATIENCE[step] if step < WS.VEIN_PATIENCE.size() else INF


## Vrai si le monde a des pierres de chemin (copie du client : état reçu
## avec des pierres ou une Mère). Sans : ni onglet rempli, ni légende des
## pierres sur la carte. La piste des pierres, l'annonce aux anciens et la
## page au crayon des fragments demandent, elles, des pierres reçues
## (`stones` non vide).
func has_any() -> bool:
	return not stones.is_empty() or mother != null


## Copie du client : une pierre reçue (receive_waystone) remplace la sienne
## ou s'ajoute, sur place (le joueur et le HUD gardent la référence de cet
## objet). Revient sa clé, "" si l'entrée est mal formée (rien ne change).
func apply_network_entry(e: Variant) -> String:
	var s := _stone_from_network(e)
	if s == null:
		return ""
	stones[s.key] = s
	return s.key


## Vector3i d'une position lue ([x, y, z], nombres entiers), sinon null.
static func vec3i_of(v: Variant) -> Variant:
	if v is Vector3i:
		return v
	if not v is Array or (v as Array).size() != 3:
		return null
	var out: Array[int] = []
	for x: Variant in v:
		if (x is int) or (x is float and is_finite(x) and x == floorf(x) and absf(x) < 1e9):
			out.append(int(x))
		else:
			return null
	return Vector3i(out[0], out[1], out[2])


## Entier lu (les nombres relus du JSON sont des flottants), sinon `default`.
static func _int(v: Variant, default: int) -> int:
	if v is int:
		return v
	if v is float and is_finite(v) and absf(v) < 1e15:
		return int(v)
	return default


# --- Zones protégées ---------------------------------------------------------------

## Volume protégé d'une pierre dont le socle est en `pos` : [coin bas, coin
## haut] (compris). Colonnes à WS.WAYSTONE_GUARD_HALF ou moins, du sol sous
## le socle jusqu'à WS.WAYSTONE_GUARD_ABOVE au-dessus du haut.
static func stone_guard(pos: Vector3i) -> Array[Vector3i]:
	var h := WS.WAYSTONE_GUARD_HALF
	var top_y := pos.y + WS.WAYSTONE_HEIGHT - 1 + WS.WAYSTONE_GUARD_ABOVE
	return [Vector3i(pos.x - h, pos.y - 1, pos.z - h), Vector3i(pos.x + h, top_y, pos.z + h)]


## Volume protégé de la Pierre-Mère de centre `pos` et de sol `ground`.
static func mother_guard(pos: Vector3i, ground: int) -> Array[Vector3i]:
	var h := WS.MOTHER_GUARD_HALF
	var top_y: int = pos.y + WS.MOTHER_SHAPE[WS.MOTHER_SHAPE.size() - 1].y + WS.WAYSTONE_GUARD_ABOVE
	return [Vector3i(pos.x - h, ground, pos.z - h), Vector3i(pos.x + h, top_y, pos.z + h)]


## Tous les volumes protégés : pierres de ce jeu, pierres gardées telles
## quelles dont la position se lit, et la Mère si elle a un bloc.
func guards() -> Array:
	var out: Array = []
	for key: String in stones:
		out.append(stone_guard((stones[key] as Stone).pos))
	for key: Variant in foreign:
		var v: Variant = foreign[key]
		var p: Variant = vec3i_of((v as Dictionary).get("pos")) if v is Dictionary else null
		if p != null:
			out.append(stone_guard(p))
	if mother != null and mother.placed:
		out.append(mother_guard(mother.pos, mother.ground))
	return out


## Faux si le bloc `cell` ne peut montrer ni cacher aucun rocher (VeinRocks.depends_on) : à
## demander avant de les parcourir, à chaque bloc qui change.
func is_by_vein(cell: Vector3i) -> bool:
	return _vein_columns.has(Vector2i(cell.x, cell.z))


## De combien de quarts de tour (0 à 3) est tournée la pierre dont le bloc du haut est en `top` :
## ses veines sont gravées sur ses deux grandes faces, qui regardent le long de z pour 0 et 2, de
## x pour 1 et 3. `props_seed` : la graine des éléments décoratifs (WS.PROPS_SEED_SALT).
static func quarter_turn(props_seed: int, top: Vector3i) -> int:
	return WorldFeatures.hash2(props_seed + WS.DRESS_SALT, top.x * 31 + top.y, top.z) & 3


## Colonnes des zones protégées (x, z), pour le refus d'un totem.
func guard_rects() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for g: Array in guards():
		var lo: Vector3i = g[0]
		var hi: Vector3i = g[1]
		out.append(Rect2i(lo.x, lo.z, hi.x - lo.x + 1, hi.z - lo.z + 1))
	return out


## Vrai si `cell` est dans une zone protégée : on n'y casse ni n'y pose rien.
func guard_contains(cell: Vector3i) -> bool:
	for g: Array in guards():
		if in_box(cell, g[0], g[1]):
			return true
	return false


static func in_box(cell: Vector3i, lo: Vector3i, hi: Vector3i) -> bool:
	return cell.x >= lo.x and cell.x <= hi.x and cell.y >= lo.y and cell.y <= hi.y \
		and cell.z >= lo.z and cell.z <= hi.z


## Clé de la pierre dont la colonne (socle compris) contient `cell`, ou "".
func stone_at_column(cell: Vector3i) -> String:
	for key: String in stones:
		var s: Stone = stones[key]
		if cell.x == s.pos.x and cell.z == s.pos.z and cell.y >= s.pos.y and cell.y <= s.top().y:
			return key
	return ""


## Vrai si `cell` est un bloc de la Pierre-Mère (WS.MOTHER_SHAPE).
func is_mother_block(cell: Vector3i) -> bool:
	if mother == null or not mother.placed:
		return false
	return WS.MOTHER_SHAPE.has(cell - mother.pos)


## Vrai si `cell` est sous le socle de la Pierre-Mère, au-dessus de son sol :
## là où sa fondation comble un creux (WaystoneKeeper.mother_cells). Avec un
## bloc de socle, c'est la Mère ; sinon, c'est le relief.
func is_under_mother(cell: Vector3i) -> bool:
	if mother == null or not mother.placed or cell.y >= mother.pos.y or cell.y <= mother.ground:
		return false
	return WS.MOTHER_SHAPE.has(Vector3i(cell.x - mother.pos.x, 0, cell.z - mother.pos.z))


# --- Progression -------------------------------------------------------------------

## Clés des biomes terrestres (« waystone:marsh »…), dans l'ordre de Biomes.LAND.
static func land_biome_keys() -> Array[String]:
	var out: Array[String] = []
	for b: int in Biomes.LAND:
		out.append(WS.BASE_NAMESPACE + str(Biomes.DEFS[b]["key"]))
	return out


## Contrées des pierres rallumées (sans doublon, dans l'ordre des clés).
func regions_lit() -> Array[String]:
	var out: Array[String] = []
	var keys := stones.keys()
	keys.sort()
	for key: String in keys:
		var s: Stone = stones[key]
		if s.lit and not out.has(s.region):
			out.append(s.region)
	return out


## Vrai quand les biomes des pierres rallumées couvrent les cinq biomes
## terrestres (un îlot compte comme plage, une cime comme montagne : c'est le
## biome qui compte, pas la contrée).
func mother_ready() -> bool:
	var lit := {}
	for key: String in stones:
		var s: Stone = stones[key]
		if s.lit:
			lit[s.biome] = true
	for b: String in land_biome_keys():
		if not lit.has(b):
			return false
	return true


## Contrées où brûle au moins une pierre, pour l'épilogue : les contrées
## terrestres dans l'ordre du carnet (WS.JOURNAL_LAND_REGIONS), puis îlots et
## cimes, puis les autres (triées).
func lit_regions() -> Array[String]:
	var found := regions_lit()
	var order: Array[String] = []
	order.append_array(WS.JOURNAL_LAND_REGIONS)
	order.append_array([Journal.REGION_ISLETS, Journal.REGION_PEAKS])
	var out: Array[String] = []
	for r in order:
		if found.has(r):
			out.append(r)
	var others := found.filter(func(r: String) -> bool: return not order.has(r) and not r.is_empty())
	others.sort()
	out.append_array(others)
	return out


## Nombre de pierres rallumées (gardé dans l'épilogue, jamais affiché).
func lit_count() -> int:
	var n := 0
	for key: String in stones:
		if (stones[key] as Stone).lit:
			n += 1
	return n


## Ceux qui ont rallumé une pierre (pseudos, sans doublon : Nickname.key_of),
## dans l'ordre des rallumages (jour, puis rang du fragment : le fil, puis
## les gravures, puis les pierres sans fragment ; puis la clé). Les pierres
## adoptées (rallumées par on ne sait qui) ne comptent pas.
func participants() -> Array[String]:
	var lit: Array[Stone] = []
	for key: String in stones:
		var s: Stone = stones[key]
		if s.lit and not s.lit_by.is_empty():
			lit.append(s)
	lit.sort_custom(func(a: Stone, b: Stone) -> bool:
		if a.lit_day != b.lit_day:
			return a.lit_day < b.lit_day
		var ra := fragment_rank(a.fragment)
		var rb := fragment_rank(b.fragment)
		if ra != rb:
			return ra < rb
		return a.key < b.key)
	var seen := {}
	var out: Array[String] = []
	for s in lit:
		var k := Nickname.key_of(s.lit_by)
		if not seen.has(k):
			seen[k] = true
			out.append(s.lit_by)
	return out


## Rang d'un fragment dans le fil : 1 à WS.FRAGMENT_COUNT ; une gravure
## (au-delà) WS.FRAGMENT_COUNT + 1 ; aucun ou illisible : WS.FRAGMENT_COUNT + 2.
static func fragment_rank(fragment: String) -> int:
	if fragment.begins_with(WS.WAYSTONE_FRAGMENT_PREFIX):
		var n := fragment.trim_prefix(WS.WAYSTONE_FRAGMENT_PREFIX)
		if n.is_valid_int():
			return clampi(n.to_int(), 1, WS.FRAGMENT_COUNT)
	if fragment.begins_with(WS.WAYSTONE_ENGRAVING_PREFIX):
		return WS.FRAGMENT_COUNT + 1
	return WS.FRAGMENT_COUNT + 2


## Fragment gravé au prochain rallumage d'une pierre de la contrée `region` :
## « waystone:fragment.NN » jusqu'au WS.FRAGMENT_COUNT-ième, ensuite la
## gravure de la contrée (sans son espace de noms).
func next_fragment(region: String) -> String:
	if next_fragment_index <= WS.FRAGMENT_COUNT:
		return "%s%02d" % [WS.WAYSTONE_FRAGMENT_PREFIX, next_fragment_index]
	return WS.WAYSTONE_ENGRAVING_PREFIX + region.trim_prefix(WS.BASE_NAMESPACE)


## Fragment de la pierre de la contrée `region` qui se rallume maintenant
## (next_fragment) : le suivant passe au rang d'après.
func take_fragment(region: String) -> String:
	var f := next_fragment(region)
	next_fragment_index += 1
	return f


## Clés des pierres dont la colonne est à `dist` blocs ou moins de `at`
## (distance horizontale au milieu de la colonne), triées.
func stones_within(at: Vector3, dist: float) -> Array[String]:
	var out: Array[String] = []
	for key: String in stones:
		if horizontal_distance(at, (stones[key] as Stone).pos) <= dist:
			out.append(key)
	out.sort()
	return out


## Distance horizontale de `at` au milieu de la colonne de `cell`.
static func horizontal_distance(at: Vector3, cell: Vector3i) -> float:
	return Vector2(at.x - (cell.x + 0.5), at.z - (cell.z + 0.5)).length()


## La pierre à révéler quand `key` se rallume : la plus proche (distance
## horizontale) qui n'est ni révélée, ni trouvée, ni rallumée ; "" s'il n'y
## en a plus. Égalité : la plus petite clé.
func neighbor_to_reveal(key: String) -> String:
	var from: Stone = stones.get(key)
	if from == null:
		return ""
	var best := ""
	var best_d := INF
	var keys := stones.keys()
	keys.sort()
	for k: String in keys:
		var s: Stone = stones[k]
		if k == key or s.revealed or s.found or s.lit:
			continue
		var d := Vector2(s.pos.x - from.pos.x, s.pos.z - from.pos.z).length()
		if d < best_d:
			best_d = d
			best = k
	return best


## Zones floues du départ : pour chaque biome terrestre qui n'en a pas
## encore, la pierre de ce biome la plus proche de `spawn` (pour la plage,
## une plage de côte d'abord : un îlot demande le radeau). Rend les clés
## révélées.
func reveal_initial(spawn: Vector3) -> Array[String]:
	var out: Array[String] = []
	var keys := stones.keys()
	keys.sort()
	for b: String in land_biome_keys():
		var best := ""
		var best_rank := INF
		var done := false
		for k: String in keys:
			var s: Stone = stones[k]
			if s.biome != b:
				continue
			if s.revealed:
				done = true
				break
			var rank := Vector2(s.pos.x - spawn.x, s.pos.z - spawn.z).length()
			if s.region != b:
				rank += WS.WORLD_SIZE # îlot, cime : seulement à défaut
			if rank < best_rank:
				best_rank = rank
				best = k
		if not done and best != "":
			(stones[best] as Stone).revealed = true
			out.append(best)
	return out


# --- Textes (serveur et client) -------------------------------------------------------

## Ce qu'on lit devant une pierre dont l'offrande vient d'une autre version
## du jeu (pack absent) : elle ne peut pas être rallumée ici.
const OFFERING_UNKNOWN_TEXT := "Cette pierre attend une offrande d'une autre version du jeu."

## Champs des gabarits des textes d'une pierre (content/waystone/carnet.json,
## « pierres ») : remplis à l'affichage par fill(), jamais des touches.
const TEMPLATE_FIELDS: Array[String] = ["de_contree", "offrande", "amount", "lieu_offrande", "lit_by", "lit_day", "gravure"]


## Blocs d'une pierre de chemin ou de la Pierre-Mère (socle, haut, cœur).
static func is_stone_block(id: int) -> bool:
	return id in [Blocks.WAYSTONE_FOOT, Blocks.WAYSTONE_DORMANT, Blocks.WAYSTONE_LIT, Blocks.MOTHER_DORMANT,
		Blocks.MOTHER_LIT]


## « de la forêt », « du marais » (champ « of » de la contrée dans le carnet).
static func of_region(region: String) -> String:
	return CarnetContent.field_of(Journal.CONTREES, region, CarnetContent.FIELD_OF,
		"de " + CarnetContent.name_of(Journal.CONTREES, region).to_lower())


## Où trouver le bloc `block_id` : « dans les plaines » (champ « where » de
## la contrée dont il est la ressource), sinon « ailleurs sur l'île ».
## Un bloc qui se cherche dit lui-même où (champ « where » de la matière).
static func where_found(block_id: int) -> String:
	var own := CarnetContent.field_of(Journal.MATIERES, Blocks.text_key(block_id), CarnetContent.FIELD_WHERE)
	if not own.is_empty():
		return own
	var region := Journal.region_of_resource(block_id)
	if region.is_empty():
		return "ailleurs sur l'île"
	return in_region(region)


## « dans les plaines », « en forêt » (champ « where » de la contrée).
static func in_region(region: String) -> String:
	return CarnetContent.field_of(Journal.CONTREES, region, CarnetContent.FIELD_WHERE,
		"en " + CarnetContent.name_of(Journal.CONTREES, region).to_lower())


## Ce qu'attend une pierre : « 6 × Argile (tu en as 2) — on en trouve dans
## les plaines » (`have` : ce qu'en a le joueur).
static func need_text(offering_id: int, amount: int, have: int) -> String:
	return "%d × %s (tu en as %d) — on en trouve %s" % [amount, Blocks.get_display_name(offering_id), have,
		where_found(offering_id)]


## Piste d'une pierre trouvée : ce qu'elle attend, et où ; puis, l'offrande en
## poche, qu'il ne reste qu'à la porter.
static func need_piste(s: Stone) -> String:
	var id := offering_id(s)
	return "La pierre %s attend %d × %s : on en trouve %s." % [of_region(s.region), s.amount,
		Blocks.get_display_name(id), where_found(id)]


static func ready_piste(s: Stone) -> String:
	return "Tu as de quoi rallumer la pierre %s : apporte-lui %d × %s." % [of_region(s.region), s.amount,
		Blocks.get_display_name(offering_id(s))]


## Vrai si la pierre se rallume par une énigme que ce jeu connaît, pas par une
## offrande.
static func has_riddle(s: Stone) -> bool:
	return not s.riddle_off and StoneRiddles.is_known(s.riddle)


## Id du bloc demandé par la pierre (-1 : offrande inconnue de ce jeu).
static func offering_id(s: Stone) -> int:
	var id := Blocks.id_of(s.offering)
	return id if id >= 0 and id != Blocks.UNKNOWN else -1


## Un gabarit rempli pour une pierre que ce jeu ne connaît pas (absente de
## la liste reçue : pack, autre version).
const UNKNOWN_STONE_FIELDS := {"de_contree": "lointaine", "offrande": "une offrande", "amount": "",
	"lieu_offrande": "ailleurs", "lit_by": "quelqu'un", "lit_day": "?", "gravure": "…"}


## Un gabarit du carnet rempli pour la pierre `s` (TEMPLATE_FIELDS ; `s`
## null : UNKNOWN_STONE_FIELDS).
static func fill(text: String, s: Stone) -> String:
	if s == null:
		return text.format(UNKNOWN_STONE_FIELDS)
	var id := offering_id(s)
	return text.format({
		"de_contree": of_region(s.region),
		"offrande": Blocks.get_display_name(id) if id >= 0 else "une offrande d'une autre version du jeu",
		"amount": s.amount,
		"lieu_offrande": where_found(id) if id >= 0 else "ailleurs",
		"lit_by": s.lit_by,
		"lit_day": s.lit_day,
		"gravure": StoneRiddles.GRAVURES.get(s.riddle, ""),
	})


## Nom d'une pierre : « Pierre de chemin du marais ».
static func stone_name(s: Stone) -> String:
	return fill(CarnetContent.name_of(JOURNAL_CATEGORY, s.key), s)


## Contrées terrestres (noms en minuscules, dans l'ordre de Biomes.LAND)
## dont une pierre au moins brûle, puis celles qui dorment encore (c'est le
## biome qui compte, comme pour mother_ready) : [brûlent, dorment].
func land_words() -> Array[PackedStringArray]:
	var lit := {}
	for key: String in stones:
		var s: Stone = stones[key]
		if s.lit:
			lit[s.biome] = true
	var burning := PackedStringArray()
	var sleeping := PackedStringArray()
	for b: String in land_biome_keys():
		var n := CarnetContent.name_of(Journal.CONTREES, b).to_lower()
		if lit.has(b):
			burning.append(n)
		else:
			sleeping.append(n)
	var out: Array[PackedStringArray] = [burning, sleeping]
	return out


## État de la Pierre-Mère dans le carnet (onglet Pierres), en mots, jamais
## un compte : « Elle attend encore — Brûlent : forêt, marais. Dorment :
## plaine, montagne, plage. » ; embrasée : « Embrasée le jour 30. » ; ""
## sans Mère.
func mother_status() -> String:
	if mother == null:
		return ""
	if mother.lit:
		return "Embrasée le jour %d." % mother.lit_day if mother.lit_day > 0 else "Embrasée."
	var words := land_words()
	var parts := PackedStringArray()
	if not words[0].is_empty():
		parts.append("Brûlent : %s." % ", ".join(words[0]))
	if not words[1].is_empty():
		parts.append("Dorment : %s." % ", ".join(words[1]))
	return "Elle attend encore — %s" % " ".join(parts)


## Ce que dit la Pierre-Mère qu'on écoute (en mots, jamais un compte) :
## avant toute pierre rallumée, elle attend ; ensuite, les contrées
## terrestres qui brûlent et celles qui dorment encore.
func mother_words() -> String:
	var lit := {}
	for key: String in stones:
		var s: Stone = stones[key]
		if s.lit:
			lit[s.biome] = true
	if mother != null and mother.lit:
		return "Elle brûle. Chaque contrée lui a parlé."
	if lit.is_empty():
		return "Une pierre froide, couverte de spirales. Elle attend que chaque contrée lui parle."
	var words := land_words()
	var burning := words[0]
	var sleeping := words[1]
	var text := "Brûlent déjà : %s." % ", ".join(burning)
	if not sleeping.is_empty():
		text += " Dorment encore : %s." % ", ".join(sleeping)
	return text
