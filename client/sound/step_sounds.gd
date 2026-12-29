class_name StepSounds
extends Node
## Les pas, la nage et les chutes de chacun, déduits de ce que l'on voit bouger : aucun
## message. À bord d'un radeau, tout se compte dans son repère : il avance, pas nous.

const WADE_PITCH := 0.0
const JUMP_TOO_FAR := 2.5 # blocs en une image : un voyage, pas un pas
const OTHERS_DB := 0.0
const OWN_DB := -3.0 # ses propres pas, moins forts que ce qu'ils accompagnent


class Walker:
	var local := Vector3.ZERO
	var raft: Raft = null
	var known := false
	var walked := 0.0
	var ground := true
	var water := false
	var under := false
	var fall := 0.0


var field: SoundField
var world: World
var player: Player
var others: Dictionary = {}
var _me := Walker.new()
var _hoisting := false # déjà dit : il se hisse
var _them := {}


func _physics_process(delta: float) -> void:
	if player == null or not world.is_ready_for_play() or delta <= 0.0:
		return
	if (player.hoist != null) != _hoisting:
		_hoisting = not _hoisting
		if _hoisting:
			_say("water.hoist", player.global_position, true)
	if not player.waiting_for_terrain:
		var still: bool = player.flying or player.is_resting() or player.hoist != null or player.driving_raft != null
		_follow(_me, player.global_position, player._carrier, player.is_on_floor(), player.in_water, player.breath.under, still, delta, true)
	else:
		_me.known = false
	for id: int in others:
		var rp: RemotePlayer = others[id]
		if not is_instance_valid(rp) or rp.global_position.distance_to(player.global_position) > WS.SOUND_STEP_DISTANCE:
			_them.erase(id)
			continue
		if not _them.has(id):
			_them[id] = Walker.new()
		var head_under := rp.is_in_water() and rp.global_position.y + WS.PLAYER_HEIGHT * 0.9 < WS.SEA_LEVEL
		_follow(_them[id], rp.global_position, rp.get_carrier(), rp.is_grounded(), rp.is_in_water(), head_under, false, delta, false)
	for id: int in _them.keys():
		if not others.has(id):
			_them.erase(id)


func _follow(w: Walker, at: Vector3, raft: Raft, ground: bool, water: bool, under: bool, still: bool, delta: float, own: bool) -> void:
	var local := raft.global_transform.affine_inverse() * at if is_instance_valid(raft) else at
	var moved := local - w.local
	if not w.known or raft != w.raft or moved.length() > JUMP_TOO_FAR:
		w.known = true
		w.raft = raft
		w.local = local
		w.ground = ground
		w.water = water
		w.under = under
		w.fall = 0.0
		return
	w.local = local
	var fall := -moved.y / delta
	var speed := Vector2(moved.x, moved.z).length() / delta
	if under != w.under:
		_say("water.dive" if under else "water.surface", at, own)
	elif water and not w.water and w.fall > WS.SOUND_SPLASH_SPEED:
		_say("water.splash", at, own, clampf((w.fall - 10.0) * 0.4, -5.0, 3.0))
	if water and not ground:
		if not still:
			w.walked += moved.length()
		if w.walked > WS.SOUND_STROKE:
			w.walked = 0.0
			_say("water.stroke", at, own, -5.0 if under else 0.0)
	elif ground:
		var land := not w.ground and w.fall > WS.SOUND_LAND_SPEED and not still
		if not still:
			w.walked += Vector2(moved.x, moved.z).length()
		var stride := WS.SOUND_STEP_RUN if speed > (WS.PLAYER_WALK_SPEED + WS.PLAYER_SPRINT_SPEED) / 2.0 else WS.SOUND_STEP_WALK
		if land or w.walked >= stride:
			w.walked = 0.0
			var wet := water or at.y < WS.SEA_LEVEL - 0.1 and world.get_block(Vector3i(at.floor())) == Blocks.WATER
			_say("step." + ("water" if wet else material_under(world, at, raft)), at, own,
				clampf((w.fall - WS.SOUND_LAND_SPEED) * 0.6, 1.0, 7.0) if land else (1.5 if stride > WS.SOUND_STEP_WALK else 0.0))
	w.fall = fall if not ground else 0.0
	w.ground = ground
	w.water = water
	w.under = under


func _say(what: String, at: Vector3, own: bool, boost := 0.0) -> void:
	if own:
		field.play_flat(SoundCatalog.PREFIX + what, boost + OWN_DB)
	else:
		field.play(SoundCatalog.PREFIX + what, at, boost + OTHERS_DB)


## Matière de ce que les pieds touchent en `at` : le pont d'un radeau, ou le premier bloc
## plein dessous (le sol montré n'est pas tout à fait celui de la grille).
static func material_under(on: World, at: Vector3, raft: Raft = null) -> String:
	if is_instance_valid(raft):
		var cell := Vector3i((raft.cells_transform().affine_inverse() * (at + Vector3.DOWN * 0.2)).floor())
		for y in 3:
			var id := raft.structure.get_block(cell + Vector3i.DOWN * y)
			if Blocks.is_solid(id):
				return Blocks.sound_of(id)
		return "wood"
	var foot := Vector3i((at + Vector3.UP * 0.05).floor())
	for y in 3:
		var id := on.get_block(foot + Vector3i.DOWN * y)
		if Blocks.is_solid(id):
			return Blocks.sound_of(id)
	return Blocks.SOUND_NEUTRAL
