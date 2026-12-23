class_name BlockInteraction
extends Node3D
## Visée et actions sur les blocs (clic gauche = casser, clic droit = poser,
## 1 à 9 ou molette = choisir la case de la barre, la 9 étant le totem).
## Attaché à la caméra de tête (l'œil) ; en troisième personne, le réticule
## vise le long du rayon de la caméra courante, la portée comptée depuis
## l'œil (aim_ray). Rien n'est visé en mode photo. Porte aussi la barre de
## blocs (Hotbar), que le joueur arrange depuis le sac et que le serveur
## sauvegarde.
##
## Le client ne modifie jamais le monde de lui-même : il demande au serveur
## (RPC). Un client distant applique quand même le changement tout de suite
## (prédiction) pour que ce soit fluide ; le serveur le corrige s'il refuse.
##
## Bêtes (jalon 10) : la plus proche gagne entre le bloc et la bête sous le
## réticule. Clic gauche la frappe (un clic, un coup), E en approche la main
## (Player.interact) ; rien n'est prédit, le serveur décide.

signal selection_changed(slot: int)
## La barre a changé (bloc ajouté, case réglée depuis le sac, barre reçue).
signal hotbar_changed
## Une action vient d'être demandée au serveur : geste du Passeur (WS.GESTURES),
## joué tout de suite par son ombre (les autres le voient si le serveur accepte).
signal action_sent(gesture: int)

var player: Player
## Barre de blocs (WS.HOTBAR_SIZE cases) et case choisie.
var hotbar := Hotbar.new()
var selected_slot := 0
## Bloc visé (position) et case libre devant lui, ou null.
var target: Variant = null
var target_place: Variant = null
## Bêtes affichées, et celle qu'on vise (beast) : jamais avec un bloc.
var animal_field: AnimalField

## Action gardée (bouton maintenu) : seule celle dont l'appui est arrivé ici
## (_unhandled_input) se répète. Un clic pris par la roue des émotes ne
## casse ni ne pose rien, même gardé après sa fermeture.
const HELD_NONE := ""
const HELD_BREAK := "break"
const HELD_PLACE := "place"

var _highlight: MeshInstance3D
var _repeat_timer := 0.0
var _held_action := HELD_NONE
var _inventory: Inventory
## Changement de la barre pas encore envoyé au serveur, et délai avant l'envoi.
var _hotbar_dirty := false
## Dernier bloc incassable dont on a demandé au serveur l'explication du
## refus pendant ce clic (remis à zéro à chaque nouvel appui).
var _explained_block: Variant = null
var _hotbar_sync_timer := 0.0
## Bloc tenu (case choisie) déjà envoyé au serveur (-1 : rien encore), délai
## avant le prochain envoi permis.
var _held_sent := -1
var _held_timer := 0.0
## Outil du sac qui sert dans le geste qu'on vient d'envoyer ("" : la main) :
## seulement pour le montrer (FirstPersonArms), le serveur décide de son effet.
var gesture_tool := ""
var _target_beast: AnimalView
## Attente (s) avant de pouvoir frapper, ou approcher la main, de nouveau.
var _hit_wait := 0.0
var _tend_wait := 0.0


func _ready() -> void:
	_highlight = MeshInstance3D.new()
	_highlight.mesh = _make_box_lines()
	_highlight.set_meta("mat", _highlight.mesh.surface_get_material(0))
	_highlight.top_level = true
	_highlight.visible = false
	add_child(_highlight)


## Barre reçue du serveur à l'arrivée (world_info["hotbar"]), complétée par
## les blocs possédés ; puis complétée à chaque changement de l'inventaire.
func setup_hotbar(slots: Variant, inventory: Inventory) -> void:
	hotbar.slots = Hotbar.sanitize(slots)
	_inventory = inventory
	if not _inventory.changed.is_connected(_on_inventory_changed):
		_inventory.changed.connect(_on_inventory_changed)
	if hotbar.auto_fill(_inventory):
		_mark_hotbar_dirty()
	hotbar_changed.emit()


func get_selected_block() -> int:
	return hotbar.slots[selected_slot]


func select_slot(slot: int) -> void:
	selected_slot = posmod(slot, WS.HOTBAR_SIZE)
	selection_changed.emit(selected_slot)


## Met le bloc `id` (ou AIR pour vider) dans la case choisie (depuis le sac).
## Renvoie false si rien n'a changé (case du totem, bloc non posable…).
func assign_to_selected(id: int) -> bool:
	if not hotbar.assign(selected_slot, id):
		return false
	_mark_hotbar_dirty()
	hotbar_changed.emit()
	return true


## Envoie tout de suite au serveur un changement de la barre en attente
## (avant de quitter la partie).
func flush_hotbar_sync() -> void:
	if not _hotbar_dirty or player == null or player.server == null:
		return
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return # connexion perdue : plus rien à envoyer
	_hotbar_dirty = false
	player.server.request_set_hotbar.rpc_id(WS.SERVER_PEER_ID, hotbar.slots)


## Vrai si un changement de la barre attend d'être envoyé au serveur.
func is_hotbar_sync_pending() -> bool:
	return _hotbar_dirty


func _on_inventory_changed() -> void:
	if hotbar.auto_fill(_inventory):
		_mark_hotbar_dirty()
		hotbar_changed.emit()


func _mark_hotbar_dirty() -> void:
	if not _hotbar_dirty:
		_hotbar_dirty = true
		_hotbar_sync_timer = WS.HOTBAR_SYNC_DELAY


func _process(delta: float) -> void:
	if _hotbar_dirty:
		_hotbar_sync_timer -= delta
		if _hotbar_sync_timer <= 0.0:
			flush_hotbar_sync()
	_held_timer -= delta
	if _held_timer <= 0.0 and get_selected_block() != _held_sent:
		_send_held()


## Bloc vu dans la main de son Passeur : la case choisie si on en a (ou s'il
## est illimité), sinon rien ; même règle que le serveur (ServerPlayer.held_block).
func held_block() -> int:
	var id := get_selected_block()
	if id == Blocks.AIR or _inventory == null:
		return Blocks.AIR
	return id if Blocks.is_unlimited(id) or _inventory.has(id) else Blocks.AIR


## Envoie au serveur la case choisie (au plus une fois par WS.HELD_SYNC_DELAY) :
## les autres verront ce bloc en main, si on l'a.
func _send_held() -> void:
	if player == null or player.server == null or _inventory == null:
		return
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_held_sent = get_selected_block()
	_held_timer = WS.HELD_SYNC_DELAY
	player.server.request_hold.rpc_id(WS.SERVER_PEER_ID, _held_sent)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_released("break_block") and _held_action == HELD_BREAK \
			or event.is_action_released("place_block") and _held_action == HELD_PLACE:
		_held_action = HELD_NONE
	if player == null or not player.takes_game_input():
		return
	for i in WS.HOTBAR_SIZE:
		if event.is_action_pressed("slot_%d" % (i + 1)):
			select_slot(i)
	if event.is_action_pressed("hotbar_next"):
		select_slot(selected_slot + 1)
	elif event.is_action_pressed("hotbar_prev"):
		select_slot(selected_slot - 1)
	elif event.is_action_pressed("break_block") and beast() != null:
		hit_beast()
		# Un clic, un coup : le bouton gardé ne répète rien, pas même sur le
		# bloc derrière elle quand elle s'enfuit.
		_held_action = HELD_NONE
	elif event.is_action_pressed("break_block"):
		press_break()
		_held_action = HELD_BREAK
		_repeat_timer = WS.BLOCK_ACTION_REPEAT
	elif event.is_action_pressed("place_block"):
		press_place()
		_held_action = HELD_PLACE
		_repeat_timer = WS.BLOCK_ACTION_REPEAT


func _physics_process(delta: float) -> void:
	_hit_wait -= delta
	_tend_wait -= delta
	_update_target()
	if player == null or not player.takes_game_input():
		# Roue des émotes, panneau, mode photo : un bouton gardé ne fait rien,
		# ni pendant, ni après (il faut cliquer de nouveau).
		_held_action = HELD_NONE
		_repeat_timer = WS.BLOCK_ACTION_REPEAT
		return
	# Bouton maintenu (appui reçu ici) : on répète l'action à intervalle régulier.
	var holding_break := _held_action == HELD_BREAK and Input.is_action_pressed("break_block")
	var holding_place := _held_action == HELD_PLACE and Input.is_action_pressed("place_block")
	if not holding_break and not holding_place:
		_held_action = HELD_NONE
	else:
		_repeat_timer -= delta
		if _repeat_timer <= 0.0:
			_repeat_timer = WS.BLOCK_ACTION_REPEAT
			if holding_break:
				try_break()
			else:
				try_place()


func _update_target() -> void:
	target = null
	target_place = null
	var aimed_beast: AnimalView = null
	var world := _world()
	var cam := get_viewport().get_camera_3d()
	if world != null and cam != null and not player.waiting_for_terrain and not player.is_photo_mode():
		# Le réticule (centre de l'écran) vise le long du rayon de la caméra
		# courante ; la portée se mesure depuis l'œil (la caméra de tête), comme
		# sur le serveur. En première personne, la caméra est l'œil.
		var eye := player.camera.global_position
		var forward := -cam.global_transform.basis.z
		var ray := aim_ray(cam.global_position, forward, eye)
		var hit: VoxelRaycastResult = null
		var ground := {}
		if float(ray[1]) > 0.0:
			if world.relief != null:
				ground = world.relief.aim(ray[0], forward, ray[1])
				hit = world.get_voxel_tool().raycast(ray[0], forward, ray[1], 1)
			else:
				hit = world.get_voxel_tool().raycast(ray[0], forward, ray[1])
		if not ground.is_empty() and (hit == null or block_distance(ray[0], forward, hit.position) > ground["distance"]):
			hit = null
			if within_reach(eye, ground["position"]):
				target = ground["position"]
				target_place = ground["previous"]
		if hit != null and within_reach(eye, hit.position):
			target = hit.position
			target_place = hit.previous_position
		_shape_highlight(world, ground if hit == null else {})
		aimed_beast = _beast_along(ray, forward, hit)
		if aimed_beast != null:
			target = null
			target_place = null
	_aim_at(aimed_beast)
	_highlight.visible = target != null
	if target != null:
		_highlight.global_transform = Transform3D(Basis(), Vector3(target))


## ESSAI : le contour suit les coins déplacés du bloc naturel visé.
func _shape_highlight(world: World, ground: Dictionary) -> void:
	if world.relief == null:
		return
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, _highlight.get_meta("mat"))
	var c := []
	for k in 8:
		var o := Vector3i(k & 1, (k >> 1) & 1, k >> 2)
		if ground.is_empty() or target == null:
			c.append(Vector3(o) * 1.004 - Vector3.ONE * 0.002)
		else:
			var r: ReliefMesh = ground["relief"]
			var p := Vector3i(target) + o
			c.append(r.corner(p.x - r.x0, p.y, p.z - r.z0) + Vector3(r.x0, 0.0, r.z0) - Vector3(target)
				+ (Vector3(o) - Vector3.ONE * 0.5) * 0.03)
	for k in 8:
		for ax in 3:
			if (k >> ax) & 1 == 0:
				mesh.surface_add_vertex(c[k])
				mesh.surface_add_vertex(c[k | (1 << ax)])
	mesh.surface_end()
	_highlight.mesh = mesh


## Bête sur le rayon de visée `ray` (aim_ray), devant le bloc touché `hit`
## (null : aucun), ou null.
func _beast_along(ray: Array, forward: Vector3, hit: VoxelRaycastResult) -> AnimalView:
	if animal_field == null or float(ray[1]) <= 0.0:
		return null
	var found := animal_field.ray_hit(ray[0], forward, ray[1])
	if found.is_empty():
		return null
	if hit != null and block_distance(ray[0], forward, hit.position) < float(found["distance"]):
		return null # un bloc la cache
	return found["view"]


## Distance (blocs) le long du rayon jusqu'à la face touchée du bloc `pos`,
## INF s'il le manque.
static func block_distance(origin: Vector3, dir: Vector3, pos: Vector3i) -> float:
	return AnimalAim.ray_distance(origin, dir, Vector3(pos) + Vector3(0.5, 0.0, 0.5), 0.0, Vector3.ONE)


func _aim_at(v: AnimalView) -> void:
	var before := _target_beast if is_instance_valid(_target_beast) else null
	_target_beast = v
	if before == v:
		return
	if before != null:
		before.set_aimed(false)
	if v != null:
		v.set_aimed(true)


## Bête visée, ou null (aucune, ou elle vient de s'effacer).
func beast() -> AnimalView:
	return _target_beast if is_instance_valid(_target_beast) and _target_beast.can_be_aimed() else null


## Frappe la bête visée : le geste et la bouffée de poils tout de suite, sa
## réaction quand le serveur l'accepte. Faux s'il n'y en a pas, ou si le coup
## d'avant est trop récent (le serveur l'ignorerait).
func hit_beast() -> bool:
	var v := beast()
	if v == null or _hit_wait > 0.0:
		return false
	_hit_wait = WS.ANIMAL_HIT_INTERVAL
	player.server.request_hit_animal.rpc_id(WS.SERVER_PEER_ID, v.net_id, v.generation, player.global_position)
	animal_field.puff(v)
	_send_gesture(WS.GESTURE_DIG)
	return true


## Approche la main de la bête visée : le geste tout de suite, le reste (elle
## est contente, un présent, un refus) vient du serveur. Vrai si une bête
## était visée : E est à elle, même trop tôt.
func tend_beast() -> bool:
	var v := beast()
	if v == null:
		return false
	if _tend_wait <= 0.0:
		_tend_wait = WS.ANIMAL_TEND_INTERVAL
		player.server.request_tend_animal.rpc_id(WS.SERVER_PEER_ID, v.net_id, v.generation, player.global_position)
		_send_gesture(WS.GESTURE_TEND)
	return true


## Rayon de visée pour une caméra en `cam_pos` qui regarde vers `cam_dir`, la
## portée comptée depuis l'œil `eye` : [origine, longueur]. L'origine est le
## point du rayon de la caméra le plus proche de l'œil (rien entre la caméra
## et le joueur n'est visé) ; la longueur s'arrête où le rayon sort de la
## sphère de portée (WS.PLAYER_REACH autour de l'œil). En première personne
## (caméra à l'œil) : [l'œil, WS.PLAYER_REACH], comme avant.
static func aim_ray(cam_pos: Vector3, cam_dir: Vector3, eye: Vector3) -> Array:
	var dir := cam_dir.normalized()
	var along := maxf((eye - cam_pos).dot(dir), 0.0)
	var origin := cam_pos + dir * along
	var off := eye.distance_squared_to(origin)
	var reach := WS.PLAYER_REACH
	return [origin, sqrt(reach * reach - off) if off < reach * reach else 0.0]


## Vrai si le bloc `pos` est à portée de l'œil `eye` : son point le plus
## proche à au plus WS.PLAYER_REACH (même mesure que le serveur, _check_common).
static func within_reach(eye: Vector3, pos: Vector3i) -> bool:
	var nearest := eye.clamp(Vector3(pos), Vector3(pos) + Vector3.ONE)
	return eye.distance_to(nearest) <= WS.PLAYER_REACH


## Nouvel appui sur « casser » : l'explication d'un bloc incassable peut être
## redemandée (l'anti-répétition ne vaut que pendant un clic maintenu).
func press_break() -> bool:
	_explained_block = null
	return try_break()


## Demande au serveur de casser le bloc visé. Renvoie false si rien à casser.
func try_break() -> bool:
	if target == null:
		return false
	var pos: Vector3i = target
	if pos.y < WS.MIN_BREAKABLE_Y:
		return false
	var current := _world().get_block(pos)
	if Blocks.is_unbreakable(current) or player.waystones.guard_contains(pos):
		# Bloc incassable (bloc inconnu, pierre de chemin) ou zone protégée
		# d'une pierre : refusé par le serveur, qui explique pourquoi (une
		# fois par bloc, pas à chaque répétition du clic maintenu) : rien à
		# prédire.
		return _ask_explanation(pos, func() -> void:
			player.server.request_break.rpc_id(WS.SERVER_PEER_ID, pos, player.global_position))
	if not Blocks.is_unlimited(current) and not player.inventory.can_add(Blocks.drop_of(current)):
		return false # inventaire plein : le serveur refuserait
	var tool := ToolEffects.tool_for(player.inventory, current)
	_predict(pos, Blocks.AIR) # ce que l'outil prend en plus, le serveur le dira
	player.server.request_break.rpc_id(WS.SERVER_PEER_ID, pos, player.global_position)
	_send_gesture(WS.GESTURE_DIG, tool)
	return true


## Demande au serveur de poser le bloc choisi devant le bloc visé.
func try_place() -> bool:
	if target_place == null:
		return false
	var pos: Vector3i = target_place
	var block := get_selected_block()
	if block == Blocks.AIR:
		return false # case vide
	if not Blocks.is_unlimited(block) and not player.inventory.has(block):
		return false # bloc à 0 : la case le garde, grisé
	if player.body_aabb().intersects(AABB(Vector3(pos), Vector3.ONE)):
		return false # on ne s'emmure pas soi-même
	if player.waystones.guard_contains(pos):
		# Zone protégée d'une pierre de chemin : refusé et expliqué par le
		# serveur, rien à prédire ni à retirer de l'inventaire.
		return _ask_explanation(pos, func() -> void:
			player.server.request_place.rpc_id(WS.SERVER_PEER_ID, pos, block, player.global_position))
	_predict(pos, block)
	player.server.request_place.rpc_id(WS.SERVER_PEER_ID, pos, block, player.global_position)
	_send_gesture(WS.GESTURE_PLACE)
	return true


## Annonce le geste d'une action qui vient de partir, faite avec l'outil `tool`
## ("" : à la main ; jamais d'outil contre une bête).
func _send_gesture(gesture: int, tool: String = "") -> void:
	gesture_tool = tool
	action_sent.emit(gesture)


## Demande (`send`) qu'on sait refusée, pour son explication : une fois par
## case et par appui (pas à chaque répétition du clic maintenu), sans
## prédiction ni geste. Le joueur se lève (son émote prend fin), comme le
## serveur le fait aussi (GameServer._end_emote).
func _ask_explanation(pos: Vector3i, send: Callable) -> bool:
	if _explained_block == pos:
		return false
	_explained_block = pos
	if player.avatar != null:
		player.avatar.stop_emote()
	send.call()
	return true


## Nouvel appui sur « poser » : l'explication d'une case protégée peut être
## redemandée.
func press_place() -> bool:
	_explained_block = null
	return try_place()


## Prédiction locale. Sur le serveur (solo, hôte) on ne prédit pas : le
## serveur modifie lui-même ce monde, immédiatement.
func _predict(pos: Vector3i, block: int) -> void:
	if not multiplayer.is_server():
		_world().apply_block_change(pos, block)


func _world() -> World:
	if player == null or player.world == null or not player.world.is_ready_for_play():
		return null
	return player.world


## Arêtes d'un cube légèrement plus grand qu'un bloc.
static func _make_box_lines() -> ImmediateMesh:
	const M := 0.002
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0, 0, 0, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var a := Vector3(-M, -M, -M)
	var b := Vector3(1 + M, 1 + M, 1 + M)
	var c := [
		Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z),
		Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z),
	]
	var edges := [[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4], [0, 4], [1, 5], [2, 6], [3, 7]]
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for e in edges:
		mesh.surface_add_vertex(c[e[0]])
		mesh.surface_add_vertex(c[e[1]])
	mesh.surface_end()
	return mesh
