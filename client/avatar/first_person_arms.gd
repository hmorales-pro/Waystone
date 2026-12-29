class_name FirstPersonArms
extends Node3D
## Bras droit du joueur en vue subjective (jalon 8, client seul) : une vue
## discrète dans le coin en bas à droite de l'écran (au plus
## WS.FP_ARMS_MAX_SCREEN_SHARE de l'écran) : la manche et la main de son
## Passeur (ArmMesh), et la matière du bloc qu'il tient, posée dans la paume
## (MatterMesh : la même que dans la barre et dans la main des autres).
##
## Place à l'écran : le poignet est posé sur un point de l'écran
## (WS.FP_VIEW_ANCHOR : distance au bord droit et au haut, en hauteurs
## d'écran), à WS.FP_VIEW_DEPTH devant l'œil ; le bras sort par le coin.
## Il garde la même place et la même taille à l'écran quelle que soit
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
## baisse l'ambiance du ciel en conséquence. Ce matériau est celui de l'allure
## (Allure.matiere_vue), sinon la lumière du moteur (viewmodel.gdshader).
## Le Passeur en ombre seule projette l'ombre du joueur.
##
## Animations (pose) : fonctions pures, dérivées de celles du Passeur
## (AvatarMotion) : respiration au repos, balancement au pas, creuser et poser
## (gestes envoyés au serveur : BlockInteraction.action_sent), main qui
## sort de l'écran par la droite au changement de case, brasse à la nage.
##
## Outil : quand un outil du sac sert sur le bloc visé, il remplace ce qui est tenu
## le temps du geste (ToolMesh) ; celui que l'on a pris en main y reste, dans le poing,
## comme la longue-vue (ItemMesh.in_fist). Son effet est décidé par le serveur
## (ToolEffects). Une provision en main monte à la bouche avec elle ; la longue-vue
## monte à l'œil, puis le bras s'efface (look).

const VIEWMODEL_SHADER := preload("res://client/avatar/viewmodel.gdshader")

## Repère de la vue (x à droite, y en haut, -Z devant, à taille réelle, en
## blocs, pour la focale WS.FP_VIEW_FOV), d'origine le poignet au repos.
## L'avant-bras vient du bas à droite, de derrière l'œil, et pointe vers
## l'avant, la gauche et un peu le haut (FOREARM_DIR, du coude vers le
## poignet) ; sa manche (ArmMesh.LENGTH) sort toujours de l'écran. Pendant un
## geste, il bascule avec le poignet (FOREARM_FOLLOW : part de sa bascule).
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
## Se hisser : ce qu'il tient s'efface, la main se pose à plat sur le bord, puis pousse.
const HOIST_GRAB := Vector3(-0.015, -0.01, -0.1)
const HOIST_PUSH := Vector3(-0.015, -0.05, -0.05)
## Le vrai bord, quand on le connaît (Hoist.hands) : les deux mains s'y posent, puis poussent.
## Parts du geste où elles y viennent, puis le quittent ; celles où l'autre bras paraît, puis
## s'en va par le bas (blocs) : on ne le voit qu'alors ; du bord au poignet (en deçà,
## au-dessus), au milieu de la paume ; les coudes, sous l'œil et en dehors ; le bras s'allonge
## au plus d'autant ; et l'échelle, plus grande : si près, le plan proche le couperait.
const EDGE_PARTS := Vector4(0.02, 0.14, 0.33, 0.45)
const LEFT_PARTS := Vector4(0.0, 0.1, 0.6, 0.9)
const LEFT_DROP := 0.3
const EDGE_WRIST := Vector2(0.045, 0.034)
const EDGE_PALM_Z := 0.045
const EDGE_ELBOW := Vector3(0.36, -0.5, 0.02)
const EDGE_STRETCH := 2.2
const EDGE_SCALE := 0.45
## Changement de case : la main sort par le bas à droite (blocs), loin de la
## barre de blocs.
const SWITCH_DROP := Vector3(0.1, -0.12, 0.03)
## Orientation de la main par rapport à l'avant-bras (tangage, lacet, roulis ;
## rad) : bloc tenu (paume vers le haut, sous le bloc, doigts un peu relevés)
## ou main vide (paume vers le bas, dos de la main tourné vers l'œil, pouce
## vers le centre).
const HAND_HOLD := Vector3(0.1, 0.0, 0.2)
const HAND_REST := Vector3(0.0, 0.0, 1.9)
const HAND_FLAT := Vector3(-0.7, 0.0, 2.9)
## Ce qu'il tient : côté (blocs), position de son centre dans le repère de la
## main (posé sur la paume, entre le poignet et le bout des doigts). On le voit
## toujours comme son icône (BlockIcons) : de face et penché de HELD_VIEW_PITCH
## vers l'œil (rad), par rapport à la ligne qui va de l'œil à lui, quelle que
## soit sa place à l'écran. Il suit le poignet pendant les gestes.
const HELD_SIZE := 0.1
const HELD_AT := Vector3(0.0, 0.058, -0.07)
const HELD_VIEW_PITCH := 0.45
## Part affichée sous laquelle le bloc tenu ou l'outil ne se montre plus : à
## la fin de l'échange, l'arrondi laisse parfois une part infime (jamais tout à
## fait 0), qui rendrait la matrice du bloc impossible à inverser.
const SHARE_MIN := 0.001
## Outil dans le poing (ArmMesh.GRIP_AT) : la main se tourne de
## HAND_TOOL, le manche dressé, et se tient un peu plus à droite (TOOL_SHIFT) :
## la tête reste hors du milieu de l'écran, même carré. Le poignet casse moins
## à l'élan et plus au coup qu'à main nue (rad).
const HAND_TOOL := Vector3(0.0, 0.0, 1.35)
const TOOL_SHIFT := Vector3(0.03, 0.0, 0.0)
## La longue-vue monte devant l'œil.
const LOOK_LIFT := Vector3(-0.1, 0.12, 0.06)
const TOOL_RAISE_WRIST := 0.15
const TOOL_STRIKE_WRIST := -0.75
## Allure lissée (par seconde) : balancement et nage qui s'installent.
const BLEND := 8.0
## Lumière reçue : la direction du soleil n'est renvoyée aux matériaux que si
## elle a tourné de plus que cela (produit scalaire avec la dernière envoyée).
const LIGHT_DIRECTION_DOT := 0.99999

var appearance := {}
## Ce qui est affiché dans la main : id de bloc ou clé d'objet (Blocks.AIR : main vide).
var held: Variant = Blocks.AIR

var _lens: Node3D
var _frame: Node3D
var _fore: MeshInstance3D
var _hand: Node3D
var _hand_mesh: MeshInstance3D
var _held_pivot: Node3D
var _held: MeshInstance3D
var _tool: MeshInstance3D
## L'autre bras (le même, en miroir), le temps de se hisser.
var _left_fore: MeshInstance3D
var _left_hand: MeshInstance3D
## Où ses mains tiennent le bord (repère de la caméra, taille réelle : la gauche, la droite) ;
## vide : nulle part. Le haut du monde, dans ce repère ; à quel point elles y sont, et l'autre
## bras là.
var _edge := PackedVector3Array()
var _edge_up := Vector3.UP
var _edge_part := 0.0
var _left_part := 0.0
## Matériaux du bras : la manche, l'outil et ce qu'il tient ; et la main (la
## même lumière, plus l'ombre de ce qu'elle tient : held_shadow_transform).
var _material: ShaderMaterial
var _hand_material: ShaderMaterial
var _fp_parts := {}
var _wanted_held: Variant = Blocks.AIR
## L'outil du geste en cours, avant que la main ne reprenne celui qu'elle tient.
var _gesture_tool := ""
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
## Lumière envoyée en dernier aux deux matériaux ({} : à envoyer).
var _sent_light := {}
var _bob := {}
## Focale et taille de l'écran de la dernière mise en place (layout).
var _layout_fov := 0.0
var _layout_size := Vector2.ZERO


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
	_held.visible = false
	_held_pivot.add_child(_held)
	_tool = MeshInstance3D.new()
	_tool.name = "tool"
	_tool.visible = false
	_hand.add_child(_tool)
	_left_fore = MeshInstance3D.new()
	_left_fore.name = "sleeve_l"
	_left_hand = MeshInstance3D.new()
	_left_hand.name = "hand_l"
	_material = _view_material()
	_hand_material = _material.duplicate() as ShaderMaterial
	_hand_material.set_shader_parameter("held_shadow", 0.0)
	for mi: MeshInstance3D in [_fore, _hand_mesh, _held, _tool]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi: MeshInstance3D in [_fore, _held, _tool, _left_fore, _left_hand]:
		mi.material_override = _material
	_hand_mesh.material_override = _hand_material
	for mi: MeshInstance3D in [_left_fore, _left_hand]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		_frame.add_child(mi)
	apply_layout(WS.FP_VIEW_FOV, Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")))
	_apply_pose(pose(0, 1.0, {}))


## Matériau de la vue subjective, à ce bras seul : la matière des figures de
## l'allure, sinon celle du Passeur sous la lumière du moteur (style blocs,
## cubes, Compatibility).
static func _view_material() -> ShaderMaterial:
	var mat: ShaderMaterial = VisualSettings.allure().matiere_vue() if VisualSettings.relief() else null
	if mat != null:
		mat = mat.duplicate() as ShaderMaterial
	else:
		mat = ShaderMaterial.new()
		mat.shader = VIEWMODEL_SHADER
		match_material(mat, PasseurMesh.material())
	mat.render_priority = WS.FP_ARMS_RENDER_PRIORITY
	return mat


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
	_fore.mesh = _fp_parts[ArmMesh.SLEEVE]
	_left_fore.mesh = _fore.mesh
	_left_hand.mesh = _fp_parts[ArmMesh.REST]
	_set_hand_mesh()


# --- Place à l'écran -----------------------------------------------------------

## Point du poignet au repos dans le repère de la caméra (taille réelle) pour
## la focale WS.FP_VIEW_FOV et un écran de `view_size` pixels :
## WS.FP_VIEW_ANCHOR (depuis le bord droit et le haut, en hauteurs d'écran), à
## côté de la barre de blocs (Hud.hotbar_rect) ; remonté au-dessus d'elle si
## l'écran est trop étroit pour les deux, jamais plus haut que
## WS.FP_VIEW_HIGHEST.
static func anchor(view_size: Vector2) -> Vector3:
	var t := tan(deg_to_rad(WS.FP_VIEW_FOV) * 0.5)
	var h := maxf(view_size.y, 1.0)
	var aspect := view_size.x / h
	var bar := Hud.hotbar_rect(view_size)
	var beside := (view_size.x - bar.end.x) / h
	var from_top := WS.FP_VIEW_ANCHOR.y
	if beside < WS.FP_VIEW_ANCHOR.x + WS.FP_VIEW_REACH_LEFT:
		from_top = clampf(bar.position.y / h - WS.FP_VIEW_REACH_BELOW
			- WS.FP_VIEW_BAR_SLOPE * maxf(WS.FP_VIEW_ANCHOR.x - beside, 0.0), WS.FP_VIEW_HIGHEST, from_top)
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

## Ce qui est tenu (BlockInteraction.held_entry) : s'il change, la main sort de
## l'écran et revient avec le nouveau ; la dernière bouchée se finit d'abord.
func set_held(entry: Variant) -> void:
	_wanted_held = entry
	if not Items.same_entry(entry, held) and _switch_t >= 1.0 and not _eats_held():
		_switch_t = 0.0


## Il mange, et c'est ce qu'il tient.
func _eats_held() -> bool:
	return current_gesture() == WS.GESTURE_EAT and held is String and Items.food_value(held) > 0


func _holds() -> bool:
	return not Hotbar.is_empty_entry(held)


## Vrai si ce qu'il tient repose dans sa paume (pas dans son poing).
func _in_palm() -> bool:
	return _holds() and not ItemMesh.in_fist(held)


## Changement de case de la barre : la main sort puis revient.
func start_switch() -> void:
	_tool_left = 0.0
	if _switch_t >= 0.5:
		_switch_t = 0.0


func _show_held(entry: Variant) -> void:
	held = entry
	_set_block_shown(_in_palm())
	_set_hand_mesh()
	if _in_palm():
		_held.mesh = ItemMesh.of(entry)
	elif _holds() and _tool_left <= 0.0:
		_show_tool(entry)
		_tool_share = 1.0 # elle vient d'en bas avec lui
	elif _tool_left <= 0.0:
		_tool_share = 0.0


## Main ouverte sous le bloc tenu, au repos sans bloc, fermée sur un outil
## (`grips`).
func _set_hand_mesh(grips: bool = false) -> void:
	if _fp_parts.is_empty():
		return
	var hand := ArmMesh.HOLD if _in_palm() else ArmMesh.REST
	_hand_mesh.mesh = _fp_parts[ArmMesh.GRIP if grips else hand]


## Outil `key` prêt dans la main ("" : aucun), montré selon _tool_share.
func _show_tool(key: String) -> void:
	if key == tool:
		return
	tool = key
	_tool.mesh = ToolMesh.mesh(key) if not key.is_empty() else null


## Bloc affiché dans la main, avec son ombre sur elle.
func _set_block_shown(shown: bool) -> void:
	_held.visible = shown
	_hand_material.set_shader_parameter("held_shadow", 1.0 if shown else 0.0)


# --- Gestes et mouvement ----------------------------------------------------------

## Geste `gesture` (WS.GESTURES) : creuser, poser, approcher la main, manger, joué
## tout de suite, avec l'outil `with_tool` du sac ("" : à la main).
func play_gesture(gesture: int, with_tool: String = "") -> void:
	if AvatarMotion.gesture_time(gesture) <= 0.0:
		return
	_tool_left = 0.0
	if not with_tool.is_empty():
		_tool_left = AvatarMotion.gesture_time(gesture) + WS.FP_TOOL_LINGER
		_gesture_tool = with_tool
		if _tool_share <= 0.5 or tool.is_empty():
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
## l'œil : ambiance du ciel réduite), hoist (part du geste de se hisser), edge (où ses mains
## tiennent le bord, dans le monde : Hoist.hands), view (la caméra, dans le monde).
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
	# L'outil du geste, sinon celui qu'il tient ; un autre : le premier s'efface d'abord.
	var fist := _gesture_tool if _tool_left > 0.0 else (str(held) if _holds() and not _in_palm() else "")
	if not fist.is_empty() and fist != tool:
		_tool_share = move_toward(_tool_share, 0.5, delta / WS.FP_TOOL_SWITCH_TIME)
		if _tool_share <= 0.5:
			_show_tool(fist)
	else:
		_tool_share = move_toward(_tool_share, 0.0 if fist.is_empty() else 1.0, delta / WS.FP_TOOL_SWITCH_TIME)
	if _switch_t >= 1.0 and not Items.same_entry(held, _wanted_held) and not _eats_held():
		_switch_t = 0.0
	# Au plus bas, le nouveau bloc arrive dans la main.
	if _switch_t >= 0.5 and not Items.same_entry(held, _wanted_held) and not _eats_held():
		_show_held(_wanted_held)
	set_light(m.get("sun_direction", _sun_direction), 1.0 if m.get("sun_visible", true) else 0.0,
		WS.FP_ARMS_COVER_SHADE if m.get("covered", false) else 1.0, WS.FP_ARMS_SHADE_SPEED * delta)
	_bob["time"] = _time
	_bob["phase"] = _phase
	_bob["stride"] = _stride
	_bob["swim"] = _swim
	_bob["lower"] = sin(PI * _switch_t) if _switch_t < 1.0 else 0.0
	_bob["tool"] = _tool_share
	_bob["fed"] = _eats_held()
	_bob["look"] = m.get("look", 0.0)
	_bob["hoist"] = m.get("hoist", 0.0)
	_see_edge(m)
	_apply_pose(pose(current_gesture(), _gesture_t, _bob))


## Lumière reçue : direction du soleil (monde), soleil visible (0 à 1) et
## ambiance du ciel (0 à 1) visées, rejointes d'au plus `step` (1 : tout de
## suite). Envoyée aux matériaux seulement si elle a changé depuis la dernière
## fois.
func set_light(sun_direction: Vector3, sun: float, sky: float, step: float = 1.0) -> void:
	_sun_direction = sun_direction.normalized() if sun_direction.length_squared() > 0.0 else Vector3.UP
	_sun = move_toward(_sun, sun, step)
	_sky = move_toward(_sky, sky, step)
	if not _sent_light.is_empty() and is_equal_approx(_sent_light["sun"], _sun) \
			and is_equal_approx(_sent_light["sky"], _sky) \
			and (_sent_light["sun_direction"] as Vector3).dot(_sun_direction) >= LIGHT_DIRECTION_DOT:
		return
	_sent_light = {"sun": _sun, "sky": _sky, "sun_direction": _sun_direction}
	for mat: ShaderMaterial in [_material, _hand_material]:
		mat.set_shader_parameter("sun_direction", _sun_direction)
		mat.set_shader_parameter("sun_visibility", _sun)
		mat.set_shader_parameter("sky_visibility", _sky)


## Lumière reçue actuelle : {sun, sky, sun_direction} (tests).
func light_state() -> Dictionary:
	return {"sun": _sun, "sky": _sky, "sun_direction": _sun_direction}


## Pose du bras : `gesture` (0, ou un geste de WS.GESTURES) arrivé à `t`
## (fraction du geste), et `bob` : time (s), phase (cycle de pas, 0 à 1),
## stride (allure de marche, 0 à 1), swim (nage, 0 à 1), lower (main
## sortie au changement de case, 0 à 1), tool (0 : le bloc tenu dans la main,
## 1 : un outil, entre les deux l'échange), fed (il mange ce qu'il tient : on le voit
## jusqu'à la bouche), look (la longue-vue monte à l'œil, 0 à 1). Rend {"hand" : où est le poignet,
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
	var hoist := clampf(float(bob.get("hoist", 0.0)), 0.0, 1.0)
	var flat := smoothstep(0.0, 0.2, hoist) * (1.0 - smoothstep(0.75, 1.0, hoist))
	if flat > 0.0:
		hand = hand.lerp(HOIST_GRAB.lerp(HOIST_PUSH, smoothstep(0.25, 0.7, hoist)), flat)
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
		hand += g * w * (1.0 - flat)
		wrist += gw * w * (1.0 - flat)
	hand += SWITCH_DROP * lower + TOOL_SHIFT * tool_part * (1.0 - flat) + LOOK_LIFT * smoothstep(0.0, 1.0, float(bob.get("look", 0.0)))
	# Échange : le bloc rapetisse, puis l'outil grandit à sa place.
	var in_hand := 1.0 if bob.get("fed", false) else AvatarMotion.held_share(gesture, t)
	return {"hand": hand, "tilt": tilt, "wrist": wrist, "held": _shown_share(in_hand * (1.0 - 2.0 * tool_part) * (1.0 - flat)),
		"tool": _shown_share(in_hand * (2.0 * tool_part - 1.0) * (1.0 - flat)), "grip": tool_part, "flat": flat}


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
	_fore.transform = Transform3D(Basis(side, -along, fwd), wrist - along * ArmMesh.LENGTH)
	# La main dans l'axe de l'avant-bras, paume vers le haut (bloc tenu) ou
	# tournée vers le centre (main vide, outil), poignet cassé selon le geste.
	var grip := float(p.get("grip", 0.0)) if not tool.is_empty() else 0.0
	_set_hand_mesh(grip >= 0.5)
	var turn := (HAND_HOLD if _in_palm() else HAND_REST).lerp(HAND_TOOL, grip).lerp(HAND_FLAT, float(p.get("flat", 0.0)))
	_hand.position = wrist
	_hand.basis = Basis.looking_at(along, Vector3.UP) * Basis.from_euler(turn + Vector3(wrist_turn, 0.0, 0.0))
	var tool_share := float(p.get("tool", 0.0)) if not tool.is_empty() else 0.0
	_tool.visible = tool_share > 0.0
	if tool_share > 0.0:
		_tool.transform = Transform3D(Basis.from_scale(Vector3.ONE * tool_share), ArmMesh.GRIP_AT)
	var share := float(p.get("held", 1.0)) if _in_palm() else 0.0
	_set_block_shown(share > 0.0)
	_hold_edge()
	if share <= 0.0:
		return
	# Face à l'œil et penché vers lui (repère de la vue, sans la bascule du pas),
	# tourné avec le poignet.
	var block_dir := (_frame.position + wrist + _hand.basis * HELD_AT).normalized()
	var facing := Basis(Vector3.RIGHT, wrist_turn) * Basis.looking_at(block_dir, Vector3.UP) \
		* Basis(Vector3.RIGHT, HELD_VIEW_PITCH)
	_held_pivot.basis = _hand.basis.inverse() * facing * Basis.from_scale(Vector3.ONE * share)
	_hand_material.set_shader_parameter("held_from_model", held_shadow_transform())


## Le bord qu'il tient, vu de l'œil.
func _see_edge(m: Dictionary) -> void:
	var t := float(m.get("hoist", 0.0))
	var held_at: PackedVector3Array = m.get("edge", PackedVector3Array())
	var known := held_at.size() == 2
	_edge_part = smoothstep(EDGE_PARTS.x, EDGE_PARTS.y, t) * (1.0 - smoothstep(EDGE_PARTS.z, EDGE_PARTS.w, t)) if known else 0.0
	_left_part = smoothstep(LEFT_PARTS.x, LEFT_PARTS.y, t) * (1.0 - smoothstep(LEFT_PARTS.z, LEFT_PARTS.w, t)) if known else 0.0
	if known:
		var back := (m["view"] as Transform3D).affine_inverse()
		_edge = back * held_at
		_edge_up = back.basis * Vector3.UP


## Les deux mains sur le bord, à plat, doigts devant : là où il est vraiment ; l'autre bras fait
## comme le droit, en miroir. Le nœud grandit autour de l'œil : l'image est la même (en tête
## de fichier).
func _hold_edge() -> void:
	for mi: MeshInstance3D in [_left_fore, _left_hand]:
		mi.visible = _left_part > 0.0
	scale = Vector3.ONE * lerpf(WS.FP_ARMS_SCALE, EDGE_SCALE, smoothstep(0.0, 0.3, _edge_part))
	if _left_part <= 0.0:
		return
	_frame.rotation *= 1.0 - _edge_part
	var own_hand := _hand.transform.orthonormalized()
	var own_fore := _fore.transform
	var right := (_edge[1] - _edge[0]).normalized()
	var way := _edge_up.cross(right).normalized()
	for i in 2:
		var side := 1.0 if i == 1 else -1.0
		var hand := Transform3D(Basis(-right * side, -_edge_up, -way).orthonormalized(),
			_in_frame(_edge[i] - way * EDGE_WRIST.x + _edge_up * EDGE_WRIST.y))
		var elbow := Transform3D(Basis.IDENTITY, _in_frame(right * EDGE_ELBOW.x * side + _edge_up * EDGE_ELBOW.y - way * EDGE_ELBOW.z))
		var ahead := way
		if i == 0:
			hand = _flipped(hand)
			elbow = _flipped(elbow)
			ahead.x = -ahead.x
		hand = Transform3D(own_hand.basis.slerp(hand.basis, _edge_part), own_hand.origin.lerp(hand.origin, _edge_part))
		var fore := own_fore
		if _edge_part > 0.0:
			var from := own_fore.origin.lerp(elbow.origin, _edge_part)
			var along := hand.origin - from
			var long := clampf(along.length() / ArmMesh.LENGTH, 1.0, EDGE_STRETCH)
			along = along.normalized()
			var out := (-along).cross(ahead).normalized()
			fore = Transform3D(Basis(out, -along * long, out.cross(-along)), hand.origin - along * ArmMesh.LENGTH * long)
		if i == 1:
			_hand.transform = hand
			_fore.transform = fore
		else:
			var low := Vector3.DOWN * LEFT_DROP * (1.0 - _left_part)
			_left_hand.transform = _flipped(hand).translated(low)
			_left_fore.transform = _flipped(fore).translated(low)


## Une pose de la vue, vue dans un miroir debout devant l'œil.
func _flipped(t: Transform3D) -> Transform3D:
	var mirror := Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
	return Transform3D(mirror * t.basis, mirror * t.origin - Vector3(2.0 * _frame.position.x, 0.0, 0.0))


## Un point du repère de la caméra (taille réelle), dans celui de la vue (_frame droit).
func _in_frame(p: Vector3) -> Vector3:
	return Vector3(p.x / _lens.scale.x, p.y / _lens.scale.y, p.z) - _frame.position


## Le milieu de chaque paume, vu de l'œil à taille réelle : la gauche, la droite (tests).
func palms() -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi: MeshInstance3D in [_left_hand, _hand_mesh]:
		out.append(_relative(mi) * Vector3(0.0, 0.0, -EDGE_PALM_Z))
	return out


## Du repère du maillage de la main à celui de ce qu'elle tient (un cube de côté
## 1 centré en 0) : elle est à son ombre là où le rayon vers le soleil passe près
## de son cœur (le bras ne reçoit pas les ombres de la scène).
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
