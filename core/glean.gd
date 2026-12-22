class_name Glean
extends RefCounted
## Glanage (jalon 10) : en cassant un bloc que la nature a mis là, on trouve
## parfois autre chose que le bloc (des baies dans le feuillage…). Logique
## pure ; les gardes contre la répétition sont dans server/gleaner.gd.
##
## Ce qu'un bloc peut donner est son réglage `glean` (Blocks.DEFS : objet et
## chances sur 1000), jamais un cas par bloc. Le tirage ne dépend que de la
## seed et de la position, en entiers : la même partout et toujours. Ce n'est
## pas du relief : WS.WORLDGEN_VERSION ne change pas.
##
## Compteur d'un joueur (« glean » dans players/<clé>.json) :
## {"day": jour du monde, "n": objets glanés ce jour-là}. Un autre jour que
## celui qui est noté (demain, ou l'heure du monde reculée) repart de 0.

const COUNTER_DAY := "day"
const COUNTER_COUNT := "n"


## Objet que donne le bloc d'origine `block_id` à la position `pos` d'un monde
## de seed `world_seed` : sa clé, ou "" (le plus souvent). Fonction pure.
static func item_at(world_seed: int, block_id: int, pos: Vector3i) -> String:
	var setting := Blocks.glean_of(block_id)
	if setting.is_empty():
		return ""
	var s := WorldShape.derive_seed(world_seed, WS.GLEAN_SALT)
	var r := WorldFeatures.hash2(WorldFeatures.hash2(s, pos.x, pos.z), pos.y, 0)
	return setting["item"] if r % WS.GLEAN_PER_MILLE_MAX < int(setting["per_mille"]) else ""


## Blocs où l'objet `item` se glane, dans l'ordre des ids (sac, carnet).
static func sources(item: String) -> Array[int]:
	var out: Array[int] = []
	for id in Blocks.COUNT:
		if Blocks.glean_of(id).get("item", "") == item:
			out.append(id)
	return out


## « feuillage » : ces blocs, en mots ("" si l'objet ne se glane pas).
static func sources_text(item: String) -> String:
	var names := PackedStringArray()
	for id in sources(item):
		names.append(Blocks.get_display_name(id).to_lower())
	return ", ".join(names)


## Objets déjà glanés le jour `day` d'après le compteur sauvegardé `counter`
## (valeur brute du fichier : absente ou illisible, c'est 0).
static func count_on(counter: Variant, day: int) -> int:
	if not counter is Dictionary or _whole(counter.get(COUNTER_DAY)) != day:
		return 0
	return maxi(_whole(counter.get(COUNTER_COUNT)), 0)


## Le compteur `counter` avec un objet de plus le jour `day` (nouveau
## dictionnaire ; ses champs inconnus restent).
static func count_one(counter: Variant, day: int) -> Dictionary:
	var out: Dictionary = (counter as Dictionary).duplicate(true) if counter is Dictionary else {}
	var n := count_on(counter, day) + 1
	out[COUNTER_DAY] = day
	out[COUNTER_COUNT] = n
	return out


## Entier d'une valeur relue (JSON : 3.0), -1 si ce n'est pas un nombre.
static func _whole(v: Variant) -> int:
	return int(v) if (v is int or v is float) and is_finite(float(v)) else -1
