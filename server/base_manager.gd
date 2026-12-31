class_name BaseManager
extends RefCounted
## Bases des joueurs, côté serveur uniquement (cadrage §4).
##
## Une base naît quand un joueur pose un totem. Elle revendique une zone carrée
## (BaseZone) où seuls son propriétaire et ses invités peuvent casser et poser.
## Elle sert de point de réapparition et apparaît sur la carte. Les zones de
## deux bases ne se chevauchent jamais. Retirer le totem (propriétaire
## seulement) supprime la base. Sauvegarde : bases.json.


class BaseData:
	var id := 0
	var owner_key := ""
	var owner_name := ""
	var name := ""
	var totem := Vector3i.ZERO
	## Invités : clé de pseudo -> pseudo affiché.
	var guests := {}
	## Champs de bases.json que cette version ne connaît pas : réécrits tels quels.
	var extra := {}

	func is_member(player_key: String) -> bool:
		return player_key == owner_key or guests.has(player_key)

	## Format envoyé aux clients.
	func to_network() -> Dictionary:
		return {"id": id, "owner_name": owner_name, "name": name, "totem": totem,
			"guests": guests.values()}

	func to_save() -> Dictionary:
		var d := extra.duplicate(true)
		d.merge({"id": id, "owner_key": owner_key, "owner_name": owner_name, "name": name,
			"totem": [totem.x, totem.y, totem.z], "guests": guests}, true)
		return d


## Champs lus par cette version, d'une base et du fichier entier.
const KNOWN_BASE_KEYS: Array[String] = ["id", "owner_key", "owner_name", "name", "totem", "guests"]
const KNOWN_KEYS: Array[String] = ["next_id", "bases"]

var bases := {} # id -> BaseData
## Colonne du point d'apparition du monde (voir set_spawn) : pas de base autour.
var spawn_column := Vector2i.ZERO
## Colonnes de chaque grande créature (GreatKeeper), clé -> [Rect2i, texte du refus] : aucune
## base ne les couvre.
var kept := {}
var has_spawn := false
## Colonnes des zones protégées des pierres de chemin (jalon 9,
## set_waystone_guards) : aucune zone de base ne les touche.
var waystone_guards: Array[Rect2i] = []
var _next_id := 1
## Ce que cette version ne sait pas lire de bases.json (champs du fichier,
## entrées abîmées ou plus récentes) : réécrit tel quel.
var _extra := {}
var _unread: Array = []


## Le point d'apparition du monde : aucune zone de base ne doit l'approcher.
func set_spawn(spawn: Vector3) -> void:
	spawn_column = Vector2i(floori(spawn.x), floori(spawn.z))
	has_spawn = true


## Zones protégées des pierres de chemin et de la Pierre-Mère (colonnes),
## données par WaystoneKeeper au démarrage : une pierre reste à tous.
func set_waystone_guards(rects: Array[Rect2i]) -> void:
	waystone_guards = rects.duplicate()


## Vrai si la zone d'une base de totem `cell` toucherait une zone protégée.
func touches_waystone_guard(cell: Vector3i) -> bool:
	var zone := BaseZone.rect(cell)
	for g: Rect2i in waystone_guards:
		if zone.intersects(g):
			return true
	return false


func get_base(id: int) -> BaseData:
	return bases.get(id)


## Les numéros de toutes les bases, celles que cette version ne sait pas lire comprises.
func known_ids() -> Array:
	return bases.keys() + _unread.filter(func(entry: Variant) -> bool: return entry is Dictionary) \
		.map(func(entry: Dictionary) -> int: return SaveData.int_of(entry.get("id")))


## Base dont la zone contient la colonne (x, z), ou null.
func base_at(x: int, z: int) -> BaseData:
	for id: int in bases:
		if BaseZone.contains(bases[id].totem, x, z):
			return bases[id]
	return null


## Base dont le totem est en `cell`, ou null.
func base_with_totem(cell: Vector3i) -> BaseData:
	for id: int in bases:
		if bases[id].totem == cell:
			return bases[id]
	return null


## Les zones, vues de dessus, des bases dont ce joueur n'est pas membre.
func zones_of_others(player_key: String) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for id: int in bases:
		if not bases[id].is_member(player_key):
			out.append(Rect2(BaseZone.rect(bases[id].totem)))
	return out


func count_of(owner_key: String) -> int:
	var n := 0
	for id: int in bases:
		if bases[id].owner_key == owner_key:
			n += 1
	return n


## Vrai si le joueur `player_key` est de l'équipage de `owner_key` : lui-même, ou
## un invité d'une de ses bases (qui bâtit à bord de son radeau).
func is_crew(owner_key: String, player_key: String) -> bool:
	return player_key == owner_key or bases.values().any(func(b: BaseData) -> bool:
		return b.owner_key == owner_key and b.guests.has(player_key))


## Raison pour laquelle le joueur `player_key` ne peut pas modifier le bloc
## `cell` (zone d'un autre), ou "".
func build_refusal(player_key: String, cell: Vector3i) -> String:
	var base := base_at(cell.x, cell.z)
	if base == null or base.is_member(player_key):
		return ""
	return "tu es chez %s : il faut y être invité pour prendre ou poser" % base.owner_name


## Le joueur pose un totem en `cell` : vérifie qu'une base peut naître là.
## Renvoie "" ou la raison du refus. Ne crée rien (voir create).
func creation_refusal(player: ServerPlayer, cell: Vector3i) -> String:
	if not WorldShape.is_inside(cell.x, cell.z):
		return "hors du monde"
	if has_spawn and BaseZone.too_close_to_spawn(cell, spawn_column):
		return BaseZone.too_close_text(BaseZone.steps_from_spawn(cell, spawn_column))
	if count_of(player.key) >= WS.BASE_MAX_PER_PLAYER:
		return "tu as déjà %d bases : retire un totem pour en fonder une autre" % WS.BASE_MAX_PER_PLAYER
	for id: int in bases:
		var other: BaseData = bases[id]
		if BaseZone.overlaps(other.totem, cell):
			if other.owner_key == player.key:
				return "trop près de ta base « %s »" % other.name
			return "trop près de la base « %s » (%s)" % [other.name, other.owner_name]
	for key: String in kept:
		if BaseZone.rect(cell).intersects(kept[key][0]):
			return kept[key][1]
	# En dernier : un totem près du départ garde son message, même si sa zone
	# touche aussi celle de la Pierre-Mère.
	if touches_waystone_guard(cell):
		return "trop près d'une pierre de chemin : elle doit rester à tous"
	return ""


## Crée la base (après creation_refusal). Nom par défaut : « Base de X »,
## numérotée s'il en a déjà une.
func create(player: ServerPlayer, cell: Vector3i) -> BaseData:
	var base := BaseData.new()
	base.id = _next_id
	_next_id += 1
	base.owner_key = player.key
	base.owner_name = player.nickname
	base.totem = cell
	var n := count_of(player.key) + 1
	base.name = BaseZone.clean_name("Base de %s" % player.nickname if n == 1 else "Base de %s %d" % [player.nickname, n])
	bases[base.id] = base
	return base


func remove(id: int) -> void:
	bases.erase(id)


## Renomme la base. Renvoie "" ou la raison du refus.
func rename(player: ServerPlayer, id: int, new_name: String) -> String:
	var base := get_base(id)
	if base == null:
		return "base inconnue"
	if base.owner_key != player.key:
		return "seul le propriétaire peut la renommer"
	var clean := BaseZone.clean_name(new_name)
	if clean.is_empty():
		return "nom vide"
	base.name = clean
	return ""


## Ajoute (add) ou retire un invité. Renvoie "" ou la raison du refus.
func set_guest(player: ServerPlayer, id: int, nickname: String, add: bool) -> String:
	var base := get_base(id)
	if base == null:
		return "base inconnue"
	if base.owner_key != player.key:
		return "seul le propriétaire choisit les invités"
	var nick := Nickname.normalize(nickname.substr(0, WS.NICKNAME_MAX_LENGTH * 4))
	if nick.is_empty():
		return "pseudo invalide"
	var key := Nickname.key_of(nick)
	if not add:
		if not base.guests.has(key):
			return "%s n'est pas invité" % nick
		base.guests.erase(key)
		return ""
	if key == base.owner_key:
		return "c'est ta base"
	if base.guests.has(key):
		return "%s est déjà invité" % base.guests[key]
	if base.guests.size() >= WS.BASE_MAX_GUESTS:
		return "%d invités au plus" % WS.BASE_MAX_GUESTS
	base.guests[key] = nick
	return ""


## Pour bases.json : le compteur des numéros est gardé, pour qu'un numéro de
## base retirée ne resserve jamais (un joueur absent peut encore l'avoir comme
## point de réapparition).
func to_save() -> Dictionary:
	var out: Array = []
	for id: int in bases:
		out.append(bases[id].to_save())
	out.append_array(_unread.duplicate(true))
	var d := _extra.duplicate(true)
	d.merge({"next_id": _next_id, "bases": out}, true)
	return d


## Relit bases.json : {"next_id", "bases"} (ou la liste seule).
func load_save(saved: Variant) -> void:
	bases.clear()
	_next_id = 1
	_extra = {}
	_unread.clear()
	var data: Array = []
	if saved is Dictionary:
		var list: Variant = saved.get("bases", [])
		if list is Array:
			data = list
		_next_id = maxi(1, SaveData.int_of(saved.get("next_id"), 1))
		_extra = SaveData.unknown_fields(saved, KNOWN_KEYS)
	elif saved is Array:
		data = saved
	for entry: Variant in data:
		var base := _read_base(entry)
		if base == null or bases.has(base.id):
			_unread.append(SaveData.as_read(entry))
			if entry is Dictionary: # un numéro ne resert jamais
				_next_id = maxi(_next_id, SaveData.int_of(entry.get("id")) + 1)
			continue
		bases[base.id] = base
		_next_id = maxi(_next_id, base.id + 1)
	if not _unread.is_empty():
		push_warning("bases.json : %d entrée(s) que cette version ne sait pas lire, gardée(s) telle(s) quelle(s)."
			% _unread.size())


## Base décrite par une entrée de bases.json, ou null si elle ne se lit pas.
func _read_base(entry: Variant) -> BaseData:
	if not entry is Dictionary or not SaveData.is_numbers(entry.get("totem"), 3):
		return null
	var t: Array = entry["totem"]
	var base := BaseData.new()
	base.id = SaveData.int_of(entry.get("id"))
	base.owner_key = str(entry.get("owner_key", ""))
	base.owner_name = str(entry.get("owner_name", ""))
	base.name = BaseZone.clean_name(str(entry.get("name", "")))
	base.totem = Vector3i(int(t[0]), int(t[1]), int(t[2]))
	base.extra = SaveData.unknown_fields(entry, KNOWN_BASE_KEYS)
	var guests: Variant = entry.get("guests", {})
	if guests is Dictionary:
		for k: Variant in guests:
			base.guests[str(k)] = str(guests[k])
	if base.id <= 0 or base.owner_key.is_empty():
		return null
	if base.name.is_empty():
		base.name = "Base de %s" % base.owner_name
	return base
