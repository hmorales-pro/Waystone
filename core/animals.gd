class_name Animals
extends RefCounted
## Registre des bêtes (jalon 10) : les espèces décrites en données dans
## content/waystone/animals.json (WS.ANIMALS_CONTENT_PATH), lues une seule
## fois puis figées (lecture seule jusque dans les dictionnaires imbriqués),
## comme le carnet (CarnetContent) : c'est déjà le modèle des packs (jalon 14).
##
## Le comportement se règle par paramètres, jamais par espèce : un
## tempérament (WS.ANIMAL_TEMPERS), une allure (WS.ANIMAL_MOVES), un archétype
## de corps (WS.ANIMAL_BODIES), tous désignés par clé texte. Une valeur
## inconnue ou mal formée prend le défaut, avec un avertissement, jamais une
## erreur ; une valeur absente prend le défaut sans rien dire.
##
## Une espèce inconnue (pack absent, version plus récente) n'est jamais une
## erreur : species() rend une définition neutre (« known » faux : silhouette
## de l'archétype par défaut, aucun troupeau), figée elle aussi et faite une
## seule fois par clé, et ses clés restent gardées là où elles sont écrites
## (carnet, mémoire des présents du fichier joueur).
##
## Définition normalisée d'une espèce (parse) :
## - "key" (clé texte), "key_hash" (HerdSites.key_hash), "known" (vrai) ;
## - "name" ; "regions" (Array de clés de contrées, Journal.region_of) ;
## - "density" (pour mille), "herd" (Vector2i min, max), "radius" (laisse) ;
## - "temper" (clé), "senses" (distances du tempérament, remplacées par
##   celles de l'espèce), "active", "moves", "speed" ({walk, run}) ;
## - "size" (Vector3 largeur, hauteur, longueur), "gift" ({item, n, days},
##   {} sans présent), "likes" (Array de clés d'objets), "body" (clé) ;
## - "voice", "rustle" : clés de sons (SoundCatalog), son appel et le bruit de
##   celle qui part ;
## - "look" : {coat, belly, accent (Color), proportions, features,
##   gift_feature, glow ({} ou {color, night_only})}.

const RUSTLE_DEFAULT := "waystone:rustle.start"

## Registre lu (clé → définition), {} tant qu'il n'est pas lu (ou s'il est
## absent ou illisible).
static var _registry := {}
static var _loaded := false
## Définitions neutres déjà faites (clé → définition figée), sous verrou :
## species() est appelée depuis plusieurs fils et, plus tard, pour chaque bête
## à chaque image. Au plus WS.ANIMAL_UNKNOWN_CACHE_MAX clés (vidées au-delà :
## des clés venues d'un hôte ne font pas grossir la mémoire sans fin).
static var _unknown := {}
static var _unknown_lock := Mutex.new()


## Le registre du jeu, lu au premier appel puis figé. Fichier absent ou
## illisible : une erreur, et l'île reste sans bêtes (le jeu continue).
## Une fois lu, sûr depuis plusieurs fils ; le premier appel ne l'est pas :
## les outils et les tests l'appellent avant de lancer des fils.
static func registry() -> Dictionary:
	if not _loaded:
		_loaded = true
		_registry = load_path(WS.ANIMALS_CONTENT_PATH)
		if _registry.is_empty():
			push_error("Bêtes : %s absent ou illisible, l'île reste sans bêtes" % WS.ANIMALS_CONTENT_PATH)
		freeze(_registry)
	return _registry


## Le registre `reg` s'il est donné (tests, outils), sinon celui du jeu.
static func resolve(reg: Variant) -> Dictionary:
	return reg if reg is Dictionary else registry()


## Registre lu depuis `path` : {} s'il est absent ou illisible (sans message :
## registry() s'en charge). `warnings` : voir parse.
static func load_path(path: String, warnings: Variant = null) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	return parse(FileAccess.get_file_as_string(path), warnings)


## Espèces d'un texte JSON (celui d'animals.json) : clé → définition
## normalisée, {} s'il est illisible. Une espèce dont la clé n'a pas d'espace
## de noms, ou qui n'est pas un dictionnaire, est ignorée. Les avertissements
## vont dans `warnings` (Array) s'il est donné, sinon dans push_warning.
static func parse(text: String, warnings: Variant = null) -> Dictionary:
	var json := JSON.new()
	if text.is_empty() or json.parse(text) != OK or not json.data is Dictionary:
		_warn(warnings, "fichier des bêtes illisible")
		return {}
	var raw: Variant = (json.data as Dictionary).get("species")
	if not raw is Dictionary:
		_warn(warnings, "« species » manque dans le fichier des bêtes")
		return {}
	var keys: Array[String] = []
	for k: Variant in raw:
		if k is String and is_namespaced(k):
			keys.append(k)
		else:
			_warn(warnings, "espèce « %s » ignorée : clé sans espace de noms" % str(k))
	keys.sort()
	var out := {}
	for key in keys:
		if raw[key] is Dictionary:
			out[key] = species_def(key, raw[key], warnings)
		else:
			_warn(warnings, "espèce « %s » ignorée : ce n'est pas un dictionnaire" % key)
	return out


## Vrai si `key` a un espace de noms (« waystone:moss_deer »).
static func is_namespaced(key: String) -> bool:
	var colon := key.find(":")
	return colon > 0 and colon < key.length() - 1 and not key.contains(" ")


## Lecture seule, jusque dans les dictionnaires et tableaux imbriqués.
static func freeze(v: Variant) -> void:
	if v is Dictionary:
		for k: Variant in v:
			freeze(v[k])
		(v as Dictionary).make_read_only()
	elif v is Array:
		for e: Variant in v:
			freeze(e)
		(v as Array).make_read_only()


# --- Accès ---------------------------------------------------------------------------

## Vrai si l'espèce `key` est dans le registre.
static func is_known(key: String, reg: Variant = null) -> bool:
	return resolve(reg).has(key)


## Définition de l'espèce `key` ; inconnue : la définition neutre
## (unknown_species), jamais une erreur.
static func species(key: String, reg: Variant = null) -> Dictionary:
	var r := resolve(reg)
	return r[key] if r.has(key) else unknown_species(key)


## Définition neutre d'une espèce inconnue (« known » faux) : nom tiré de la
## clé, archétype et allure par défaut, gris, aucune contrée (aucun troupeau).
## Figée comme le registre, faite une seule fois par clé (sûr depuis
## plusieurs fils).
static func unknown_species(key: String) -> Dictionary:
	_unknown_lock.lock()
	var kept: Variant = _unknown.get(key)
	_unknown_lock.unlock()
	if kept != null:
		return kept
	var d := species_def(key, {}, [])
	d["known"] = false
	freeze(d)
	_unknown_lock.lock()
	if _unknown.has(key):
		d = _unknown[key] # faite entre-temps par un autre fil : la même pour tous
	else:
		if _unknown.size() >= WS.ANIMAL_UNKNOWN_CACHE_MAX:
			_unknown.clear()
		_unknown[key] = d
	_unknown_lock.unlock()
	return d


## Clés des espèces, triées (l'ordre du fichier ne compte jamais).
static func keys(reg: Variant = null) -> Array[String]:
	var out: Array[String] = []
	for k: String in resolve(reg):
		out.append(k)
	out.sort()
	return out


## Espèces de la contrée `region`, triées par clé.
static func for_region(region: String, reg: Variant = null) -> Array[Dictionary]:
	var r := resolve(reg)
	var out: Array[Dictionary] = []
	for k in keys(r):
		if (r[k]["regions"] as Array).has(region):
			out.append(r[k])
	return out


## Qui offre l'objet `item`, et où (sac, carnet) : « chèvre des crêtes, dans la
## montagne » ; "" si personne. `brief` : plusieurs bêtes se nomment, sans dire où.
static func givers_text(item: String, reg: Variant = null, brief := false) -> String:
	var r := resolve(reg)
	var out := PackedStringArray()
	var names := PackedStringArray()
	for key in keys(r):
		var def := species(key, r)
		if (def["gift"] as Dictionary).get("item") != item:
			continue
		var where := PackedStringArray()
		for region: String in def["regions"]:
			where.append(Waystones.in_region(region))
		names.append(str(def["name"]).to_lower())
		out.append("%s, %s" % [names[-1], Journal.join_and(where)])
	return " ou ".join(names) if brief and names.size() > 1 else " ; ".join(out)


## Contrées que les espèces peuvent habiter : celles du carnet
## (Journal.region_of), terrestres puis îlots, cimes et large.
static func known_regions() -> Array[String]:
	var out: Array[String] = WS.JOURNAL_LAND_REGIONS.duplicate()
	for r: String in [Journal.REGION_ISLETS, Journal.REGION_PEAKS, Journal.REGION_OPEN_SEA]:
		out.append(r)
	return out


## Blocs d'air qu'une bête demande au-dessus du sol : 2 si elle est plus haute
## que WS.ANIMAL_TALL_HEIGHT, sinon 1.
static func body_blocks(def: Dictionary) -> int:
	var size: Vector3 = def.get("size", WS.ANIMAL_SIZE_DEFAULT)
	return 2 if size.y > WS.ANIMAL_TALL_HEIGHT else 1


## Hauteur (blocs) du bas de son corps au-dessus de ses pieds (la position du
## serveur) : 0, sauf une bête qui nage, à la surface (WS.ANIMAL_SWIM_RISE).
static func body_lift(def: Dictionary) -> float:
	return WS.ANIMAL_SWIM_RISE * (def["size"] as Vector3).y if def.get("moves", "") == "swim" else 0.0


## Vrai si l'espèce est douce à l'arrivée (curieuse ou placide : elle ne fuit
## pas un joueur au pas, le troupeau d'accueil la préfère).
static func is_gentle(def: Dictionary) -> bool:
	return def.get("temper", "") != "waystone:shy"


## Ce qu'un joueur a à donner à manger à une bête de l'espèce `def` : la première
## entrée de ses « likes » (id de bloc ou clé d'objet, Items.entry_of_saved) que
## contient l'inventaire, ou null. La même réponse chez le serveur, qui en
## retire une, et dans l'aide du HUD.
static func treat_in(def: Dictionary, inventory: Inventory) -> Variant:
	if inventory == null:
		return null
	for key: String in def["likes"]:
		var entry: Variant = Items.entry_of_saved(key, inventory.items_registry)
		if entry != null and inventory.count_of(entry) > 0:
			return entry
	return null


## Vrai si une espèce au moins mange l'objet `key`.
static func is_liked(key: String, reg: Variant = null) -> bool:
	return resolve(reg).values().any(func(def: Dictionary) -> bool: return key in def["likes"])


# --- Normalisation d'une espèce -----------------------------------------------------

## Définition normalisée de l'espèce `key` à partir de son dictionnaire brut
## `src` (voir l'en-tête). Chaque réglage absent prend son défaut ; mal formé
## ou inconnu, son défaut avec un avertissement.
static func species_def(key: String, src: Dictionary, warnings: Variant = null) -> Dictionary:
	var at := "bête « %s »" % key
	var d := {"key": key, "key_hash": HerdSites.key_hash(key), "known": true}
	d["name"] = _text(src, "name", CarnetContent.generic_name(key), at, warnings)
	d["regions"] = _regions(src, at, warnings)
	d["density"] = _int(src, "density", 0, 0, WS.ANIMAL_DENSITY_MAX, at, warnings)
	d["herd"] = _herd(src, at, warnings)
	d["radius"] = _int(src, "radius", WS.ANIMAL_RADIUS_DEFAULT, WS.ANIMAL_RADIUS_MIN, WS.ANIMAL_RADIUS_MAX, at, warnings)
	var temper := _choice(src, "temper", WS.ANIMAL_TEMPERS.keys(), WS.ANIMAL_TEMPER_DEFAULT, at, warnings)
	d["temper"] = temper
	d["senses"] = _senses(src, temper, at, warnings)
	d["active"] = _choice(src, "active", WS.ANIMAL_ACTIVE, WS.ANIMAL_ACTIVE[0], at, warnings)
	d["moves"] = _choice(src, "moves", WS.ANIMAL_MOVES, WS.ANIMAL_MOVES[0], at, warnings)
	d["speed"] = _speed(src, at, warnings)
	d["size"] = _size(src, at, warnings)
	d["gift"] = _gift(src, at, warnings)
	d["likes"] = _keys_list(src, "likes", at, warnings)
	d["body"] = _choice(src, "body", WS.ANIMAL_BODIES, WS.ANIMAL_BODIES[0], at, warnings)
	d["voice"] = _text(src, "voice", "", at, warnings)
	d["rustle"] = _text(src, "rustle", RUSTLE_DEFAULT, at, warnings)
	d["look"] = _look(src, at, warnings)
	return d


static func _warn(warnings: Variant, msg: String) -> void:
	if warnings is Array:
		(warnings as Array).append(msg)
	else:
		push_warning("Bêtes : " + msg)


static func _text(src: Dictionary, field: String, fallback: String, at: String, warnings: Variant) -> String:
	var v: Variant = src.get(field)
	if v == null:
		return fallback
	if not v is String or (v as String).strip_edges().is_empty():
		_warn(warnings, "%s : « %s » illisible" % [at, field])
		return fallback
	return v


## Entier de `field` dans [lo, hi] (un nombre hors bornes y est ramené, avec
## un avertissement).
static func _int(src: Dictionary, field: String, fallback: int, lo: int, hi: int, at: String, warnings: Variant) -> int:
	var v: Variant = src.get(field)
	if v == null:
		return fallback
	if not (v is float or v is int):
		_warn(warnings, "%s : « %s » n'est pas un nombre" % [at, field])
		return fallback
	var n := int(v)
	if n < lo or n > hi:
		_warn(warnings, "%s : « %s » ramené dans [%d, %d]" % [at, field, lo, hi])
	return clampi(n, lo, hi)


static func _float(v: Variant, fallback: float, lo: float, hi: float, what: String, at: String,
		warnings: Variant) -> float:
	if v == null:
		return fallback
	if not (v is float or v is int):
		_warn(warnings, "%s : « %s » n'est pas un nombre" % [at, what])
		return fallback
	var f := float(v)
	if f < lo or f > hi:
		_warn(warnings, "%s : « %s » ramené dans [%s, %s]" % [at, what, lo, hi])
	return clampf(f, lo, hi)


## Clé parmi `options` ; inconnue : `fallback`, avec un avertissement.
static func _choice(src: Dictionary, field: String, options: Array, fallback: String, at: String,
		warnings: Variant) -> String:
	var v: Variant = src.get(field)
	if v == null:
		return fallback
	if not v is String or not options.has(v):
		_warn(warnings, "%s : « %s » inconnu (%s), « %s » à la place" % [at, field, str(v), fallback])
		return fallback
	return v


static func _regions(src: Dictionary, at: String, warnings: Variant) -> Array[String]:
	var out: Array[String] = []
	var v: Variant = src.get("regions")
	if v == null:
		return out
	if not v is Array:
		_warn(warnings, "%s : « regions » n'est pas une liste" % at)
		return out
	var known := known_regions()
	for r: Variant in v:
		if r is String and known.has(r):
			if not out.has(r):
				out.append(r)
		else:
			_warn(warnings, "%s : contrée « %s » inconnue, ignorée" % [at, str(r)])
	return out


## Liste de clés texte avec espace de noms (« likes »).
static func _keys_list(src: Dictionary, field: String, at: String, warnings: Variant) -> Array[String]:
	var out: Array[String] = []
	var v: Variant = src.get(field)
	if v == null:
		return out
	if not v is Array:
		_warn(warnings, "%s : « %s » n'est pas une liste" % [at, field])
		return out
	for e: Variant in v:
		if e is String and is_namespaced(e):
			if not out.has(e):
				out.append(e)
		else:
			_warn(warnings, "%s : « %s » : « %s » ignoré" % [at, field, str(e)])
	return out


static func _herd(src: Dictionary, at: String, warnings: Variant) -> Vector2i:
	var v: Variant = src.get("herd")
	if v == null:
		return Vector2i.ONE
	if not v is Array or (v as Array).size() != 2 or not (v[0] is float or v[0] is int) \
			or not (v[1] is float or v[1] is int):
		_warn(warnings, "%s : « herd » illisible ([min, max] attendu)" % at)
		return Vector2i.ONE
	var a := int(v[0])
	var b := int(v[1])
	if a > b or a < 1 or b > WS.ANIMAL_HERD_MAX:
		_warn(warnings, "%s : « herd » ramené dans [1, %d], min ≤ max" % [at, WS.ANIMAL_HERD_MAX])
	var lo := clampi(mini(a, b), 1, WS.ANIMAL_HERD_MAX)
	var hi := clampi(maxi(a, b), 1, WS.ANIMAL_HERD_MAX)
	return Vector2i(lo, hi)


## Distances du tempérament, remplacées par celles de « senses » (bornées).
static func _senses(src: Dictionary, temper: String, at: String, warnings: Variant) -> Dictionary:
	var out: Dictionary = (WS.ANIMAL_TEMPERS[temper] as Dictionary).duplicate()
	var v: Variant = src.get("senses")
	if v == null:
		return out
	if not v is Dictionary:
		_warn(warnings, "%s : « senses » n'est pas un dictionnaire" % at)
		return out
	for k: Variant in v:
		if out.has(k):
			out[k] = _float(v[k], out[k], 0.0, WS.ANIMAL_SENSE_MAX, "senses." + str(k), at, warnings)
		else:
			_warn(warnings, "%s : « senses.%s » ne sert pas à ce tempérament, ignoré" % [at, str(k)])
	return out


static func _speed(src: Dictionary, at: String, warnings: Variant) -> Dictionary:
	var out := {"walk": WS.ANIMAL_WALK_SPEED_DEFAULT, "run": WS.ANIMAL_RUN_SPEED_DEFAULT}
	var v: Variant = src.get("speed")
	if v == null:
		return out
	if not v is Dictionary:
		_warn(warnings, "%s : « speed » n'est pas un dictionnaire" % at)
		return out
	for k: String in out:
		out[k] = _float(v.get(k), out[k], WS.ANIMAL_SPEED_MIN, WS.ANIMAL_SPEED_MAX, "speed." + k, at, warnings)
	return out


static func _size(src: Dictionary, at: String, warnings: Variant) -> Vector3:
	var v: Variant = src.get("size")
	if v == null:
		return WS.ANIMAL_SIZE_DEFAULT
	if not v is Array or (v as Array).size() != 3:
		_warn(warnings, "%s : « size » illisible ([largeur, hauteur, longueur] attendu)" % at)
		return WS.ANIMAL_SIZE_DEFAULT
	var out := WS.ANIMAL_SIZE_DEFAULT
	for i in 3:
		out[i] = _float(v[i], WS.ANIMAL_SIZE_DEFAULT[i], WS.ANIMAL_SIZE_MIN, WS.ANIMAL_SIZE_MAX, "size", at, warnings)
	return out


## Présent : {item, n, days}, ou {} (null ou absent : caresse seulement).
static func _gift(src: Dictionary, at: String, warnings: Variant) -> Dictionary:
	var v: Variant = src.get("gift")
	if v == null:
		return {}
	if not v is Dictionary or not (v as Dictionary).get("item") is String or not is_namespaced(v["item"]):
		_warn(warnings, "%s : « gift » illisible, aucun présent" % at)
		return {}
	return {
		"item": v["item"],
		"n": _int(v, "n", 1, 1, WS.ANIMAL_GIFT_COUNT_MAX, at + ", présent", warnings),
		"days": _int(v, "days", 1, 1, WS.ANIMAL_GIFT_DAYS_MAX, at + ", présent", warnings),
	}


static func _color(v: Variant, what: String, at: String, warnings: Variant) -> Color:
	if v == null:
		return WS.ANIMAL_COLOR_DEFAULT
	if not v is String or not Color.html_is_valid(v):
		_warn(warnings, "%s : couleur « %s » illisible" % [at, what])
		return WS.ANIMAL_COLOR_DEFAULT
	return Color(v as String)


static func _look(src: Dictionary, at: String, warnings: Variant) -> Dictionary:
	var v: Variant = src.get("look")
	var look: Dictionary = {}
	if v is Dictionary:
		look = v
	elif v != null:
		_warn(warnings, "%s : « look » n'est pas un dictionnaire" % at)
	var out := {}
	for c: String in ["coat", "belly", "accent"]:
		out[c] = _color(look.get(c), c, at, warnings)
	var props: Dictionary = WS.ANIMAL_PROPORTIONS_DEFAULT.duplicate()
	var pv: Variant = look.get("proportions")
	if pv is Dictionary:
		for k: String in props:
			props[k] = _float(pv.get(k), props[k], 0.0, WS.ANIMAL_PROPORTION_MAX, "proportions." + k, at, warnings)
	elif pv != null:
		_warn(warnings, "%s : « proportions » n'est pas un dictionnaire" % at)
	out["proportions"] = props
	var features: Array[String] = []
	var fv: Variant = look.get("features")
	if fv is Array:
		for f: Variant in fv:
			if f is String and WS.ANIMAL_FEATURES.has(f):
				if not features.has(f):
					features.append(f)
			else:
				_warn(warnings, "%s : élément « %s » inconnu, ignoré" % [at, str(f)])
	elif fv != null:
		_warn(warnings, "%s : « features » n'est pas une liste" % at)
	out["features"] = features
	var gf: Variant = look.get("gift_feature", "")
	if gf == null:
		gf = ""
	if not gf is String or (not (gf as String).is_empty() and not features.has(gf)):
		_warn(warnings, "%s : « gift_feature » absent des éléments, ignoré" % at)
		gf = ""
	out["gift_feature"] = gf
	var glow := {}
	var gv: Variant = look.get("glow")
	if gv is Dictionary:
		glow = {"color": _color(gv.get("color"), "glow", at, warnings), "night_only": gv.get("night_only") == true}
	elif gv != null:
		_warn(warnings, "%s : « glow » n'est pas un dictionnaire" % at)
	out["glow"] = glow
	return out
