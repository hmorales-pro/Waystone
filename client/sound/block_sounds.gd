class_name BlockSounds
extends Node
## Prendre, poser, couper un arbre : déduit des blocs qui changent, chez soi comme chez
## les autres. Les changements d'une même image se lisent ensemble : une couronne qui
## s'en va, un pays qui se bâtit ne font pas cent bruits.

const MOST_AT_ONCE := 3
## Un refus du serveur remet le bloc d'avant dans ce délai : il ne s'entend pas.
const TAKEN_BACK_MS := 1500
const TRUNK_EAR := 1.3 # hauteur où un coup sur un tronc s'entend

var field: SoundField
var world: World
var _changes: Array = [] # [pos, avant, après] de cette image
var _guessed := {} # pos -> [ce qu'il y avait, ms]
var _falls: Array = [] # [quand (ms), où]


func watch(p_world: World, interaction: BlockInteraction) -> void:
	world = p_world
	world.block_replaced.connect(_on_replaced)
	interaction.predicted.connect(_on_predicted)


func _on_replaced(pos: Vector3i, before: int, after: int) -> void:
	var g: Array = _guessed.get(pos, [])
	if not g.is_empty():
		_guessed.erase(pos)
		if g[0] == after and Time.get_ticks_msec() - g[1] < TAKEN_BACK_MS:
			return
	_changes.append([pos, before, after])


func _on_predicted(pos: Vector3i) -> void:
	for c: Array in _changes:
		if c[0] == pos:
			_guessed[pos] = [c[1], Time.get_ticks_msec()]


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	for f: Array in _falls.duplicate():
		if now >= f[0]:
			_falls.erase(f)
			field.play(SoundCatalog.PREFIX + "tree.land", f[1])
	if not _changes.is_empty():
		if _changes.size() <= MOST_AT_ONCE * 4 or _changes.any(func(c: Array) -> bool: return c[1] == Blocks.LOG):
			_say_changes()
		_changes.clear()


func _say_changes() -> void:
	var trunk: Variant = null
	var rest: Array = []
	for c: Array in _changes:
		if c[1] == Blocks.LOG and c[2] != Blocks.LOG:
			var t := Felling.tree_at(world.shape, c[0])
			if t.w != 0 and t.x == c[0].x and t.y == c[0].z:
				trunk = Vector3(t.x + 0.5, minf(c[0].y + 0.5, t.z + TRUNK_EAR), t.y + 0.5)
				continue
		rest.append(c)
	if trunk != null: # sa couronne, si elle part avec lui, a son propre bruit
		field.play(SoundCatalog.PREFIX + "tree.chop", trunk)
		return
	for c: Array in rest.slice(0, MOST_AT_ONCE):
		say(c[0] as Vector3 + Vector3.ONE * 0.5 if c[0] is Vector3 else Vector3(c[0]) + Vector3.ONE * 0.5, c[1], c[2])


## Un bloc a changé en `at` (à bord d'un radeau aussi).
func say(at: Vector3, before: int, after: int) -> void:
	if Blocks.is_solid(before) and Blocks.is_solid(after):
		return # un bloc qui change d'état (une pierre qui se rallume) a son propre bruit
	if Blocks.is_solid(after):
		field.play(SoundCatalog.PREFIX + "place." + Blocks.sound_of(after), at)
	elif Blocks.is_solid(before):
		field.play(SoundCatalog.PREFIX + "break." + Blocks.sound_of(before), at)


## Un arbre bascule au pied `foot`, vers `dir` ; il se couche un peu plus tard, plus loin.
func tree_falls(foot: Vector3, dir: Vector2, height: float) -> void:
	field.play(SoundCatalog.PREFIX + "tree.fall", foot + Vector3.UP * TRUNK_EAR)
	_falls.append([Time.get_ticks_msec() + roundi(WS.SOUND_TREE_LANDS * 1000.0), foot + Vector3(dir.x, 0.0, dir.y) * height * 0.7])
