class_name Aurora
extends Node3D
## L'aurore (jalon 9, étape 7, plan §8.6) : quand la Pierre-Mère s'embrase,
## des voiles vert-turquoise et or ondulent très haut au nord, la nuit de
## l'embrasement s'il a lieu de nuit (pas trop près du lever :
## WS.AURORA_MIN_NIGHT), sinon la suivante (de la tombée de la nuit au
## lever). Purement visuel : ni règle, ni réseau ; l'heure est celle de
## l'horloge locale du ciel (SkyController, recalée par receive_time), la
## Pierre-Mère celle de la copie reçue (Waystones.mother : lit_time).
##
## « Revoir l'aurore » (carnet, replay) : WS.AURORA_REPLAY_SECONDS s chez
## soi, ciel assombri (SkyController.dim), quelle que soit l'heure.
##
## Dessinée autour de la caméra (comme un rayon rapproché) : une seule
## MeshInstance3D, des voiles sur une sphère de rayon 1 mise à l'échelle,
## matériau additif sans brouillard (client/aurora.gdshader).

const SHADER := preload("res://client/aurora.gdshader")
## Ligne de la carte de l'aube qui suit la nuit de l'aurore (« Jour 24 »).
const DAWN_TEXT := "La Pierre-Mère brûle."
## Forme des voiles (curtain_mesh, radians sur la sphère de rayon 1) : le bas
## serpente (deux plis : amplitude et nombre sur la largeur), le haut suit à
## moitié et penche un peu ; chaque voile est un peu plus étroite que la
## précédente.
const FOLD_LARGE := 0.05
const FOLD_LARGE_COUNT := 1.5
const FOLD_SMALL := 0.025
const FOLD_SMALL_COUNT := 4.0
const FOLD_PHASE := 1.7
const FOLD_TOP_PART := 0.5
const FOLD_LEAN := 0.3
const NARROWING := 0.15

## Copie des pierres (celle du joueur local, posée par la partie).
var waystones: Waystones
var sky: SkyController
## Force affichée à la dernière image (0 à 1 : heure ou revoir, ciel ; tests).
var shown_strength := 0.0
## « Revoir l'aurore » demandés (tests).
var replays := 0
## Captures : temps (s) du revoir figé ; < 0 : le vrai temps.
var freeze_replay := -1.0

var _mesh: MeshInstance3D
var _material: ShaderMaterial
## Début du revoir en cours (Time.get_ticks_msec), -1 sans.
var _replay_start := -1


func _ready() -> void:
	_material = material()
	_mesh = MeshInstance3D.new()
	_mesh.name = "Voiles"
	_mesh.mesh = curtain_mesh()
	_mesh.material_override = _material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# L'ondulation déborde un peu des sommets (shader).
	_mesh.extra_cull_margin = WS.AURORA_WAVE_AMOUNT * 2.0
	_mesh.visible = false
	add_child(_mesh)


## Le ciel n'est assombri que pendant un revoir (et jamais laissé ainsi).
func _exit_tree() -> void:
	if sky != null and is_instance_valid(sky):
		sky.dim = 0.0


func _process(_delta: float) -> void:
	var replay := replay_part()
	if sky != null:
		sky.dim = replay
	var natural := 0.0
	var m := waystones.mother if waystones != null else null
	if m != null and m.lit and m.lit_day > 0 and sky != null and sky.running:
		natural = strength(sky.time, m.lit_time)
	var darkness := 1.0 - (sky.daylight if sky != null else 0.0)
	shown_strength = clampf(maxf(natural, replay) * darkness, 0.0, 1.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null or shown_strength <= 0.0:
		_mesh.visible = false
		return
	_mesh.visible = true
	var radius := minf(WS.AURORA_DISTANCE, cam.far * WS.BEAM_PROXY_FAR_PART)
	global_transform = Transform3D(Basis.from_scale(Vector3.ONE * radius), cam.global_position)
	_material.set_shader_parameter("strength", shown_strength)


## Revoir l'aurore (carnet) : WS.AURORA_REPLAY_SECONDS s, ciel assombri.
func replay() -> void:
	_replay_start = Time.get_ticks_msec()
	replays += 1


func is_replaying() -> bool:
	replay_part() # un revoir fini est oublié
	return freeze_replay >= 0.0 or _replay_start >= 0


## Part du revoir en cours (0 à 1, apparition et effacement compris).
func replay_part() -> float:
	if freeze_replay >= 0.0:
		return replay_envelope(freeze_replay)
	if _replay_start < 0:
		return 0.0
	var t := float(Time.get_ticks_msec() - _replay_start) / 1000.0
	if t >= WS.AURORA_REPLAY_SECONDS:
		_replay_start = -1
		return 0.0
	return replay_envelope(t)


# --- Fonctions pures (testées) ------------------------------------------------------

## Nuit de l'aurore d'un embrasement à l'heure `lit_time` (jours du monde) :
## [début, fin) (en 64 bits : un Vector2 arrondirait l'heure). Embrasée la
## nuit (après la tombée de la nuit, DayCycle.nightfall_phase, ou avant le
## lever, WS.DAWN_PHASE) : de cet instant au lever, s'il reste au moins
## WS.AURORA_MIN_NIGHT jour d'ici là ; le jour, ou trop près du lever : de la
## tombée de la nuit suivante au lever.
static func window(lit_time: float) -> PackedFloat64Array:
	var day0 := floorf(lit_time)
	var p := lit_time - day0
	var nightfall := DayCycle.nightfall_phase()
	if p < WS.DAWN_PHASE:
		if day0 + WS.DAWN_PHASE - lit_time >= WS.AURORA_MIN_NIGHT:
			return PackedFloat64Array([lit_time, day0 + WS.DAWN_PHASE])
		return PackedFloat64Array([day0 + nightfall, day0 + 1.0 + WS.DAWN_PHASE])
	if p >= nightfall:
		if day0 + 1.0 + WS.DAWN_PHASE - lit_time >= WS.AURORA_MIN_NIGHT:
			return PackedFloat64Array([lit_time, day0 + 1.0 + WS.DAWN_PHASE])
		return PackedFloat64Array([day0 + 1.0 + nightfall, day0 + 2.0 + WS.DAWN_PHASE])
	return PackedFloat64Array([day0 + nightfall, day0 + 1.0 + WS.DAWN_PHASE])


## Vrai si l'aurore d'un embrasement à `lit_time` passe à l'heure `t` (plan :
## Aurora.visible ; « visible » est déjà la propriété d'un nœud 3D).
static func visible_at(t: float, lit_time: float) -> bool:
	var w := window(lit_time)
	return t >= w[0] and t < w[1]


## Force de l'aurore à l'heure `t` (0 à 1) : apparition et effacement en
## WS.AURORA_FADE jour, 0 hors de sa nuit.
static func strength(t: float, lit_time: float) -> float:
	var w := window(lit_time)
	if t < w[0] or t >= w[1]:
		return 0.0
	return clampf(minf(t - w[0], w[1] - t) / WS.AURORA_FADE, 0.0, 1.0)


## Jour dont le lever termine la nuit de l'aurore (sa carte de l'aube dit
## « La Pierre-Mère brûle. »).
static func dawn_day(lit_time: float) -> int:
	return DayCycle.day_number(window(lit_time)[1])


## Ligne de la carte de l'aube du jour `day` : DAWN_TEXT au lever qui suit
## l'aurore de la Mère `m` (embrasée devant les joueurs : lit_day > 0), sinon
## celle de tous les jours.
static func dawn_text(m: Waystones.Mother, day: int) -> String:
	if m != null and m.lit and m.lit_day > 0 and day == dawn_day(m.lit_time):
		return DAWN_TEXT
	return SkyController.DAWN_TEXT


## Part d'un revoir commencé il y a `t` s : monte puis descend en
## WS.AURORA_REPLAY_FADE s, 0 en dehors de ses WS.AURORA_REPLAY_SECONDS s.
static func replay_envelope(t: float) -> float:
	if t < 0.0 or t >= WS.AURORA_REPLAY_SECONDS:
		return 0.0
	return clampf(minf(t, WS.AURORA_REPLAY_SECONDS - t) / WS.AURORA_REPLAY_FADE, 0.0, 1.0)


## Direction (unitaire) d'azimut `az` (0 : le nord, -Z ; positif vers l'est,
## +X) et d'élévation `el` (radians).
static func sky_direction(az: float, el: float) -> Vector3:
	return Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))


## Les voiles, sur une sphère de rayon 1 centrée sur la caméra :
## WS.AURORA_CURTAINS bandes de WS.AURORA_SEGMENTS pans, de
## WS.AURORA_HEIGHT.x à .y d'élévation, sur ±WS.AURORA_SPAN autour du nord,
## chacune un peu plus haute, décalée et ondulée que la précédente.
## UV.x le long de la voile, UV.y de bas en haut, COLOR.r = son rang.
static func curtain_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in WS.AURORA_CURTAINS:
		var rank := float(c) / maxf(WS.AURORA_CURTAINS - 1, 1)
		var shift := (float(c) - (WS.AURORA_CURTAINS - 1) / 2.0) * WS.AURORA_CURTAIN_STEP
		var lift := float(c) * WS.AURORA_CURTAIN_STEP
		var span := WS.AURORA_SPAN * (1.0 - NARROWING * rank)
		var color := Color(rank, 0.0, 0.0)
		var columns: Array[Array] = []
		for i in WS.AURORA_SEGMENTS + 1:
			var u := float(i) / WS.AURORA_SEGMENTS
			var az := lerpf(-span, span, u) + shift
			# Le bas de la voile serpente : des plis, pas un arc régulier.
			var fold := FOLD_LARGE * sin(u * TAU * FOLD_LARGE_COUNT + c * FOLD_PHASE) \
				+ FOLD_SMALL * sin(u * TAU * FOLD_SMALL_COUNT + c)
			var low := WS.AURORA_HEIGHT.x + lift + fold
			var high := WS.AURORA_HEIGHT.y + lift + fold * FOLD_TOP_PART
			columns.append([u, sky_direction(az, low), sky_direction(az + fold * FOLD_LEAN, high)])
		for i in WS.AURORA_SEGMENTS:
			var a: Array = columns[i]
			var b: Array = columns[i + 1]
			for v: Array in [[a, 1], [b, 1], [a, 2], [b, 1], [b, 2], [a, 2]]:
				var col: Array = v[0]
				var top: int = v[1]
				var p: Vector3 = col[top]
				st.set_color(color)
				st.set_normal(-p)
				st.set_uv(Vector2(col[0], 0.0 if top == 1 else 1.0))
				st.add_vertex(p)
	return st.commit()


## Matériau des voiles (voir aurora.gdshader).
static func material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	var low := WS.AURORA_LOW_COLOR.srgb_to_linear()
	var high := WS.AURORA_HIGH_COLOR.srgb_to_linear()
	mat.set_shader_parameter("strength", 0.0)
	mat.set_shader_parameter("low_color", Vector3(low.r, low.g, low.b))
	mat.set_shader_parameter("high_color", Vector3(high.r, high.g, high.b))
	mat.set_shader_parameter("intensity", WS.AURORA_INTENSITY)
	mat.set_shader_parameter("wave_speed", WS.AURORA_WAVE_SPEED)
	mat.set_shader_parameter("wave_amount", WS.AURORA_WAVE_AMOUNT)
	mat.set_shader_parameter("rays", WS.AURORA_RAYS)
	mat.set_shader_parameter("ray_speed", WS.AURORA_RAY_SPEED)
	return mat
