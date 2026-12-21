class_name WaystoneBeams
extends Node3D
## Rayons visibles de loin (jalon 9, plan §8.2) et animation d'allumage,
## dans les deux styles. Purement visuel : ni collision, ni visée, ni réseau.
##
## Un prisme vertical par bloc à réglage « beam » (Blocks.DEFS) de la copie
## des pierres reçue du serveur (le chunk n'a pas besoin d'être chargé), dans
## un seul MultiMeshInstance3D (un appel de dessin), recalculé à chaque
## image :
## - force selon l'heure : franc la nuit, en fondu au crépuscule, caché en
##   plein jour, sauf un rayon « always » (la Pierre-Mère embrasée), plus pâle
##   le jour ;
## - distance : au-delà de beam_distance (WS.QUALITY_PRESETS) un rayon n'est
##   pas dessiné, il s'efface avant (« always » ignore ce plafond) ;
## - un rayon qui dépasse la portée de la caméra est dessiné rapproché, dans
##   la même direction et réduit d'autant : même taille à l'écran ;
## - une caméra dans la colonne d'un rayon (posée sur la pierre, en vol) ne
##   le voit pas : il s'efface à son approche (sinon l'intérieur du prisme,
##   additif et sans faces cachées, teinterait tout l'écran).
##
## Allumage (une pierre rallumée reçue du serveur, `ignite`) : la spirale de
## l'habillage (style mid-poly) et la lumière du bloc montent en
## WS.IGNITE_SPIRAL_SECONDS, puis le rayon monte en WS.IGNITE_BEAM_SECONDS.

const BEAM_SHADER := preload("res://client/waystone_beam.gdshader")

## Copie des pierres (celle du joueur local, posée par la partie).
var waystones: Waystones
var sky: SkyController
## Plafond de distance des rayons (beam_distance) ; les captures le changent.
var max_distance: float = VisualSettings.get_value("beam_distance")
## Captures : temps d'allumage (s) figé pour les allumages en cours ; < 0 :
## le vrai temps.
var freeze_elapsed := -1.0

var _instances: MultiMeshInstance3D
## Allumages en cours : cellule du bloc -> début (Time.get_ticks_msec).
var _ignitions := {}
## Habillage en cours d'allumage (shader de l'habillage réglé).
var _dress_igniting := false
## Rayons dessinés à la dernière image : transformation et donnée (couleur,
## force) de chacun (gardées ici : le serveur de rendu sans affichage des
## tests ne les rend pas).
var _drawn_transforms: Array[Transform3D] = []
var _drawn_custom := PackedColorArray()


func _ready() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = prism_mesh()
	_instances = MultiMeshInstance3D.new()
	_instances.name = "Rayons"
	_instances.multimesh = mm
	_instances.material_override = beam_material()
	_instances.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Largeur minimale à l'écran (élargi par le shader, hors de la boîte).
	_instances.extra_cull_margin = WS.BEAM_PROXY_DISTANCE * WS.BEAM_MIN_ANGLE
	add_child(_instances)


## Le matériau de l'habillage est partagé et gardé d'une partie à l'autre :
## un allumage en cours n'y reste pas (retour au menu, déconnexion).
func _exit_tree() -> void:
	if _dress_igniting:
		MidPolyStyle.clear_dress_ignition()
		_dress_igniting = false


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	_prune_ignitions(now)
	var cam := get_viewport().get_camera_3d()
	if waystones == null or cam == null:
		_instances.multimesh.visible_instance_count = 0
		_drawn_transforms.clear()
		_drawn_custom.clear()
	else:
		_draw(cam, now)
	_update_dress(now)


func _draw(cam: Camera3D, now: int) -> void:
	var mm := _instances.multimesh
	var beams := beams_of(waystones)
	if mm.instance_count < beams.size():
		mm.instance_count = beams.size()
	var daylight := sky.daylight if sky != null else 0.0
	var proxy := minf(WS.BEAM_PROXY_DISTANCE, cam.far * WS.BEAM_PROXY_FAR_PART)
	var eye := cam.global_position
	_drawn_transforms.clear()
	_drawn_custom.clear()
	for b: Dictionary in beams:
		var cell: Vector3i = b["cell"]
		var rise := ignition(_elapsed(cell, now)).y if _ignitions.has(cell) else 1.0
		var base := Vector3(cell.x + 0.5, cell.y + 1.0, cell.z + 0.5)
		var always: bool = b["always"]
		var dist := Vector2(base.x - eye.x, base.z - eye.z).length()
		var height := float(b["height"]) * rise
		var width := float(b["width"])
		var s := strength(daylight, always) * distance_factor(dist, max_distance, always) \
			* outside_factor(eye, base, height, width)
		if s <= 0.0 or rise <= 0.0:
			continue
		var c: Color = (b["color"] as Color).srgb_to_linear() # le shader l'écrit telle quelle
		var t := placement(eye, base, height, width, proxy)
		var custom := Color(c.r, c.g, c.b, s)
		mm.set_instance_transform(_drawn_transforms.size(), t)
		mm.set_instance_custom_data(_drawn_transforms.size(), custom)
		_drawn_transforms.append(t)
		_drawn_custom.append(custom)
	mm.visible_instance_count = _drawn_transforms.size()


## Une pierre vient d'être rallumée (reçu du serveur) : son allumage commence.
func ignite(cell: Vector3i) -> void:
	_ignitions[cell] = Time.get_ticks_msec()


## Vrai si le bloc `cell` est en train de s'allumer.
func is_igniting(cell: Vector3i) -> bool:
	return _ignitions.has(cell)


## Part de la lueur du bloc `cell` (spirale, lumière) : de 0 à 1 pendant son
## allumage, 1 sinon.
func glow_part(cell: Vector3i) -> float:
	return ignition(_elapsed(cell, Time.get_ticks_msec())).x if _ignitions.has(cell) else 1.0


## Nombre de rayons dessinés à la dernière image.
func get_drawn_count() -> int:
	return _drawn_transforms.size()


## Transformation et donnée (couleur, force) du rayon dessiné `i`.
func get_drawn(i: int) -> Dictionary:
	return {"transform": _drawn_transforms[i], "custom": _drawn_custom[i]}


func _elapsed(cell: Vector3i, now: int) -> float:
	if freeze_elapsed >= 0.0:
		return freeze_elapsed
	return float(now - int(_ignitions[cell])) / 1000.0


func _prune_ignitions(now: int) -> void:
	for cell: Vector3i in _ignitions.keys():
		if _elapsed(cell, now) >= WS.IGNITE_SPIRAL_SECONDS + WS.IGNITE_BEAM_SECONDS:
			_ignitions.erase(cell)


## Habillage du dernier allumage dont la spirale monte encore (style
## mid-poly) : le shader de l'habillage l'éclaire de bas en haut.
func _update_dress(now: int) -> void:
	if not VisualSettings.midpoly():
		return
	var latest := -1
	var cell := Vector3i.ZERO
	for c: Vector3i in _ignitions:
		var start := int(_ignitions[c])
		if start > latest and ignition(_elapsed(c, now)).x < 1.0:
			latest = start
			cell = c
	if latest >= 0:
		MidPolyStyle.set_dress_ignition(Vector3(cell.x + 0.5, cell.y, cell.z + 0.5),
			ignition(_elapsed(cell, now)).x)
		_dress_igniting = true
	elif _dress_igniting:
		MidPolyStyle.clear_dress_ignition()
		_dress_igniting = false


# --- Fonctions pures (testées) ------------------------------------------------------

## Force d'un rayon (0 à 1) au niveau de jour `daylight` (DayCycle.daylight :
## 0 la nuit, 1 en plein jour).
static func strength(daylight: float, always: bool) -> float:
	var night := 1.0 - smoothstep(WS.BEAM_NIGHT_DAYLIGHT, WS.BEAM_HIDE_DAYLIGHT, daylight)
	return lerpf(WS.BEAM_DAY_STRENGTH, 1.0, night) if always else night


## Part gardée d'un rayon à `dist` blocs (à plat) de la caméra, pour le
## plafond `cap` (beam_distance) : 0 au-delà, fondu sur les
## WS.BEAM_DISTANCE_FADE derniers blocs. Un rayon « always » l'ignore.
static func distance_factor(dist: float, cap: float, always: bool) -> float:
	if always:
		return 1.0
	if dist >= cap:
		return 0.0
	return clampf((cap - dist) / WS.BEAM_DISTANCE_FADE, 0.0, 1.0)


## Part gardée d'un rayon de pied `base`, de hauteur `height` et de largeur
## `width`, vu de `eye` : 0 l'œil dans sa colonne, fondu sur les
## WS.BEAM_INSIDE_FADE blocs autour (à plat) ; 1 plus loin, ou l'œil plus
## bas que son pied ou plus haut que son sommet.
static func outside_factor(eye: Vector3, base: Vector3, height: float, width: float) -> float:
	if eye.y < base.y or eye.y > base.y + height:
		return 1.0
	var gap := Vector2(eye.x - base.x, eye.z - base.z).length() - width / 2.0
	return clampf(gap / WS.BEAM_INSIDE_FADE, 0.0, 1.0)


## Transformation du prisme (rayon 0,5, hauteur 1) d'un rayon de pied `base`,
## de hauteur `height` et de largeur `width`, vu de `eye`. Si un de ses bouts
## est à plus de `proxy` blocs, il est rapproché par une homothétie de
## centre `eye` : même direction, même taille à l'écran, plus loin rien.
static func placement(eye: Vector3, base: Vector3, height: float, width: float, proxy: float) -> Transform3D:
	var far := maxf(eye.distance_to(base), eye.distance_to(base + Vector3.UP * height))
	var k := proxy / far if far > proxy else 1.0
	return Transform3D(Basis.from_scale(Vector3(width, height, width) * k), eye + (base - eye) * k)


## Avancement d'un allumage commencé il y a `elapsed` secondes : x = lueur
## de la spirale et du bloc, y = montée du rayon (chacun de 0 à 1).
static func ignition(elapsed: float) -> Vector2:
	return Vector2(clampf(elapsed / WS.IGNITE_SPIRAL_SECONDS, 0.0, 1.0),
		clampf((elapsed - WS.IGNITE_SPIRAL_SECONDS) / WS.IGNITE_BEAM_SECONDS, 0.0, 1.0))


## Rayons de la copie des pierres `w` : un par bloc posé à réglage « beam »
## (haut des pierres rallumées, cœur de la Mère embrasée), dans l'ordre des
## clés : {cell, color, width, height, always}.
static func beams_of(w: Waystones) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if w == null:
		return out
	var keys := w.stones.keys()
	keys.sort()
	for key: String in keys:
		var s: Waystones.Stone = w.stones[key]
		_add_beam(out, s.top(), s.top_block())
	if w.mother != null and w.mother.placed:
		_add_beam(out, w.mother.heart(), w.mother.heart_block())
	return out


static func _add_beam(out: Array[Dictionary], cell: Vector3i, block_id: int) -> void:
	var def := Blocks.beam_of(block_id)
	if def.is_empty():
		return
	out.append({"cell": cell, "color": def["color"], "width": float(def["width"]),
		"height": float(def["height"]), "always": def.get("always", false) == true})


## Prisme ouvert de WS.BEAM_SIDES pans, rayon 0,5, de y = 0 (UV.y = 0) à
## y = 1 (UV.y = 1), normales vers l'extérieur.
static func prism_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in WS.BEAM_SIDES:
		var a0 := TAU * i / WS.BEAM_SIDES
		var a1 := TAU * (i + 1) / WS.BEAM_SIDES
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		for v: Array in [[d0, 0.0], [d1, 1.0], [d0, 1.0], [d0, 0.0], [d1, 0.0], [d1, 1.0]]:
			var d: Vector3 = v[0]
			st.set_normal(d)
			st.set_uv(Vector2(0.0, v[1]))
			st.add_vertex(d * 0.5 + Vector3.UP * float(v[1]))
	st.index()
	return st.commit()


## Matériau des rayons (voir waystone_beam.gdshader).
static func beam_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = BEAM_SHADER
	mat.set_shader_parameter("intensity", WS.BEAM_INTENSITY)
	mat.set_shader_parameter("top_falloff", WS.BEAM_TOP_FALLOFF)
	mat.set_shader_parameter("edge_softness", WS.BEAM_EDGE_SOFTNESS)
	mat.set_shader_parameter("shimmer", WS.BEAM_SHIMMER)
	mat.set_shader_parameter("shimmer_speed", WS.BEAM_SHIMMER_SPEED)
	mat.set_shader_parameter("shimmer_scale", WS.BEAM_SHIMMER_SCALE)
	mat.set_shader_parameter("min_angle", WS.BEAM_MIN_ANGLE)
	return mat
