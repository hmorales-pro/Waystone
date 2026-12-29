class_name CameraRig
extends Node3D
## Caméras du joueur local (jalon 8). Client seul : aucune règle de jeu,
## aucun RPC, aucune sauvegarde de monde.
##
## - Première personne (par défaut) : la caméra de tête du joueur, l'« œil ».
## - Troisième personne (V ; automatique à la barre) : la caméra de ce nœud,
##   au-dessus de l'épaule, qui recule jusqu'au premier bloc (rayon voxel).
## - Mode photo (P) : la même caméra, libre autour du joueur, interface
##   masquée ; clic ou Entrée enregistrent l'image (WS.PHOTO_DIR).
##
## La caméra de tête reste toujours l'œil : la visée (BlockInteraction.aim_ray),
## la portée et l'appel du radeau partent de là, quelle que soit la vue.
##
## Longue-vue (BlockInteraction.looks_far) : tant que le bouton est gardé, on regarde
## par l'œil, de plus près ; la souris tourne d'autant moins. Rien n'en part au serveur.
##
## Le mode choisi avec V est gardé dans le profil local ([options] vue).
## Des « raisons » forcent la troisième personne (REASON_HELM à la barre,
## REASON_EMOTE pendant une émote) ; V reste permis (il bascule la vue tant
## qu'elles durent) et, quand la dernière cesse, on retrouve le mode choisi.

signal mode_changed(mode: Mode)
## Mode photo quitté : nombre de photos enregistrées pendant ce mode.
signal photo_mode_left(photos: int)
## N en mode photo : pseudos des autres joueurs affichés ou masqués.
signal names_shown_changed(shown: bool)
signal photo_taken

enum Mode { FIRST, THIRD, PHOTO }

## Raisons de forcer la troisième personne.
const REASON_HELM := "helm"
const REASON_EMOTE := "emote"
## Valeurs de [options] vue dans le profil.
const VIEW_FIRST := "premiere"
const VIEW_THIRD := "troisieme"
## Marge (radians) avant la verticale de la caméra du mode photo, la même que
## celle du regard du joueur (player.gd).
const PHOTO_PITCH_MARGIN := 0.01

var player: Player
## Caméra de la troisième personne et du mode photo.
var camera: Camera3D
var mode: Mode = Mode.FIRST
## Vue choisie avec V (FIRST ou THIRD).
var preferred: Mode = Mode.FIRST
## Bras en vue subjective affichés (réglage du menu pause, [options] bras).
var arms_shown := true
## Pseudos des autres joueurs affichés (N, en mode photo seulement).
var names_shown := true
## Photos enregistrées pendant le mode photo en cours, et la dernière.
var photos_taken := 0
var last_photo_path := ""
## Recul de la caméra (blocs) tel qu'utilisé à cette image.
var distance := 0.0

## La longue-vue à l'œil, de 0 à 1.
var look_far := 0.0

var _reasons := {}
var _own_fov := 0.0
var _lens_veil: SpyglassView
## V appuyé pendant une troisième personne forcée : première personne
## jusqu'à la fin des raisons.
var _override := false
var _photo := false
var _pivot := Vector3.INF
var _photo_yaw := 0.0
var _photo_pitch := 0.0
var _capturing := false
## P ou Échap pendant l'enregistrement d'une photo : on sort une fois la
## photo enregistrée (sans interface sur l'image, et comptée au retour).
var _leave_pending := false
var _flash_layer: CanvasLayer
var _flash: ColorRect
var _flash_tween: Tween


## Préférences du profil local : vue choisie et bras (une fois dans l'arbre).
func load_preferences() -> void:
	var session := _session()
	if session != null:
		preferred = Mode.THIRD if str(session.get_option("vue", VIEW_FIRST)) == VIEW_THIRD else Mode.FIRST
		arms_shown = session.get_option("bras", true) != false
	_apply_mode()


func _ready() -> void:
	top_level = true
	camera = Camera3D.new()
	camera.name = "CameraRig"
	camera.top_level = true
	add_child(camera)
	_flash_layer = CanvasLayer.new()
	_flash_layer.name = "PhotoFlash"
	_flash_layer.layer = 100
	add_child(_flash_layer)
	_flash = ColorRect.new()
	_flash.color = Color.WHITE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.visible = false
	_flash_layer.add_child(_flash)
	_sync_lens()
	_apply_mode()


## L'autoload Session (profil local) ; null hors du jeu.
func _session() -> Node:
	return get_node_or_null("/root/Session") if is_inside_tree() else null


# --- Modes -----------------------------------------------------------------------

## Mode qui s'applique : photo, sinon troisième personne forcée (sauf V), sinon
## le mode choisi.
func effective_mode() -> Mode:
	if _photo:
		return Mode.PHOTO
	if look_far > 0.0:
		return Mode.FIRST
	if not _reasons.is_empty():
		return Mode.FIRST if _override else Mode.THIRD
	return preferred


## V : bascule entre première et troisième personne. Pendant une troisième
## personne forcée (barre), la bascule ne dure que le temps de la raison ;
## sinon c'est le mode choisi, retenu dans le profil si `remember`.
func toggle_view(remember := true) -> void:
	if _photo:
		return
	if not _reasons.is_empty():
		_override = not _override
	else:
		set_preferred(Mode.FIRST if preferred == Mode.THIRD else Mode.THIRD, remember)
		return
	_apply_mode()


## Choisit la vue (FIRST ou THIRD) ; `remember` : retenue dans le profil.
func set_preferred(view: Mode, remember := false) -> void:
	preferred = Mode.THIRD if view == Mode.THIRD else Mode.FIRST
	var session := _session()
	if remember and session != null:
		session.set_option("vue", VIEW_THIRD if preferred == Mode.THIRD else VIEW_FIRST)
	_apply_mode()


## Une raison de forcer la troisième personne commence (`on`) ou cesse.
func set_reason(reason: String, on: bool) -> void:
	if on == _reasons.has(reason):
		return
	if on:
		_reasons[reason] = true
	else:
		_reasons.erase(reason)
		if _reasons.is_empty():
			_override = false
	_apply_mode()


func has_reason(reason: String) -> bool:
	return _reasons.has(reason)


## Bras en vue subjective (bouton du menu pause) ; `remember` : retenu dans
## le profil ([options] bras).
func set_arms_shown(shown: bool, remember := false) -> void:
	arms_shown = shown
	var session := _session()
	if remember and session != null:
		session.set_option("bras", shown)


func is_photo() -> bool:
	return mode == Mode.PHOTO


func _apply_mode() -> void:
	var m := effective_mode()
	if camera == null:
		mode = m
		return
	var changed := m != mode
	mode = m
	if mode == Mode.FIRST:
		if player != null and player.camera != null:
			player.camera.make_current()
	else:
		camera.make_current()
	if changed:
		_pivot = Vector3.INF
		mode_changed.emit(mode)
	_update_avatar()


## Focale et plans de la caméra de tête (hors focale du mode photo).
func _sync_lens() -> void:
	if player == null or player.camera == null:
		return
	camera.fov = player.camera.fov
	camera.near = player.camera.near
	camera.far = player.camera.far


# --- Longue-vue --------------------------------------------------------------------

## Focale de l'œil quand la longue-vue y est à `share` (0 à 1), `own` : la sienne.
static func far_fov(own: float, share: float) -> float:
	var t := lerpf(tan(deg_to_rad(own) * 0.5), tan(deg_to_rad(WS.SPYGLASS_FOV) * 0.5), smoothstep(0.4, 1.0, share))
	return rad_to_deg(atan(t)) * 2.0


## Ce dont la souris tourne encore : une même main, un même trajet sur l'image.
func look_scale() -> float:
	return tan(deg_to_rad(player.camera.fov) * 0.5) / tan(deg_to_rad(_own_fov) * 0.5) if look_far > 0.0 else 1.0


func _look_far(delta: float) -> void:
	var on := player.interaction != null and player.interaction.looks_far() and not _photo
	if not on and look_far <= 0.0:
		return
	if look_far <= 0.0:
		_own_fov = player.camera.fov
	var was := look_far
	look_far = move_toward(look_far, 1.0 if on else 0.0, delta / WS.SPYGLASS_RAISE_TIME) if not _photo else 0.0
	if look_far >= 1.0 and was < 1.0:
		player.interaction.item_used.emit(GestureLessons.LOOK_FAR)
	player.camera.fov = far_fov(_own_fov, look_far) if look_far > 0.0 else _own_fov
	if _lens_veil == null:
		_lens_veil = SpyglassView.new()
		add_child(_lens_veil)
	_lens_veil.show_share(smoothstep(0.4, 1.0, look_far))
	_apply_mode()


# --- Image par image --------------------------------------------------------------

func _process(delta: float) -> void:
	if player == null or camera == null:
		return
	_look_far(delta)
	if mode == Mode.THIRD:
		_follow(delta)
	elif mode == Mode.PHOTO:
		_fly(delta)
	_update_avatar()


## Le Passeur local : ombre seule en première personne, visible avec son
## ombre sinon ; tête cachée si la caméra en est trop près. Les bras en vue
## subjective : seulement en première personne, hors chargement, si réglés,
## et pas à la barre (le Passeur y tient la rame, l'autre main sur le genou).
func _update_avatar() -> void:
	if player == null:
		return
	var first := mode == Mode.FIRST
	if player.avatar != null:
		player.avatar.set_shadow_mode(GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if first
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		var too_close := not first and camera.global_position.distance_to(player.head.global_position) \
			< WS.THIRD_PERSON_MIN_DISTANCE
		player.avatar.set_head_shown(not too_close)
		# Caméra poussée contre le corps par un mur : le Passeur s'efface
		# avant de couvrir l'écran ou la barre de blocs. En photo, il s'efface quand elle
		# part de son œil : elle ne montrerait que son écharpe et ses épaules, de dedans.
		var fade := 1.0 if mode == Mode.PHOTO and too_close else 0.0
		if not first and mode != Mode.PHOTO:
			var view := camera.get_viewport().get_visible_rect().size
			var pitch := asin(clampf(-camera.global_basis.z.normalized().y, -1.0, 1.0))
			var helm := player.driving_raft != null and is_instance_valid(player.driving_raft)
			fade = avatar_fade(body_screen_rect(camera.global_transform,
				Transform3D(Basis(Vector3.UP, player.rotation.y), player.global_position), view, camera.fov),
				avatar_screen_rect(pitch, helm, view, camera.fov, helm_rise(player.driving_raft.shape) if helm else 0.0), view)
			if player.is_resting(): # la boîte d'un corps debout n'y dit rien
				fade = clampf(inverse_lerp(WS.REST_CLOSE, WS.REST_CLOSE * 0.6, distance), 0.0, 1.0)
		player.avatar.set_fade(fade)
	if player.arms != null:
		player.arms.visible = first and arms_shown and not player.waiting_for_terrain \
			and player.driving_raft == null and not player.is_resting() and look_far < 0.6


## Troisième personne : pivot lissé (épaule, ou au-dessus du barreur),
## recul jusqu'au premier bloc derrière lui, garde au-dessus de l'eau.
func _follow(delta: float) -> void:
	var eye := player.head.global_position
	var look := player.camera.global_basis.orthonormalized()
	var helm := player.driving_raft != null and is_instance_valid(player.driving_raft)
	var rise := helm_rise(player.driving_raft.shape) if helm else 0.0
	var wanted := WS.THIRD_PERSON_HELM_DISTANCE + rise if helm else WS.THIRD_PERSON_DISTANCE
	var offset := Basis(Vector3.UP, player.rotation.y) * (WS.THIRD_PERSON_HELM_OFFSET if helm
		else (Vector3.ZERO if player.is_resting() else WS.THIRD_PERSON_SHOULDER)) + Vector3.UP * rise
	var first_frame := not _pivot.is_finite()
	_pivot = smooth_pivot(_pivot, eye + offset, delta)
	# Le pivot ne passe pas dans un mur (épaule contre une paroi).
	var to_pivot := _pivot - eye
	var reach := _ray_distance(eye, to_pivot.normalized(), to_pivot.length() + WS.THIRD_PERSON_MARGIN)
	var pivot := eye + to_pivot.normalized() * clampf(reach - WS.THIRD_PERSON_MARGIN, 0.0, to_pivot.length()) \
		if to_pivot.length() > 0.001 else eye
	var hit := _ray_distance(pivot, look.z, wanted + WS.THIRD_PERSON_MARGIN)
	if player.is_resting():
		var above := _ray_distance(pivot + Vector3.UP * WS.REST_HEADROOM, look.z, wanted + WS.THIRD_PERSON_MARGIN)
		if above >= WS.REST_VIEW_LEAST:
			hit = minf(hit, above)
	var allowed := allowed_distance(wanted, hit)
	distance = allowed if first_frame else follow_distance(distance, allowed, delta)
	var water_min := -INF if eye.y < WS.SEA_LEVEL else WS.SEA_LEVEL + WS.THIRD_PERSON_WATER_CLEARANCE
	var pos := third_person_position(pivot, look, hit, water_min, distance)
	if water_min > -INF and _solid_at(pos):
		pos = third_person_position(pivot, look, hit, -INF, distance) # relevée dans un bloc : non
	camera.global_transform = Transform3D(look, pos)


## Effacement du Passeur (0 : opaque, 1 : effacé, son ombre reste) selon la
## place qu'il prend sur un écran de `view_size` pixels (`rect` :
## body_screen_rect ; `free` : la même au cadrage libre, sans mur, pour ce
## regard : avatar_screen_rect). Il est effacé dès qu'il toucherait la barre
## de blocs (Hud.hotbar_rect) ou dépasserait WS.THIRD_PERSON_FADE_HEIGHT de
## la hauteur de l'écran ; le fondu commence à WS.THIRD_PERSON_FADE_FROM du
## chemin entre le cadrage libre (opaque) et ces limites, quelle que soit la
## taille de l'écran.
static func avatar_fade(rect: Rect2, free: Rect2, view_size: Vector2) -> float:
	var limit_h := WS.THIRD_PERSON_FADE_HEIGHT * view_size.y
	var by_height := (rect.size.y - free.size.y) / maxf(limit_h - free.size.y, 1.0)
	var by_bar := 0.0
	var bar := Hud.hotbar_rect(view_size)
	if rect.position.x < bar.end.x and rect.end.x > bar.position.x:
		by_bar = (rect.end.y - free.end.y) / maxf(bar.position.y - free.end.y, 1.0)
	var u := maxf(by_height, by_bar)
	return clampf((u - WS.THIRD_PERSON_FADE_FROM) / (1.0 - WS.THIRD_PERSON_FADE_FROM), 0.0, 1.0)


## Rectangle de l'écran (pixels, écran de `view_size`, focale `fov` en
## degrés) où se tient le Passeur (boîte des pieds au sommet de la tête,
## largeur des épaules ; `body` : ses pieds et son cap) vu par une caméra
## placée en `cam` (elle regarde vers -Z). Un coin derrière la caméra (ou
## presque) : plus grand que l'écran.
static func body_screen_rect(cam: Transform3D, body: Transform3D, view_size: Vector2, fov: float) -> Rect2:
	var inv := cam.affine_inverse() * body
	var t := tan(deg_to_rad(fov) * 0.5)
	var aspect := view_size.x / maxf(view_size.y, 1.0)
	var lo := Vector2(INF, INF)
	var hi := -lo
	var half := WS.PLAYER_RADIUS
	for x: float in [-half, half]:
		for y: float in [0.0, WS.PLAYER_HEIGHT]:
			for z: float in [-half, half]:
				var p := inv * Vector3(x, y, z)
				if -p.z < WS.THIRD_PERSON_NEAR_BODY:
					return Rect2(-view_size, view_size * 3.0)
				var ndc := Vector2(p.x / (-p.z * t * aspect), p.y / (-p.z * t))
				var px := Vector2((ndc.x + 1.0) * 0.5 * view_size.x, (1.0 - ndc.y) * 0.5 * view_size.y)
				lo = lo.min(px)
				hi = hi.max(px)
	return Rect2(lo, hi - lo)


## Ce dont la caméra de barre monte pour voir par-dessus la maison que porte un radeau
## de forme `shape` ; elle recule d'autant, le Passeur reste à l'image.
static func helm_rise(shape: RaftShape) -> float:
	if shape.house_top <= WS.RAFT_DECK_HEIGHT:
		return 0.0
	return maxf(shape.house_top + WS.RAFT_VIEW_OVER - WS.RAFT_DECK_HEIGHT - WS.PLAYER_EYE_HEIGHT - WS.THIRD_PERSON_HELM_OFFSET.y, 0.0)


## Caméra de troisième personne, sans mur, au recul `distance` (blocs ;
## défaut : le recul entier), pour un regard de tangage `pitch` (rad,
## positif vers le haut), le Passeur aux pieds à l'origine, de cap nul ;
## `helm` : à la barre (tests), `rise` plus haut (helm_rise).
static func free_camera(pitch: float, helm: bool, distance := -1.0, rise := 0.0) -> Transform3D:
	var eye := Vector3(0.0, WS.PLAYER_EYE_HEIGHT, 0.0)
	var look := Basis(Vector3.RIGHT, pitch)
	var offset := WS.THIRD_PERSON_HELM_OFFSET if helm else WS.THIRD_PERSON_SHOULDER
	var d := distance if distance >= 0.0 else (WS.THIRD_PERSON_HELM_DISTANCE + rise if helm else WS.THIRD_PERSON_DISTANCE)
	return Transform3D(look, third_person_position(eye + offset + Vector3.UP * rise, look, INF, -INF, d))


## Rectangle de l'écran où se tient le Passeur en troisième personne, sans
## mur (free_camera ; body_screen_rect) (tests).
static func avatar_screen_rect(pitch: float, helm: bool, view_size: Vector2, fov: float, rise := 0.0) -> Rect2:
	return body_screen_rect(free_camera(pitch, helm, -1.0, rise), Transform3D.IDENTITY, view_size, fov)


## Recul permis (blocs) : `wanted`, ou moins si un bloc est touché à
## `hit_distance` derrière le pivot (moins la marge) ; jamais négatif.
static func allowed_distance(wanted: float, hit_distance: float) -> float:
	return clampf(hit_distance - WS.THIRD_PERSON_MARGIN, 0.0, wanted)


## Recul suivi d'une image à l'autre : on se rapproche tout de suite, on
## repart en douceur (WS.THIRD_PERSON_RETURN_SPEED).
static func follow_distance(current: float, allowed: float, delta: float) -> float:
	if allowed <= current:
		return allowed
	return move_toward(current, allowed, WS.THIRD_PERSON_RETURN_SPEED * delta)


## Position de la caméra en troisième personne : derrière `pivot` dans l'axe
## du regard (`look_basis`, la caméra regarde vers -Z), à `distance` blocs ou
## moins si un bloc est touché à `hit_distance` (INF : rien), et au moins à
## `water_y_min` de hauteur (-INF : pas de garde).
static func third_person_position(pivot: Vector3, look_basis: Basis, hit_distance: float, water_y_min: float,
		distance_wanted: float = WS.THIRD_PERSON_DISTANCE) -> Vector3:
	var d := allowed_distance(distance_wanted, hit_distance)
	var p := pivot + look_basis.z.normalized() * d
	p.y = maxf(p.y, water_y_min)
	return p


## Pivot lissé vers `target` (WS.THIRD_PERSON_FOLLOW_SMOOTHING), jamais plus
## de WS.THIRD_PERSON_FOLLOW_MAX_LAG en retard ; `current` non fini : `target`.
static func smooth_pivot(current: Vector3, target: Vector3, delta: float) -> Vector3:
	if not current.is_finite():
		return target
	var p := current.lerp(target, 1.0 - exp(-WS.THIRD_PERSON_FOLLOW_SMOOTHING * maxf(delta, 0.0)))
	var lag := p - target
	if lag.length() > WS.THIRD_PERSON_FOLLOW_MAX_LAG:
		p = target + lag.normalized() * WS.THIRD_PERSON_FOLLOW_MAX_LAG
	return p


## Distance du premier bloc touché depuis `from` dans la direction `dir` (comme
## la visée : rayon voxel, et sol montré avec le relief sans cubes ; ce qui est bâti
## sur les radeaux ; les grandes créatures), INF sinon.
func _ray_distance(from: Vector3, dir: Vector3, length: float) -> float:
	var world := player.world
	if world == null or not world.is_ready_for_play() or dir.length_squared() < 0.000001:
		return INF
	var d := dir.normalized()
	var aboard := _raft_distance(from, d, length)
	if player.great_field != null: # le dragon couché et le géant, comme une paroi
		aboard = minf(aboard, player.great_field.aim_camera(from, d, length))
	if world.relief == null:
		var hit := world.get_voxel_tool().raycast(from, d, length)
		return minf(hit.distance if hit != null else INF, aboard)
	var block := world.get_voxel_tool().raycast(from, d, length, BlockLibrary.SOLID_MASK)
	return minf(minf(block.distance if block != null else INF, world.relief.ray_distance(from, d, length)), aboard)


## Distance du premier bloc d'un radeau, tel qu'on le voit, INF sinon.
func _raft_distance(from: Vector3, dir: Vector3, length: float) -> float:
	var nearest := INF
	for raft: Raft in player.rafts.values():
		if not is_instance_valid(raft) or from.distance_to(raft.global_position) > length + raft.shape.radius + WS.RAFT_GRID_MAX.y + 1.0:
			continue
		var to_raft := raft.global_transform.affine_inverse()
		var hit := raft.structure.raycast(to_raft * from - raft.cell_offset(), to_raft.basis * dir, length)
		if not hit.is_empty():
			nearest = minf(nearest, hit["distance"])
	return nearest


func _solid_at(p: Vector3) -> bool:
	var world := player.world
	return world != null and world.is_ready_for_play() and world.is_solid_seen(p) \
		or player.great_field != null and player.great_field.fills(p)


# --- Mode photo -------------------------------------------------------------------

## P : mode photo (interface masquée, caméra libre). Part de la vue actuelle.
func enter_photo() -> void:
	if _photo or player == null or player.waiting_for_terrain or player.needs_air():
		return
	var from := get_viewport().get_camera_3d() if is_inside_tree() else null
	var xf := from.global_transform if from != null else player.camera.global_transform
	camera.global_transform = xf
	var euler := xf.basis.orthonormalized().get_euler()
	_photo_pitch = euler.x
	_photo_yaw = euler.y
	camera.fov = from.fov if from != null else player.camera.fov
	if look_far > 0.0: # longue-vue levée : la photo part de la focale d'avant
		camera.fov = _own_fov
	photos_taken = 0
	_photo = true
	_apply_mode()


## P ou Échap : retour au jeu (pseudos de nouveau affichés). Pendant
## l'enregistrement d'une photo, la sortie attend qu'elle soit faite.
func leave_photo() -> void:
	if not _photo:
		return
	if _capturing:
		_leave_pending = true
		return
	_leave_pending = false
	_photo = false
	_sync_lens()
	if not names_shown:
		set_names_shown(true)
	_apply_mode()
	photo_mode_left.emit(photos_taken)


func set_names_shown(shown: bool) -> void:
	names_shown = shown
	names_shown_changed.emit(shown)


## Focale du mode photo : `steps` pas de WS.PHOTO_FOV_STEP, bornée.
func zoom(steps: int) -> void:
	camera.fov = clampf(camera.fov + steps * WS.PHOTO_FOV_STEP, WS.PHOTO_FOV_MIN, WS.PHOTO_FOV_MAX)


## Oriente la caméra du mode photo (radians ; inclinaison bornée juste avant
## la verticale, comme le regard du joueur).
func look_photo(pitch: float, yaw: float) -> void:
	_photo_pitch = clampf(pitch, -PI / 2.0 + PHOTO_PITCH_MARGIN, PI / 2.0 - PHOTO_PITCH_MARGIN)
	_photo_yaw = yaw
	camera.global_basis = Basis.from_euler(Vector3(_photo_pitch, _photo_yaw, 0.0))


## Caméra libre : ZQSD dans l'axe du regard, Espace / C, dans le rayon
## autorisé et jamais à travers le terrain.
func _fly(delta: float) -> void:
	var captured := _has_focus()
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if captured else Vector2.ZERO
	var vertical := Input.get_axis("descend", "jump") if captured else 0.0
	var basis := Basis.from_euler(Vector3(_photo_pitch, _photo_yaw, 0.0))
	var move := basis * Vector3(input.x, 0.0, input.y) + Vector3.UP * vertical
	if move.length() > 1.0:
		move = move.normalized()
	move_photo_camera(camera.global_position + move * WS.PHOTO_MOVE_SPEED * delta)
	camera.global_basis = basis


## Déplace la caméra du mode photo vers `wanted`, autant que le permettent le
## rayon autour de l'œil et le terrain (glisse le long d'un mur).
func move_photo_camera(wanted: Vector3) -> void:
	var eye := player.head.global_position
	camera.global_position = photo_step(eye, camera.global_position, wanted, WS.PHOTO_MAX_DISTANCE, photo_clear.bind(eye))


## Pas de la caméra libre : de `current` vers `wanted`, ramené dans le rayon
## `max_distance` autour de `eye` ; refusé si `is_clear(position)` est faux,
## en essayant alors chaque axe seul (on glisse le long des murs). Si même la
## position actuelle n'est plus permise (le joueur s'est éloigné), la caméra
## revient vers l'œil.
static func photo_step(eye: Vector3, current: Vector3, wanted: Vector3, max_distance: float,
		is_clear: Callable) -> Vector3:
	var w := eye + (wanted - eye).limit_length(max_distance)
	if is_clear.call(w):
		return w
	var p := eye + (current - eye).limit_length(max_distance)
	if not is_clear.call(p):
		return eye
	for axis in 3:
		var q := p
		q[axis] = w[axis]
		if is_clear.call(q):
			p = q
	return p


## Vrai si la caméra peut être en `p` : pas dans un bloc plein (à
## WS.PHOTO_WALL_MARGIN près) et rien entre l'œil et elle (rayon voxel).
func photo_clear(p: Vector3, eye: Vector3) -> bool:
	if _solid_at(p):
		return false
	var m := WS.PHOTO_WALL_MARGIN
	for d: Vector3 in [Vector3(m, 0, 0), Vector3(-m, 0, 0), Vector3(0, m, 0), Vector3(0, -m, 0), Vector3(0, 0, m),
			Vector3(0, 0, -m)]:
		if _solid_at(p + d):
			return false
	var to := p - eye
	return to.length() < 0.001 or _ray_distance(eye, to, to.length() + m) == INF


## Clic ou Entrée : l'image (sans interface) en PNG dans WS.PHOTO_DIR, puis
## un flash. Rend le chemin, "" si rien n'a été enregistré.
func take_photo() -> String:
	if not _photo or _capturing:
		return ""
	_capturing = true
	_leave_pending = false
	var img: Image
	if DisplayServer.get_name() == "headless":
		# Sans affichage, rien n'est dessiné (frame_post_draw n'arrive jamais,
		# la texture de l'écran n'existe pas) : image unie de la taille de
		# l'écran, pour que l'enregistrement reste vérifiable par les tests.
		var size := get_viewport().get_visible_rect().size
		img = Image.create_empty(maxi(int(size.x), 1), maxi(int(size.y), 1), false, Image.FORMAT_RGB8)
	else:
		if _flash.visible:
			_flash.visible = false
			await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		img = get_viewport().get_texture().get_image()
	return _finish_photo(img)


## Fin de l'enregistrement : `img` en PNG, flash, puis la sortie du mode photo
## demandée entre-temps (P ou Échap pendant la capture). Rend le chemin.
func _finish_photo(img: Image) -> String:
	var path := save_photo(img)
	_capturing = false
	if not path.is_empty():
		photos_taken += 1
		photo_taken.emit()
		last_photo_path = path
		print("[Photo] ", ProjectSettings.globalize_path(path))
		_flash_once()
	if _leave_pending:
		leave_photo()
	return path


func _flash_once() -> void:
	if _flash_tween != null:
		_flash_tween.kill()
	_flash.visible = true
	_flash.modulate.a = 0.6
	_flash_tween = _flash.create_tween()
	_flash_tween.tween_property(_flash, "modulate:a", 0.0, WS.PHOTO_FLASH_TIME)
	_flash_tween.tween_callback(func() -> void: _flash.visible = false)


## Enregistre `img` dans WS.PHOTO_DIR (créé au besoin) sous le nom de la date
## `now` (Time.get_datetime_dict_from_system). Rend le chemin, "" en cas
## d'échec (image vide, disque).
static func save_photo(img: Image, now: Dictionary = {}) -> String:
	if img == null or img.is_empty():
		push_warning("Photo non enregistrée : image vide.")
		return ""
	var err := DirAccess.make_dir_recursive_absolute(WS.PHOTO_DIR)
	if err != OK:
		push_warning("Dossier des photos %s non créé : %s" % [WS.PHOTO_DIR, error_string(err)])
		return ""
	var path := photo_path(now if not now.is_empty() else Time.get_datetime_dict_from_system())
	err = img.save_png(path)
	if err != OK:
		push_warning("Photo %s non enregistrée : %s" % [path, error_string(err)])
		return ""
	return path


## Chemin d'une photo prise à la date `now` :
## WS.PHOTO_DIR/waystone_AAAA-MM-JJ_HH-MM-SS.png (« _2 », « _3 »… si
## plusieurs dans la même seconde).
static func photo_path(now: Dictionary) -> String:
	var base := "waystone_%04d-%02d-%02d_%02d-%02d-%02d" % [int(now.get("year", 0)), int(now.get("month", 0)),
		int(now.get("day", 0)), int(now.get("hour", 0)), int(now.get("minute", 0)), int(now.get("second", 0))]
	var path := WS.PHOTO_DIR.path_join(base + ".png")
	var n := 2
	while FileAccess.file_exists(path):
		path = WS.PHOTO_DIR.path_join("%s_%d.png" % [base, n])
		n += 1
	return path


# --- Touches ----------------------------------------------------------------------

## Vrai si les touches vont au jeu (souris capturée ; toujours sans affichage,
## pour les tests, comme Player._physics_process).
func _has_focus() -> bool:
	return player.is_mouse_captured() or DisplayServer.get_name() == "headless"


func _unhandled_input(event: InputEvent) -> void:
	if player == null:
		return
	if _photo:
		_photo_input(event)
		return
	if not _has_focus() or player.waiting_for_terrain or player.controls_paused():
		return
	if event.is_action_pressed("toggle_view"):
		toggle_view()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("photo_mode"):
		enter_photo()
		get_viewport().set_input_as_handled()


## Vrai si `event` est un clic (pas la molette) alors que la souris est libre
## (`has_focus` faux) : en mode photo, il reprend la souris sans photo.
static func click_only_recaptures(event: InputEvent, has_focus: bool) -> bool:
	var click := event as InputEventMouseButton
	return click != null and click.pressed and not has_focus and click.button_index not in [
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]


## En mode photo, toutes les touches du jeu sont gardées ici : aucun panneau
## ne s'ouvre, le Passeur ne bouge plus. Souris libre : le premier clic la
## reprend seulement (pas de photo).
func _photo_input(event: InputEvent) -> void:
	if click_only_recaptures(event, _has_focus()):
		player.set_mouse_captured(true)
	elif event is InputEventMouseMotion and player.is_mouse_captured():
		var turn := Player.look_turn(event)
		look_photo(_photo_pitch - turn.y, _photo_yaw - turn.x)
	elif event.is_action_pressed("photo_mode") or event.is_action_pressed("pause"):
		leave_photo()
	elif event.is_action_pressed("photo_names"):
		set_names_shown(not names_shown)
	elif event.is_action_pressed("break_block") or event.is_action_pressed("photo_capture"):
		take_photo()
	elif event.is_action_pressed("hotbar_prev"):
		zoom(-1)
	elif event.is_action_pressed("hotbar_next"):
		zoom(1)
	if not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
