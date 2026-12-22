class_name AnimalGifts
extends RefCounted
## Présents reçus des bêtes par un joueur (jalon 10) : « animal_gifts » dans
## players/<clé>.json, à côté de l'inventaire (écrits d'un coup : un arrêt
## brutal ne perd ni ne double un présent). Logique pure.
##
##   {"waystone:herd.12_30/2": {"day": 41, "species": "waystone:moss_deer"}}
##
## Clé de la bête (HerdSites.beast_key) → jour du monde de son dernier présent
## à ce joueur, et son espèce. Le doute profite toujours au joueur :
## - une entrée d'une autre espèce (sa cellule en a changé : pack ajouté ou
##   retiré) ne vaut pas pour la bête qui est là maintenant ;
## - un jour noté plus tard qu'aujourd'hui (l'heure du monde a reculé) ne
##   compte plus ;
## - une valeur que ce jeu ne sait pas lire ne bloque aucun présent : gardée
##   telle quelle et réécrite, elle n'est jamais remplacée (le présent donné
##   depuis n'est retenu que le temps de la partie).

const DAY := "day"
const SPECIES := "species"

## Clé de la bête → {day, species, champs inconnus lus}.
var _entries := {}
## Valeurs illisibles, par clé ; et le champ entier s'il n'est pas un
## dictionnaire (null sinon).
var _kept := {}
var _kept_whole: Variant = null


## Relit le champ « animal_gifts » (null : absent).
func load_save(v: Variant) -> void:
	_entries.clear()
	_kept.clear()
	_kept_whole = null
	if v == null:
		return
	if not v is Dictionary:
		_kept_whole = SaveData.as_read(v)
		return
	for key: Variant in v:
		var entry: Variant = SaveData.as_read(v[key])
		if _is_entry(entry):
			_entries[str(key)] = entry
		else:
			_kept[str(key)] = entry


## Ce qui s'écrit dans le fichier du joueur, null s'il n'y a rien à écrire.
func to_save() -> Variant:
	if _kept_whole != null:
		return _kept_whole
	var out := _entries.duplicate(true)
	out.merge(_kept.duplicate(true), true)
	return out if not out.is_empty() else null


## Vrai si la bête `beast_key`, de l'espèce `species`, a un présent pour ce
## joueur le jour `today` ; `days` : jours entre deux présents de l'espèce.
func is_ready(beast_key: String, species: String, days: int, today: int) -> bool:
	var e: Dictionary = _entries.get(beast_key, {})
	if e.is_empty() or e[SPECIES] != species:
		return true
	var day := int(e[DAY])
	return day > today or day + days <= today


## Note le présent de la bête le jour `today`, et oublie les vieux.
func note(beast_key: String, species: String, today: int) -> void:
	var e: Dictionary = _entries.get(beast_key, {})
	if e.get(SPECIES) != species:
		e = {}
	e[DAY] = today
	e[SPECIES] = species
	_entries[beast_key] = e
	prune(today)


## Oublie les présents à plus de WS.ANIMAL_GIFT_MEMORY_DAYS jours
## d'aujourd'hui, dans un sens ou dans l'autre (l'heure a pu reculer).
func prune(today: int) -> void:
	for key: String in _entries.keys():
		if absi(int(_entries[key][DAY]) - today) > WS.ANIMAL_GIFT_MEMORY_DAYS:
			_entries.erase(key)


static func _is_entry(v: Variant) -> bool:
	return v is Dictionary and v.get(DAY) is int and v.get(SPECIES) is String
