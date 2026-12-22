class_name PasseurMesh
extends RefCounted
## Maillages du Passeur (jalon 7) : un corps mid-poly en pièces rigides,
## construites par code (comme PropMeshes), sans squelette ni peau qui se
## déforme. Chaque pièce est un maillage à facettes (normales plates) dont
## l'origine est son articulation ; Passeur les accroche à des pivots que
## AvatarMotion fait tourner.
##
## Deux versions : détaillée (WS.AVATAR_TRIANGLES_MIN à MAX triangles) et
## simplifiée (au plus WS.AVATAR_FAR_TRIANGLES_MAX), au-delà de
## avatar_lod_distance (WS.QUALITY_PRESETS). Mêmes pivots : les animations ne
## changent pas d'une version à l'autre. Les pièces d'un même pivot sont
## fusionnées en un seul maillage (un appel de dessin) : bassin et sacoche,
## tronc et tour de cou, tête et cheveux ; la version simplifiée n'a pas les
## pans de l'écharpe (pièces vides, masquées par Passeur).
##
## Le souvenir porté (jalon 9, clé d'apparence « souvenir ») est fusionné
## dans le maillage de son pivot (tête : chapeau, plume ; tronc : gland,
## brin de mousse, collier), de près seulement : au loin, il est caché (le
## chapeau remplace le bonnet dans les deux versions). Le brin de mousse
## luisante brille sans surface de plus (un appel de dessin par pièce) : le
## tronc qui le porte prend souvenir_glow_material, dont la lueur se lit
## dans une texture par les UV des sommets (chaque surface porte son
## matériau, set_surface_materials).
##
## Les maillages sont gardés par apparence tant qu'un Passeur l'utilise
## (retain / release) : un joueur parti ne laisse rien derrière lui.
##
## Conventions : unité = bloc, pieds à y = 0, avant vers -Z (comme le joueur),
## couleurs dans les sommets (sRGB), un seul matériau partagé (material(),
## porté par chaque surface ; seul le tronc au brin de mousse a le sien).

# --- Carrures neutres (WS.AVATAR_BUILDS) : largeur du tronc et des épaules,
# épaisseur des membres. La taille ne change pas (collisions identiques).
const BUILD_WIDTH := {"waystone:fine": 0.9, "waystone:moyenne": 1.0, "waystone:robuste": 1.13}
const BUILD_THICKNESS := {"waystone:fine": 0.88, "waystone:moyenne": 1.0, "waystone:robuste": 1.16}

# --- Articulations (blocs), relatives au pivot parent.
## Bassin au-dessus des pieds ; taille au-dessus du bassin ; tête au-dessus de
## la taille (les yeux tombent à WS.PLAYER_EYE_HEIGHT).
const HIPS_HEIGHT := 0.92
const SPINE_UP := 0.07
const HEAD_UP := 0.47
## Tête un peu plus grande que nature : lisible de loin, plus douce.
const HEAD_SCALE := 1.1
## Épaule (x : demi-largeur avant carrure, y : depuis la taille), longueur du
## bras et de l'avant-bras (jusqu'au creux de la main).
const SHOULDER := Vector2(0.205, 0.375)
const UPPER_ARM := 0.27
const FOREARM := 0.255
## Hanche (x : demi-écart avant carrure, y : depuis le bassin), cuisse, jambe
## (jusqu'à la semelle).
const HIP_JOINT := Vector2(0.095, -0.05)
const THIGH := 0.41
const SHIN := 0.46
## Écharpe : attaches des deux pans (dans le repère de la taille, à l'arrière
## du cou), longueur, largeur (haut, bas) et épaisseur d'un segment.
const SCARF_ANCHORS: Array[Vector3] = [Vector3(-0.045, 0.415, 0.115), Vector3(0.04, 0.42, 0.12)]
const SCARF_SEGMENTS := 3
const SCARF_SEGMENT := 0.125
const SCARF_WIDTH := Vector2(0.085, 0.06)
const SCARF_THICKNESS := 0.022
## Sacoche, dans le repère du bassin (côté droit, un peu en arrière), et son
## inclinaison (rad, autour de Y).
const BAG_AT := Vector3(0.2, -0.06, 0.05)
const BAG_YAW := -0.35
const BAG_SIZE := Vector3(0.055, 0.15, 0.17)
## Queue de cheveux : nœud (repère de la tête, bas de la nuque) et
## inclinaison (rad : elle tombe en suivant la nuque).
const PONYTAIL_AT := Vector3(0.0, 0.125, 0.112)
const PONYTAIL_TILT := -0.22
## Rame du barreur (une rame de gouverne, posée sur la poupe) : longueur
## totale (blocs : à peu près la taille d'un adulte, WS.PLAYER_HEIGHT ; le
## pont est haut sur l'eau, il en faut un peu plus pour que la pale y
## plonge), part de cette longueur entre l'appui et le bout du manche (vers
## les mains, +Y ; le reste descend vers la pale, -Y), pale (épaisseur, part
## de la longueur, largeur : à plat dans le plan vertical), rayon du manche.
const OAR_LENGTH := 2.15
const OAR_INBOARD_SHARE := 0.44
const OAR_INBOARD := OAR_LENGTH * OAR_INBOARD_SHARE
const OAR_OUTBOARD := OAR_LENGTH - OAR_INBOARD
const OAR_BLADE_SHARE := 0.17
const OAR_BLADE := Vector3(0.03, OAR_LENGTH * OAR_BLADE_SHARE, 0.15)
const OAR_RADIUS := 0.024

# --- Côtés des pièces tournées : version détaillée, version simplifiée.
const SIDES_BODY := Vector2i(10, 6)
const SIDES_LIMB := Vector2i(8, 5)
const SIDES_HAND := Vector2i(6, 4)

# --- Couleurs fixes (sRGB) et ombrage peint.
const BOOT_COLOR := Color("4a3324")
const SOLE_COLOR := Color("261a12")
const BELT_COLOR := Color("3b2a1e")
const BAG_COLOR := Color("8a6038")
const BUCKLE_COLOR := Color("d9b75e")
## Œil : demi-tailles du blanc et de la pupille (le long du visage, en
## hauteur ; blocs).
const EYE_WHITE_SIZE := Vector2(0.014, 0.017)
const EYE_PUPIL_SIZE := Vector2(0.0085, 0.014)
const OAR_COLOR := Color("9a6a3a")
## Assombrissement du bas de chaque pièce (occlusion peinte), des poignets et
## de l'ourlet du manteau.
const LOW_SHADE := 0.2
const CUFF_SHADE := 0.25
## Le bonnet reprend la couleur de l'écharpe, un peu plus sombre.
const BONNET_SHADE := 0.15

# --- Souvenirs (jalon 9) : pièces fusionnées dans la tête ou le tronc, de près.
## Côtés des pièces tournées des souvenirs (chapeau, gland).
const SOUVENIR_SIDES := 8
## Chapeau de paille (repère de la tête) : anneaux [y, demi-axes x et z] du
## dessous du bord (contre la calotte), du bord, du dessus du bord, du haut de
## la calotte (fermée) ; assez large pour couvrir les cheveux entre ses pans.
## Il remplace le bonnet à l'écran (cheveux courts dessous).
const HAT_RINGS := [[0.215, 0.15, 0.16], [0.2, 0.26, 0.27], [0.228, 0.155, 0.165], [0.35, 0.13, 0.14]]
const STRAW_COLOR := Color("dcbc68")
## Plume de crête (repère de la tête) : pied dans les cheveux, au-dessus de
## l'oreille droite, direction (vers le haut, le dehors, un peu l'arrière),
## face tournée de biais (vue de face comme de côté) ; anneaux [distance
## depuis le pied, demi-largeur, demi-épaisseur] (4 pans : une plume plate),
## couleurs du tuyau à la pointe : presque blanche, pointe noire (elle se
## détache des cheveux comme d'un fond de feuillage gris-vert, à distance
## de conversation).
const FEATHER_AT := Vector3(0.12, 0.19, 0.03)
const FEATHER_DIR := Vector3(0.5, 1.0, 0.2)
const FEATHER_FACE := Vector3(1.0, 0.0, -1.2)
const FEATHER_RINGS := [[0.0, 0.006, 0.005], [0.06, 0.034, 0.005], [0.17, 0.043, 0.005], [0.27, 0.024, 0.004],
	[0.33, 0.0, 0.0]]
const FEATHER_COLORS: Array[Color] = [Color("8a8172"), Color("eeece6"), Color("fbfaf6"), Color("d9dadb"),
	Color("26262b")]
## Gland de bois (repère du tronc) : pendu à la bandoulière de la sacoche,
## sur la poitrine ; anneaux [y, rayon] de la noix (de la pointe à la
## cupule) et de la cupule (fermée dessous), inclinaison (rad, autour de Z).
const ACORN_AT := Vector3(-0.07, 0.235, -0.178)
const ACORN_TILT := 0.25
const ACORN_NUT := [[-0.082, 0.0], [-0.05, 0.04], [-0.01, 0.042]]
const ACORN_CAP := [[-0.017, 0.05], [0.013, 0.046], [0.03, 0.0]]
const ACORN_COLOR := Color("dba35c")
const ACORN_CAP_COLOR := Color("5e3f22")
## Brin de mousse luisante (repère du tronc), épinglé à l'écharpe, devant à
## droite : feuilles (direction, longueur) en losanges plats ; couleur (et
## lueur : le même vert, émis, WS.SOUVENIR_GLOW_ENERGY). Lueur par sommet :
## UV du tronc qui le porte (texel sombre) et du brin (texel vert) dans la
## texture de souvenir_glow_material.
const SPRIG_AT := Vector3(0.075, 0.415, -0.112)
const SPRIG_LEAVES := [[Vector3(-0.5, 1.0, -0.15), 0.08], [Vector3(0.05, 1.0, -0.2), 0.092],
	[Vector3(0.6, 0.9, -0.15), 0.078], [Vector3(0.9, 0.2, -0.3), 0.06], [Vector3(-0.8, 0.1, -0.3), 0.056],
	[Vector3(0.2, -0.6, -0.4), 0.058]]
const SPRIG_WIDTH := 0.017
const SPRIG_COLOR := Color("5fd6ae")
const SPRIG_UV_DARK := Vector2(0.25, 0.5)
const SPRIG_UV_GLOW := Vector2(0.75, 0.5)
## Collier de coquillages (repère du tronc) : cordon posé sur le manteau,
## des épaules (sous l'écharpe) au creux de la poitrine ; demi-largeur (avant
## carrure), hauteurs du creux et des bouts, écart au manteau, épaisseur ;
## coquillages (part du cordon où chacun pend, taille), couleurs.
const NECKLACE_HALF := 0.11
const NECKLACE_LOW := 0.3
const NECKLACE_HIGH := 0.43
const NECKLACE_GAP := 0.01
const NECKLACE_POINTS := 7
const NECKLACE_CORD := 0.009
const NECKLACE_SHELLS: Array[float] = [-0.66, -0.33, 0.0, 0.33, 0.66]
const SHELL_SIZE := Vector2(0.032, 0.036)
const CORD_COLOR := Color("4a3324")
const SHELL_COLORS: Array[Color] = [Color("f1e6d0"), Color("e8b8a8"), Color("f6efe4")]

## Pièces accrochées à chaque pivot (pivot -> maillages), dans l'ordre de
## construction de Passeur. Les pans de l'écharpe : "tail_<pan>_<segment>".
const LAYOUT := {
	"hips": ["pelvis"],
	"spine": ["torso"],
	"head": ["head"],
	"shoulder_l": ["upper_arm"], "shoulder_r": ["upper_arm"],
	"elbow_l": ["forearm"], "elbow_r": ["forearm"],
	"hip_l": ["thigh"], "hip_r": ["thigh"],
	"knee_l": ["shin"], "knee_r": ["shin"],
	"tail_0_0": ["tail_0"], "tail_0_1": ["tail_1"], "tail_0_2": ["tail_2"],
	"tail_1_0": ["tail_0"], "tail_1_1": ["tail_1"], "tail_1_2": ["tail_2"],
	"oar": ["oar"],
}
## Triangles du bloc tenu en main (un cube).
const HELD_TRIANGLES := 12
## Bras en vue subjective (first_person_parts) : longueur de la manche
## montrée (du bord de l'écran au poignet), paume (largeur, épaisseur, longueur), longueur de la
## première phalange de chaque doigt (de l'auriculaire, côté -X, à l'index,
## côté du pouce), hauteur de la seconde (relevée ou repliée), longueur du
## pouce (blocs).
const FP_SLEEVE := 0.3
const FP_PALM := Vector3(0.075, 0.032, 0.07)
const FP_FINGER_LENGTHS: Array[float] = [0.022, 0.028, 0.03, 0.027]
const FP_FINGER_TIP := 0.032
const FP_THUMB_LENGTH := 0.04
## Mains de la vue subjective (clés de first_person_parts) : sous un bloc tenu,
## au repos, fermée sur le manche d'un outil.
const FP_HAND_HOLD := "hand_hold"
const FP_HAND_REST := "hand_rest"
const FP_HAND_GRIP := "hand_grip"
const FP_HANDS: Array[String] = [FP_HAND_HOLD, FP_HAND_REST, FP_HAND_GRIP]
## Main qui tient un bloc (repère de la main, voir first_person_parts) : le
## bloc s'y pose penché (FirstPersonArms : de trois quarts face à l'œil), son
## arête basse du fond juste au bout des premières phalanges. Les secondes
## phalanges remontent le long de sa face du fond (inclinaison de
## FP_HOLD_CURL, rad, depuis l'axe des doigts vers la paume) et en dépassent
## l'arête basse : on les voit à gauche du bloc. Le pouce se dresse le long de
## son flanc (direction FP_HOLD_THUMB_DIR, puis la dernière phalange se
## recourbe vers le bloc selon FP_HOLD_THUMB_TIP_DIR) : on le voit à droite
## du bloc, la peau se lit ainsi des deux côtés du cube.
const FP_HOLD_CURL := 1.0
const FP_HOLD_THUMB_DIR := Vector3(-0.18, 0.9, -0.3)
const FP_HOLD_THUMB_TIP_DIR := Vector3(-0.6, 0.6, -0.5)
## Main fermée sur le manche d'un outil (ToolMesh, qui suit X) : axe du manche
## (y, z), contre la paume et au creux des doigts, son épaisseur (demi) et
## celle des phalanges qui l'entourent.
const FP_GRIP_AT := Vector3(0.0, 0.026, -0.076)
const FP_GRIP_HANDLE := 0.0105
const FP_GRIP_FINGER := 0.015
## Manche en vue subjective : section à pans coupés (un carré de demi-côté s
## dont les quatre coins sont abattus de FP_SLEEVE_BEVEL × s : quatre grands
## pans et quatre biseaux étroits, qui accrochent la lumière), profil du
## poignet (d = 0) vers le coude (d = FP_SLEEVE), en blocs, [d, s, teinte] :
## le revers retourné (lèvre, bord, haut du revers replié sur la manche), le
## creux sous le revers, puis deux plis (bosse, creux) et la manche qui
## s'élargit vers le coude. Teintes (FP_SLEEVE_TONES) : 0 lèvre du revers, 1
## revers, 2 arête du revers, 3 creux sous le revers, 4 bosse d'un pli, 5
## creux d'un pli, 6 manche, 7 vers le coude.
const FP_SLEEVE_BEVEL := 0.42
const FP_SLEEVE_PROFILE := [
	[0.0, 0.036, 0], [0.004, 0.046, 1], [0.038, 0.048, 1], [0.044, 0.045, 2], [0.049, 0.04, 3],
	[0.095, 0.043, 4], [0.125, 0.041, 5], [0.185, 0.045, 6], [FP_SLEEVE, 0.052, 7]]
## Teintes du profil (FP_SLEEVE_PROFILE) : [revers (true) ou manteau (false),
## éclairci (positif) ou assombri (négatif)]. La manche s'assombrit vers le
## coude (occlusion peinte, près du corps) : un léger dégradé le long du bras.
const FP_SLEEVE_TONES := [[true, -0.2], [true, 0.0], [true, 0.08], [false, -0.28], [false, 0.04],
	[false, -0.1], [false, 0.0], [false, -0.16]]
## Éclaircissement des biseaux de la manche (arêtes peintes, comme le liseré
## des blocs du style mid-poly).
const FP_SLEEVE_BEVEL_LIGHT := 0.07
## Main en vue subjective : poignet plus étroit et plus mince que la paume
## (parts de sa largeur et de son épaisseur) et assombri (dans l'ombre du
## revers) ; jointures en relief sur le dos de la main (épaisseur,
## profondeur, blocs ; largeur : part de celle de la paume ; éclaircies).
const FP_WRIST_WIDTH := 0.72
const FP_WRIST_THICKNESS := 0.9
const FP_WRIST_SHADE := 0.14
const FP_KNUCKLES := Vector2(0.007, 0.013)
const FP_KNUCKLES_WIDTH := 0.94
const FP_KNUCKLE_LIGHT := 0.07

## Maillages par apparence (Appearance.cache_key|far) et nombre de Passeurs
## qui l'utilisent (cache_key). Les blocs tenus (au plus un par bloc posable,
## 12 triangles chacun) restent : leur nombre est borné.
static var _cache := {}
static var _users := {}
static var _held_cache := {}
static var _material: StandardMaterial3D
static var _glow_material: StandardMaterial3D
static var _souvenir_glow_material: StandardMaterial3D


## Position de chaque pivot par rapport à son parent (voir Passeur).
static func skeleton(a: Dictionary) -> Dictionary:
	var w: float = BUILD_WIDTH.get(a.get("build", ""), 1.0)
	var out := {
		"hips": Vector3(0.0, HIPS_HEIGHT, 0.0),
		"spine": Vector3(0.0, SPINE_UP, 0.0),
		"head": Vector3(0.0, HEAD_UP, 0.0),
		"shoulder_l": Vector3(-SHOULDER.x * w, SHOULDER.y, 0.0),
		"shoulder_r": Vector3(SHOULDER.x * w, SHOULDER.y, 0.0),
		"elbow_l": Vector3(0.0, -UPPER_ARM, 0.0),
		"elbow_r": Vector3(0.0, -UPPER_ARM, 0.0),
		"hand_l": Vector3(0.0, -FOREARM, 0.0),
		"hand_r": Vector3(0.0, -FOREARM, 0.0),
		"hip_l": Vector3(-HIP_JOINT.x * w, HIP_JOINT.y, 0.0),
		"hip_r": Vector3(HIP_JOINT.x * w, HIP_JOINT.y, 0.0),
		"knee_l": Vector3(0.0, -THIGH, 0.0),
		"knee_r": Vector3(0.0, -THIGH, 0.0),
	}
	for c in SCARF_ANCHORS.size():
		out["tail_%d_0" % c] = Vector3(SCARF_ANCHORS[c].x * w, SCARF_ANCHORS[c].y, SCARF_ANCHORS[c].z)
		for s in range(1, SCARF_SEGMENTS):
			out["tail_%d_%d" % [c, s]] = Vector3(0.0, -SCARF_SEGMENT, 0.0)
	return out


## Maillages de toutes les pièces (nom -> ArrayMesh) pour l'apparence `a`,
## version simplifiée si `far`. Construits une fois par apparence.
static func parts(a: Dictionary, far: bool) -> Dictionary:
	var key := "%s|%s" % [Appearance.cache_key(a), far]
	if not _cache.has(key):
		_cache[key] = _build_parts(a, far)
	return _cache[key]


## Un Passeur de plus utilise l'apparence `a` (ses maillages restent gardés).
static func retain(a: Dictionary) -> void:
	var key := Appearance.cache_key(a)
	_users[key] = int(_users.get(key, 0)) + 1


## Un Passeur de moins utilise `a` ; plus aucun : ses maillages sont oubliés.
static func release(a: Dictionary) -> void:
	var key := Appearance.cache_key(a)
	var n := int(_users.get(key, 0)) - 1
	if n > 0:
		_users[key] = n
		return
	_users.erase(key)
	_cache.erase("%s|%s" % [key, false])
	_cache.erase("%s|%s" % [key, true])
	_cache.erase("%s|fp" % key)


## Vrai si les maillages de l'apparence `a` sont gardés (tests).
static func is_cached(a: Dictionary) -> bool:
	var key := Appearance.cache_key(a)
	return _cache.has("%s|%s" % [key, false]) or _cache.has("%s|%s" % [key, true])


## Triangles d'un personnage complet (toutes ses pièces, rame et bloc tenu
## compris : le pire cas).
static func triangle_count(a: Dictionary, far: bool) -> int:
	var meshes := parts(a, far)
	var n := HELD_TRIANGLES
	for joint: String in LAYOUT:
		for part: String in LAYOUT[joint]:
			n += mesh_triangles(meshes[part])
	return n


static func mesh_triangles(mesh: ArrayMesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		n += (mesh.surface_get_array_index_len(s) if mesh.surface_get_array_index_len(s) > 0
			else mesh.surface_get_array_len(s)) / 3
	return n


## Pièces du bras en vue subjective (FirstPersonArms) pour l'apparence `a` :
## "sleeve" (avant-bras : manche et revers, sans la main, du coude en y = 0
## jusqu'au poignet en y = -FP_SLEEVE ; plus longue que celle du Passeur,
## elle sort de l'écran), et trois
## mains à doigts : "hand_hold" (paume vers le haut, doigts relevés autour du
## bloc tenu), "hand_rest" (main vide, doigts repliés) et "hand_grip" (fermée
## sur le manche d'un outil, FP_GRIP_AT). Repère des mains :
## le poignet à l'origine, les doigts vers -Z, la paume vers +Y, le pouce
## vers +X (main droite). Gardées avec les autres pièces de l'apparence.
static func first_person_parts(a: Dictionary) -> Dictionary:
	var key := "%s|fp" % Appearance.cache_key(a)
	if not _cache.has(key):
		_cache[key] = _build_first_person(a)
	return _cache[key]


static func _build_first_person(a: Dictionary) -> Dictionary:
	var t: float = BUILD_THICKNESS.get(a.get("build", ""), 1.0)
	var c := Appearance.colors_of(a)
	var coat: Color = c["coat"]
	var skin: Color = c["skin"]
	var out := {}
	# Manche : à pans coupés, revers retourné au poignet (même couleur que
	# celui du Passeur), plis, dégradé vers le coude.
	var st := _begin()
	_fp_sleeve(st, t, coat, Appearance.cuff_color(coat, skin, CUFF_SHADE))
	out["sleeve"] = st.commit()
	for hand in FP_HANDS:
		out[hand] = _fp_hand(skin, t, hand)
	return out


## Couleur d'un anneau de la manche en vue subjective (FP_SLEEVE_TONES).
static func fp_sleeve_tone(tone: int, coat: Color, cuff: Color) -> Color:
	var entry: Array = FP_SLEEVE_TONES[tone]
	var base: Color = cuff if entry[0] else coat
	var k: float = entry[1]
	return base.lightened(k) if k > 0.0 else base.darkened(-k)


## Coins d'un anneau à pans coupés de la manche (demi-côté `half`, à la
## hauteur `y`), dans l'ordre des angles : un grand pan, puis un biseau.
static func _bevel_ring(y: float, half: float) -> Array[Vector3]:
	var cut := half * (1.0 - FP_SLEEVE_BEVEL)
	var out: Array[Vector3] = []
	for corner in 4:
		var a := TAU * corner / 4.0
		var u := Vector3(cos(a), 0.0, sin(a))
		var v := Vector3(-sin(a), 0.0, cos(a))
		out.append(u * half + v * -cut + Vector3(0.0, y, 0.0))
		out.append(u * half + v * cut + Vector3(0.0, y, 0.0))
	return out


## Manche en vue subjective (FP_SLEEVE_PROFILE), du poignet en y = -FP_SLEEVE
## au coude en y = 0, fermée côté poignet (au fond du revers).
static func _fp_sleeve(st: SurfaceTool, t: float, coat: Color, cuff: Color) -> void:
	var rings: Array = []
	var colors: Array[Color] = []
	for p: Array in FP_SLEEVE_PROFILE:
		rings.append(_bevel_ring(float(p[0]) - FP_SLEEVE, float(p[1]) * t))
		colors.append(fp_sleeve_tone(int(p[2]), coat, cuff))
	var sides: int = (rings[0] as Array).size()
	for i in rings.size() - 1:
		var lo: Array[Vector3] = rings[i]
		var hi: Array[Vector3] = rings[i + 1]
		for k in sides:
			var k1 := (k + 1) % sides
			# Pans impairs : les biseaux, éclaircis.
			var light := FP_SLEEVE_BEVEL_LIGHT if k % 2 == 1 else 0.0
			var c0 := colors[i].lightened(light)
			var c1 := colors[i + 1].lightened(light)
			_quad_tri(st, lo[k], lo[k1], hi[k1], c0, c0, c1)
			_quad_tri(st, lo[k], hi[k1], hi[k], c0, c1, c1)
	var bottom: Array[Vector3] = rings[0]
	for k in range(1, sides - 1):
		_quad_tri(st, bottom[0], bottom[k + 1], bottom[k], colors[0], colors[0], colors[0])


## Main droite en vue subjective (voir first_person_parts) : poignet, paume,
## quatre doigts à deux phalanges et le pouce, en pavés à facettes. `hand`
## (FP_HANDS) : bloc posé sur la paume, doigts recourbés par-dessus son arête
## basse du fond, pouce dressé contre son flanc (FP_HOLD_CURL,
## FP_HOLD_THUMB_DIR) ; doigts repliés vers la paume (main au repos) ; ou
## refermés sur un manche, le pouce par-dessus.
static func _fp_hand(skin: Color, t: float, hand: String) -> ArrayMesh:
	var hold := hand == FP_HAND_HOLD
	var grip := hand == FP_HAND_GRIP
	var st := _begin()
	var palm_side := skin.lightened(0.04)
	var back := skin
	var under := skin.darkened(LOW_SHADE)
	var w := FP_PALM.x * t
	# Poignet (sort du revers), plus étroit et plus sombre que la main, et
	# paume ; jointures en relief sur le dos de la main (-Y).
	var wrist := skin.darkened(FP_WRIST_SHADE)
	_box(st, Vector3(0.0, 0.0, 0.012), Vector3(w * FP_WRIST_WIDTH, FP_PALM.y * t * FP_WRIST_THICKNESS, 0.04), wrist, wrist,
		wrist.darkened(LOW_SHADE))
	_box(st, Vector3(0.0, 0.0, -FP_PALM.z * 0.5), Vector3(w, FP_PALM.y * t, FP_PALM.z), palm_side, back, under)
	var knuckles := skin.lightened(FP_KNUCKLE_LIGHT)
	_box(st, Vector3(0.0, -FP_PALM.y * t * 0.5, -FP_PALM.z + FP_KNUCKLES.y * 0.5),
		Vector3(w * FP_KNUCKLES_WIDTH, FP_KNUCKLES.x * 2.0, FP_KNUCKLES.y), knuckles, knuckles, knuckles)
	var finger := w / 4.0
	# Autour d'un manche : dessus des doigts refermés (y), au ras du manche.
	var over := FP_GRIP_AT.y + FP_GRIP_HANDLE + FP_GRIP_FINGER * 0.5
	if grip:
		# Premières phalanges d'un seul tenant : derrière le manche, on ne les
		# distingue pas.
		var reach := FP_FINGER_LENGTHS[0]
		_box(st, Vector3(0.0, 0.0, -FP_PALM.z - reach * 0.5), Vector3(w * 0.98, FP_PALM.y * t * 0.8, reach), back, back, under)
	for i in 4:
		var x := -w * 0.5 + finger * (i + 0.5)
		# Doigts alternés un peu plus sombres : ils se lisent un à un.
		var tone := skin.darkened(0.06 * (i % 2))
		var reach := FP_FINGER_LENGTHS[i]
		if grip:
			# Le bout du doigt devant le manche, puis replié par-dessus.
			var front := -FP_PALM.z - reach
			_box(st, Vector3(x, over * 0.5, front + FP_GRIP_FINGER * 0.5),
				Vector3(finger * 0.9, over + FP_GRIP_FINGER, FP_GRIP_FINGER), tone, tone.lightened(0.03), tone)
			_box(st, Vector3(x, over, front + FP_FINGER_TIP * 0.65 + FP_GRIP_FINGER * 0.5),
				Vector3(finger * 0.86, FP_GRIP_FINGER, FP_FINGER_TIP * 1.3), tone.lightened(0.04), tone,
				tone.darkened(LOW_SHADE))
			continue
		var seg := Vector3(finger * 0.86, FP_PALM.y * t * 0.8, reach)
		_box(st, Vector3(x, 0.0, -FP_PALM.z - reach * 0.5), seg, tone.lightened(0.04), tone, tone.darkened(LOW_SHADE))
		var tip := Vector3(finger * 0.84, FP_FINGER_TIP, seg.y)
		var tip_z := -FP_PALM.z - reach - seg.y * 0.5
		if hold:
			# Recourbé par-dessus l'arête basse du fond du bloc, le long de
			# sa face du fond (vers +Y, la paume, et -Z).
			var curl := Transform3D(Basis(Vector3.RIGHT, FP_HOLD_CURL), Vector3(x, 0.0, -FP_PALM.z - reach))
			_box(st, Vector3(0.0, 0.0, -FP_FINGER_TIP * 0.5), Vector3(tip.x, seg.y, FP_FINGER_TIP), tone,
				tone.lightened(0.03), tone.darkened(LOW_SHADE), curl)
		else:
			# Replié vers la paume (+Y) : un poing lâche.
			_box(st, Vector3(x, FP_FINGER_TIP * 0.5 - seg.y * 0.5, tip_z + seg.y), tip, tone, tone,
				tone.darkened(LOW_SHADE))
	# Pouce : à la base de la paume, côté +X, dressé (bloc tenu) ou couché
	# le long de l'index replié.
	var thumb := Vector3(finger * 1.1, FP_PALM.y * t * 0.85, FP_THUMB_LENGTH)
	_box(st, Vector3(w * 0.5 + thumb.x * 0.3, FP_PALM.y * 0.2, -FP_PALM.z * 0.3), thumb, palm_side, back, under)
	if hold:
		# Dressé le long du flanc du bloc, la dernière phalange recourbée
		# vers lui (deux pavés orientés : leur longueur suit -Z).
		var root := Vector3(w * 0.5 + thumb.x * 0.2, FP_PALM.y * 0.3, FP_PALM.z * 0.12)
		var up := _along(FP_HOLD_THUMB_DIR, root)
		_box(st, Vector3(0.0, 0.0, -FP_THUMB_LENGTH * 0.5), Vector3(thumb.x * 0.9, thumb.y * 0.8, FP_THUMB_LENGTH),
			back, palm_side, under, up)
		var tip_root := up * Vector3(0.0, 0.0, -FP_THUMB_LENGTH)
		_box(st, Vector3(0.0, 0.0, -FP_FINGER_TIP * 0.4), Vector3(thumb.x * 0.8, thumb.y * 0.7, FP_FINGER_TIP * 0.8),
			back, palm_side, under, _along(FP_HOLD_THUMB_TIP_DIR, tip_root))
	elif grip:
		# Passé par-dessus le manche, à côté de l'index.
		_box(st, Vector3(w * 0.5 + thumb.x * 0.3, over, FP_GRIP_AT.z + FP_GRIP_HANDLE),
			Vector3(thumb.x, FP_GRIP_FINGER, FP_THUMB_LENGTH), palm_side, back, under)
	else:
		_box(st, Vector3(w * 0.25, FP_PALM.y * 0.9, -FP_PALM.z - thumb.y * 0.5),
			Vector3(thumb.x * 1.2, thumb.y, thumb.x), back, back, under)
	return st.commit()


## Repère d'un pavé dont la longueur (-Z) suit `dir`, posé en `origin` ; sa
## largeur (+X) reste à l'horizontale.
static func _along(dir: Vector3, origin: Vector3) -> Transform3D:
	var z := -dir.normalized()
	var x := Vector3.UP.cross(z).normalized() if absf(z.y) < 0.99 else Vector3.RIGHT
	return Transform3D(Basis(x, z.cross(x), z), origin)


## Matériau partagé de toutes les pièces : couleurs des sommets, mat.
static func material() -> StandardMaterial3D:
	if _material == null:
		_material = _make_material(false)
	return _material


## Petit cube du bloc `id` tenu en main (couleurs du bloc, dessus compris).
static func held_mesh(id: int) -> ArrayMesh:
	if not _held_cache.has(id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var side := Blocks.swatch_color(id)
		side.a = 1.0
		var top: Color = Blocks.get_def(id).get("top_color", side)
		top.a = 1.0
		_box(st, Vector3.ZERO, Vector3.ONE * WS.AVATAR_HELD_SIZE, top, side, side.darkened(LOW_SHADE))
		var mesh := st.commit()
		# Couleurs des sommets : le matériau du Passeur (lumineux si le bloc
		# éclaire, comme la lanterne).
		if Blocks.is_emissive(id):
			if _glow_material == null:
				_glow_material = _make_material(true)
			mesh.surface_set_material(0, _glow_material)
		else:
			mesh.surface_set_material(0, material())
		_held_cache[id] = mesh
	return _held_cache[id]


## Matériau du tronc qui porte un souvenir brillant sans éclairer (brin de
## mousse luisante) : celui du Passeur, plus une lueur lue par les UV des
## sommets dans une texture de deux texels (SPRIG_UV_DARK : aucune, le
## reste du tronc a le même rendu qu'avec material() ; SPRIG_UV_GLOW : le
## vert du brin). Une seule surface : pas d'appel de dessin de plus.
static func souvenir_glow_material() -> StandardMaterial3D:
	if _souvenir_glow_material == null:
		var img := Image.create(2, 1, false, Image.FORMAT_RGB8)
		img.set_pixel(0, 0, Color.BLACK)
		img.set_pixel(1, 0, SPRIG_COLOR)
		var mat := _make_material(false)
		mat.emission_enabled = true
		mat.emission = Color.BLACK
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
		mat.emission_texture = ImageTexture.create_from_image(img)
		mat.emission_energy_multiplier = WS.SOUVENIR_GLOW_ENERGY
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.texture_repeat = false
		_souvenir_glow_material = mat
	return _souvenir_glow_material


## Chaque surface sans matériau des pièces `parts` prend celui du Passeur
## (material) ; celles qui ont le leur (lueur d'un souvenir) le gardent.
static func set_surface_materials(parts: Dictionary) -> void:
	for part: String in parts:
		var mesh: ArrayMesh = parts[part]
		for i in mesh.get_surface_count():
			if mesh.surface_get_material(i) == null:
				mesh.surface_set_material(i, material())


static func _make_material(glow: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.85
	mat.metallic_specular = 0.3
	mat.rim_enabled = true
	mat.rim = 0.25
	mat.rim_tint = 0.6
	if glow:
		mat.emission_enabled = true
		mat.emission = Color.WHITE
		mat.emission_energy_multiplier = WS.EMISSIVE_ENERGY
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	return mat


# --- Construction ----------------------------------------------------------

static func _build_parts(a: Dictionary, far: bool) -> Dictionary:
	var w: float = BUILD_WIDTH.get(a.get("build", ""), 1.0)
	var t: float = BUILD_THICKNESS.get(a.get("build", ""), 1.0)
	var c := Appearance.colors_of(a)
	var lod := 1 if far else 0
	var body_sides := SIDES_BODY[lod]
	var limb_sides := SIDES_LIMB[lod]
	var hand_sides := SIDES_HAND[lod]
	var coat: Color = c["coat"]
	# Souvenir porté, dessiné de près seulement (au loin, il ne se lit plus) ;
	# mais le chapeau remplace le bonnet dans les deux versions (la coiffure
	# ne change pas en passant avatar_lod_distance).
	var worn := str(a.get("souvenir", WS.SOUVENIR_NONE))
	var souvenir: String = WS.SOUVENIR_NONE if far else worn
	var out := {}

	# Bassin : pans du manteau (évasés, ourlet replié vers les jambes), ceinture.
	var st := _begin()
	# Profils toujours du bas vers le haut, par l'extérieur (normales sortantes).
	var skirt: Array = [
		_ring(-0.19, 0.12 * w, 0.095), _ring(-0.21, 0.205 * w, 0.15), _ring(-0.08, 0.19 * w, 0.14),
		_ring(0.1, 0.17 * w, 0.125)]
	if far:
		skirt = [skirt[0], skirt[1], skirt[3]]
	_lathe(st, skirt, body_sides, _shades(coat, skirt.size(), CUFF_SHADE), false, false)
	if not far:
		_lathe(st, [_ring(0.06, 0.182 * w, 0.134), _ring(0.11, 0.18 * w, 0.132)], body_sides,
			[BELT_COLOR, BELT_COLOR], false, false)
	# Sacoche (même pivot : même maillage) : cuir, rabat, boucle.
	var bag := Transform3D(Basis(Vector3.UP, BAG_YAW), BAG_AT * Vector3(w, 1.0, 1.0))
	_box(st, Vector3.ZERO, BAG_SIZE, BAG_COLOR.lightened(0.05), BAG_COLOR, BAG_COLOR.darkened(LOW_SHADE), bag)
	if not far:
		var flap := BAG_SIZE * Vector3(1.15, 0.45, 1.05)
		_box(st, Vector3(0.006, BAG_SIZE.y * 0.3, 0.0), flap, BAG_COLOR.darkened(0.1), BAG_COLOR.darkened(0.12),
			BAG_COLOR.darkened(0.25), bag)
		_box(st, Vector3(BAG_SIZE.x * 0.6, BAG_SIZE.y * 0.12, 0.0), Vector3(0.012, 0.03, 0.03), BUCKLE_COLOR,
			BUCKLE_COLOR, BUCKLE_COLOR.darkened(0.2), bag)
	out["pelvis"] = st.commit()

	# Tronc : manteau, épaules larges, base du cou ; bandoulière de la sacoche.
	st = _begin()
	if souvenir == WS.SOUVENIR_GLOWMOSS_SPRIG:
		st.set_uv(SPRIG_UV_DARK) # avant le premier sommet (souvenir_glow_material)
	var torso: Array = [
		_ring(0.0, 0.165 * w, 0.12), _ring(0.13, 0.17 * w, 0.122), _ring(0.26, 0.19 * w, 0.13),
		_ring(0.35, 0.205 * w, 0.128), _ring(0.41, 0.168 * w, 0.115), _ring(0.455, 0.08, 0.075)]
	if far:
		torso = [torso[0], torso[3], torso[5]]
	_lathe(st, torso, body_sides, _shades(coat, torso.size(), LOW_SHADE), false, true)
	if not far:
		var strap := Transform3D(Basis(Vector3.BACK, -0.6), Vector3(0.0, 0.24, 0.0))
		_lathe(st, [_ring(-0.018, 0.2 * w, 0.138), _ring(0.018, 0.2 * w, 0.138)], body_sides,
			[BAG_COLOR.darkened(0.2), BAG_COLOR.darkened(0.2)], false, false, strap)

	# Écharpe : épais tour de cou, nœud à l'arrière (avec le tronc).
	var scarf_color: Color = c["scarf"]
	var wrap: Array = [
		_ring(0.37, 0.075, 0.065), _ring(0.395, 0.118 * w, 0.1), _ring(0.445, 0.13 * w, 0.11),
		_ring(0.49, 0.112, 0.094), _ring(0.505, 0.066, 0.06)]
	if far:
		wrap = [wrap[0], wrap[2], wrap[4]]
	_lathe(st, wrap, body_sides, _shades(scarf_color, wrap.size(), LOW_SHADE), false, false)
	if not far:
		_box(st, Vector3(0.0, 0.425, 0.125), Vector3(0.09, 0.07, 0.05), scarf_color, scarf_color.darkened(0.08),
			scarf_color.darkened(0.2))
	# Souvenirs du tronc : gland à la bandoulière, collier sur le manteau,
	# brin de mousse à l'écharpe (il brille : ses sommets lisent le texel vert
	# de souvenir_glow_material, porté par tout le tronc ; même surface).
	match souvenir:
		WS.SOUVENIR_ACORN:
			_acorn(st, w)
		WS.SOUVENIR_SHELL_NECKLACE:
			_necklace(st, torso, w)
		WS.SOUVENIR_GLOWMOSS_SPRIG:
			st.set_uv(SPRIG_UV_GLOW)
			_sprig(st, w)
	out["torso"] = st.commit()
	if souvenir == WS.SOUVENIR_GLOWMOSS_SPRIG:
		(out["torso"] as ArrayMesh).surface_set_material(0, souvenir_glow_material())
	# Pans de l'écharpe : de près seulement (au loin, ils ne se lisent plus).
	for s in SCARF_SEGMENTS:
		if far:
			out["tail_%d" % s] = _empty_mesh()
			continue
		st = _begin()
		var w0 := lerpf(SCARF_WIDTH.x, SCARF_WIDTH.y, float(s) / SCARF_SEGMENTS)
		var w1 := lerpf(SCARF_WIDTH.x, SCARF_WIDTH.y, float(s + 1) / SCARF_SEGMENTS)
		_ribbon(st, w0, w1, SCARF_SEGMENT, SCARF_THICKNESS, scarf_color.darkened(0.1 * s),
			scarf_color.darkened(0.1 * (s + 1)))
		out["tail_%d" % s] = st.commit()

	# Tête : cou, mâchoire, crâne ; yeux, sourcils, nez.
	st = _begin()
	var skin: Color = c["skin"]
	var head: Array = [
		_ring(-0.06, 0.05, 0.05), _ring(0.02, 0.052, 0.05), _ring(0.06, 0.088, 0.094, -0.012),
		_ring(0.11, 0.112, 0.122, -0.01), _ring(0.155, 0.118, 0.127, -0.01), _ring(0.2, 0.117, 0.126, -0.005),
		_ring(0.26, 0.1, 0.108), _ring(0.3, 0.055, 0.06)]
	if far:
		head = [head[0], head[3], head[5], head[7]]
	var head_shades: Array = []
	for i in head.size():
		head_shades.append(skin.darkened(LOW_SHADE * (1.0 - float(i) / (head.size() - 1)) * 0.5))
	_lathe(st, head, body_sides, head_shades, false, true, Transform3D.IDENTITY, PI / body_sides)
	if not far:
		_face_details(st, head[4], head[3], body_sides, c["hair"], skin)

	# Cheveux ou bonnet (même pivot que la tête : même maillage).
	var hair: Color = c["hair"]
	var haircut := str(a.get("haircut", ""))
	if worn == WS.SOUVENIR_STRAW_HAT and haircut == "waystone:bonnet":
		haircut = "waystone:courte" # le chapeau remplace le bonnet à l'écran, même au loin
	match haircut:
		"waystone:bonnet":
			var knit := scarf_color.darkened(BONNET_SHADE)
			var cap: Array = [
				_ring(0.125, 0.128, 0.138, 0.0, 0.07), _ring(0.19, 0.134, 0.144, 0.0, 0.05),
				_ring(0.2, 0.126, 0.136, 0.0, 0.04), _ring(0.29, 0.11, 0.118), _ring(0.355, 0.055, 0.06)]
			if far:
				cap = [cap[0], cap[3], cap[4]]
			_lathe(st, cap, body_sides, _shades(knit, cap.size(), LOW_SHADE), false, true)
		_:
			var cap: Array = [
				_ring(0.12, 0.124, 0.134, 0.006, 0.08), _ring(0.21, 0.127, 0.137, 0.0, 0.03),
				_ring(0.265, 0.112, 0.12), _ring(0.3, 0.084, 0.09), _ring(0.32, 0.042, 0.046)]
			if far:
				cap = [cap[0], cap[2], cap[4]]
			_lathe(st, cap, body_sides, _shades(hair, cap.size(), LOW_SHADE), false, true)
			if haircut == "waystone:queue":
				# Queue courte et ronde, nouée bas sur la nuque et qui tombe
				# contre elle : de profil, rien ne dépasse au-dessus du crâne.
				var tail := Transform3D(Basis(Vector3.RIGHT, PONYTAIL_TILT), PONYTAIL_AT)
				var tail_rings: Array = [_ring(-0.15, 0.014, 0.012), _ring(-0.1, 0.034, 0.028),
					_ring(-0.035, 0.038, 0.032), _ring(0.015, 0.026, 0.024)]
				if far:
					tail_rings = [tail_rings[0], tail_rings[2], tail_rings[3]]
				_lathe(st, tail_rings, hand_sides, _shades(hair, tail_rings.size(), LOW_SHADE), false, true, tail)
	# Souvenirs de la tête : chapeau de paille, plume de crête.
	match souvenir:
		WS.SOUVENIR_STRAW_HAT:
			_straw_hat(st)
		WS.SOUVENIR_GREY_FEATHER:
			_feather(st)
	out["head"] = st.commit()

	# Bras : manche du manteau, épaule arrondie.
	st = _begin()
	var arm: Array = [
		_ring(-0.29, 0.058 * t, 0.057 * t), _ring(-0.2, 0.064 * t, 0.062 * t), _ring(-0.06, 0.074 * t, 0.072 * t),
		_ring(0.02, 0.073 * t, 0.071 * t), _ring(0.05, 0.045 * t, 0.045 * t)]
	if far:
		arm = [arm[0], arm[3]]
	_lathe(st, arm, limb_sides, _shades(coat, arm.size(), LOW_SHADE * 0.5), false, true)
	out["upper_arm"] = st.commit()

	# Avant-bras : manche, revers contrasté avec la peau (Appearance.cuff_color),
	# main en moufle.
	st = _begin()
	var cuff := Appearance.cuff_color(coat, skin, CUFF_SHADE)
	var sleeve: Array = [
		_ring(-0.215, 0.052 * t, 0.05 * t), _ring(-0.195, 0.057 * t, 0.055 * t), _ring(-0.185, 0.051 * t, 0.049 * t),
		_ring(-0.12, 0.053 * t, 0.051 * t), _ring(0.03, 0.057 * t, 0.056 * t)]
	var sleeve_colors: Array = [cuff, cuff, coat.darkened(LOW_SHADE * 0.5), coat.darkened(LOW_SHADE * 0.3), coat]
	if far:
		sleeve = [sleeve[0], sleeve[4]]
		sleeve_colors = [cuff, coat]
	_lathe(st, sleeve, limb_sides, sleeve_colors, true, false)
	var hand: Array = [
		_ring(-0.318, 0.02 * t, 0.015 * t), _ring(-0.295, 0.037 * t, 0.025 * t),
		_ring(-0.255, 0.043 * t, 0.029 * t), _ring(-0.21, 0.034 * t, 0.026 * t)]
	if far:
		hand = [hand[1], hand[3]]
	_lathe(st, hand, hand_sides, _shades(skin, hand.size(), LOW_SHADE * 0.5),
		true, false, Transform3D.IDENTITY, PI / hand_sides)
	out["forearm"] = st.commit()

	# Cuisse : pantalon.
	st = _begin()
	var trousers: Color = c["trousers"]
	# Haut de la cuisse resserré : il reste sous les pans du manteau (même
	# en carrure robuste), qu'il traversait sur les côtés (points de la
	# couleur du pantalon au bas du manteau).
	var thigh: Array = [
		_ring(-0.41, 0.062 * t, 0.064 * t), _ring(-0.2, 0.078 * t, 0.08 * t), _ring(0.0, 0.072 * t, 0.075 * t),
		_ring(0.045, 0.055 * t, 0.058 * t)]
	if far:
		thigh = [thigh[0], thigh[2]]
	_lathe(st, thigh, limb_sides, _shades(trousers, thigh.size(), LOW_SHADE * 0.5), false, true)
	out["thigh"] = st.commit()

	# Jambe : pantalon, botte à revers, semelle.
	st = _begin()
	var shin: Array = [
		_ring(-SHIN, 0.062 * t, 0.1, -0.04), _ring(-0.42, 0.064 * t, 0.1, -0.035),
		_ring(-0.37, 0.058 * t, 0.066 * t, -0.005), _ring(-0.22, 0.062 * t, 0.066 * t),
		_ring(-0.22, 0.054 * t, 0.056 * t), _ring(0.03, 0.064 * t, 0.066 * t)]
	var shin_colors: Array = [SOLE_COLOR, BOOT_COLOR.darkened(0.1), BOOT_COLOR, BOOT_COLOR.lightened(0.08),
		trousers.darkened(LOW_SHADE * 0.5), trousers]
	if far:
		shin = [shin[0], shin[3], shin[5]]
		shin_colors = [SOLE_COLOR, BOOT_COLOR, trousers]
	_lathe(st, shin, limb_sides, shin_colors, true, false)
	out["shin"] = st.commit()

	# Rame du barreur : manche (de la pale vers les mains, le long de +Y
	# depuis l'appui sur la poupe), pale au bout.
	st = _begin()
	_lathe(st, [_ring(-OAR_OUTBOARD, OAR_RADIUS, OAR_RADIUS), _ring(OAR_INBOARD, OAR_RADIUS, OAR_RADIUS)],
		SIDES_HAND[lod], [OAR_COLOR, OAR_COLOR.lightened(0.1)], false, true)
	_box(st, Vector3(0.0, -OAR_OUTBOARD + OAR_BLADE.y * 0.5, 0.0), OAR_BLADE, OAR_COLOR,
		OAR_COLOR.darkened(0.05), OAR_COLOR.darkened(0.2))
	out["oar"] = st.commit()
	set_surface_materials(out)
	return out


# --- Souvenirs (jalon 9) -----------------------------------------------------

## Chapeau de paille (HAT_RINGS) : dessous du bord, bord, dessus, calotte
## fermée ; plus clair en haut, ombré sous le bord.
static func _straw_hat(st: SurfaceTool) -> void:
	var rings: Array = []
	for r: Array in HAT_RINGS:
		rings.append(_ring(r[0], r[1], r[2]))
	var colors: Array = [STRAW_COLOR.darkened(0.3), STRAW_COLOR.darkened(0.08), STRAW_COLOR.darkened(0.15),
		STRAW_COLOR.lightened(0.06)]
	_lathe(st, rings, SOUVENIR_SIDES, colors, false, true, Transform3D.IDENTITY, PI / SOUVENIR_SIDES)


## Plume de crête (FEATHER_RINGS), plantée dans les cheveux : une plume
## plate (4 pans), face vers le dehors.
static func _feather(st: SurfaceTool) -> void:
	var rings: Array = []
	for r: Array in FEATHER_RINGS:
		rings.append(_ring(r[0], r[1], r[2]))
	_lathe(st, rings, 4, Array(FEATHER_COLORS), true, false, _y_along(FEATHER_DIR, FEATHER_FACE, FEATHER_AT))


## Gland de bois (ACORN_NUT, ACORN_CAP) pendu à la bandoulière, sur la
## poitrine (carrure `w`).
static func _acorn(st: SurfaceTool, w: float) -> void:
	var xf := Transform3D(Basis(Vector3.BACK, ACORN_TILT), ACORN_AT * Vector3(w, 1.0, 1.0))
	var nut: Array = []
	for r: Array in ACORN_NUT:
		nut.append(_ring(r[0], r[1], r[1]))
	_lathe(st, nut, SOUVENIR_SIDES, [ACORN_COLOR.darkened(0.25), ACORN_COLOR, ACORN_COLOR.lightened(0.08)],
		false, false, xf)
	var cap: Array = []
	for r: Array in ACORN_CAP:
		cap.append(_ring(r[0], r[1], r[1]))
	_lathe(st, cap, SOUVENIR_SIDES, [ACORN_CAP_COLOR.darkened(0.2), ACORN_CAP_COLOR, ACORN_CAP_COLOR.lightened(0.1)],
		true, false, xf)


## Brin de mousse luisante (SPRIG_LEAVES) épinglé à l'écharpe : des
## feuilles en losanges plats (4 pans) ; leur lueur vient des UV (voir
## souvenir_glow_material), posés par l'appelant.
static func _sprig(st: SurfaceTool, w: float) -> void:
	var at := SPRIG_AT * Vector3(w, 1.0, 1.0)
	for leaf: Array in SPRIG_LEAVES:
		var length: float = leaf[1]
		var rings: Array = [_ring(0.0, 0.0, 0.0), _ring(length * 0.45, SPRIG_WIDTH, SPRIG_WIDTH * 0.25),
			_ring(length, 0.0, 0.0)]
		_lathe(st, rings, 4, [SPRIG_COLOR.darkened(0.35), SPRIG_COLOR, SPRIG_COLOR.lightened(0.15)], false, false,
			_y_along(leaf[0], Vector3.FORWARD, at))


## Collier de coquillages : un cordon de NECKLACE_POINTS points posé sur le
## manteau (anneaux `torso` du tronc, carrure `w`), en creux sur la
## poitrine ; les coquillages (NECKLACE_SHELLS) y pendent, petites
## pyramides tournées vers le dehors.
static func _necklace(st: SurfaceTool, torso: Array, w: float) -> void:
	var points: Array[Vector3] = []
	for i in NECKLACE_POINTS:
		var u := lerpf(-1.0, 1.0, float(i) / (NECKLACE_POINTS - 1))
		points.append(_necklace_point(torso, w, u))
	for i in points.size() - 1:
		# Cordon : un ruban étroit, face vers le dehors.
		var a := points[i]
		var b := points[i + 1]
		var side := Vector3.UP * NECKLACE_CORD
		var c := Vector3(0.0, (a.y + b.y) * 0.5, 0.0)
		_tri_out(st, a - side, b - side, b + side, CORD_COLOR, c)
		_tri_out(st, a - side, b + side, a + side, CORD_COLOR, c)
	for k in NECKLACE_SHELLS.size():
		var hinge := _necklace_point(torso, w, NECKLACE_SHELLS[k])
		var out := Vector3(hinge.x, 0.0, hinge.z).normalized()
		var across := Vector3.UP.cross(out).normalized() * SHELL_SIZE.x * 0.5
		var low := hinge + Vector3.DOWN * SHELL_SIZE.y
		var mid := hinge + Vector3.DOWN * SHELL_SIZE.y * 0.6
		var apex := mid + out * SHELL_SIZE.x * 0.35
		var col: Color = SHELL_COLORS[k % SHELL_COLORS.size()]
		var c := Vector3(0.0, mid.y, 0.0)
		_tri_out(st, hinge, mid + across, apex, col, c)
		_tri_out(st, mid + across, low, apex, col.darkened(0.08), c)
		_tri_out(st, low, mid - across, apex, col.darkened(0.12), c)
		_tri_out(st, mid - across, hinge, apex, col.lightened(0.04), c)


## Point du cordon du collier, de -1 (épaule gauche) à 1 (épaule droite) :
## sur le manteau (anneaux `torso`, interpolés à sa hauteur), écarté de
## NECKLACE_GAP, plus bas au milieu (NECKLACE_LOW) qu'aux bouts.
static func _necklace_point(torso: Array, w: float, u: float) -> Vector3:
	var y := lerpf(NECKLACE_LOW, NECKLACE_HIGH, u * u)
	var r := _surface_at(torso, y)
	var x := u * NECKLACE_HALF * w
	var along := clampf(x / r.x, -1.0, 1.0)
	var z := -r.y * sqrt(1.0 - along * along)
	var out := Vector3(x / r.x / r.x, 0.0, z / r.y / r.y).normalized() # normale de l'ellipse
	return Vector3(x, y, z) + out * NECKLACE_GAP


## Demi-axes (x, z) d'une pièce tournée (anneaux du bas vers le haut) à la
## hauteur `y`, interpolés entre ses deux anneaux voisins.
static func _surface_at(rings: Array, y: float) -> Vector2:
	for i in rings.size() - 1:
		var lo: PackedFloat32Array = rings[i]
		var hi: PackedFloat32Array = rings[i + 1]
		if y <= hi[0] or i == rings.size() - 2:
			var t := clampf(inverse_lerp(lo[0], hi[0], y), 0.0, 1.0)
			return Vector2(lerpf(lo[1], hi[1], t), lerpf(lo[2], hi[2], t))
	return Vector2.ZERO


## Repère d'une pièce tournée dont l'axe (+Y) suit `dir`, posée en
## `origin` ; son épaisseur (z de l'anneau) va vers `thickness_dir` (rendu
## perpendiculaire à l'axe), sa largeur (x) en travers.
static func _y_along(dir: Vector3, thickness_dir: Vector3, origin: Vector3) -> Transform3D:
	var y := dir.normalized()
	var x := y.cross(thickness_dir).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), origin)


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _empty_mesh() -> ArrayMesh:
	return ArrayMesh.new()


## Un anneau d'une pièce tournée : hauteur, demi-axes (x, z), décalage vers
## l'arrière (z) et inclinaison (l'avant monte de `tilt`, l'arrière descend).
static func _ring(y: float, rx: float, rz: float, cz: float = 0.0, tilt: float = 0.0) -> PackedFloat32Array:
	return PackedFloat32Array([y, rx, rz, cz, tilt])


## `n` teintes de `color`, du bas (assombri de `shade`) vers le haut.
static func _shades(color: Color, n: int, shade: float) -> Array:
	var out: Array = []
	for i in n:
		out.append(color.darkened(shade * (1.0 - float(i) / maxf(n - 1, 1))))
	return out


static func _ring_point(r: PackedFloat32Array, angle: float) -> Vector3:
	var s := sin(angle)
	return Vector3(r[1] * cos(angle), r[0] + r[4] * -s, r[3] + r[2] * s)


## Pièce tournée : anneaux du bas vers le haut, `sides` pans à facettes,
## couvercles facultatifs, transformée par `xf`.
static func _lathe(st: SurfaceTool, rings: Array, sides: int, colors: Array, cap_bottom: bool, cap_top: bool,
		xf: Transform3D = Transform3D.IDENTITY, angle0: float = 0.0) -> void:
	var pts: Array = []
	for r: PackedFloat32Array in rings:
		var ring: Array[Vector3] = []
		for k in sides:
			ring.append(xf * _ring_point(r, angle0 + TAU * k / sides))
		pts.append(ring)
	for i in rings.size() - 1:
		var lo: Array[Vector3] = pts[i]
		var hi: Array[Vector3] = pts[i + 1]
		var c0: Color = colors[i]
		var c1: Color = colors[i + 1]
		for k in sides:
			var k1 := (k + 1) % sides
			_quad_tri(st, lo[k], lo[k1], hi[k1], c0, c0, c1)
			_quad_tri(st, lo[k], hi[k1], hi[k], c0, c1, c1)
	if cap_top:
		var top: Array[Vector3] = pts[-1]
		var ct: Color = colors[-1]
		for k in range(1, sides - 1):
			_quad_tri(st, top[0], top[k], top[k + 1], ct, ct, ct)
	if cap_bottom:
		var bottom: Array[Vector3] = pts[0]
		var cb: Color = colors[0]
		for k in range(1, sides - 1):
			_quad_tri(st, bottom[0], bottom[k + 1], bottom[k], cb, cb, cb)


## Triangle d'une pièce tournée : sommets dans le sens de Godot (horaire vu
## de l'extérieur), normale plate sortante. Les triangles dégénérés (anneaux
## confondus) sont sautés.
static func _quad_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	for v: Array in [[a, ca], [b, cb], [c, cc]]:
		st.set_color(v[1])
		st.set_normal(n)
		st.add_vertex(v[0])


## Triangle orienté vers l'extérieur de `center` (petites pièces).
static func _tri_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, center: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.dot((a + b + c) / 3.0 - center) < 0.0:
		_quad_tri(st, a, c, b, col, col, col)
	else:
		_quad_tri(st, a, b, c, col, col, col)


## Pavé centré en `center`, de côtés `size` : dessus, côtés, dessous ;
## transformé par `xf`.
static func _box(st: SurfaceTool, center: Vector3, size: Vector3, top: Color, side: Color, bottom: Color,
		xf: Transform3D = Transform3D.IDENTITY) -> void:
	var h := size * 0.5
	var p: Array[Vector3] = []
	for i in 8:
		p.append(xf * (center + Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z)))
	center = xf * center
	# Faces : indices des quatre coins, couleur.
	var faces := [[[2, 3, 7, 6], top], [[0, 1, 5, 4], bottom], [[0, 2, 6, 4], side], [[1, 3, 7, 5], side],
		[[0, 1, 3, 2], side], [[4, 5, 7, 6], side]]
	for f: Array in faces:
		var q: Array = f[0]
		var col: Color = f[1]
		_tri_out(st, p[q[0]], p[q[1]], p[q[2]], col, center)
		_tri_out(st, p[q[0]], p[q[2]], p[q[3]], col, center)


## Ruban (pan d'écharpe) qui pend sous son attache : largeur en haut et en
## bas, longueur, épaisseur.
static func _ribbon(st: SurfaceTool, w0: float, w1: float, length: float, thick: float, c0: Color, c1: Color) -> void:
	var h := thick * 0.5
	var p: Array[Vector3] = [
		Vector3(-w0 * 0.5, 0.0, -h), Vector3(w0 * 0.5, 0.0, -h), Vector3(w0 * 0.5, 0.0, h), Vector3(-w0 * 0.5, 0.0, h),
		Vector3(-w1 * 0.5, -length, -h), Vector3(w1 * 0.5, -length, -h), Vector3(w1 * 0.5, -length, h),
		Vector3(-w1 * 0.5, -length, h)]
	var center := Vector3(0.0, -length * 0.5, 0.0)
	var quads := [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
	for q: Array in quads:
		_tri_out(st, p[q[0]], p[q[1]], p[q[2]], c0.lerp(c1, 0.5), center)
		_tri_out(st, p[q[0]], p[q[2]], p[q[3]], c0.lerp(c1, 0.5), center)
	_tri_out(st, p[4], p[5], p[6], c1, center)
	_tri_out(st, p[4], p[6], p[7], c1, center)


## Yeux, sourcils et nez sur les deux pans avant de la tête (sommet à l'avant :
## angle0 = PI / sides), entre l'anneau `upper` (yeux) et `lower` (nez). L'œil
## est une pupille sombre sur un blanc (Appearance.face_colors) : lisible sur
## toutes les peaux.
static func _face_details(st: SurfaceTool, upper: PackedFloat32Array, lower: PackedFloat32Array, sides: int,
		hair: Color, skin: Color) -> void:
	var face := Appearance.face_colors(skin, hair)
	var step := TAU / sides
	var front := 1.5 * PI # -Z (sin = -1) : un sommet, l'arête du nez
	var center := Vector3(0.0, upper[0], upper[3])
	for side in [-1, 1]:
		var a := _ring_point(upper, front)
		var b := _ring_point(upper, front + side * step)
		var face_mid := (a + b) * 0.5
		var along := (b - a).normalized()
		var out := (face_mid - center)
		out.y = 0.0
		out = out.normalized()
		var eye := face_mid - along * 0.004 + out * 0.004
		# Blanc de l'œil, puis la pupille un peu devant, côté du nez.
		var wx := along * EYE_WHITE_SIZE.x
		var wy := Vector3.UP * EYE_WHITE_SIZE.y
		_tri_out(st, eye - wx - wy, eye + wx - wy, eye + wx + wy, face["eye_white"], center)
		_tri_out(st, eye - wx - wy, eye + wx + wy, eye - wx + wy, face["eye_white"], center)
		var pupil := eye - along * EYE_WHITE_SIZE.x * 0.25 + out * 0.0015
		var ex := along * EYE_PUPIL_SIZE.x
		var ey := Vector3.UP * EYE_PUPIL_SIZE.y
		_tri_out(st, pupil - ex - ey, pupil + ex - ey, pupil + ex + ey, face["pupil"], center)
		_tri_out(st, pupil - ex - ey, pupil + ex + ey, pupil - ex + ey, face["pupil"], center)
		var brow_at := eye + Vector3.UP * 0.032 + out * 0.003
		var bx := along * 0.02
		var by := Vector3.UP * 0.006
		var brow: Color = face["brow"]
		_tri_out(st, brow_at - bx - by, brow_at + bx - by * 2.0, brow_at + bx + by, brow, center)
		_tri_out(st, brow_at - bx - by, brow_at + bx + by, brow_at - bx + by, brow, center)
	var tip := _ring_point(lower, front)
	var nose_top := Vector3(0.0, lerpf(lower[0], upper[0], 0.75), tip.z)
	var nose_l := Vector3(-0.017, lower[0] - 0.012, tip.z + 0.006)
	var nose_r := Vector3(0.017, lower[0] - 0.012, tip.z + 0.006)
	var nose_tip := Vector3(0.0, lower[0] - 0.006, tip.z - 0.03)
	var nose := skin.darkened(0.05)
	var c := Vector3(0.0, lower[0], tip.z + 0.05)
	_tri_out(st, nose_top, nose_l, nose_tip, nose, c)
	_tri_out(st, nose_top, nose_tip, nose_r, nose.lightened(0.05), c)
	_tri_out(st, nose_l, nose_r, nose_tip, nose.darkened(0.15), c)
