class_name FirstPersonArms
extends Node3D
## Bras droit du joueur en vue subjective (jalon 8, client seul) : une vue
## discrète dans le coin en bas à droite de l'écran, comme dans les bons jeux
## à la première personne (au plus WS.FP_ARMS_MAX_SCREEN_SHARE de l'écran). La
## manche à la couleur de son manteau, à pans coupés et plis, avec le revers
## de sa tenue (Appearance.cuff_color, comme son Passeur), une main à doigts
## à sa peau
## (PasseurMesh.first_person_parts) et le bloc qu'il tient, posé dans la
## paume, avec l'allure du bloc posé dans le monde (même atlas, même
## peinture : held_block_mesh).
##
## Place à l'écran : le poignet est posé sur un point de l'écran
## (WS.FP_VIEW_ANCHOR : distance au bord droit et au haut, en hauteurs
## d'écran), à WS.FP_VIEW_DEPTH devant l'œil ; le bras sort par le bord
## droit. Il garde la même place et la même taille à l'écran quelle que soit
## la forme de la fenêtre (4:3, 16:9, 21:9…) et la focale (view_scale : il
## est posé pour la focale WS.FP_VIEW_FOV, puis étiré en largeur et en
## hauteur autour de l'œil, ce qui donne exactement la même image) :
## jamais sur la barre de blocs, jamais dans le tiers central de l'écran
## (vérifié par les tests, pour toutes les poses).
##
## Enfant de la caméra de tête. Le bras est construit à taille réelle devant
## l'œil, puis ce nœud est mis à l'échelle WS.FP_ARMS_SCALE autour de l'œil
## (l'origine de la caméra) : la caméra en voit exactement la même image (un
## point et son homothétique se projettent au même pixel), mais tout tient à
## l'intérieur du corps (rayon PLAYER_RADIUS) : le bras ne rentre jamais dans
## un mur, même collé à la paroi. Pas de seconde caméra.
##
## Lumière : il reçoit les lumières de la scène (soleil, lune, lanternes,
## ambiance) mais pas ses ombres (collé à l'œil, il serait dans celle de la
## tête du Passeur) ; le joueur lui dit si le soleil lui est caché et s'il est
## à couvert (Player.light_exposure), et le matériau coupe le soleil et
## baisse l'ambiance du ciel en conséquence (viewmodel_light.gdshaderinc).
## Le Passeur en ombre seule projette l'ombre du joueur.
##
## Animations (pose) : fonctions pures, dérivées de celles du Passeur
## (AvatarMotion) : respiration au repos, balancement au pas, creuser et poser
## (gestes envoyés au serveur : BlockInteraction.action_sent), main qui
## sort de l'écran par la droite au changement de case, brasse à la nage.
##
## Outil (jalon 10) : quand un outil du sac sert sur le bloc visé, il remplace
## le bloc tenu dans la main le temps du geste (ToolMesh). Affichage chez soi
## seulement : son effet est décidé par le serveur (ToolEffects).

const VIEWMODEL_SHADER := preload("res://client/avatar/viewmodel.gdshader")

## Repère de la vue (x à droite, y en haut, -Z devant, à taille réelle, en
## blocs, pour la focale WS.FP_VIEW_FOV), d'origine le poignet au repos.
## L'avant-bras vient du bas à droite, de derrière l'œil, et pointe vers
## l'avant, la gauche et un peu le haut (FOREARM_DIR, du coude vers le
## poignet) ; sa manche (PasseurMesh.FP_SLEEVE) sort toujours de l'écran par
## le bord droit. Pendant un geste, il bascule avec le poignet
## (FOREARM_FOLLOW : part de la bascule du poignet).
const REST_HAND := Vector3.ZERO
const FOREARM_DIR := Vector3(-0.35, 0.55, -0.75)
const FOREARM_FOLLOW := 0.5
## Respiration (blocs, la main monte et descend) ; balancement au pas (x : de
## côté, y : rebond, blocs ; z : bascule, rad) à pleine allure.
const BREATH := 0.004
const SWAY := Vector3(0.012, 0.01, 0.03)
## Brasse : la main va devant puis s'ouvre vers l'arrière et l'extérieur
## (décalages du poignet, blocs).
const SWIM_FRONT := Vector3(-0.02, 0.03, -0.05)
const SWIM_BACK := Vector3(0.05, -0.03, 0.04)
## Creuser : main levée et ramenée (élan, poignet cassé vers l'arrière), puis
## coup vers le bas et l'avant (poignet vers l'avant) ; poser : main poussée
## vers l'avant, le bloc incliné vers là où il va (blocs ; rad) ; approcher la
## main d'une bête : main tendue vers le centre, doigts vers l'avant, qui va et
## vient doucement (la manche reste coupée par le bord de l'écran) ; manger :
## main levée vers l'œil, poignet cassé vers l'arrière, qui s'écarte un peu à
## chaque bouchée.
const DIG_RAISE := Vector3(0.0, 0.07, 0.04)
const DIG_STRIKE := Vector3(-0.025, -0.05, -0.05)
const DIG_RAISE_WRIST := 0.3
const DIG_STRIKE_WRIST := -0.5
const PLACE_PUSH := Vector3(-0.015, 0.02, -0.07)
const PLACE_WRIST := -0.35
const TEND_PUSH := Vector3(-0.03, 0.015, -0.075)
const TEND_WRIST := -0.3
const TEND_STROKE := Vector3(0.012, 0.0, -0.006)
const EAT_LIFT := Vector3(-0.01, 0.05, 0.05)
const EAT_WRIST := 0.55
const EAT_BITE := Vector3(0.0, -0.012, -0.014)
const EAT_BITE_WRIST := -0.18
## Changement de case : la main sort par le bas à droite (blocs), loin de la
## barre de blocs.
const SWITCH_DROP := Vector3(0.1, -0.12, 0.03)
## Orientation de la main par rapport à l'avant-bras (tangage, lacet, roulis ;
## rad) : bloc tenu (paume vers le haut, sous le bloc, doigts un peu relevés)
## ou main vide (paume vers le bas, dos de la main tourné vers l'œil, pouce
## vers le centre).
const HAND_HOLD := Vector3(0.1, 0.0, 0.2)
const HAND_REST := Vector3(0.0, 0.0, 1.9)
## Bloc tenu : côté (blocs), position de son centre dans le repère de la main
## (posé sur la paume, entre le poignet et le bout des doigts). Il est
## toujours vu de trois quarts, comme une icône : tourné de HELD_VIEW_YAW
## autour de sa verticale et penché de HELD_VIEW_PITCH vers l'œil (rad), par
## rapport à la ligne qui va de l'œil au bloc ; on en voit le dessus et deux
## côtés, quelle que soit sa place à l'écran. Il suit le poignet pendant les
## gestes.
const HELD_SIZE := 0.085
const HELD_AT := Vector3(0.0, 0.055, -0.07)
const HELD_VIEW_PITCH := 0.45
const HELD_VIEW_YAW := PI / 4.0
## Part affichée sous laquelle le bloc tenu ou l'outil ne se montre plus : à
## la fin de l'échange, l'arrondi laisse parfois une part infime (jamais tout à
## fait 0), qui rendrait la matrice du bloc impossible à inverser.
const SHARE_MIN := 0.001
## Outil dans le poing (PasseurMesh.FP_GRIP_AT) : la main se tourne de
## HAND_TOOL, le manche dressé, et se tient un peu plus à droite (TOOL_SHIFT) :
## la tête reste hors du milieu de l'écran, même carré. Le poignet casse moins
## à l'élan et plus au coup qu'à main nue (rad).
const HAND_TOOL := Vector3(0.0, 0.0, 1.35)
const TOOL_SHIFT := Vector3(0.03, 0.0, 0.0)
const TOOL_RAISE_WRIST := 0.15
const TOOL_STRIKE_WRIST := -0.75
## Allure lissée (par seconde) : balancement et nage qui s'installent.
const BLEND := 8.0
## Lumière reçue : la direction du soleil n'est renvoyée aux matériaux que si
## elle a tourné de plus que cela (produit scalaire avec la dernière envoyée).
const LIGHT_DIRECTION_DOT := 0.99999

var appearance := {}
## Bloc affiché dans la main (Blocks.AIR : main vide).
var held := Blocks.AIR

var _lens: Node3D
var _frame: Node3D
var _fore: MeshInstance3D
var _hand: Node3D
var _hand_mesh: MeshInstance3D
var _held_pivot: Node3D
var _held: MeshInstance3D
var _tool: MeshInstance3D
## Matériaux du bras : la manche, et la main (la même lumière, plus l'ombre
## du bloc tenu : held_shadow_transform).
var _material: ShaderMaterial
var _hand_material: ShaderMaterial
var _fp_parts := {}
var _wanted_held := Blocks.AIR
var _gesture := 0
var _gesture_t := 1.0
## Changement de case : fraction (1 : fini).
var _switch_t := 1.0
## Outil : clé de celui de la main, part de l'échange (0 : le bloc tenu ; 1 :
## l'outil) et temps qui lui reste (s).
var tool := ""
var _tool_share := 0.0
var _tool_left := 0.0
var _time := 0.0
var _phase := 0.0
var _stride := 0.0
var _swim := 0.0
## Soleil visible (0 à 1) et ambiance du ciel (WS.FP_ARMS_COVER_SHADE à 1),
## lissés ; direction du soleil (monde).
var _sun := 1.0
var _sky := 1.0
var _sun_direction := Vector3.UP
## Matériaux du bras et du bloc tenu (refaits avec le bloc tenu) et lumière
## qui leur a été envoyée en dernier ({} : à envoyer).
var _mats: Array[Material] = []
var _sent_light := {}
var _bob := {}
## Focale et taille de l'écran de la dernière mise en place (layout).
var _layout_fov := 0.0
var _layout_size := Vector2.ZERO

## Maillages des blocs tenus (id -> Mesh) et matériaux de vue subjective
## (id d'instance du matériau d'origine -> copie) : au plus un par bloc et par
## matériau de la bibliothèque, partagés.
static var _block_meshes := {}
static var _view_materials := {}
## Matériaux du bloc tenu qui ne sont pas de la vue subjective (ancien style,
## verre) : [matériau, couleur d'origine] ; leur couleur est assombrie à
## l'ombre à la place.
static var _fallback := {}


func _init() -> void:
	name = "BrasSubjectifs"
	scale = Vector3.ONE * WS.FP_ARMS_SCALE
	_lens = Node3D.new()
	_lens.name = "Focale"
	add_child(_lens)
	_frame = Node3D.new()
	_frame.name = "Vue"
	_lens.add_child(_frame)
	_fore = MeshInstance3D.new()
	_fore.name = "sleeve"
	_frame.add_child(_fore)
	_hand = Node3D.new()
	_hand.name = "hand_r"
	_frame.add_child(_hand)
	_hand_mesh = MeshInstance3D.new()
	_hand_mesh.name = "hand"
	_hand.add_child(_hand_mesh)
	_held_pivot = Node3D.new()
	_held_pivot.name = "held_pivot"
	_held_pivot.position = HELD_AT
	_hand.add_child(_held_pivot)
	_held = MeshInstance3D.new()
	_held.name = "held"
	_held.scale = Vector3.ONE * HELD_SIZE
	_held.position = -Vector3.ONE * HELD_SIZE * 0.5 # le maillage du bloc va de 0 à 1
	_held.visible = false
	_held_pivot.add_child(_held)
	_tool = MeshInstance3D.new()
	_tool.name = "tool"
	_tool.visible = false
	_hand.add_child(_tool)
	_material = ShaderMaterial.new()
	_material.shader = VIEWMODEL_SHADER
	_material.render_priority = WS.FP_ARMS_RENDER_PRIORITY
	match_material(_material, PasseurMesh.material())
	_hand_material = _material.duplicate() as ShaderMaterial
	_hand_material.set_shader_parameter("held_shadow", 0.0)
	for mi: MeshInstance3D in [_fore, _hand_mesh, _held, _tool]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fore.material_override = _material
	_tool.material_override = _material
	_hand_mesh.material_override = _hand_material
	_collect_materials()
	apply_layout(WS.FP_VIEW_FOV, Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")))
	_apply_pose(pose(0, 1.0, {}))


## Règle le matériau de vue subjective `view` comme le matériau du Passeur
## `src` (rugosité, spéculaire, liseré) : même lumière, même couleur que le
## Passeur vu en troisième personne.
static func match_material(view: ShaderMaterial, src: BaseMaterial3D) -> void:
	view.set_shader_parameter("roughness_value", src.roughness)
	view.set_shader_parameter("view_specular", src.metallic_specular)
	view.set_shader_parameter("view_rim", src.rim if src.rim_enabled else 0.0)
	view.set_shader_parameter("view_rim_tint", src.rim_tint)


## Pièces et couleurs de l'apparence `a` (celle du joueur local).
func setup(a: Dictionary) -> void:
	appearance = a
	_fp_parts = PasseurMesh.first_person_parts(a)
	_fore.mesh = _fp_parts["sleeve"]
	_set_hand_mesh()


# --- Place à l'écran -----------------------------------------------------------

## Point du poignet au repos dans le repère de la caméra (taille réelle) pour
## la focale WS.FP_VIEW_FOV et un écran de `view_size` pixels :
## WS.FP_VIEW_ANCHOR (depuis le bord droit et le haut, en hauteurs d'écran),
## remonté si l'écran est si bas ou si étroit que le bras toucherait la barre
## de blocs (Hud.hotbar_rect), jamais au-dessus de WS.FP_VIEW_HIGHEST.
static func anchor(view_size: Vector2) -> Vector3:
	var t := tan(deg_to_rad(WS.FP_VIEW_FOV) * 0.5)
	var h := maxf(view_size.y, 1.0)
	var aspect := view_size.x / h
	var bar := Hud.hotbar_rect(view_size)
	var under := maxf(WS.FP_VIEW_ANCHOR.x - (view_size.x - bar.end.x) / h, 0.0)
	var from_top := clampf(bar.position.y / h - WS.FP_VIEW_REACH_BELOW - WS.FP_VIEW_BAR_SLOPE * under,
		WS.FP_VIEW_HIGHEST, WS.FP_VIEW_ANCHOR.y)
	var ndc := Vector2(1.0 - 2.0 * WS.FP_VIEW_ANCHOR.x / aspect, 1.0 - 2.0 * from_top)
	return Vector3(ndc.x * t * aspect, ndc.y * t, -1.0) * WS.FP_VIEW_DEPTH


## Étirement du bras (largeur et hauteur, autour de l'œil) pour la focale
## `fov` (degrés) : la même image qu'avec WS.FP_VIEW_FOV.
static func view_scale(fov: float) -> float:
	return tan(deg_to_rad(fov) * 0.5) / tan(deg_to_rad(WS.FP_VIEW_FOV) * 0.5)


## Met la vue en place pour la focale `fov` et un écran de `view_size` pixels.
func apply_layout(fov: float, view_size: Vector2) -> void:
	if fov == _layout_fov and view_size == _layout_size:
		return
	_layout_fov = fov
	_layout_size = view_size
	_frame.position = anchor(view_size)
	var k := view_scale(fov)
	_lens.scale = Vector3(k, k, 1.0)


## Mise en place d'après la caméra parente et la taille de l'écran.
func _refresh_layout() -> void:
	var cam := get_parent() as Camera3D
	if cam == null or not is_inside_tree():
		return
	apply_layout(cam.fov, get_viewport().get_visible_rect().size)


# --- Bloc tenu --------------------------------------------------------------------

## Bloc tenu (BlockInteraction.held_block) : s'il change, la main sort de
## l'écran et revient avec le nouveau.
func set_held(id: int) -> void:
	_wanted_held = id
	if id != held and _switch_t >= 1.0:
		_switch_t = 0.0


## Changement de case de la barre : la main sort puis revient.
func start_switch() -> void:
	_tool_left = 0.0
	if _switch_t >= 0.5:
		_switch_t = 0.0


## Maillage du bloc `id` tenu en main : le cube du bloc tel que le monde le
## dessine (même bibliothèque, mêmes tuiles de l'atlas, faces et cadre
## compris), de 0 à 1 sur chaque axe, avec les matériaux de la vue subjective
## (view_material). Calculé une fois par bloc.
static func held_block_mesh(id: int) -> Mesh:
	if not _block_meshes.has(id):
		var buffer := VoxelBuffer.new()
		buffer.create(3, 3, 3) # le mesher demande une bordure vide d'une cellule
		buffer.set_voxel(id, 1, 1, 1, VoxelBuffer.CHANNEL_TYPE)
		var mesher := VoxelMesherBlocky.new()
		mesher.library = BlockLibrary.get_shared_library()
		var mesh := mesher.build_mesh(buffer, BlockLibrary.get_shared_materials()) as ArrayMesh
		if mesh != null:
			for s in mesh.get_surface_count():
				mesh.surface_set_material(s, view_material(mesh.surface_get_material(s)))
		_block_meshes[id] = mesh
	return _block_meshes[id]


## Matériau de vue subjective tiré d'un matériau de la bibliothèque : la
## peinture du terrain avec la lumière de la vue subjective (style mid-poly,
## MidPolyStyle.viewmodel_copy) ; sinon (ancien style, verre) une copie sans
## ombres reçues, dessinée pleine après le reste, assombrie à l'ombre par sa
## couleur. Une copie par matériau d'origine.
static func view_material(src: Material) -> Material:
	if src == null:
		return null
	var key := src.get_instance_id()
	if not _view_materials.has(key):
		var copy: Material = MidPolyStyle.viewmodel_copy(src)
		if copy == null and src is BaseMaterial3D:
			var fp := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
			fp.disable_receive_shadows = true
			if fp.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				fp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fp.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
			fp.render_priority = WS.FP_ARMS_RENDER_PRIORITY
			_fallback[fp.get_instance_id()] = [fp, fp.albedo_color]
			copy = fp
		_view_materials[key] = copy if copy != null else src
	return _view_materials[key]


func _show_held(id: int) -> void:
	held = id
	_set_block_shown(id != Blocks.AIR)
	_set_hand_mesh()
	if id != Blocks.AIR:
		_held.mesh = held_block_mesh(id)
	_collect_materials()


## Main ouverte sous le bloc tenu, au repos sans bloc, fermée sur un outil
## (`grips`).
func _set_hand_mesh(grips: bool = false) -> void:
	if _fp_parts.is_empty():
		return
	var hand := PasseurMesh.FP_HAND_HOLD if held != Blocks.AIR else PasseurMesh.FP_HAND_REST
	_hand_mesh.mesh = _fp_parts[PasseurMesh.FP_HAND_GRIP if grips else hand]


## Outil `key` prêt dans la main ("" : aucun) ; il ne s'y montre que le temps
## d'un geste (_tool_share).
func _show_tool(key: String) -> void:
	if key == tool:
		return
	tool = key
	_tool.mesh = ToolMesh.mesh(key) if not key.is_empty() else null


## Bloc affiché dans la main, avec son ombre sur elle.
func _set_block_shown(shown: bool) -> void:
	_held.visible = shown
	_hand_material.set_shader_parameter("held_shadow", 1.0 if shown else 0.0)


## Matériaux du bras et du bloc tenu ; la lumière leur sera renvoyée.
func _collect_materials() -> void:
	_mats = [_material, _hand_material]
	if _held.mesh != null:
		for s in _held.mesh.get_surface_count():
			_mats.append(_held.mesh.surface_get_material(s))
	_sent_light = {}


# --- Gestes et mouvement ----------------------------------------------------------

## Geste `gesture` (WS.GESTURES) : creuser, poser, approcher la main, manger, joué
## tout de suite, avec l'outil `with_tool` du sac ("" : à la main).
func play_gesture(gesture: int, with_tool: String = "") -> void:
	if AvatarMotion.gesture_time(gesture) <= 0.0:
		return
	_tool_left = 0.0
	if not with_tool.is_empty():
		_tool_left = AvatarMotion.gesture_time(gesture) + WS.FP_TOOL_LINGER
		_show_tool(with_tool)
	if gesture == _gesture and _gesture_t < Passeur.GESTURE_RESTART:
		return
	_gesture = gesture
	_gesture_t = 0.0


func current_gesture() -> int:
	return _gesture if _gesture_t < 1.0 else 0


## Une image. `m` : velocity (Vector3), on_ground, in_water, flying,
## sun_direction (Vector3, monde, vers le soleil), sun_visible (le soleil
## éclaire l'œil : aucun bloc ne le cache), covered (un bloc au-dessus de
## l'œil : ambiance du ciel réduite).
func update_motion(delta: float, m: Dictionary) -> void:
	delta = clampf(delta, 0.0, Passeur.MAX_STEP)
	_refresh_layout()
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
	_tool_left = maxf(_tool_left - delta, 0.0)
	_tool_share = move_toward(_tool_share, 1.0 if _tool_left > 0.0 else 0.0, delta / WS.FP_TOOL_SWITCH_TIME)
	# Au plus bas, le nouveau bloc arrive dans la main.
	if _switch_t >= 0.5 and held != _wanted_held:
		_show_held(_wanted_held)
	set_light(m.get("sun_direction", _sun_direction), 1.0 if m.get("sun_visible", true) else 0.0,
		WS.FP_ARMS_COVER_SHADE if m.get("covered", false) else 1.0, WS.FP_ARMS_SHADE_SPEED * delta)
	_bob["time"] = _time
	_bob["phase"] = _phase
	_bob["stride"] = _stride
	_bob["swim"] = _swim
	_bob["lower"] = sin(PI * _switch_t) if _switch_t < 1.0 else 0.0
	_bob["tool"] = _tool_share
	_apply_pose(pose(current_gesture(), _gesture_t, _bob))


## Lumière reçue : direction du soleil (monde), soleil visible (0 à 1) et
## ambiance du ciel (0 à 1) visées, rejointes d'au plus `step` (1 : tout de
## suite). Réglée sur le matériau du bras et ceux du bloc tenu, seulement
## si elle a changé depuis le dernier envoi (ou si le bloc tenu a changé).
func set_light(sun_direction: Vector3, sun: float, sky: float, step: float = 1.0) -> void:
	_sun_direction = sun_direction.normalized() if sun_direction.length_squared() > 0.0 else Vector3.UP
	_sun = move_toward(_sun, sun, step)
	_sky = move_toward(_sky, sky, step)
	if not _sent_light.is_empty() and is_equal_approx(_sent_light["sun"], _sun) \
			and is_equal_approx(_sent_light["sky"], _sky) \
			and (_sent_light["sun_direction"] as Vector3).dot(_sun_direction) >= LIGHT_DIRECTION_DOT:
		return
	_sent_light = {"sun": _sun, "sky": _sky, "sun_direction": _sun_direction}
	for mat in _mats:
		if mat is ShaderMaterial:
			var sm := mat as ShaderMaterial
			sm.set_shader_parameter("sun_direction", _sun_direction)
			sm.set_shader_parameter("sun_visibility", _sun)
			sm.set_shader_parameter("sky_visibility", _sky)
		elif mat != null and _fallback.has(mat.get_instance_id()):
			# Ancien style : pas de lumière à part, la couleur s'assombrit.
			var entry: Array = _fallback[mat.get_instance_id()]
			var shade := lerpf(WS.FP_ARMS_COVER_SHADE, 1.0, minf(_sun, _sky))
			var base: Color = entry[1]
			(entry[0] as BaseMaterial3D).albedo_color = Color(base.r * shade, base.g * shade, base.b * shade, base.a)


## Lumière reçue actuelle : {sun, sky, sun_direction} (tests).
func light_state() -> Dictionary:
	return {"sun": _sun, "sky": _sky, "sun_direction": _sun_direction}


## Pose du bras : `gesture` (0, ou un geste de WS.GESTURES) arrivé à `t`
## (fraction du geste), et `bob` : time (s), phase (cycle de pas, 0 à 1),
## stride (allure de marche, 0 à 1), swim (nage, 0 à 1), lower (main
## sortie au changement de case, 0 à 1), tool (0 : le bloc tenu dans la main,
## 1 : un outil, entre les deux l'échange). Rend {"hand" : où est le poignet,
## "tilt" : bascule du bras (rad), "wrist" : poignet cassé vers l'arrière
## (positif) ou vers l'avant (rad), "held" : part affichée du bloc tenu
## (AvatarMotion.held_share), "tool" : celle de l'outil, "grip" : l'échange,
## tel que reçu}, dans le repère de la vue.
static func pose(gesture: int, t: float, bob: Dictionary) -> Dictionary:
	var time := float(bob.get("time", 0.0))
	var a := TAU * float(bob.get("phase", 0.0))
	var stride := clampf(float(bob.get("stride", 0.0)), 0.0, 1.0)
	var swim := clampf(float(bob.get("swim", 0.0)), 0.0, 1.0)
	var lower := clampf(float(bob.get("lower", 0.0)), 0.0, 1.0)
	var tool_part := clampf(float(bob.get("tool", 0.0)), 0.0, 1.0)
	# Respiration du repos (même période que le Passeur), balancement au pas
	# (un rebond par pas : deux par cycle).
	var breath := sin(TAU * time / AvatarMotion.IDLE_BREATH_PERIOD)
	var hand := REST_HAND + Vector3(0.0, BREATH * breath, 0.0)
	hand += Vector3(SWAY.x * sin(a), -SWAY.y * absf(sin(a)), 0.0) * stride * (1.0 - swim)
	var tilt := Vector3(0.0, 0.0, SWAY.z * sin(a) * stride * (1.0 - swim))
	var wrist := 0.0
	# Brasse : devant au début du cycle, ouverte vers l'arrière à mi-cycle.
	if swim > 0.0:
		hand += SWIM_BACK.lerp(SWIM_FRONT, 0.5 + 0.5 * cos(a)) * swim
	# Gestes (mêmes moments et même fondu que ceux du Passeur).
	if AvatarMotion.gesture_time(gesture) > 0.0:
		t = clampf(t, 0.0, 1.0)
		var w := smoothstep(0.0, AvatarMotion.GESTURE_FADE_IN, t) * (1.0 - smoothstep(0.75, 1.0, t))
		var g := Vector3.ZERO
		var gw := 0.0
		if gesture == WS.GESTURE_DIG:
			var keys := AvatarMotion.DIG_KEYS
			var raise := lerpf(DIG_RAISE_WRIST, TOOL_RAISE_WRIST, tool_part)
			if t < keys.x:
				var u := smoothstep(0.0, keys.x, t)
				g = DIG_RAISE * u
				gw = raise * u
			else:
				var u := smoothstep(keys.x, keys.y, t)
				g = DIG_RAISE.lerp(DIG_STRIKE, u)
				gw = lerpf(raise, lerpf(DIG_STRIKE_WRIST, TOOL_STRIKE_WRIST, tool_part), u)
		elif gesture == WS.GESTURE_TEND:
			var u := AvatarMotion.tend_reach(t)
			g = TEND_PUSH * u + TEND_STROKE * AvatarMotion.tend_stroke(t)
			gw = TEND_WRIST * u
		elif gesture == WS.GESTURE_EAT:
			var u := AvatarMotion.eat_reach(t)
			var bite := AvatarMotion.eat_bite(t) * u
			g = EAT_LIFT * u + EAT_BITE * bite
			gw = EAT_WRIST * u + EAT_BITE_WRIST * bite
		else:
			var keys := AvatarMotion.PLACE_KEYS
			var u := smoothstep(0.0, keys.x, t) * (1.0 - smoothstep(keys.y, 1.0, t))
			g = PLACE_PUSH * u
			gw = PLACE_WRIST * u
		hand += g * w
		wrist += gw * w
	hand += SWITCH_DROP * lower + TOOL_SHIFT * tool_part
	# Échange : le bloc rapetisse, puis l'outil grandit à sa place.
	var in_hand := AvatarMotion.held_share(gesture, t)
	return {"hand": hand, "tilt": tilt, "wrist": wrist, "held": _shown_share(in_hand * (1.0 - 2.0 * tool_part)),
		"tool": _shown_share(in_hand * (2.0 * tool_part - 1.0)), "grip": tool_part}


## Part affichée (0 à 1), 0 sous SHARE_MIN.
static func _shown_share(share: float) -> float:
	return minf(share, 1.0) if share >= SHARE_MIN else 0.0


func _apply_pose(p: Dictionary) -> void:
	_frame.rotation = p["tilt"]
	var wrist_turn := float(p.get("wrist", 0.0))
	# Avant-bras : du coude (hors de l'écran) au poignet, basculé avec lui
	# autour de l'axe x de la vue.
	var along := (Basis(Vector3.RIGHT, wrist_turn * FOREARM_FOLLOW) * FOREARM_DIR).normalized()
	var wrist: Vector3 = p["hand"]
	var side := along.cross(Vector3.UP).normalized()
	var fwd := side.cross(-along).normalized()
	# Manche le long de -Y (du coude, à l'origine, au poignet).
	_fore.transform = Transform3D(Basis(side, -along, fwd), wrist - along * PasseurMesh.FP_SLEEVE)
	# La main dans l'axe de l'avant-bras, paume vers le haut (bloc tenu) ou
	# tournée vers le centre (main vide, outil), poignet cassé selon le geste.
	var grip := float(p.get("grip", 0.0)) if not tool.is_empty() else 0.0
	_set_hand_mesh(grip >= 0.5)
	var turn := (HAND_HOLD if held != Blocks.AIR else HAND_REST).lerp(HAND_TOOL, grip)
	_hand.position = wrist
	_hand.basis = Basis.looking_at(along, Vector3.UP) * Basis.from_euler(turn + Vector3(wrist_turn, 0.0, 0.0))
	var tool_share := float(p.get("tool", 0.0)) if not tool.is_empty() else 0.0
	_tool.visible = tool_share > 0.0
	if tool_share > 0.0:
		_tool.transform = Transform3D(Basis.from_scale(Vector3.ONE * tool_share), PasseurMesh.FP_GRIP_AT)
	var share := float(p.get("held", 1.0)) if held != Blocks.AIR else 0.0
	_set_block_shown(share > 0.0)
	if share <= 0.0:
		return
	# Bloc tenu de trois quarts face à l'œil (repère de la vue, sans la
	# bascule du pas), tourné avec le poignet.
	var block_dir := (_frame.position + wrist + _hand.basis * HELD_AT).normalized()
	var facing := Basis(Vector3.RIGHT, wrist_turn) * Basis.looking_at(block_dir, Vector3.UP) \
		* Basis(Vector3.RIGHT, HELD_VIEW_PITCH) * Basis(Vector3.UP, HELD_VIEW_YAW)
	_held_pivot.basis = _hand.basis.inverse() * facing * Basis.from_scale(Vector3.ONE * share)
	_hand_material.set_shader_parameter("held_from_model", held_shadow_transform())


## Du repère du maillage de la main à celui du bloc tenu (cube de 0 à 1) :
## la main est à l'ombre du bloc là où le rayon vers le soleil le traverse,
## comme celle du Passeur (le bras ne reçoit pas les ombres de la scène).
func held_shadow_transform() -> Transform3D:
	return (_held_pivot.transform * _held.transform).affine_inverse() * _hand_mesh.transform


# --- Mesures (tests) ---------------------------------------------------------------

func _parts() -> Array[MeshInstance3D]:
	return [_fore, _hand_mesh, _held, _tool]


## Triangles dessinés (manche, main, bloc tenu ou outil s'il y en a un).
func triangle_count() -> int:
	var n := 0
	for mi in _parts():
		if mi.mesh != null and mi.visible:
			n += PasseurMesh.mesh_triangles(mi.mesh)
	return n


## Transformation d'un nœud du bras dans le repère de ce nœud (la caméra, à
## taille réelle), sans passer par l'arbre de scène.
func _relative(node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n := node
	while n != null and n != self:
		xf = n.transform * xf
		n = n.get_parent() as Node3D
	return xf


## Coins de la boîte de chaque pièce affichée, dans le repère de la caméra à
## taille réelle.
func _corners() -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi in _parts():
		if mi.mesh == null or not mi.visible:
			continue
		var box := mi.mesh.get_aabb()
		var xf := _relative(mi)
		for i in 8:
			out.append(xf * box.get_endpoint(i))
	return out


## Triangles du bras à l'écran (pixels, trois points par triangle) pour un
## écran de `view_size` pixels et la focale `fov` (degrés) : toutes les faces
## des pièces affichées, projetées. Un sommet derrière l'œil (jamais attendu)
## rend une liste vide.
func screen_triangles(view_size: Vector2, fov: float) -> PackedVector2Array:
	var t := tan(deg_to_rad(fov) * 0.5)
	var aspect := view_size.x / view_size.y
	var out := PackedVector2Array()
	for mi in _parts():
		if mi.mesh == null or not mi.visible:
			continue
		var xf := _relative(mi)
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
				else PackedInt32Array()
			var n := idx.size() if not idx.is_empty() else verts.size()
			for i in n:
				var p := xf * verts[idx[i] if not idx.is_empty() else i]
				if p.z >= 0.0:
					return PackedVector2Array()
				var ndc := Vector2(p.x / (-p.z * t * aspect), p.y / (-p.z * t))
				out.append(Vector2((ndc.x + 1.0) * 0.5 * view_size.x, (1.0 - ndc.y) * 0.5 * view_size.y))
	return out


## Rectangle de l'écran couvert par le bras (screen_triangles), limité à
## l'écran ; vide si rien ne s'y voit.
func screen_rect(view_size: Vector2, fov: float) -> Rect2:
	var pts := screen_triangles(view_size, fov)
	if pts.is_empty():
		return Rect2()
	var lo := pts[0]
	var hi := pts[0]
	for q in pts:
		lo = lo.min(q)
		hi = hi.max(q)
	return Rect2(lo, hi - lo).intersection(Rect2(Vector2.ZERO, view_size))


## Distances (repère du monde) entre `eye` et les sommets de la boîte de
## chaque pièce affichée : [la plus petite, la plus grande] (tests).
func distance_range(eye: Vector3) -> Vector2:
	var lo := INF
	var hi := 0.0
	for mi in _parts():
		if mi.mesh == null or not mi.visible:
			continue
		var box := mi.mesh.get_aabb()
		for i in 8:
			var d := eye.distance_to(mi.global_transform * box.get_endpoint(i))
			lo = minf(lo, d)
			hi = maxf(hi, d)
	return Vector2(lo, hi)


## Plus petite profondeur (le long du regard, repère de la caméra à taille
## réelle) des boîtes des pièces affichées (tests : au-delà du plan proche).
func nearest_depth() -> float:
	var lo := INF
	for p in _corners():
		lo = minf(lo, -p.z)
	return lo


## Point du poignet (repère du monde) (tests).
func hand_global_position() -> Vector3:
	return _hand.global_position


## Point du poignet dans le repère de la caméra, à taille réelle (sans la
## mise à l'échelle) : ce que l'on verrait d'un bras de vraie taille (tests).
func hand_unscaled_position() -> Vector3:
	return _relative(_hand).origin


## Matériaux du bras et du bloc tenu (tests).
func materials() -> Array[Material]:
	return _mats.duplicate()
