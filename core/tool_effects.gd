class_name ToolEffects
extends RefCounted
## Outils facultatifs (jalon 10) : ce qu'un outil porté dans le sac prend en
## plus du bloc qu'on casse. Logique pure, partagée par le serveur, qui décide
## et applique (GameServer.handle_break), et par le client, qui ne fait que
## montrer l'outil dans la main (BlockInteraction).
##
## Un outil sert de lui-même, sans le choisir : le premier du sac dont la
## famille (Items, « tool ») est celle du bloc visé (réglage `family` de
## Blocks.DEFS). Il n'est jamais usé, et la main nue n'est jamais ralentie :
## un outil ne change pas la cadence, il prend un peu plus à chaque coup.
##
## Seuls des blocs d'origine (aucune entrée dans ChunkEdits) du même id sont
## pris en plus, à la suite l'un de l'autre : ce qu'un joueur a bâti n'est
## jamais emporté. Un bloc remis à l'identique là où la nature l'avait mis est
## de nouveau d'origine : sans gain, chacun rend le bloc qu'il était.


## Clé du premier outil de `inventory` (ordre du registre) qui sert sur le
## bloc `block_id`, "" sans outil de cette famille.
static func tool_for(inventory: Inventory, block_id: int) -> String:
	var family := Blocks.family_of(block_id)
	if family.is_empty():
		return ""
	for key in inventory.item_keys():
		if Items.tool_of(key, inventory.items_registry).get("family", "") == family:
			return key
	return ""


## Cases que l'outil `tool` (Items.tool_of) prend en plus de `pos`, de la plus
## proche à la plus lointaine, pour un œil en `eye` : au plus `extra`, sans
## regarder ce qui s'y trouve. Aucune pour {} ou un effet inconnu.
static func cells(tool: Dictionary, pos: Vector3i, eye: Vector3) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var step := Vector3i.ZERO
	match tool.get("effect", ""):
		WS.TOOL_EFFECT_COLUMN:
			step = Vector3i.UP
		WS.TOOL_EFFECT_BEHIND:
			step = behind_step(pos, eye)
	if step == Vector3i.ZERO:
		return out
	for i in int(tool.get("extra", 0)):
		out.append(pos + step * (i + 1))
	return out


## Pas vers la case « derrière » `pos` pour un œil en `eye` : l'axe principal du
## regard (œil → centre du bloc). Un bloc à côté du joueur et à hauteur de son
## corps (son centre entre les pieds et l'œil) se creuse toujours à plat : de
## tout près, l'œil plonge vers le bloc du bas d'un tunnel, et l'axe principal
## prendrait le sol à la place de ce qui est derrière.
static func behind_step(pos: Vector3i, eye: Vector3) -> Vector3i:
	var v := Vector3(pos) + Vector3.ONE * 0.5 - eye
	var beside := maxf(absf(v.x), absf(v.z)) > 0.5 # hors de sa colonne de blocs
	if beside and v.y <= 0.0 and v.y >= -WS.PLAYER_EYE_HEIGHT:
		v.y = 0.0
	return main_axis(v)


## Pas d'une case le long de l'axe où `v` va le plus loin, dans son sens (à
## égalité : x, puis z, puis y, pour creuser droit devant soi plutôt que vers
## le bas) ; nul pour un vecteur nul.
static func main_axis(v: Vector3) -> Vector3i:
	var a := v.abs()
	if a.is_zero_approx():
		return Vector3i.ZERO
	if a.x >= a.y and a.x >= a.z:
		return Vector3i(int(signf(v.x)), 0, 0)
	if a.z >= a.y:
		return Vector3i(0, 0, int(signf(v.z)))
	return Vector3i(0, int(signf(v.y)), 0)
