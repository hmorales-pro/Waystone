class_name Hotbar
extends RefCounted
## Barre de blocs : WS.HOTBAR_SIZE cases (touches 1 à 9), réglable par le
## joueur depuis le sac (Tab). Logique pure, partagée par le client (qui
## l'arrange) et le serveur (qui la sauvegarde avec le joueur).
##
## Blocks.AIR signifie « case vide ». La dernière case garde toujours le totem.
## Une case dont le bloc retombe à 0 le garde (grisé) : rien ne se décale.
## C'est une préférence d'affichage : pour poser, le serveur vérifie
## l'inventaire, jamais la barre.

## Case réservée au totem (la dernière, touche 9).
const TOTEM_SLOT := WS.HOTBAR_SIZE - 1
## Barre d'un nouveau joueur.
const DEFAULT: Array[int] = [Blocks.STONE, Blocks.DIRT, Blocks.GRASS, Blocks.SAND,
	Blocks.AIR, Blocks.AIR, Blocks.AIR, Blocks.AIR, Blocks.TOTEM]

var slots := PackedInt32Array(DEFAULT)


## Range chaque bloc possédé qui n'est pas encore dans la barre dans la
## première case vide (dans l'ordre de Blocks.PLACEABLE). Renvoie true si la
## barre a changé.
func auto_fill(inv: Inventory) -> bool:
	var changed := false
	for id: int in Blocks.PLACEABLE:
		if inv.get_count(id) <= 0 or slots.has(id):
			continue
		var empty := slots.find(Blocks.AIR)
		if empty < 0 or empty >= TOTEM_SLOT:
			break
		slots[empty] = id
		changed = true
	return changed


## Met le bloc `id` (posable, ou AIR pour vider) dans la case `slot`. S'il est
## déjà dans une autre case, les deux cases s'échangent. La case du totem ne
## change pas. Renvoie true si la barre a changé.
func assign(slot: int, id: int) -> bool:
	if slot < 0 or slot >= TOTEM_SLOT or not (id == Blocks.AIR or Blocks.is_placeable(id)):
		return false
	if slots[slot] == id:
		return false
	var other := slots.find(id) if id != Blocks.AIR else -1
	if other >= 0:
		slots[other] = slots[slot]
	slots[slot] = id
	return true


## Barre reçue d'un client ou lue dans une sauvegarde, rendue valide : taille
## WS.HOTBAR_SIZE, des ids posables ou AIR (le reste devient AIR), aucun
## doublon (on garde le premier) et le totem dans la dernière case. Ce qui
## n'est pas un tableau donne la barre par défaut.
static func sanitize(value: Variant) -> PackedInt32Array:
	if not (value is Array or value is PackedInt32Array or value is PackedInt64Array):
		return PackedInt32Array(DEFAULT)
	var out := PackedInt32Array()
	out.resize(WS.HOTBAR_SIZE)
	out.fill(Blocks.AIR)
	out[TOTEM_SLOT] = Blocks.TOTEM
	var n := mini(value.size(), TOTEM_SLOT)
	for i in n:
		var v: Variant = value[i]
		if not (v is int or v is float):
			continue
		var id := int(v)
		if Blocks.is_placeable(id) and not out.has(id):
			out[i] = id
	return out


## Barre au format JSON (sauvegarde du joueur).
func to_array() -> Array:
	return Array(slots)
