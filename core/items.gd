class_name Items
extends RefCounted
## Registre des objets qui ne sont pas des blocs (jalon 10) : provisions,
## matières et outils, décrits en données dans content/waystone/items.json
## (WS.ITEMS_CONTENT_PATH), lus une seule fois puis figés, comme les bêtes
## (Animals) : le modèle des packs (jalon 14).
##
## Un objet est désigné par sa clé texte (« waystone:berries ») partout, dans
## les sauvegardes comme sur le réseau, jamais par un numéro. Il va dans le
## sac, jamais dans le monde ; ce qui se tient (goes_in_bar) va aussi dans la barre,
## si le joueur l'y met.
##
## Définition normalisée d'un objet (parse) :
## - "key", "known" (vrai) ;
## - "name", "one" (« une hache », dans une phrase), "single" et "several" (le
##   nom après un nombre : « 1 Baie », « 2 Œufs ») ;
## - "kind" : une des WS.ITEM_KINDS (nourriture, matière, outil, équipement) ;
## - "food" : crans d'appétit (0 si ce n'est pas de la nourriture) ;
## - "max" : nombre maximum qu'on porte (WS.STACK_MAX par défaut) ;
## - "tool" : {family, effect, extra}, {} sans effet (effet inconnu compris) ;
## - "use" : ce qu'on dit en le recevant (à quoi il sert, touches entre accolades),
##   "" si rien n'est à dire ;
## - "act" : ce que fait le clic droit avec lui en main (WS.ITEM_ACTS), "" si rien ;
## - "icon" : {shape, color} (couleur transparente : celle de la forme).
##
## Une « entrée » d'inventaire ou de recette est un id de bloc (int) ou une
## clé d'objet (String). GDScript refuse de comparer les deux : toujours
## passer par same_entry, entry_name, entry_save_key et entry_of_saved.
## Aucune clé d'objet n'est une clé de bloc : une seule clé texte suffit donc
## à désigner l'un ou l'autre dans les sauvegardes.

static var _registry := {}
static var _loaded := false


## Le registre du jeu, lu au premier appel puis figé. Fichier absent ou
## illisible : une erreur, et le jeu continue sans objets (ceux des
## sauvegardes sont gardés tels quels, voir Inventory).
static func registry() -> Dictionary:
	if not _loaded:
		_loaded = true
		_registry = load_path(WS.ITEMS_CONTENT_PATH)
		if _registry.is_empty():
			push_error("Objets : %s absent ou illisible, le jeu continue sans objets" % WS.ITEMS_CONTENT_PATH)
		Animals.freeze(_registry)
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


## Objets d'un texte JSON (celui d'items.json) : clé → définition normalisée,
## {} s'il est illisible. Fonction pure. Ignorés avec un avertissement : une
## clé sans espace de noms, une clé de bloc (le bloc garde la sienne), une
## entrée qui n'est pas un dictionnaire. Les avertissements vont dans
## `warnings` (Array) s'il est donné, sinon dans push_warning.
static func parse(text: String, warnings: Variant = null) -> Dictionary:
	var json := JSON.new()
	if text.is_empty() or json.parse(text) != OK or not json.data is Dictionary:
		_warn(warnings, "fichier des objets illisible")
		return {}
	var raw: Variant = (json.data as Dictionary).get("items")
	if not raw is Dictionary:
		_warn(warnings, "« items » manque dans le fichier des objets")
		return {}
	var out := {}
	for k: Variant in raw: # ordre du fichier : celui du sac et du carnet
		if not k is String or not Animals.is_namespaced(k):
			_warn(warnings, "objet « %s » ignoré : clé sans espace de noms" % str(k))
		elif Blocks.id_of(k) >= 0:
			_warn(warnings, "objet « %s » ignoré : c'est la clé d'un bloc" % k)
		elif not raw[k] is Dictionary:
			_warn(warnings, "objet « %s » ignoré : ce n'est pas un dictionnaire" % k)
		else:
			out[k] = item_def(k, raw[k], warnings)
	return out


# --- Accès -----------------------------------------------------------------------------

## Vrai si l'objet `key` est dans le registre.
static func is_known(key: String, reg: Variant = null) -> bool:
	return resolve(reg).has(key)


## Définition de l'objet `key` ; inconnu : une définition neutre (« known »
## faux : nom tiré de la clé, matière, bourse), jamais une erreur.
static func def(key: String, reg: Variant = null) -> Dictionary:
	var r := resolve(reg)
	if r.has(key):
		return r[key]
	var d := item_def(key, {}, [])
	d["known"] = false
	return d


static func display_name(key: String, reg: Variant = null) -> String:
	return def(key, reg)["name"]


## « une hache » ; sans « one » dans les données : « Hache » entre guillemets.
static func one_of(key: String, reg: Variant = null) -> String:
	return def(key, reg)["one"]


## Le nom après un nombre : « Baie » pour une, « Baies » pour plusieurs.
static func counted_name(key: String, n: int, reg: Variant = null) -> String:
	return def(key, reg)["single" if n == 1 else "several"]


static func kind(key: String, reg: Variant = null) -> String:
	return def(key, reg)["kind"]


## Crans d'appétit rendus par l'objet (0 : ce n'est pas de la nourriture).
static func food_value(key: String, reg: Variant = null) -> int:
	return def(key, reg)["food"]


## Vrai si l'objet se tient en main, et va donc dans la barre : une provision, un outil,
## ou ce qui sert dans la main (longue-vue). Ni une matière, ni ce qui se porte sur soi, ni un
## objet inconnu.
static func goes_in_bar(key: String, reg: Variant = null) -> bool:
	return is_known(key, reg) and kind(key, reg) in WS.ITEM_KINDS_IN_HAND and wear_of(key, reg).is_empty()


## Outil : {family, effect, extra} ; {} si ce n'en est pas un, ou si son effet
## est inconnu de ce jeu.
static func tool_of(key: String, reg: Variant = null) -> Dictionary:
	return def(key, reg)["tool"]


## Ce qu'on dit à qui vient d'en avoir un (KeyLabels.fill) ; "" : rien à dire.
static func use_of(key: String, reg: Variant = null) -> String:
	return def(key, reg)["use"]


## Ce que fait le clic droit avec cet objet en main (une des WS.ITEM_ACTS) ; "" : rien.
static func act_of(key: String, reg: Variant = null) -> String:
	return def(key, reg)["act"]


## Place où l'objet se porte (une des WS.EQUIP_SLOTS) ; "" : il ne se porte pas.
static func wear_of(key: String, reg: Variant = null) -> String:
	return def(key, reg)["wear"]


## Nombre maximum qu'on porte de cet objet (au plus WS.STACK_MAX).
static func max_of(key: String, reg: Variant = null) -> int:
	return def(key, reg)["max"]


## Clés des objets, dans l'ordre du fichier (celui du sac).
static func keys(reg: Variant = null) -> Array[String]:
	var out: Array[String] = []
	for k: String in resolve(reg):
		out.append(k)
	return out


## Nourriture de l'inventaire qui comble le mieux `gap` crans d'appétit
## manquants sans gaspiller : la plus grande valeur qui tient dans le creux,
## sinon la plus petite. À valeur égale, la première du registre. "" sans
## nourriture, ou si rien ne manque.
static func best_food(inventory: Inventory, gap: int) -> String:
	if gap <= 0:
		return ""
	var best := ""
	var best_value := 0
	for k in inventory.item_keys():
		var v := food_value(k, inventory.items_registry)
		if v <= 0:
			continue
		var better := true
		if not best.is_empty():
			better = v <= gap and v > best_value if best_value <= gap else v < best_value
		if better:
			best = k
			best_value = v
	return best


# --- Entrées : un bloc (id) ou un objet (clé) --------------------------------------------

## Vrai si `a` et `b` désignent la même entrée (jamais `==` entre un id et une
## clé : GDScript en fait une erreur).
static func same_entry(a: Variant, b: Variant) -> bool:
	if a is int and b is int:
		return int(a) == int(b)
	if a is String and b is String:
		return str(a) == str(b)
	return false


## Nom affiché d'une entrée.
static func entry_name(e: Variant) -> String:
	return Blocks.get_display_name(e) if e is int else display_name(str(e))


## Clé texte d'une entrée, celle des sauvegardes et du carnet
## (« waystone:stone », « waystone:berries »).
static func entry_save_key(e: Variant) -> String:
	return Blocks.text_key(e) if e is int else str(e)


## Entrée désignée par une valeur sauvegardée ou reçue (« 1 »,
## « waystone:stone », « waystone:berries ») : id de bloc, clé d'objet, ou null
## si ce n'est ni un bloc ni un objet connus.
static func entry_of_saved(v: Variant, reg: Variant = null) -> Variant:
	var text := str(v)
	var id := Blocks.id_of_saved(text.to_int() if text.is_valid_int() else text)
	if id >= 0:
		return id
	return text if is_known(text, reg) else null


# --- Normalisation d'un objet ------------------------------------------------------------

## Définition normalisée de l'objet `key` à partir de son dictionnaire brut
## `src` (voir l'en-tête). Un réglage absent prend son défaut ; mal formé ou
## inconnu, son défaut avec un avertissement.
static func item_def(key: String, src: Dictionary, warnings: Variant = null) -> Dictionary:
	var at := "« %s »" % key
	var d := {"key": key, "known": true}
	d["name"] = _text(src, "name", CarnetContent.generic_name(key), at, warnings)
	d["one"] = _text(src, "one", "« %s »" % d["name"], at, warnings)
	for field: String in ["single", "several"]:
		d[field] = _text(src, field, d["name"], at, warnings)
	d["use"] = _text(src, "use", "", at, warnings)
	d["act"] = _text(src, "act", "", at, warnings)
	if not d["act"].is_empty() and not WS.ITEM_ACTS.has(d["act"]):
		_warn(warnings, "%s : usage « %s » inconnu, aucun à la place" % [at, d["act"]])
		d["act"] = ""
	d["kind"] = WS.ITEM_KIND_DEFAULT
	var raw_kind: Variant = src.get("kind")
	if raw_kind is String and WS.ITEM_KINDS.has(raw_kind):
		d["kind"] = raw_kind
	elif raw_kind != null:
		_warn(warnings, "%s : sorte « %s » inconnue, « %s » à la place" % [at, str(raw_kind), d["kind"]])
	d["food"] = _int(src, "food", 1, 1, WS.ITEM_FOOD_MAX, at, warnings) if d["kind"] == WS.ITEM_KIND_FOOD else 0
	if d["food"] > 0 and d["act"].is_empty():
		d["act"] = WS.ITEM_ACT_EAT
	d["max"] = _int(src, "max", WS.STACK_MAX, 1, WS.STACK_MAX, at, warnings)
	d["wear"] = _one_of(src, "wear", WS.EQUIP_SLOTS, at, warnings)
	d["effect"] = _one_of(src, "effect", WS.WEAR_EFFECTS, at, warnings)
	var light: Variant = src.get("light", 0.0)
	d["light"] = clampf(light, 0.0, 1.0) if light is float or light is int else 0.0
	d["tool"] = _tool(src, at, warnings) if d["kind"] == WS.ITEM_KIND_TOOL else {}
	d["icon"] = _icon(src, at, warnings)
	return d


static func _warn(warnings: Variant, msg: String) -> void:
	if warnings is Array:
		(warnings as Array).append(msg)
	else:
		push_warning("Objets : " + msg)


static func _text(src: Dictionary, field: String, fallback: String, at: String, warnings: Variant) -> String:
	var v: Variant = src.get(field)
	if v == null:
		return fallback
	if not v is String or (v as String).strip_edges().is_empty():
		_warn(warnings, "%s : « %s » illisible" % [at, field])
		return fallback
	return v


## Texte de `field` s'il est dans `known`, sinon "" (avec un avertissement s'il y en avait un).
static func _one_of(src: Dictionary, field: String, known: Array[String], at: String, warnings: Variant) -> String:
	var v := _text(src, field, "", at, warnings)
	if v.is_empty() or known.has(v):
		return v
	_warn(warnings, "%s : « %s » vaut « %s », inconnu ici" % [at, field, v])
	return ""


## Entier de `field` ramené dans [lo, hi] (avec un avertissement s'il en sort).
static func _int(src: Dictionary, field: String, fallback: int, lo: int, hi: int, at: String, warnings: Variant) -> int:
	var v: Variant = src.get(field)
	if v == null:
		return fallback
	if not (v is float or v is int) or not is_finite(float(v)):
		_warn(warnings, "%s : « %s » n'est pas un nombre" % [at, field])
		return fallback
	var n := int(v)
	if n < lo or n > hi:
		_warn(warnings, "%s : « %s » ramené dans [%d, %d]" % [at, field, lo, hi])
	return clampi(n, lo, hi)


## {family, effect, extra} ; {} (la main fait aussi bien) si la famille n'est
## pas une clé ou si l'effet est inconnu.
static func _tool(src: Dictionary, at: String, warnings: Variant) -> Dictionary:
	var v: Variant = src.get("tool")
	if not v is Dictionary:
		_warn(warnings, "%s : outil sans effet (« tool » manque)" % at)
		return {}
	var family: Variant = v.get("family")
	var effect: Variant = v.get("effect")
	if not family is String or not Animals.is_namespaced(family):
		_warn(warnings, "%s : famille d'outil « %s » illisible, aucun effet" % [at, str(family)])
		return {}
	if not effect is String or not WS.TOOL_EFFECTS.has(effect):
		_warn(warnings, "%s : effet d'outil « %s » inconnu, aucun effet" % [at, str(effect)])
		return {}
	return {"family": family, "effect": effect, "extra": _int(v, "extra", 0, 0, WS.TOOL_EXTRA_MAX, at, warnings)}


static func _icon(src: Dictionary, at: String, warnings: Variant) -> Dictionary:
	var out := {"shape": WS.ITEM_ICON_DEFAULT, "color": Color.TRANSPARENT}
	var v: Variant = src.get("icon")
	if v == null:
		return out
	if not v is Dictionary:
		_warn(warnings, "%s : « icon » illisible" % at)
		return out
	var shape: Variant = v.get("shape")
	if shape is String and WS.ITEM_ICON_SHAPES.has(shape):
		out["shape"] = shape
	elif shape != null:
		_warn(warnings, "%s : forme d'icône « %s » inconnue, une bourse à la place" % [at, str(shape)])
	var color: Variant = v.get("color")
	if color is String and Color.html_is_valid(color):
		out["color"] = Color.html(color)
	elif color != null:
		_warn(warnings, "%s : couleur d'icône « %s » illisible" % [at, str(color)])
	return out
