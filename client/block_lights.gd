class_name BlockLights
extends Node3D
## Lumières des blocs posés (lanterne, feu de camp, totem, pierre de passage), côté client.
##
## Voxel Tools ne propage pas la lumière pour le mesher blocky : chaque source
## proche du joueur reçoit une OmniLight3D (sans ombres), prise dans une
## réserve fixe de WS.MAX_BLOCK_LIGHTS lumières attribuées aux sources les
## plus proches. Les sources sont toujours posées par des joueurs : on les
## cherche dans l'index des sources des modifications du monde
## (ChunkEdits.find_lights_near), jamais dans le relief généré, et sur les
## radeaux (RaftShape.lights), qu'elles suivent. Elles s'éteignent le jour. La
## mousse luisante n'a que son matériau émissif, pas de lumière. En style mid-poly,
## les blocs qui brillent et éclairent (lanterne, feu de camp, pierre rallumée) ont en
## plus un halo la nuit.

## Une source éclairée : son bloc, sa case, et le radeau qui la porte (null : à
## terre).
class Source:
	var id: int
	var cell: Vector3i
	var raft: Raft
	## Passeur qui la porte à la ceinture (null : un bloc), et sa part de cette lumière.
	var carrier: Passeur
	var part := 1.0

	func _init(p_id: int, p_cell: Vector3i, p_raft: Raft = null) -> void:
		id = p_id
		cell = p_cell
		raft = p_raft

	## Où est, dans le monde, ce qui est à `offset` du coin de sa case.
	func place(offset: Vector3) -> Vector3:
		if carrier != null:
			return carrier.lamp_place() if is_instance_valid(carrier) else Vector3(cell)
		return Vector3(cell) + offset if raft == null else raft.global_transform * (Vector3(cell) + offset + raft.cell_offset())

	## Où est sa lumière : celle d'une vasque est au-dessus de son eau, pas dans la pierre.
	func lamp() -> Vector3:
		return place(Blocks.light_place(id))

@export var world: World
@export var sky: SkyController
## Joueur local (posé par la partie à son apparition).
var player: Node3D
## Rayons et allumages des pierres de chemin (posés par la partie) : la
## lumière d'une pierre qui s'allume monte avec sa spirale.
var beams: WaystoneBeams

## Ceux qui portent une lanterne (posé par la partie) : () -> Array[Passeur], soi en tête.
var carriers := Callable()

var _lights: Array[OmniLight3D] = []
## Halo de chaque lumière (style mid-poly), et s'il est allumé avec elle
## (blocs qui brillent : pas le totem).
var _halos: Array[MeshInstance3D] = []
var _halo_on: Array[bool] = []
## Énergie de chaque lumière en pleine nuit (selon son bloc).
var _base_energy: PackedFloat32Array = []
## Sources éclairées, dans l'ordre des lumières (les plus proches d'abord).
var _sources: Array[Source] = []
## Toutes les sources trouvées au dernier relevé (pos -> true) : en casser
## une demande un nouveau relevé.
var _known := {}
var _light_ids: Array[int] = Blocks.light_sources()
var _scan_pos := Vector3.INF
var _scan_rafts := {} # id de radeau -> où il était au dernier relevé (Transform3D)
var _scan_carriers := {} # Passeur -> où il était au dernier relevé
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
		if VisualSettings.midpoly() and VisualSettings.get_value("halo"):
			var halo := MidPolyStyle.make_halo()
			light.add_child(halo)
			_halos.append(halo)
			_halo_on.append(false)
	_base_energy.resize(WS.MAX_BLOCK_LIGHTS)
	if world != null:
		world.block_changed.connect(_on_block_changed)


## Un radeau, ou ce qu'il porte, a changé : nouveau relevé à la prochaine image.
func rafts_changed() -> void:
	_dirty = true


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
		if player.global_position.distance_to(_scan_pos) > WS.LIGHT_REFRESH_DISTANCE or _has_lit_raft_moved() or _is_dark() and _have_carriers_moved():
			_dirty = true
	if _dirty:
		refresh()
	if _is_dark():
		_follow_rafts()
	_update_energy()


## Une lampe suit le radeau qui la porte ; rien n'est redit d'un radeau immobile.
func _follow_rafts() -> void:
	for i in _sources.size():
		var s := _sources[i]
		if is_instance_valid(s.raft) or is_instance_valid(s.carrier):
			var at := _sources[i].lamp()
			if not _lights[i].position.is_equal_approx(at):
				_lights[i].position = at


## Lanternes portées à montrer : la sienne, puis celles des plus proches, autant que le
## permet le réglage de qualité. Elles ne comptent pour aucune règle.
func _lit_carriers() -> Array[Passeur]:
	var out: Array[Passeur] = []
	if not carriers.is_valid():
		return out
	for p: Passeur in carriers.call():
		if p.global_position.distance_to(player.global_position) <= WS.BLOCK_LIGHT_VIEW and Equipment.light(p.worn) > 0.0:
			out.append(p)
	var from := player.global_position
	var mine := 1 if not out.is_empty() and player.is_ancestor_of(out[0]) else 0
	var others := out.slice(mine)
	others.sort_custom(func(a: Passeur, b: Passeur) -> bool:
		return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	return out.slice(0, mine) + others.slice(0, VisualSettings.get_value("carried_lights"))


func _have_carriers_moved() -> bool:
	var lit := _lit_carriers()
	if lit.size() != _scan_carriers.size():
		return true
	for p in lit:
		if not _scan_carriers.has(p) or p.global_position.distance_to(_scan_carriers[p]) > WS.LIGHT_REFRESH_DISTANCE:
			return true
	return false


## Radeaux éclairés à portée de vue.
func _lit_rafts() -> Array[Raft]:
	var out: Array[Raft] = []
	var rafts: Variant = player.get("rafts")
	if rafts is Dictionary:
		for raft: Raft in rafts.values():
			if is_instance_valid(raft) and not raft.shape.lights.is_empty() \
					and raft.global_position.distance_to(player.global_position) <= WS.BLOCK_LIGHT_VIEW:
				out.append(raft)
	return out


## Vrai si, à l'heure où les lumières se voient, un radeau éclairé est arrivé, parti ou
## a bougé (une de ses lampes, de plus de WS.LIGHT_REFRESH_DISTANCE) depuis le relevé.
func _has_lit_raft_moved() -> bool:
	if not _is_dark():
		return false
	var lit := _lit_rafts()
	if lit.size() != _scan_rafts.size():
		return true
	for raft in lit:
		if not _scan_rafts.has(raft.raft_id):
			return true
		var was: Transform3D = _scan_rafts[raft.raft_id]
		var turned := absf(angle_difference(was.basis.get_euler().y, raft.global_rotation.y)) * raft.shape.radius
		if was.origin.distance_to(raft.global_position) + turned > WS.LIGHT_REFRESH_DISTANCE:
			return true
	return false


## Vrai si les lumières se voient à cette heure.
func _is_dark() -> bool:
	return sky == null or sky.daylight <= WS.LIGHT_HIDE_DAYLIGHT


## Cherche les sources autour du joueur et attribue les lumières aux plus proches.
func refresh() -> void:
	_dirty = false
	if player == null or world == null or not world.is_ready_for_play():
		return
	_scan_pos = player.global_position
	var found := world.edits.find_lights_near(Vector3i(_scan_pos.floor()), WS.BLOCK_LIGHT_VIEW)
	var from := _scan_pos
	var all: Array[Source] = []
	_known.clear()
	for pos in found:
		_known[pos] = true
		all.append(Source.new(world.edits.get_block(pos), pos))
	_scan_rafts.clear()
	for raft in _lit_rafts():
		_scan_rafts[raft.raft_id] = raft.global_transform
		for cell in raft.shape.lights:
			all.append(Source.new(raft.shape.cells[cell], cell, raft))
	_scan_carriers.clear()
	for p in _lit_carriers():
		_scan_carriers[p] = p.global_position
		var s := Source.new(Blocks.LANTERN, Vector3i(p.global_position.floor()))
		s.carrier = p
		s.part = Equipment.light(p.worn)
		all.append(s)
	all.sort_custom(func(a: Source, b: Source) -> bool:
		return (a.place(Vector3.ZERO) - from).length_squared() < (b.place(Vector3.ZERO) - from).length_squared())
	_sources = all.slice(0, WS.MAX_BLOCK_LIGHTS)
	for i in _lights.size():
		var light := _lights[i]
		if i >= _sources.size():
			light.visible = false
			continue
		var id := _sources[i].id
		var def := Blocks.light_of(id)
		if i < _halo_on.size():
			_halo_on[i] = Blocks.is_emissive(id) and _sources[i].carrier == null # sur soi, il voilerait tout
			MidPolyStyle.fit_halo(_halos[i], id)
		light.position = _sources[i].lamp()
		light.light_color = def["color"]
		light.omni_range = def["range"] * _sources[i].part
		_base_energy[i] = def["energy"] * _sources[i].part
	_update_energy()


## Énergie selon l'heure : pleine la nuit, nulle (et lumières cachées) le jour.
func _update_energy() -> void:
	var daylight := sky.daylight if sky != null else 0.0
	var factor := lerpf(1.0, WS.DAY_LIGHT_FACTOR, daylight)
	var shown := _is_dark()
	for i in _lights.size():
		var on := shown and i < _sources.size()
		var part := beams.glow_part(_sources[i].cell) if on and beams != null and _sources[i].raft == null and _sources[i].carrier == null else 1.0
		_lights[i].visible = on and part > 0.0
		if on:
			_lights[i].light_energy = _base_energy[i] * factor * part
		if i < _halos.size():
			MidPolyStyle.set_halo(_halos[i], _lights[i].light_color,
				WS.HALO_STRENGTH * factor * part if on and _halo_on[i] else 0.0)


func _hide_all() -> void:
	for light in _lights:
		light.visible = false


## Sources éclairées (au plus WS.MAX_BLOCK_LIGHTS), les plus proches d'abord ; la
## lumière n° i est à la source n° i.
func lit_sources() -> Array[Source]:
	return _sources


## Celles qui sont à terre : leurs cases dans le monde.
func get_sources() -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for s in _sources:
		if s.raft == null and s.carrier == null:
			out.append(s.cell)
	return out


## Nombre de halos allumés en ce moment (style mid-poly).
func get_halo_count() -> int:
	var n := 0
	for halo in _halos:
		if halo.visible:
			n += 1
	return n


## Nombre de lumières allumées et visibles en ce moment.
func get_visible_count() -> int:
	var n := 0
	for light in _lights:
		if light.visible:
			n += 1
	return n


func get_light_count() -> int:
	return _lights.size()
