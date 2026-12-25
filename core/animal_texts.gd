class_name AnimalTexts
extends RefCounted
## Ce que le serveur dit d'une bête à un joueur (jalon 10) : textes propres à
## chaque espèce dans content/waystone/carnet.json (section « betes »), et un
## gabarit commun pour une espèce sans texte (pack, version plus récente).
## Gabarits : {n} (nombre), {item} (nom de l'objet), {bete} (nom de l'espèce).

const GIFT := "+ {n} {item}, présent ({bete})"
const EMPTY := "{bete} : rien pour toi aujourd'hui."
const SHOO := "{bete} : elle s'enfuit loin de toi, et t'évitera jusqu'à demain."


## « + 1 Œuf, présent de l'outarde ». Commence comme l'annonce de l'objet
## (Hud.item_notice), qu'il complète à l'écran.
static func gift(species: String, item: String, n: int, reg: Variant = null) -> String:
	return _fill(CarnetContent.FIELD_GIFT_LOG, GIFT, species, reg, {"n": n, "item": Items.counted_name(item, n)})


## « Le daguet moussu n'a rien pour toi aujourd'hui. »
static func empty(species: String, reg: Variant = null) -> String:
	return _fill(CarnetContent.FIELD_EMPTY_LOG, EMPTY, species, reg)


## « Le daguet moussu s'enfuit loin de toi. Il t'évitera jusqu'à demain. »
static func shoo(species: String, reg: Variant = null) -> String:
	return _fill(CarnetContent.FIELD_SHOO_LOG, SHOO, species, reg)


static func _fill(field: String, fallback: String, species: String, reg: Variant, values := {}) -> String:
	values["bete"] = Animals.species(species, reg)["name"]
	return CarnetContent.field_of(Journal.BETES, species, field, fallback).format(values)
