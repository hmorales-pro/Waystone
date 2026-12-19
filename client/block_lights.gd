class_name BlockLights
extends Node3D
## Lumières des blocs posés (lanterne, feu de camp, totem), côté client.
##
## Voxel Tools ne propage pas la lumière pour le mesher blocky : chaque source
## proche du joueur reçoit une OmniLight3D (sans ombres), prise dans une
## réserve fixe de WS.MAX_BLOCK_LIGHTS lumières attribuées aux sources les
## plus proches. Les sources sont toujours posées par des joueurs : on les
## cherche dans l'index des sources des modifications du monde
## (ChunkEdits.find_lights_near), jamais dans le relief généré. Elles
## s'éteignent le jour. La mousse luisante n'a que son matériau émissif, pas
## de lumière.

@export var world: World
@export var sky: SkyController
## Joueur local (posé par la partie à son apparition).
var player: Node3D

var _lights: Array[OmniLight3D] = []
## Énergie de chaque lumière en pleine nuit (selon son bloc).
var _base_energy: PackedFloat32Array = []
## Sources éclairées, dans l'ordre des lumières (les plus proches d'abord).
var _sources: Array[Vector3i] = []
## Toutes les sources trouvées au dernier relevé (pos -> true) : en casser
## une demande un nouveau relevé.
var _known := {}
var _light_ids: Array[int] = Blocks.light_sources()
var _scan_pos := Vector3.INF
var _timer := 0.0
var _dirty := true


func _ready() -> void:
	for i in WS.MAX_BLOCK_LIGHTS:
		var light := OmniLight3D.new()
		light.name = "Lumiere%d" % i
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		_lights.append(light)
	_base_energy.resize(WS.MAX_BLOCK_LIGHTS)
	if world != null:
		world.block_changed.connect(_on_block_changed)


## Une source posée ou cassée : nouveau relevé à la prochaine image.
func _on_block_changed(pos: Vector3i, block_id: int) -> void:
	if _light_ids.has(block_id) or _known.has(pos):
		_dirty = true


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or world == null or not world.is_ready_for_play():
		_hide_all()
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = WS.LIGHT_UPDATE_INTERVAL
		if player.global_position.distance_to(_scan_pos) > WS.LIGHT_REFRESH_DISTANCE:
			_dirty = true
	if _dirty:
		refresh()
	_update_energy()


## Cherche les sources autour du joueur et attribue les lumières aux plus proches.
func refresh() -> void:
	_dirty = false
	if player == null or world == null or not world.is_ready_for_play():
		return
	_scan_pos = player.global_position
	var found := world.edits.find_lights_near(Vector3i(_scan_pos.floor()), WS.BLOCK_LIGHT_VIEW)
	var from := _scan_pos
	found.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		return (Vector3(a) - from).length_squared() < (Vector3(b) - from).length_squared())
	_known.clear()
	for pos in found:
		_known[pos] = true
	_sources = found.slice(0, WS.MAX_BLOCK_LIGHTS)
	for i in _lights.size():
		var light := _lights[i]
		if i >= _sources.size():
			light.visible = false
			continue
		var def := Blocks.light_of(world.edits.get_block(_sources[i]))
		light.position = Vector3(_sources[i]) + Vector3(0.5, 0.5, 0.5)
		light.light_color = def["color"]
		light.omni_range = def["range"]
		_base_energy[i] = def["energy"]
	_update_energy()


## Énergie selon l'heure : pleine la nuit, nulle (et lumières cachées) le jour.
func _update_energy() -> void:
	var daylight := sky.daylight if sky != null else 0.0
	var factor := lerpf(1.0, WS.DAY_LIGHT_FACTOR, daylight)
	var shown := daylight <= WS.LIGHT_HIDE_DAYLIGHT
	for i in _lights.size():
		var on := shown and i < _sources.size()
		_lights[i].visible = on
		if on:
			_lights[i].light_energy = _base_energy[i] * factor


func _hide_all() -> void:
	for light in _lights:
		light.visible = false


## Sources éclairées (au plus WS.MAX_BLOCK_LIGHTS), les plus proches d'abord.
func get_sources() -> Array[Vector3i]:
	return _sources.duplicate()


## Nombre de lumières allumées et visibles en ce moment.
func get_visible_count() -> int:
	var n := 0
	for light in _lights:
		if light.visible:
			n += 1
	return n


func get_light_count() -> int:
	return _lights.size()
