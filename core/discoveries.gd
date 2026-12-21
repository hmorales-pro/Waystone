class_name Discoveries
extends RefCounted
## « Découvert d'abord par… » (jalon 8) : pour chaque entrée du carnet, le
## premier joueur du monde qui l'a notée, et le jour. Logique pure. Le
## serveur le tient et le sauvegarde dans world.json (« discoveries ») ; les
## joueurs en reçoivent une copie (world_info, receive_discovery).
##
## Format : {catégorie: {clé: {"by": pseudo, "day": jour}}}. Le premier
## seulement : une découverte n'est jamais réécrite. Ce qui n'a pas la bonne
## forme (version plus récente…) est gardé tel quel et réécrit ; une valeur
## qui n'est même pas un dictionnaire est réécrite telle quelle tant
## qu'aucune découverte n'a été faite (ensuite, on ne peut pas garder les
## deux : les découvertes la remplacent).

const FIELD_BY := "by"
const FIELD_DAY := "day"

## {catégorie: {clé: {"by", "day"}}}.
var entries := {}
## Gardés tels quels : catégories et entrées mal formées.
var _unknown := {}
## Valeur lue qui n'est pas un dictionnaire (null sinon) : réécrite telle
## quelle tant que `entries` est vide.
var _unreadable: Variant = null


## Note que `nickname` a découvert `key` (catégorie `cat`) le jour `day`.
## Vrai seulement s'il est le premier.
func claim(cat: String, key: String, nickname: String, day: int) -> bool:
	if cat.is_empty() or key.is_empty() or has(cat, key):
		return false
	var odd: Variant = _unknown.get(cat)
	if odd is Dictionary and (odd as Dictionary).has(key):
		return false # déjà découverte, sous une forme que ce jeu ne lit pas
	if not entries.has(cat):
		entries[cat] = {}
	if (entries[cat] as Dictionary).size() >= WS.JOURNAL_MAX_ENTRIES:
		return false
	entries[cat][key] = {FIELD_BY: nickname, FIELD_DAY: day}
	return true


func has(cat: String, key: String) -> bool:
	return entries.has(cat) and (entries[cat] as Dictionary).has(key)


## Pseudo du premier découvreur, "" si personne.
func by_of(cat: String, key: String) -> String:
	return str(entries[cat][key][FIELD_BY]) if has(cat, key) else ""


## Jour de la découverte, 0 si personne.
func day_of(cat: String, key: String) -> int:
	return int(entries[cat][key][FIELD_DAY]) if has(cat, key) else 0


## Contenu écrit dans world.json : tout ce qui a été lu, connu ou non (une
## valeur illisible, telle quelle tant qu'aucune découverte n'est faite).
func to_save() -> Variant:
	if _unreadable != null and entries.is_empty():
		return _unreadable
	var d := _unknown.duplicate(true)
	for cat: String in entries:
		var odd: Variant = d.get(cat)
		var merged: Dictionary = (odd as Dictionary).duplicate(true) if odd is Dictionary else {}
		merged.merge((entries[cat] as Dictionary).duplicate(true), true)
		d[cat] = merged
	return d


## Ce que reçoivent les joueurs : les découvertes bien formées.
func to_network() -> Dictionary:
	return entries.duplicate(true)


## Relit les découvertes (world.json ou réseau) ; absent : aucune.
func load_save(v: Variant) -> void:
	entries = {}
	_unknown = {}
	_unreadable = null
	if v == null:
		return
	if not v is Dictionary:
		push_warning("Découvertes du monde illisibles (%s) : gardées telles quelles jusqu'à la première découverte, qui les remplacera"
			% type_string(typeof(v)))
		_unreadable = SaveData.as_read(v)
		return
	for cat: Variant in v:
		var raw: Variant = v[cat]
		if not cat is String or not raw is Dictionary:
			_unknown[cat] = SaveData.as_read(raw)
			continue
		var good := {}
		var bad := {}
		for key: Variant in raw:
			if good.size() + bad.size() >= WS.JOURNAL_MAX_ENTRIES:
				break
			var e: Variant = raw[key]
			if key is String and e is Dictionary and (e as Dictionary).get(FIELD_BY) is String \
					and ((e as Dictionary).get(FIELD_DAY) is float or (e as Dictionary).get(FIELD_DAY) is int):
				good[key] = SaveData.as_read(e)
			else:
				bad[key] = SaveData.as_read(e)
		if not good.is_empty():
			entries[cat] = good
		if not bad.is_empty():
			_unknown[cat] = bad
