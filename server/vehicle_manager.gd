class_name VehicleManager
extends RefCounted
## Radeaux côté serveur : c'est ici qu'ils existent vraiment (position, cap,
## barreur). Les nœuds Raft chez les joueurs ne font qu'afficher l'état envoyé.
##
## Règles :
## - un radeau par joueur pour l'instant (pas encore de fabrication) : l'appeler
##   à nouveau le déplace ;
## - il ne se pose et n'avance que sur l'eau (sous tout son pont) ;
## - un seul barreur, qui doit être à côté pour prendre la barre.

class RaftData:
	var id := 0
	var owner_key := ""
	var owner_name := ""
	var position := Vector3.ZERO
	var yaw := 0.0
	var speed := 0.0
	var throttle := 0.0
	var turn := 0.0
	var driver_peer := 0
	var last_input_ms := 0
	## Numéro du placement : augmente à chaque appel du radeau. Les clients
	## ignorent un état plus ancien (les états partent en « unreliable » et
	## peuvent arriver après l'annonce d'un nouveau placement).
	var placement := 0
	## Depuis quand (ms) le barreur est trop loin, 0 s'il est à sa place.
	var driver_far_since_ms := 0
	## Champs de rafts.json que cette version ne connaît pas (version plus
	## récente du jeu) : réécrits tels quels.
	var extra := {}

	func state() -> Array:
		return [id, position, yaw, driver_peer, placement]


var world: World
var rafts := {} # id -> RaftData
var _next_id := 1
## Entrées de rafts.json que ce jeu ne sait pas lire (abîmées, version plus
## récente) : ni montrées ni perdues, réécrites telles quelles.
var _unread: Array = []

## Champs d'un radeau lus par cette version (les autres : RaftData.extra).
const KNOWN_KEYS: Array[String] = ["id", "owner_key", "owner_name", "position", "yaw"]


func _init(p_world: World) -> void:
	world = p_world


func get_raft(id: int) -> RaftData:
	return rafts.get(id)


func raft_of_owner(owner_key: String) -> RaftData:
	for id: int in rafts:
		if rafts[id].owner_key == owner_key:
			return rafts[id]
	return null


func raft_driven_by(peer_id: int) -> RaftData:
	for id: int in rafts:
		if rafts[id].driver_peer == peer_id:
			return rafts[id]
	return null


func states() -> Array:
	var out: Array = []
	for id: int in rafts:
		out.append(rafts[id].state())
	return out


## Vrai si un radeau placé là flotte : de l'eau sous chaque point du pont, et
## rien de solide au niveau du pont.
func can_float_at(pos: Vector3, yaw: float) -> bool:
	for p in Raft.footprint(pos, yaw):
		var x := floori(p.x)
		var z := floori(p.y)
		if not WorldShape.is_inside(x, z):
			return false
		if world.get_block(Vector3i(x, WS.SEA_LEVEL - 1, z)) != Blocks.WATER:
			return false
		if Blocks.is_solid(world.get_block(Vector3i(x, WS.SEA_LEVEL, z))):
			return false
	return true


## Cherche, en spirale autour de `center`, un point d'eau où un radeau tient
## cap au nord et peut avancer de `run` blocs. Renvoie null si rien trouvé.
## Sert aux tests et aux captures d'écran.
func find_open_water(center: Vector3, run: float) -> Variant:
	var step := 8
	for r in range(0, WS.WORLD_SIZE / 2, step):
		for i in range(-r, r + 1, step):
			for c: Vector2i in [Vector2i(i, -r), Vector2i(i, r), Vector2i(-r, i), Vector2i(r, i)]:
				var p := Vector3(floorf(center.x) + 0.5 + c.x, Raft.float_height(), floorf(center.z) + 0.5 + c.y)
				if can_float_at(p, 0.0) and can_float_at(p + Vector3(0, 0, -run), 0.0) \
						and can_float_at(p + Vector3(0, 0, -run / 2.0), 0.0):
					return p
	return null


func _too_close_to_another(pos: Vector3, except_id: int) -> bool:
	for id: int in rafts:
		if id != except_id and Vector2(pos.x, pos.z).distance_to(
				Vector2(rafts[id].position.x, rafts[id].position.z)) < WS.RAFT_MIN_SPACING:
			return true
	return false


## Le joueur appelle son radeau sur l'eau en `point` (cap `yaw`). Renvoie ""
## et le radeau, ou la raison du refus.
func summon(player: ServerPlayer, point: Vector3, yaw: float) -> Array:
	if not point.is_finite() or not is_finite(yaw):
		return ["position invalide", null]
	var pos := Vector3(point.x, Raft.float_height(), point.z)
	if player.eye_position().distance_to(Vector3(point.x, WS.SEA_LEVEL, point.z)) > WS.RAFT_SUMMON_REACH:
		return ["trop loin", null]
	var raft := raft_of_owner(player.key)
	if not can_float_at(pos, yaw):
		return ["pas assez d'eau ici pour le radeau", null]
	if _too_close_to_another(pos, raft.id if raft != null else 0):
		return ["trop près d'un autre radeau", null]
	if raft == null:
		raft = RaftData.new()
		raft.id = _next_id
		_next_id += 1
		raft.owner_key = player.key
		raft.owner_name = player.nickname
		rafts[raft.id] = raft
	raft.position = pos
	raft.yaw = wrapf(yaw, -PI, PI)
	raft.speed = 0.0
	raft.placement += 1
	return ["", raft]


## Vrai si `pos` est à moins de `distance` du radeau (à l'horizontale comme
## en hauteur).
static func is_near(raft: RaftData, pos: Vector3, distance: float) -> bool:
	return Vector2(pos.x, pos.z).distance_to(Vector2(raft.position.x, raft.position.z)) <= distance \
		and absf(pos.y - raft.position.y) <= distance


## Le joueur prend la barre du radeau `raft_id`. Le propriétaire peut reprendre
## la barre de son radeau à quelqu'un d'autre (l'appelant prévient l'ancien
## barreur : lire driver_peer avant l'appel).
func start_driving(player: ServerPlayer, raft_id: int) -> String:
	var raft := get_raft(raft_id)
	if raft == null:
		return "radeau inconnu"
	if raft.driver_peer != 0 and raft.driver_peer != player.peer_id and raft.owner_key != player.key:
		return "quelqu'un est déjà à la barre"
	if not is_near(raft, player.position, WS.RAFT_BOARD_DISTANCE):
		return "trop loin du radeau"
	stop_driving(player.peer_id)
	raft.driver_peer = player.peer_id
	raft.driver_far_since_ms = 0
	raft.throttle = 0.0
	raft.turn = 0.0
	raft.last_input_ms = Time.get_ticks_msec()
	return ""


## Lâche la barre. Renvoie l'id du radeau lâché, ou 0.
func stop_driving(peer_id: int) -> int:
	var raft := raft_driven_by(peer_id)
	if raft == null:
		return 0
	raft.driver_peer = 0
	raft.driver_far_since_ms = 0
	raft.throttle = 0.0
	raft.turn = 0.0
	return raft.id


## Consignes du barreur : avancer/reculer et tourner, entre -1 et 1.
func set_input(peer_id: int, throttle: float, turn: float, now_ms: int) -> void:
	var raft := raft_driven_by(peer_id)
	if raft == null or not is_finite(throttle) or not is_finite(turn):
		return
	raft.throttle = clampf(throttle, -1.0, 1.0)
	raft.turn = clampf(turn, -1.0, 1.0)
	raft.last_input_ms = now_ms


## Vrai si le bloc `cell` du terrain recouperait un radeau (sous la ligne de
## flottaison ou à hauteur du pont) : y poser un bloc bloquerait le radeau.
func occupies_block(cell: Vector3i) -> bool:
	if cell.y != WS.SEA_LEVEL - 1 and cell.y != WS.SEA_LEVEL:
		return false
	for id: int in rafts:
		var r: RaftData = rafts[id]
		if Vector2(cell.x + 0.5, cell.z + 0.5).distance_to(Vector2(r.position.x, r.position.z)) > WS.RAFT_MIN_SPACING:
			continue
		for p in Raft.footprint(r.position, r.yaw):
			if floori(p.x) == cell.x and floori(p.y) == cell.z:
				return true
	return false


## Vrai si un radeau a une partie au-dessus d'une colonne du rectangle
## `rect` (x, z), quelle que soit la hauteur : un radeau échoué sur une plage
## n'est jamais pris dans une pierre de chemin posée par le serveur.
func covers_columns(rect: Rect2i) -> bool:
	for id: int in rafts:
		var r: RaftData = rafts[id]
		for p in Raft.footprint(r.position, r.yaw):
			if rect.has_point(Vector2i(floori(p.x), floori(p.y))):
				return true
	return false


## Vrai si le radeau `id` passant de `from` à `to` se rapprocherait d'un autre
## radeau déjà à moins de RAFT_MIN_SPACING (s'éloigner reste possible).
func _move_blocked(id: int, from: Vector3, to: Vector3) -> bool:
	for other_id: int in rafts:
		if other_id == id:
			continue
		var o := Vector2(rafts[other_id].position.x, rafts[other_id].position.z)
		var new_d := Vector2(to.x, to.z).distance_to(o)
		if new_d < WS.RAFT_MIN_SPACING and new_d < Vector2(from.x, from.z).distance_to(o):
			return true
	return false


## Avance la simulation. Renvoie vrai si un radeau a bougé.
func step(delta: float, now_ms: int) -> bool:
	var moved := false
	for id: int in rafts:
		var r: RaftData = rafts[id]
		if r.driver_peer == 0 or now_ms - r.last_input_ms > int(WS.RAFT_INPUT_TIMEOUT * 1000.0):
			r.throttle = 0.0
			r.turn = 0.0
		r.speed = move_toward(r.speed, r.throttle * WS.RAFT_SPEED, WS.RAFT_ACCELERATION * delta)
		if r.turn != 0.0:
			var new_yaw := wrapf(r.yaw + r.turn * WS.RAFT_TURN_SPEED * delta, -PI, PI)
			if can_float_at(r.position, new_yaw):
				r.yaw = new_yaw
				moved = true
		if absf(r.speed) > 0.001:
			var new_pos := r.position + Raft.forward_of(r.yaw) * r.speed * delta
			# Deux radeaux ne se chevauchent pas.
			if not _move_blocked(id, r.position, new_pos) and can_float_at(new_pos, r.yaw):
				r.position = new_pos
				moved = true
			else:
				r.speed = 0.0 # échoué contre la rive ou un autre radeau : on s'arrête
	return moved


## Pour la sauvegarde (rafts.json) : les radeaux, avec leurs champs inconnus,
## puis les entrées que ce jeu ne sait pas lire.
func to_save() -> Array:
	var out: Array = []
	for id: int in rafts:
		var r: RaftData = rafts[id]
		var d := r.extra.duplicate(true)
		d.merge({"id": r.id, "owner_key": r.owner_key, "owner_name": r.owner_name,
			"position": [r.position.x, r.position.y, r.position.z], "yaw": r.yaw}, true)
		out.append(d)
	out.append_array(_unread.duplicate(true))
	return out


func load_save(data: Array) -> void:
	rafts.clear()
	_unread.clear()
	for entry: Variant in data:
		var r := _read_raft(entry)
		if r == null or rafts.has(r.id):
			_unread.append(SaveData.as_read(entry))
			if entry is Dictionary: # son numéro ne sert à aucun autre radeau
				_next_id = maxi(_next_id, SaveData.int_of(entry.get("id")) + 1)
			continue
		rafts[r.id] = r
		_next_id = maxi(_next_id, r.id + 1)
	if not _unread.is_empty():
		push_warning("%s : %d entrée(s) que cette version ne sait pas lire, gardée(s) telle(s) quelle(s)."
			% [WorldSave.RAFTS_FILE, _unread.size()])


## Radeau décrit par une entrée de rafts.json, ou null si elle ne se lit pas.
func _read_raft(entry: Variant) -> RaftData:
	if not entry is Dictionary or not SaveData.is_numbers(entry.get("position"), 3):
		return null
	var p: Array = entry["position"]
	var r := RaftData.new()
	r.id = SaveData.int_of(entry.get("id"))
	r.owner_key = str(entry.get("owner_key", ""))
	r.owner_name = str(entry.get("owner_name", ""))
	r.position = Vector3(float(p[0]), Raft.float_height(), float(p[2]))
	r.yaw = float(entry["yaw"]) if SaveData.is_number(entry.get("yaw")) else 0.0
	r.extra = SaveData.unknown_fields(entry, KNOWN_KEYS)
	return null if r.id <= 0 or r.owner_key.is_empty() else r
