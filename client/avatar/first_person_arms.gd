class_name FirstPersonArms
extends Node3D
## Bras droit du joueur en vue subjective (jalon 8, client seul) : la manche
## à la couleur de son manteau, la main à sa peau (mêmes pièces et couleurs
## que son Passeur, PasseurMesh.parts) et le bloc qu'il tient
## (PasseurMesh.held_mesh).
##
## Enfant de la caméra de tête. Le bras est construit à taille réelle devant
## l'œil, puis ce nœud est mis à l'échelle WS.FP_ARMS_SCALE autour de l'œil
## (l'origine de la caméra) : la caméra en voit exactement la même image (un
## point et son homothétique se projettent au même pixel), mais tout tient à
## moins de 0,2 bloc de l'œil, à l'intérieur du corps (rayon PLAYER_RADIUS) :
## le bras ne rentre jamais dans un mur, même collé à la paroi. Pas de shader
## « par-dessus », pas de seconde caméra.
##
## Il ne projette pas d'ombre (le Passeur en ombre seule s'en charge) et n'en
## reçoit pas : si petit et collé à la tête du Passeur, il serait dans son
## ombre. Sous un toit (cover), il s'assombrit à la place.
##
## Animations (pose) : fonctions pures, dérivées de celles du Passeur
## (AvatarMotion) : respiration au repos, balancement au pas, creuser et poser
## (gestes envoyés au serveur : BlockInteraction.action_sent), main qui
## s'abaisse au changement de case, brasse à la nage.

## Repère de la caméra (x à droite, y en haut, la caméra regarde vers -Z), à
## taille réelle (blocs) : épaule droite (sous l'œil), main au repos (bout de
## l'avant-bras), et côté vers lequel plie le coude (en bas, en dehors). Le
## bras est posé à partir de la main (deux segments, comme les mains du
## barreur sur la rame : Passeur._reach).
const SHOULDER_AT := Vector3(0.24, -0.34, 0.02)
const REST_HAND := Vector3(0.17, -0.25, -0.44)
const ELBOW_POLE := Vector3(0.6, -1.0, 0.2)
## Respiration (blocs, la main monte et descend) ; balancement au pas (x : de
## côté, y : rebond, blocs ; z : bascule, rad) à pleine allure.
const BREATH := 0.006
const SWAY := Vector3(0.02, 0.016, 0.04)
## Brasse : la main va devant (tendue vers le centre) puis s'ouvre vers
## l'arrière et l'extérieur (décalages de la main, blocs).
const SWIM_FRONT := Vector3(-0.05, 0.05, -0.1)
const SWIM_BACK := Vector3(0.12, -0.05, 0.07)
## Creuser : main levée et ramenée (élan), puis coup vers le bas, l'avant et
## le centre ; poser : main poussée vers l'avant et le centre (blocs).
const DIG_RAISE := Vector3(-0.02, 0.14, 0.12)
const DIG_STRIKE := Vector3(-0.07, -0.07, -0.08)
const PLACE_PUSH := Vector3(-0.06, 0.04, -0.1)
## Main abaissée au changement de case (blocs, vers le bas et un peu en
## arrière : elle sort de l'écran).
const SWITCH_DROP := Vector3(0.0, -0.24, 0.06)
## Allure lissée (par seconde) : balancement et nage qui s'installent.
const BLEND := 8.0

var appearance := {}
## Bloc affiché dans la main (Blocks.AIR : main vide).
var held := Blocks.AIR

var _root: Node3D
var _shoulder: Node3D
var _elbow: Node3D
var _upper: MeshInstance3D
var _fore: MeshInstance3D
var _held: MeshInstance3D
var _material: StandardMaterial3D
var _glow_material: StandardMaterial3D
var _wanted_held := Blocks.AIR
var _gesture := 0
var _gesture_t := 1.0
## Changement de case : fraction (1 : fini).
var _switch_t := 1.0
var _time := 0.0
var _phase := 0.0
var _stride := 0.0
var _swim := 0.0
var _shade := 1.0
var _bob := {}


func _init() -> void:
	name = "BrasSubjectifs"
	scale = Vector3.ONE * WS.FP_ARMS_SCALE
	_root = Node3D.new()
	_root.name = "Racine"
	add_child(_root)
	_shoulder = Node3D.new()
	_shoulder.name = "shoulder_r"
	_root.add_child(_shoulder)
	_upper = MeshInstance3D.new()
	_upper.name = "upper_arm"
	_shoulder.add_child(_upper)
	_elbow = Node3D.new()
	_elbow.name = "elbow_r"
	_elbow.position = Vector3(0.0, -PasseurMesh.UPPER_ARM, 0.0)
	_shoulder.add_child(_elbow)
	_fore = MeshInstance3D.new()
	_fore.name = "forearm"
	_elbow.add_child(_fore)
	var hand := Node3D.new()
	hand.name = "hand_r"
	hand.position = Vector3(0.0, -PasseurMesh.FOREARM, 0.0)
	_elbow.add_child(hand)
	_held = MeshInstance3D.new()
	_held.name = "held"
	_held.position = Passeur.HELD_OFFSET
	_held.rotation = Passeur.HELD_TILT
	_held.visible = false
	hand.add_child(_held)
	_material = _first_person(PasseurMesh.material())
	for mi: MeshInstance3D in [_upper, _fore, _held]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_upper.material_override = _material
	_fore.material_override = _material
	_apply_pose(pose(0, 1.0, {}))


## Copie de `m` pour les bras : sans ombres reçues (ils seraient dans celle de
## la tête du Passeur), et dessinés dans la passe transparente (alpha 1, donc
## pleins) : hors du prépassage de profondeur, le bras n'entre pas dans le
## calcul de l'occlusion ambiante d'écran (SSAO), qui dessinerait sinon un
## halo sombre autour de la main collée à un mur (0,1 bloc d'écart de
## profondeur). Il écrit quand même sa profondeur (ses faces se cachent les
## unes les autres) et passe en dernier, après le voile des arêtes
## (MidpolyStyle.make_edge_overlay), qui sinon y reporterait les arêtes du
## relief caché derrière.
static func _first_person(m: Material) -> StandardMaterial3D:
	var fp := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
	fp.disable_receive_shadows = true
	fp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fp.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	fp.render_priority = WS.FP_ARMS_RENDER_PRIORITY
	return fp


## Pièces et couleurs de l'apparence `a` (celle du joueur local).
func setup(a: Dictionary) -> void:
	appearance = a
	var meshes := PasseurMesh.parts(a, false)
	_upper.mesh = meshes["upper_arm"]
	_fore.mesh = meshes["forearm"]


## Bloc tenu (BlockInteraction.held_block) : s'il change, la main s'abaisse
## et revient avec le nouveau.
func set_held(id: int) -> void:
	_wanted_held = id
	if id != held and _switch_t >= 1.0:
		_switch_t = 0.0


## Changement de case de la barre : la main s'abaisse puis remonte.
func start_switch() -> void:
	if _switch_t >= 0.5:
		_switch_t = 0.0


## Geste `gesture` (WS.GESTURES) : creuser ou poser, joué tout de suite.
func play_gesture(gesture: int) -> void:
	if AvatarMotion.gesture_time(gesture) <= 0.0:
		return
	if gesture == _gesture and _gesture_t < Passeur.GESTURE_RESTART:
		return
	_gesture = gesture
	_gesture_t = 0.0


func current_gesture() -> int:
	return _gesture if _gesture_t < 1.0 else 0


## Une image. `m` : velocity (Vector3), on_ground, in_water, flying, covered
## (un bloc au-dessus de l'œil : bras assombri).
func update_motion(delta: float, m: Dictionary) -> void:
	delta = clampf(delta, 0.0, Passeur.MAX_STEP)
	_time += delta
	var velocity: Vector3 = m.get("velocity", Vector3.ZERO)
	var in_water: bool = m.get("in_water", false)
	var walking: bool = m.get("on_ground", true) and not m.get("flying", false) and not in_water
	var speed := Vector2(velocity.x, velocity.z).length()
	var k := 1.0 - exp(-BLEND * delta)
	_stride = lerpf(_stride, clampf(speed / WS.PLAYER_WALK_SPEED, 0.0, 1.0) if walking else 0.0, k)
	_swim = lerpf(_swim, 1.0 if in_water else 0.0, k)
	var stride_length := WS.AVATAR_STRIDE_SWIM if in_water else WS.AVATAR_STRIDE_WALK
	if in_water:
		speed = maxf(speed, WS.AVATAR_SWIM_MIN_SPEED) # surplace : la brasse continue, lente
	_phase = fposmod(_phase + speed * delta / stride_length, 1.0)
	if _gesture_t < 1.0:
		_gesture_t = minf(_gesture_t + delta / AvatarMotion.gesture_time(_gesture), 1.0)
	if _switch_t < 1.0:
		_switch_t = minf(_switch_t + delta / WS.FP_ARMS_SWITCH_TIME, 1.0)
	# Au plus bas, le nouveau bloc arrive dans la main.
	if _switch_t >= 0.5 and held != _wanted_held:
		_show_held(_wanted_held)
	var target_shade := WS.FP_ARMS_COVER_SHADE if m.get("covered", false) else 1.0
	_shade = move_toward(_shade, target_shade, WS.FP_ARMS_SHADE_SPEED * delta)
	_material.albedo_color = Color(_shade, _shade, _shade)
	if _glow_material != null:
		_glow_material.albedo_color = _material.albedo_color
	_bob["time"] = _time
	_bob["phase"] = _phase
	_bob["stride"] = _stride
	_bob["swim"] = _swim
	_bob["lower"] = sin(PI * _switch_t) if _switch_t < 1.0 else 0.0
	_apply_pose(pose(current_gesture(), _gesture_t, _bob))


func _show_held(id: int) -> void:
	held = id
	_held.visible = id != Blocks.AIR
	if id == Blocks.AIR:
		return
	var mesh := PasseurMesh.held_mesh(id)
	_held.mesh = mesh
	if Blocks.is_emissive(id):
		if _glow_material == null:
			_glow_material = _first_person(mesh.surface_get_material(0))
		_held.material_override = _glow_material
	else:
		_held.material_override = _material


## Pose du bras : `gesture` (0, WS.GESTURE_DIG, WS.GESTURE_PLACE) arrivé à
## `t` (fraction du geste), et `bob` : time (s), phase (cycle de pas, 0 à 1),
## stride (allure de marche, 0 à 1), swim (nage, 0 à 1), lower (main
## abaissée au changement de case, 0 à 1). Rend {"hand" : où est la main,
## "tilt" : bascule du bras (rad)}, dans le repère de la caméra à taille
## réelle.
static func pose(gesture: int, t: float, bob: Dictionary) -> Dictionary:
	var time := float(bob.get("time", 0.0))
	var a := TAU * float(bob.get("phase", 0.0))
	var stride := clampf(float(bob.get("stride", 0.0)), 0.0, 1.0)
	var swim := clampf(float(bob.get("swim", 0.0)), 0.0, 1.0)
	var lower := clampf(float(bob.get("lower", 0.0)), 0.0, 1.0)
	# Respiration du repos (même période que le Passeur), balancement au pas
	# (un rebond par pas : deux par cycle).
	var breath := sin(TAU * time / AvatarMotion.IDLE_BREATH_PERIOD)
	var hand := REST_HAND + Vector3(0.0, BREATH * breath, 0.0)
	hand += Vector3(SWAY.x * sin(a), -SWAY.y * absf(sin(a)), 0.0) * stride * (1.0 - swim)
	var tilt := Vector3(0.0, 0.0, SWAY.z * sin(a) * stride * (1.0 - swim))
	# Brasse : devant au début du cycle, ouverte vers l'arrière à mi-cycle.
	if swim > 0.0:
		hand += SWIM_BACK.lerp(SWIM_FRONT, 0.5 + 0.5 * cos(a)) * swim
	# Gestes (mêmes moments et même fondu que ceux du Passeur).
	if gesture == WS.GESTURE_DIG or gesture == WS.GESTURE_PLACE:
		t = clampf(t, 0.0, 1.0)
		var w := smoothstep(0.0, AvatarMotion.GESTURE_FADE_IN, t) * (1.0 - smoothstep(0.75, 1.0, t))
		var g := Vector3.ZERO
		if gesture == WS.GESTURE_DIG:
			var keys := AvatarMotion.DIG_KEYS
			if t < keys.x:
				g = DIG_RAISE * smoothstep(0.0, keys.x, t)
			else:
				g = DIG_RAISE.lerp(DIG_STRIKE, smoothstep(keys.x, keys.y, t))
		else:
			var keys := AvatarMotion.PLACE_KEYS
			g = PLACE_PUSH * smoothstep(0.0, keys.x, t) * (1.0 - smoothstep(keys.y, 1.0, t))
		hand += g * w
	hand += SWITCH_DROP * lower
	return {"hand": hand, "tilt": tilt}


## Bras à deux segments (épaule en `shoulder`, main visée `target`, coude du
## côté de `pole`) : [orientation de l'épaule, pliure du coude (rad)]. La
## main va aussi loin que le bras le permet.
static func reach(shoulder: Vector3, target: Vector3, pole: Vector3) -> Array:
	var a := PasseurMesh.UPPER_ARM
	var b := PasseurMesh.FOREARM
	var to := target - shoulder
	var d := clampf(to.length(), absf(a - b) + 0.001, a + b - 0.001)
	var dir := to.normalized()
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var bend := (pole - dir * pole.dot(dir)).normalized()
	var e := shoulder + dir * x + bend * sqrt(maxf(a * a - x * x, 0.0))
	var y_axis := (shoulder - e).normalized()
	var v := shoulder + dir * d - e
	var v_perp := v - y_axis * v.dot(y_axis)
	var z_axis := -v_perp.normalized()
	return [Basis(y_axis.cross(z_axis), y_axis, z_axis), atan2(v_perp.length(), -v.dot(y_axis))]


func _apply_pose(p: Dictionary) -> void:
	_root.position = SHOULDER_AT
	_root.rotation = p["tilt"]
	var hand: Vector3 = _root.transform.affine_inverse() * (p["hand"] as Vector3)
	var arm := reach(Vector3.ZERO, hand, ELBOW_POLE)
	_shoulder.basis = arm[0]
	_elbow.rotation = Vector3(arm[1], 0.0, 0.0)


## Triangles dessinés (manche, main et bloc tenu s'il y en a un).
func triangle_count() -> int:
	var n := 0
	for mi: MeshInstance3D in [_upper, _fore]:
		if mi.mesh != null:
			n += PasseurMesh.mesh_triangles(mi.mesh)
	if _held.visible:
		n += PasseurMesh.HELD_TRIANGLES
	return n


## Distances (repère du monde) entre `eye` et les sommets de la boîte de
## chaque pièce affichée : [la plus petite, la plus grande] (tests).
func distance_range(eye: Vector3) -> Vector2:
	var lo := INF
	var hi := 0.0
	for mi: MeshInstance3D in [_upper, _fore, _held]:
		if mi.mesh == null or not mi.visible:
			continue
		var box := mi.mesh.get_aabb()
		for i in 8:
			var d := eye.distance_to(mi.global_transform * box.get_endpoint(i))
			lo = minf(lo, d)
			hi = maxf(hi, d)
	return Vector2(lo, hi)


## Point de la main (repère du monde), au bout de l'avant-bras (tests).
func hand_global_position() -> Vector3:
	return _elbow.global_transform * Vector3(0.0, -PasseurMesh.FOREARM, 0.0)


## Point de la main dans le repère de la caméra, à taille réelle (sans la
## mise à l'échelle) : ce que l'on verrait d'un bras de vraie taille (tests).
func hand_unscaled_position() -> Vector3:
	return global_transform.affine_inverse() * hand_global_position()
