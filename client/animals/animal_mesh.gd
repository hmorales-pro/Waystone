class_name AnimalMesh
extends RefCounted
## Corps des bêtes (jalon 10) : maillages en pièces rigides, construits par du
## code pur à partir de l'archétype (« body »), de la taille et des données
## « look » d'une espèce, jamais d'après sa clé. Gardés en mémoire par espèce
## et par style (VisualSettings.midpoly()) :
## - mid-poly : pièces tournées et biseautées, couleurs dans les sommets, avec
##   les aides du Passeur (PasseurMesh), appelées telles quelles, et son
##   matériau partagé ;
## - blocs : les mêmes pièces en boîtes pleines, mêmes pivots, donc mêmes
##   animations (AnimalMotion).
## Au loin, toute la bête tient dans une seule pièce figée (far_mesh).
##
## Repère : origine au sol, entre les pieds ; l'avant est vers -z. Chaque pièce
## tourne autour de son pivot (measures()["pivots"], dans le corps ; la tête
## porte ce qui est dessus).
##
## Élément montré quand un présent est prêt (« gift_feature ») : une pièce à
## part, « gift », portée par la pièce où il pousse (gift_on). Lueur
## (« glow ») : une seconde surface, au matériau émissif de l'espèce, dont
## l'énergie suit la nuit (set_night). Aucune lumière.

const QUADRUPED := "waystone:quadruped"
const WALKER_BIRD := "waystone:walker_bird"
const HOPPER := "waystone:hopper"
const CRAWLER := "waystone:crawler"
const SWIMMER := "waystone:swimmer"

const BODY := "body"
const HEAD := "head"
const GIFT := "gift"
## Pattes : avant gauche, avant droite, arrière gauche, arrière droite (un
## oiseau n'a que les deux premières ; un crabe, deux groupes par côté ; une
## bête qui nage, ses nageoires).
const LEGS: Array[String] = ["leg_fl", "leg_fr", "leg_bl", "leg_br"]
const PIECES: Array[String] = ["body", "head", "leg_fl", "leg_fr", "leg_bl", "leg_br", "wing_l", "wing_r",
	"claws", "sac", "tail", "gift"]

## Couleurs communes : œil, reflet, bec et pattes des oiseaux.
const EYE_COLOR := Color("1d1b20")
const EYE_LIGHT := Color("f7f5ee")
const BEAK_COLOR := Color("cf9440")
## Une queue plus courte (blocs) n'a pas de boîte à elle en style blocs.
const BOX_TAIL_MIN := 0.12
## Style blocs : tête d'un oiseau un peu plus grosse que ses mesures, et écart
## d'une face peinte (_plate) à la boîte dessous (blocs).
const BOX_SKULL_SCALE := 1.18
const PLATE_GAP := 0.005

static var _cache := {}
static var _measures := {}
static var _glows := {}
static var _night := 0.0


# --- Ce qu'on demande ------------------------------------------------------------------

## Pièces de l'espèce `def` de près : {nom de pièce : ArrayMesh}.
static func pieces(def: Dictionary, midpoly: bool) -> Dictionary:
	return _built(def, midpoly)["pieces"]


## Toute la bête en une seule pièce, simplifiée, debout : au loin.
static func far_mesh(def: Dictionary, midpoly: bool) -> ArrayMesh:
	return _built(def, midpoly)["far"]


## Pièce qui porte l'élément du présent (« body », « head » ou « claws ») :
## toujours une de `pieces`, vide si rien d'autre n'y est dessiné.
static func gift_on(def: Dictionary, midpoly: bool) -> String:
	return _built(def, midpoly)["gift_on"]


## Triangles d'une bête (près : toutes ses pièces, présent compris).
static func triangle_count(def: Dictionary, midpoly: bool, far: bool) -> int:
	if far:
		return PasseurMesh.mesh_triangles(far_mesh(def, midpoly))
	var n := 0
	var parts := pieces(def, midpoly)
	for part: String in parts:
		n += PasseurMesh.mesh_triangles(parts[part])
	return n


## Mesures du corps (blocs), communes aux deux styles et aux animations.
static func measures(def: Dictionary) -> Dictionary:
	var key := _key(def)
	if not _measures.has(key):
		_measures[key] = _measure(def)
	return _measures[key]


## Part de nuit (0 : plein jour, 1 : nuit) : règle la lueur de toutes les bêtes.
static func set_night(night: float) -> void:
	if is_equal_approx(night, _night):
		return
	_night = night
	for key: String in _glows:
		var g: Array = _glows[key]
		(g[0] as StandardMaterial3D).emission_energy_multiplier = glow_energy(g[1], night)


## Énergie de la lueur `glow` ({color, night_only}) à cette part de nuit.
static func glow_energy(glow: Dictionary, night: float) -> float:
	return lerpf(0.0 if glow["night_only"] else WS.ANIMAL_GLOW_DAY_ENERGY, WS.ANIMAL_GLOW_NIGHT_ENERGY,
		clampf(night, 0.0, 1.0))


## Matériau de la lueur `glow` : les couleurs des sommets, plus l'émission.
static func glow_material(glow: Dictionary) -> StandardMaterial3D:
	var color: Color = glow["color"]
	var key := "%s|%s" % [color.to_html(), glow["night_only"]]
	if not _glows.has(key):
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = WS.STYLE_ROUGHNESS
		mat.emission_enabled = true
		mat.emission = Color.from_hsv(color.h, minf(color.s + WS.ANIMAL_GLOW_SATURATION * signf(color.s), 1.0), color.v)
		mat.emission_energy_multiplier = glow_energy(glow, _night)
		_glows[key] = [mat, glow]
	return _glows[key][0]


# --- Construction ----------------------------------------------------------------------

## La même espèce, avec d'autres données (autre pack), a un autre corps.
static func _key(def: Dictionary) -> String:
	return "%s|%d" % [def["key"], hash([def["body"], def["size"], def["look"], def["moves"]])]


static func _built(def: Dictionary, midpoly: bool) -> Dictionary:
	var key := "%s|%s" % [_key(def), midpoly]
	if not _cache.has(key):
		var near := Kit.new(def, midpoly, false)
		_assemble(near)
		var far := Kit.new(def, midpoly, true)
		_assemble(far)
		_cache[key] = {"pieces": near.meshes(), "far": far.merged(), "gift_on": near.gift_parent}
	return _cache[key]


static func _assemble(k: Kit) -> void:
	match k.m["body"]:
		WALKER_BIRD:
			_bird(k)
		HOPPER:
			_hopper(k)
		CRAWLER:
			_crawler(k)
		SWIMMER:
			_swimmer(k)
		_:
			_quadruped(k)
	_add_features(k)


## Une bête en construction : un outil par pièce, les points d'attache des
## éléments (« anchors » : pièce, place, taille), ses couleurs.
class Kit:
	var def: Dictionary
	var m: Dictionary
	var midpoly: bool
	var far: bool
	var coat: Color
	var belly: Color
	var accent: Color
	## Teintes du dos, du flanc, du ventre et du haut des flancs ; de la tête
	## (« cap » : son dessus prend la couleur d'accent).
	var tones: Array[Color]
	var head_tones: Array[Color]
	var features: Array[String]
	var gift_feature: String
	var gift_parent := BODY
	var anchors := {}
	var _tools := {}
	var _glow_tools := {}

	func _init(p_def: Dictionary, p_midpoly: bool, p_far: bool) -> void:
		def = p_def
		m = AnimalMesh.measures(def)
		midpoly = p_midpoly
		far = p_far
		var look: Dictionary = def["look"]
		coat = look["coat"]
		belly = look["belly"]
		accent = look["accent"]
		features = look["features"]
		gift_feature = look["gift_feature"]
		tones = [coat.lightened(0.07), coat, belly, coat.lightened(0.035)]
		head_tones = tones.duplicate()
		if not midpoly and features.has("waystone:moss_tufts"):
			tones[0] = accent
		if features.has("waystone:cap"):
			head_tones[0] = accent
			head_tones[3] = accent

	func on(piece: String) -> SurfaceTool:
		if not _tools.has(piece):
			_tools[piece] = PasseurMesh._begin()
		return _tools[piece]

	## Outil de l'élément `feature` posé sur `piece`. Celui du présent a sa
	## pièce à lui, au même repère ; au loin, il n'est pas dessiné (null).
	func feature_tool(feature: String, piece: String) -> SurfaceTool:
		if feature != gift_feature:
			return on(piece)
		gift_parent = piece
		return null if far else on(GIFT)

	func glow_tool(feature: String, piece: String) -> SurfaceTool:
		if (def["look"]["glow"] as Dictionary).is_empty():
			return feature_tool(feature, piece)
		if feature == gift_feature:
			gift_parent = piece
			if far:
				return null
			piece = GIFT
		if not _glow_tools.has(piece):
			_glow_tools[piece] = PasseurMesh._begin()
		return _glow_tools[piece]

	func meshes() -> Dictionary:
		var out := {}
		for piece: String in PIECES:
			var mesh := ArrayMesh.new()
			if _tools.has(piece):
				_commit(_tools[piece], mesh, PasseurMesh.material())
			if _glow_tools.has(piece):
				_commit(_glow_tools[piece], mesh, AnimalMesh.glow_material(def["look"]["glow"]))
			if mesh.get_surface_count() > 0:
				out[piece] = mesh
		# Le présent pousse sur une pièce que rien d'autre ne dessine (la tête
		# d'un crabe sans yeux) : vide, elle le porte et l'anime quand même.
		if out.has(GIFT) and not out.has(gift_parent):
			out[gift_parent] = ArrayMesh.new()
		return out

	## Toutes les pièces à leur place de repos, dans un seul maillage.
	func merged() -> ArrayMesh:
		var body := PasseurMesh._begin()
		var glow := PasseurMesh._begin()
		var parts := meshes()
		for piece: String in parts:
			var mesh: ArrayMesh = parts[piece]
			var at := Transform3D(Basis.IDENTITY, m["pivots"][piece])
			for i in mesh.get_surface_count():
				var plain := mesh.surface_get_material(i) == PasseurMesh.material()
				(body if plain else glow).append_from(mesh, i, at)
		var out := ArrayMesh.new()
		_commit(body, out, PasseurMesh.material())
		if not _glow_tools.is_empty():
			_commit(glow, out, AnimalMesh.glow_material(def["look"]["glow"]))
		return out

	func _commit(st: SurfaceTool, mesh: ArrayMesh, mat: Material) -> void:
		var i := mesh.get_surface_count()
		st.commit(mesh)
		if mesh.get_surface_count() > i:
			mesh.surface_set_material(i, mat)


# --- Mesures ---------------------------------------------------------------------------

static func _measure(def: Dictionary) -> Dictionary:
	var size: Vector3 = def["size"]
	var p: Dictionary = def["look"]["proportions"]
	var m := {"body": def["body"], "size": size, "lift": Animals.body_lift(def), "pivots": {BODY: Vector3.ZERO}}
	match def["body"]:
		WALKER_BIRD:
			_measure_bird(m, size, p)
		HOPPER:
			_measure_hopper(m, size, p)
		CRAWLER:
			_measure_crawler(m, size, p)
		SWIMMER:
			_measure_swimmer(m, size, p)
		_:
			_measure_quadruped(m, size, p)
	var pivots: Dictionary = m["pivots"]
	pivots[GIFT] = Vector3.ZERO
	m["center"] = Vector3(0, m["belly_y"] + float(m["trunk"]) * 0.5, 0)
	m["graze"] = _graze_pitch(m)
	return m


## Tangage de la tête (rad) qui amène le museau au ras du sol, sans la
## retourner sous le corps.
static func _graze_pitch(m: Dictionary) -> float:
	if not (m["pivots"] as Dictionary).has(HEAD):
		return -0.5
	var neck: Vector3 = m["pivots"][HEAD]
	var muzzle: Vector3 = m["head_at"] + Vector3(0, 0, -(m["head"] as Vector3).z * 0.5)
	var target: float = (m["size"] as Vector3).y * 0.06
	var best := 0.0
	var off := INF
	for i in 37:
		var a := -0.05 * i
		var y := neck.y + muzzle.y * cos(a) - muzzle.z * sin(a)
		if absf(y - target) < off:
			off = absf(y - target)
			best = a
	return best


static func _measure_quadruped(m: Dictionary, size: Vector3, p: Dictionary) -> void:
	var legs := size.y * (0.2 + 0.24 * minf(p["legs"], 1.2))
	var rise := size.y * (0.06 + 0.25 * minf(p["neck"], 1.4))
	var hl := clampf(size.z * float(p["head"]) * 0.85, size.y * 0.12, size.y * 0.45)
	var head := Vector3(minf(hl * 0.52, size.x * 0.62), hl * 0.56, hl)
	var head_y := size.y * 0.9 - head.y * 0.5
	var trunk := clampf((head_y - rise - legs) / 0.72, size.y * 0.2, size.y * 0.42)
	var tail := size.z * float(p["tail"])
	var rear := size.z * 0.5 - tail * 0.5
	var front := minf(-size.z * 0.5 + hl * 0.72, rear - size.z * 0.4)
	var w := size.x * 0.33
	m["legs"] = legs
	m["belly_y"] = legs
	m["trunk"] = trunk
	m["half_width"] = w
	m["front"] = front
	m["rear"] = rear
	m["head"] = head
	m["tail"] = tail
	m["hip"] = legs + trunk * 0.3
	var neck := Vector3(0, legs + trunk * 0.7, front + trunk * 0.28)
	m["head_at"] = Vector3(0, head_y - neck.y, -size.z * 0.5 + hl * 0.5 - neck.z)
	m["pivots"].merge({
		HEAD: neck,
		"leg_fl": Vector3(-w * 0.58, m["hip"], front + trunk * 0.42),
		"leg_fr": Vector3(w * 0.58, m["hip"], front + trunk * 0.42),
		"leg_bl": Vector3(-w * 0.58, m["hip"], rear - trunk * 0.42),
		"leg_br": Vector3(w * 0.58, m["hip"], rear - trunk * 0.42),
		"tail": Vector3(0, legs + trunk * 0.82, rear - trunk * 0.06),
	})


static func _measure_bird(m: Dictionary, size: Vector3, p: Dictionary) -> void:
	var legs := size.y * (0.1 + 0.4 * minf(p["legs"], 1.2))
	var skull := clampf(size.z * float(p["head"]) * 0.95, size.y * 0.12, size.y * 0.4)
	var rise := size.y * (0.05 + 0.5 * minf(p["neck"], 1.0))
	var head_y := size.y - skull * 0.55
	var trunk := clampf((head_y - rise - legs) / 0.66, size.y * 0.25, size.x * 0.64)
	head_y = legs + trunk * 0.66 + rise
	var tail := size.z * float(p["tail"])
	var rear := size.z * 0.5 - tail
	var beak := skull * 0.6
	var front := -size.z * 0.5 + (skull + beak) * 0.42
	var w := size.x * 0.36
	m["legs"] = legs
	m["belly_y"] = legs
	m["trunk"] = trunk
	m["half_width"] = w
	m["front"] = front
	m["rear"] = rear
	m["head"] = Vector3(skull * 0.86, skull * 0.9, skull)
	m["beak"] = beak
	m["tail"] = tail
	m["hip"] = legs + trunk * 0.2
	var neck := Vector3(0, legs + trunk * 0.66, front + trunk * 0.32)
	m["head_at"] = Vector3(0, head_y - neck.y, -size.z * 0.5 + beak + skull * 0.5 - neck.z)
	var mid := (front + rear) * 0.5
	m["pivots"].merge({
		HEAD: neck,
		"leg_fl": Vector3(-w * 0.45, m["hip"], mid),
		"leg_fr": Vector3(w * 0.45, m["hip"], mid),
		"wing_l": Vector3(-w * 0.86, legs + trunk * 0.8, front + (rear - front) * 0.28),
		"wing_r": Vector3(w * 0.86, legs + trunk * 0.8, front + (rear - front) * 0.28),
		"tail": Vector3(0, legs + trunk * 0.72, rear - trunk * 0.12),
	})


static func _measure_hopper(m: Dictionary, size: Vector3, p: Dictionary) -> void:
	var legs := size.y * 0.24 * minf(float(p["legs"]) * 2.0, 1.4)
	var trunk := size.y * 0.5
	var hl := size.z * clampf(p["head"], 0.2, 0.6)
	m["legs"] = legs
	m["belly_y"] = legs * 0.5
	m["trunk"] = trunk
	m["half_width"] = size.x * 0.36
	m["front"] = -size.z * 0.5 + hl * 0.55
	m["rear"] = size.z * 0.48
	m["head"] = Vector3(size.x * 0.66, size.y * 0.42, hl)
	m["tail"] = size.z * float(p["tail"])
	m["hip"] = legs * 0.5 + trunk * 0.4
	var neck := Vector3(0, legs * 0.5 + trunk * 0.62, float(m["front"]) + hl * 0.35)
	m["head_at"] = Vector3(0, size.y * 0.08, -size.z * 0.5 + hl * 0.5 - neck.z)
	var x := size.x * 0.3
	m["pivots"].merge({
		HEAD: neck,
		"leg_fl": Vector3(-x * 0.85, legs * 0.5 + trunk * 0.3, float(m["front"]) + size.z * 0.12),
		"leg_fr": Vector3(x * 0.85, legs * 0.5 + trunk * 0.3, float(m["front"]) + size.z * 0.12),
		"leg_bl": Vector3(-x, legs * 0.5 + trunk * 0.34, size.z * 0.3),
		"leg_br": Vector3(x, legs * 0.5 + trunk * 0.34, size.z * 0.3),
		"sac": Vector3(0, neck.y + size.y * 0.08 - size.y * 0.42 * 0.36, -size.z * 0.5 + hl * 0.36),
		"tail": Vector3(0, legs * 0.5 + trunk * 0.6, size.z * 0.42),
	})


static func _measure_crawler(m: Dictionary, size: Vector3, p: Dictionary) -> void:
	var legs := size.y * (0.16 + 0.32 * minf(p["legs"], 1.2))
	var trunk := size.y * 0.46
	m["legs"] = legs
	m["belly_y"] = legs * 0.62
	m["trunk"] = trunk
	m["half_width"] = size.x * 0.36
	m["front"] = -size.z * 0.36
	m["rear"] = size.z * 0.4
	m["head"] = Vector3(size.x * 0.3, size.y * 0.24, size.y * 0.24)
	m["tail"] = size.z * float(p["tail"])
	m["hip"] = float(m["belly_y"]) + trunk * 0.3
	var y: float = m["belly_y"]
	m["head_at"] = Vector3(0, size.y * 0.2, 0)
	var x: float = float(m["half_width"]) * 0.82
	m["pivots"].merge({
		HEAD: Vector3(0, y + trunk * 0.72, -size.z * 0.26),
		"leg_fl": Vector3(-x, m["hip"], -size.z * 0.1),
		"leg_fr": Vector3(x, m["hip"], -size.z * 0.1),
		"leg_bl": Vector3(-x, m["hip"], size.z * 0.12),
		"leg_br": Vector3(x, m["hip"], size.z * 0.12),
		"claws": Vector3(0, y + trunk * 0.4, -size.z * 0.24),
		"tail": Vector3(0, y + trunk * 0.5, size.z * 0.36),
	})


static func _measure_swimmer(m: Dictionary, size: Vector3, p: Dictionary) -> void:
	var tail := size.z * clampf(p["tail"], 0.15, 0.5)
	var trunk := size.y * 0.72
	m["legs"] = 0.0
	m["belly_y"] = size.y * 0.06
	m["trunk"] = trunk
	m["half_width"] = size.x * 0.4
	m["front"] = -size.z * 0.5
	m["rear"] = size.z * 0.5 - tail
	m["head"] = Vector3(size.x * 0.6, trunk * 0.7, size.z * clampf(p["head"], 0.15, 0.5))
	m["tail"] = tail
	m["hip"] = trunk * 0.3
	var y: float = float(m["belly_y"]) + trunk * 0.5
	m["pivots"].merge({
		"leg_fl": Vector3(-size.x * 0.32, y - trunk * 0.26, -size.z * 0.2),
		"leg_fr": Vector3(size.x * 0.32, y - trunk * 0.26, -size.z * 0.2),
		"tail": Vector3(0, y, float(m["rear"]) - tail * 0.1),
	})


# --- Les cinq archétypes ----------------------------------------------------------------

static func _quadruped(k: Kit) -> void:
	var m := k.m
	var w: float = m["half_width"]
	var t: float = m["trunk"]
	var y: float = float(m["belly_y"]) + t * 0.5
	var front: float = m["front"]
	var rear: float = m["rear"]
	var span := rear - front
	var head: Vector3 = m["head"]
	var at: Vector3 = m["head_at"]
	var hip: float = m["hip"]
	var hoof := k.coat.darkened(0.6)
	var shin := k.coat.darkened(0.2)
	k.anchors = {
		"crown": [HEAD, at + Vector3(0, head.y * 0.46, head.z * 0.2), head.z],
		"brow": [HEAD, at + Vector3(0, head.y * 0.1, -head.z * 0.02), head.z],
		"chin": [HEAD, at + Vector3(0, -head.y * 0.42, -head.z * 0.22), head.z],
		"cheek": [HEAD, at + Vector3(head.x * 0.36, -head.y * 0.2, -head.z * 0.36), head.z],
		"neck": [BODY, m["pivots"][HEAD], t],
		"back": [BODY, Vector3(0, y + t * 0.47, (front + rear) * 0.5), t],
		"rump": [BODY, Vector3(0, y + t * 0.4, rear - t * 0.3), t],
		"span": [BODY, Vector3(w, 0, span), t],
		"claw": [BODY, Vector3(w * 0.9, y - t * 0.2, front), t],
	}
	if not k.midpoly:
		_brick(k.on(BODY), Vector3(0, y, (front + rear) * 0.5), Vector3(w * 2.0, t, span), k.tones)
		if not k.far:
			# Cou couché, du dedans du tronc à la tête : il sort par le dessus, son
			# pied reste caché quand elle lève ou baisse la tête.
			var root := Vector3(0, t * 0.04, t * 0.26)
			_open_brick(k.on(HEAD), Vector3(0, (at - root).length() * 0.5, 0), Vector3(w * 0.8, (at - root).length(), t * 0.34),
				[k.coat, k.coat, k.coat], [Vector3.UP, Vector3.DOWN], PasseurMesh._y_along(at - root, Vector3.UP, root))
			# À sa place : le museau clair et le nez, peints sur la face avant.
			var face := at + Vector3(0, 0, -head.z * 0.5 - PLATE_GAP)
			_plate(k.on(HEAD), face + Vector3(0, -head.y * 0.2, 0), Vector3.FORWARD, Vector2(head.x * 0.98, head.y * 0.58), k.belly)
			_plate(k.on(HEAD), face + Vector3(0, -head.y * 0.06, -PLATE_GAP), Vector3.FORWARD, Vector2(head.x * 0.44, head.y * 0.26), EYE_COLOR)
		_brick(k.on(HEAD), at, Vector3(head.x, head.y, head.z), k.head_tones)
		if not k.features.has("waystone:horns"): # les cornes tiennent leur place
			_brick(k.on(HEAD), at + Vector3(0, head.y * 0.62, head.z * 0.24), Vector3(head.x * 1.5, head.y * 0.3, head.z * 0.14),
				[shin, shin, k.belly])
		_box_eyes(k, at + Vector3(0, head.y * 0.2, -head.z * 0.12), head)
		for leg in LEGS:
			_brick(k.on(leg), Vector3(0, -hip * 0.5, 0), Vector3(w * 0.42, hip, w * 0.42), [shin, shin, hoof])
		if float(m["tail"]) >= BOX_TAIL_MIN:
			_brick(k.on("tail"), Vector3(0, -t * 0.16, float(m["tail"]) * 0.42), Vector3(w * 0.5, t * 0.4, m["tail"]), [k.coat, k.coat, k.belly])
		return
	var h := t * 0.5
	if k.far:
		_hull(k.on(BODY), [[rear, y + t * 0.08, w * 0.6, h * 0.62], [(front + rear) * 0.5, y, w * 0.94, h],
			[front, y + t * 0.05, w * 0.6, h * 0.72]], 6, k.tones)
		_limb(k.on(HEAD), Vector3(0, -t * 0.1, t * 0.06), at, Vector2(w * 0.5, t * 0.32), Vector2(head.x * 0.3, head.x * 0.36), 4, k.coat, k.coat)
		_hull(k.on(HEAD), [[at.z + head.z * 0.42, at.y, head.x * 0.42, head.y * 0.46],
			[at.z - head.z * 0.5, at.y - head.y * 0.16, head.x * 0.24, head.y * 0.26]], 5, k.head_tones)
		for side: float in [-1.0, 1.0]:
			_leaf(k.on(HEAD), at + Vector3(side * head.x * 0.36, head.y * 0.32, head.z * 0.28),
				Vector3(side * 0.8, 1.0, 0.2), head.z * 0.4, head.x * 0.2, shin)
		for leg in LEGS:
			_limb(k.on(leg), Vector3.ZERO, Vector3(0, -hip, 0), Vector2(w * 0.3, w * 0.34), Vector2(w * 0.16, w * 0.16), 3, shin, hoof)
		_leaf(k.on("tail"), Vector3.ZERO, Vector3(0, -0.5, 1.0), float(m["tail"]) + t * 0.1, w * 0.24, k.belly)
		return
	_hull(k.on(BODY), [
		[rear, y + t * 0.12, w * 0.42, h * 0.4],
		[rear - span * 0.09, y + t * 0.03, w * 0.84, h * 0.88],
		[rear - span * 0.28, y, w * 0.98, h * 0.98],
		[rear - span * 0.52, y + t * 0.03, w * 0.92, h * 0.88],
		[rear - span * 0.78, y - t * 0.02, w, h * 1.04],
		[rear - span * 0.94, y + t * 0.03, w * 0.76, h * 0.86],
		[front, y + t * 0.1, w * 0.44, h * 0.5]], 8, k.tones)
	var neck := k.on(HEAD)
	var nape := at + Vector3(0, -head.y * 0.06, head.z * 0.26)
	var throat := Vector3(0, -t * 0.1, t * 0.12)
	var bend := throat.lerp(nape, 0.55) + Vector3(0, -t * 0.03, -t * 0.04)
	_tube(neck, [throat, bend, nape], [Vector2(w * 0.6, t * 0.42), Vector2(w * 0.42, t * 0.28), Vector2(head.x * 0.34, head.x * 0.42)], 6,
		[k.coat, k.coat, k.coat])
	_hull(neck, [
		[at.z + head.z * 0.46, at.y + head.y * 0.02, head.x * 0.28, head.y * 0.3],
		[at.z + head.z * 0.24, at.y + head.y * 0.02, head.x * 0.5, head.y * 0.5],
		[at.z - head.z * 0.08, at.y - head.y * 0.04, head.x * 0.46, head.y * 0.44],
		[at.z - head.z * 0.3, at.y - head.y * 0.18, head.x * 0.29, head.y * 0.29],
		[at.z - head.z * 0.5, at.y - head.y * 0.2, head.x * 0.24, head.y * 0.24]], 8, k.head_tones)
	_gem(neck, at + Vector3(0, -head.y * 0.1, -head.z * 0.5), Vector3.FORWARD, Vector2(head.x * 0.15, head.y * 0.1), head.z * 0.04, EYE_COLOR)
	for side: float in [-1.0, 1.0]:
		_leaf(neck, at + Vector3(side * head.x * 0.36, head.y * 0.34, head.z * 0.3), Vector3(side * 0.85, 1.0, 0.25),
			head.z * 0.46, head.x * 0.24, shin)
		_eye(neck, at + Vector3(side * head.x * 0.45, head.y * 0.12, -head.z * 0.02), Vector3(side, 0.1, -0.35), head.z * 0.1, k.belly)
	for leg in LEGS:
		var st := k.on(leg)
		var rear_leg := leg.begins_with("leg_b")
		# Le jarret d'une patte arrière est en retrait.
		var knee := Vector3(0, -hip * 0.52, w * (0.2 if rear_leg else -0.04))
		var thigh := Vector2(w * 0.34, t * (0.36 if rear_leg else 0.28))
		_tube(st, [Vector3.ZERO, knee, Vector3(0, -hip * 0.9, 0)], [thigh, Vector2(w * 0.17, w * 0.2), Vector2(w * 0.12, w * 0.13)], 5,
			[k.coat, shin, shin])
		_limb(st, Vector3(0, -hip * 0.88, 0), Vector3(0, -hip, 0), Vector2(w * 0.14, w * 0.15), Vector2(w * 0.17, w * 0.2), 5, hoof, hoof)
	var tail: float = maxf(m["tail"], t * 0.2)
	_tube(k.on("tail"), [Vector3.ZERO, Vector3(0, -tail * 0.35, tail * 0.6), Vector3(0, -tail * 0.9, tail * 0.9)],
		[Vector2(w * 0.2, t * 0.1), Vector2(w * 0.26, t * 0.13), Vector2.ZERO], 5, [k.coat, k.belly, k.belly])


static func _bird(k: Kit) -> void:
	var m := k.m
	var w: float = m["half_width"]
	var t: float = m["trunk"]
	var y: float = float(m["belly_y"]) + t * 0.5
	var front: float = m["front"]
	var rear: float = m["rear"]
	var span := rear - front
	var head: Vector3 = m["head"]
	var at: Vector3 = m["head_at"]
	var hip: float = m["hip"]
	var beak: float = m["beak"]
	var tail: float = m["tail"]
	var tip := k.accent.lerp(k.coat, 0.25)
	k.anchors = {
		"crown": [HEAD, at + Vector3(0, head.y * 0.44, head.z * 0.2), head.z * 1.3],
		"brow": [HEAD, at + Vector3(0, head.y * 0.1, -head.z * 0.1), head.z],
		"chin": [HEAD, at + Vector3(0, -head.y * 0.4, -head.z * 0.3), head.z],
		"cheek": [HEAD, at + Vector3(head.x * 0.3, -head.y * 0.18, -head.z * 0.36), head.z],
		"neck": [BODY, m["pivots"][HEAD], t],
		"back": [BODY, Vector3(0, y + t * 0.46, (front + rear) * 0.5), t],
		"rump": [BODY, Vector3(0, y + t * 0.3, rear - t * 0.2), t],
		"span": [BODY, Vector3(w, 0, span), t],
		"claw": [BODY, Vector3(w * 0.8, y - t * 0.2, front), t],
	}
	var fluffy := k.features.has("waystone:feather_feet")
	var forked := k.features.has("waystone:forked_tail")
	var foot := k.belly if fluffy else BEAK_COLOR
	if not k.midpoly:
		# Un tronc d'oiseau, plus long que haut et large, sous une tête dégagée.
		var skull := head * BOX_SKULL_SCALE
		var face := at + Vector3(0, head.y * 0.1, -head.z * 0.14)
		var chin: float = (m["pivots"][HEAD] as Vector3).y + face.y - skull.y * 0.5
		var top := minf(float(m["belly_y"]) + t * 0.96, chin + skull.y * 0.08)
		var deep := minf(t * 0.9, span * 0.56)
		var wide := minf(w * 1.8, span * 0.66)
		_brick(k.on(BODY), Vector3(0, top - deep * 0.5, (front + rear) * 0.5), Vector3(wide, deep, span), k.tones)
		# Cou : du haut du tronc à la tête, en retrait du poitrail.
		var nape := top - t * 0.14 - (m["pivots"][HEAD] as Vector3).y
		_open_brick(k.on(HEAD), Vector3(0, (nape + face.y) * 0.5, face.z * 0.5 + head.z * 0.08), Vector3(head.x * 0.7, absf(face.y - nape), head.z * 0.54),
			[k.coat, k.coat, k.belly], [] if k.far else [Vector3.UP, Vector3.DOWN])
		_brick(k.on(HEAD), face, skull, k.head_tones)
		_brick(k.on(HEAD), face + Vector3(0, -skull.y * 0.1, -skull.z * 0.5 - beak * 0.4), Vector3(head.x * 0.34, head.y * 0.26, beak * 0.9),
			[BEAK_COLOR, BEAK_COLOR, BEAK_COLOR.darkened(0.2)])
		for side: float in [-1.0, 1.0]:
			# Les pattes, à découvert sous le ventre ; à la place des faces cachées
			# (dessus des pattes, bouts du cou), deux yeux : au flanc et de face.
			var leg_w := w * (0.42 if fluffy else 0.26)
			var leg := k.on(LEGS[1] if side > 0.0 else LEGS[0])
			var reach := maxf(top - deep * 0.8 - hip, 0.0)
			_open_brick(leg, Vector3(0, (reach - hip) * 0.5, 0), Vector3(leg_w, hip + reach, leg_w), [foot, foot, foot],
				[] if k.far else [Vector3.UP])
			if not k.far:
				var eye := skull.y * 0.26
				_plate(k.on(HEAD), face + Vector3(side * (skull.x * 0.5 + PLATE_GAP), skull.y * 0.08, eye * 0.6 - skull.z * 0.5),
					Vector3(side, 0, 0), Vector2(eye * 1.2, eye), EYE_COLOR)
				_plate(k.on(HEAD), face + Vector3(side * (skull.x * 0.5 - eye * 0.35), skull.y * 0.08, -skull.z * 0.5 - PLATE_GAP),
					Vector3.FORWARD, Vector2(eye * 0.7, eye), EYE_COLOR)
			# Aile repliée contre le flanc, quelle que soit la largeur du tronc.
			_brick(k.on("wing_r" if side > 0.0 else "wing_l"), Vector3(side * (wide * 0.5 + w * 0.07 - w * 0.86), top - deep * 0.46 - (float(m["belly_y"]) + t * 0.8), span * 0.34),
				Vector3(w * 0.2, deep * 0.62, span * 0.78), [k.coat.darkened(0.12), k.coat.darkened(0.12), tip])
		if forked:
			for side: float in [-1.0, 1.0]:
				_brick(k.on("tail"), Vector3(side * w * 0.42, 0, tail * 0.5), Vector3(w * 0.3, t * 0.12, tail), [tip, tip, k.belly])
		else:
			_brick(k.on("tail"), Vector3(0, 0, tail * 0.45), Vector3(w * 1.1, t * 0.14, tail * 1.1), [tip, tip, k.belly])
		return
	var h := t * 0.5
	if k.far:
		# Ses flancs ont la teinte des ailes repliées de près (_wing : l'épaule,
		# puis la pointe) : le passage au dessin lointain ne change pas l'oiseau.
		var middle := [(front + rear) * 0.5 + span * 0.1, y, w, h]
		var under := k.coat.lerp(k.belly, 0.3)
		var wing := k.coat.darkened(0.1)
		_hull(k.on(BODY), [[rear, y + t * 0.18, w * 0.3, h * 0.3], middle], 6, [k.tones[0], tip, under, tip])
		_hull(k.on(BODY), [middle, [front + span * 0.12, y, w * 0.8, h * 0.84], [front, y + t * 0.1, w * 0.36, h * 0.36]], 6,
			[k.tones[0], wing, under, wing])
		_limb(k.on(HEAD), Vector3(0, -t * 0.12, 0), at, Vector2(head.x * 0.46, head.z * 0.44), Vector2(head.x * 0.3, head.z * 0.3), 4, k.coat, k.coat)
		_hull(k.on(HEAD), [[at.z + head.z * 0.42, at.y, head.x * 0.4, head.y * 0.42],
			[at.z - head.z * 0.42, at.y, head.x * 0.36, head.y * 0.38]], 5, k.head_tones)
		_limb(k.on(HEAD), at + Vector3(0, -head.y * 0.06, -head.z * 0.36), at + Vector3(0, -head.y * 0.14, -head.z * 0.5 - beak),
			Vector2(head.x * 0.2, head.y * 0.16), Vector2.ZERO, 4, BEAK_COLOR, BEAK_COLOR)
		for i in 2:
			_limb(k.on(LEGS[i]), Vector3.ZERO, Vector3(0, -hip, 0), Vector2(w * 0.2, w * 0.2), Vector2(w * 0.12, w * 0.12), 3, foot, foot)
		_leaf(k.on("tail"), Vector3.ZERO, Vector3(0, 0.05, 1.0), tail * 1.1, w * 0.6, tip)
		return
	_hull(k.on(BODY), [
		[rear, y + t * 0.24, w * 0.3, h * 0.24],
		[rear - span * 0.16, y + t * 0.12, w * 0.68, h * 0.62],
		[rear - span * 0.42, y + t * 0.0, w * 0.96, h * 0.98],
		[rear - span * 0.68, y - t * 0.02, w, h],
		[rear - span * 0.88, y + t * 0.04, w * 0.78, h * 0.8],
		[front, y + t * 0.12, w * 0.4, h * 0.42]], 8, k.tones)
	var st := k.on(HEAD)
	var nape := at + Vector3(0, -head.y * 0.2, head.z * 0.1)
	_tube(st, [Vector3(0, -t * 0.16, t * 0.06), nape * 0.55, nape],
		[Vector2(head.x * 0.62, head.z * 0.6), Vector2(head.x * 0.4, head.z * 0.4), Vector2(head.x * 0.34, head.z * 0.34)], 6,
		[k.coat, k.coat, k.coat])
	_hull(st, [
		[at.z + head.z * 0.5, at.y + head.y * 0.02, head.x * 0.24, head.y * 0.26],
		[at.z + head.z * 0.26, at.y + head.y * 0.02, head.x * 0.47, head.y * 0.47],
		[at.z - head.z * 0.14, at.y, head.x * 0.48, head.y * 0.48],
		[at.z - head.z * 0.46, at.y - head.y * 0.06, head.x * 0.26, head.y * 0.28]], 8, k.head_tones)
	_limb(st, at + Vector3(0, -head.y * 0.06, -head.z * 0.42), at + Vector3(0, -head.y * 0.2, -head.z * 0.5 - beak),
		Vector2(head.x * 0.2, head.y * 0.18), Vector2.ZERO, 5, BEAK_COLOR, BEAK_COLOR.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		_eye(st, at + Vector3(side * head.x * 0.43, head.y * 0.1, -head.z * 0.2), Vector3(side, 0.1, -0.5), head.z * 0.12, k.belly)
	for i in 2:
		var leg := k.on(LEGS[i])
		if fluffy:
			_limb(leg, Vector3.ZERO, Vector3(0, -hip * 0.94, 0), Vector2(w * 0.32, w * 0.34), Vector2(w * 0.3, w * 0.36), 6, k.coat, k.belly)
			_gem(leg, Vector3(0, -hip * 0.98, -w * 0.05), Vector3.FORWARD, Vector2(w * 0.32, hip * 0.08), w * 0.7, foot)
		else:
			var knee := Vector3(0, -hip * 0.42, w * 0.1)
			_limb(leg, Vector3.ZERO, knee, Vector2(w * 0.28, w * 0.3), Vector2(w * 0.13, w * 0.13), 5, k.coat, k.coat, false, true)
			_limb(leg, knee + Vector3(0, hip * 0.02, 0), Vector3(0, -hip * 0.97, 0), Vector2(w * 0.09, w * 0.09), Vector2(w * 0.08, w * 0.08), 4, foot, foot)
			for toe: float in [-0.55, 0.0, 0.55]:
				_gem(leg, Vector3(0, -hip * 0.985, 0), Vector3(toe, 0, -1), Vector2(w * 0.1, hip * 0.05), w * 0.5, foot)
	for side: float in [-1.0, 1.0]:
		_wing(k.on("wing_r" if side > 0.0 else "wing_l"), side, w, t, span, k.coat.darkened(0.1), tip)
	var tail_st := k.on("tail")
	if forked:
		for side: float in [-1.0, 1.0]:
			_limb(tail_st, Vector3(side * w * 0.12, 0, 0), Vector3(side * w * 0.55, t * 0.04, tail * 1.15), Vector2(w * 0.24, t * 0.09),
				Vector2.ZERO, 4, k.coat, tip)
	else:
		for side: float in [-1.0, 0.0, 1.0]:
			_limb(tail_st, Vector3(side * w * 0.1, 0, 0), Vector3(side * w * 0.42, t * 0.12, tail * (1.0 if side == 0.0 else 0.88)),
				Vector2(w * 0.26, t * 0.08), Vector2(w * 0.24, t * 0.03), 4, k.coat, tip)


## Aile repliée contre le flanc : elle pend à son pivot (le haut de l'épaule)
## et s'étire vers l'arrière ; AnimalMotion l'ouvre.
static func _wing(st: SurfaceTool, side: float, w: float, t: float, span: float, color: Color, tip: Color) -> void:
	_hull(st, [
		[-span * 0.08, -t * 0.2, w * 0.05, t * 0.16],
		[span * 0.12, -t * 0.26, w * 0.14, t * 0.3],
		[span * 0.42, -t * 0.22, w * 0.1, t * 0.24]], 6, [color, color, color.darkened(0.08)],
		Transform3D(Basis.IDENTITY, Vector3(side * w * 0.04, 0, 0)))
	_hull(st, [
		[span * 0.42, -t * 0.22, w * 0.1, t * 0.24],
		[span * 0.86, -t * 0.1, 0.0, 0.0]], 6, [tip, tip, tip],
		Transform3D(Basis.IDENTITY, Vector3(side * w * 0.04, 0, 0)))


static func _hopper(k: Kit) -> void:
	var m := k.m
	var w: float = m["half_width"]
	var t: float = m["trunk"]
	var y: float = float(m["belly_y"]) + t * 0.5
	var front: float = m["front"]
	var rear: float = m["rear"]
	var span := rear - front
	var head: Vector3 = m["head"]
	var at: Vector3 = m["head_at"]
	var low := k.coat.darkened(0.12)
	k.anchors = {
		"crown": [HEAD, at + Vector3(0, head.y * 0.4, head.z * 0.1), head.z],
		"brow": [HEAD, at + Vector3(0, head.y * 0.2, 0), head.z],
		"chin": [HEAD, at + Vector3(0, -head.y * 0.4, -head.z * 0.2), head.z],
		"cheek": [HEAD, at + Vector3(head.x * 0.4, -head.y * 0.1, -head.z * 0.3), head.z],
		"neck": [BODY, m["pivots"][HEAD], t],
		"back": [BODY, Vector3(0, y + t * 0.4, front + span * 0.5), t],
		"rump": [BODY, Vector3(0, y + t * 0.2, rear - t * 0.2), t],
		"span": [BODY, Vector3(w, 0, span), t],
		"claw": [BODY, Vector3(w, y - t * 0.2, front), t],
	}
	var pop := head.y * 0.34 # rayon des yeux saillants
	if not k.midpoly:
		_brick(k.on(BODY), Vector3(0, y, front + span * 0.5), Vector3(w * 2.0, t, span), k.tones)
		_brick(k.on(HEAD), at, head, k.head_tones)
		for side: float in [-1.0, 1.0]:
			_brick(k.on(HEAD), at + Vector3(side * head.x * 0.34, head.y * 0.56, -head.z * 0.02), Vector3(pop * 1.5, pop * 1.5, pop * 1.5),
				[k.coat, EYE_COLOR, k.coat])
		for i in 4:
			var out := -1.0 if i % 2 == 0 else 1.0
			var hip: float = (m["pivots"][LEGS[i]] as Vector3).y
			var big := i >= 2
			_brick(k.on(LEGS[i]), Vector3(out * w * 0.3, -hip * 0.5, 0), Vector3(w * (0.6 if big else 0.32), hip, span * (0.5 if big else 0.16)),
				[k.coat, low, low])
		return
	var h := t * 0.5
	var sides := 6 if k.far else 8
	_hull(k.on(BODY), [
		[rear, y - t * 0.12, w * 0.42, h * 0.4],
		[rear - span * 0.3, y, w * 0.96, h * 0.9],
		[front + span * 0.22, y + t * 0.08, w, h],
		[front, y + t * 0.12, w * 0.8, h * 0.72]], sides, k.tones)
	var st := k.on(HEAD)
	_hull(st, [
		[at.z + head.z * 0.5, at.y - head.y * 0.04, head.x * 0.46, head.y * 0.46],
		[at.z + head.z * 0.02, at.y, head.x * 0.52, head.y * 0.46],
		[at.z - head.z * 0.34, at.y - head.y * 0.08, head.x * 0.4, head.y * 0.32],
		[at.z - head.z * 0.5, at.y - head.y * 0.12, head.x * 0.22, head.y * 0.16]].slice(1 if k.far else 0), sides, k.head_tones)
	for side: float in [-1.0, 1.0]:
		var eye := at + Vector3(side * head.x * 0.36, head.y * 0.42, -head.z * 0.02)
		if k.far:
			_gem(st, eye, Vector3.UP, Vector2(pop, pop), pop, EYE_COLOR)
			continue
		_limb(st, eye - Vector3(0, pop * 0.6, 0), eye + Vector3(0, pop * 0.2, 0), Vector2(pop, pop), Vector2(pop * 0.92, pop * 0.92), 6, k.coat, k.coat)
		_limb(st, eye + Vector3(0, pop * 0.2, 0), eye + Vector3(0, pop * 0.72, 0), Vector2(pop * 0.92, pop * 0.92), Vector2(pop * 0.4, pop * 0.4), 6, k.coat, k.coat, false, true)
		_eye(st, eye + Vector3(side * pop * 0.72, pop * 0.08, -pop * 0.42), Vector3(side, 0.15, -0.55), pop * 0.72, k.belly)
	for i in 4:
		var leg := k.on(LEGS[i])
		var out := -1.0 if i % 2 == 0 else 1.0
		var hip: float = (m["pivots"][LEGS[i]] as Vector3).y
		if i < 2:
			var foot := Vector3(out * w * 0.42, -hip, -span * 0.1)
			_limb(leg, Vector3.ZERO, foot, Vector2(w * 0.18, w * 0.18), Vector2(w * 0.1, w * 0.1), 3 if k.far else 5, k.coat, low)
			if not k.far:
				_gem(leg, foot + Vector3(0, hip * 0.08, 0), Vector3(out * 0.3, 0, -1), Vector2(w * 0.24, hip * 0.09), w * 0.36, low)
			continue
		# Grosse cuisse repliée, tibia ramené dessous, long pied vers l'avant.
		var knee := Vector3(out * w * 0.5, hip * 0.12, -span * 0.3)
		var heel := Vector3(out * w * 0.42, -hip * 0.84, span * 0.06)
		_limb(leg, Vector3(0, -hip * 0.1, 0), knee, Vector2(w * 0.24, t * 0.26), Vector2(w * 0.22, t * 0.2), 4 if k.far else 6, k.coat, k.coat, false, not k.far)
		if k.far:
			continue
		_limb(leg, knee, heel, Vector2(w * 0.17, t * 0.15), Vector2(w * 0.1, t * 0.09), 5, k.coat, low)
		_gem(leg, heel + Vector3(0, -hip * 0.06, 0), Vector3(out * 0.25, 0, -1), Vector2(w * 0.24, hip * 0.1), span * 0.42, low)


static func _crawler(k: Kit) -> void:
	var m := k.m
	var w: float = m["half_width"]
	var t: float = m["trunk"]
	var low: float = m["belly_y"]
	var y := low + t * 0.5
	var front: float = m["front"]
	var rear: float = m["rear"]
	var span := rear - front
	var hip: float = m["hip"]
	var head: Vector3 = m["head"]
	var dark := k.coat.darkened(0.15)
	k.anchors = {
		"crown": [HEAD, Vector3.ZERO, head.z],
		"brow": [HEAD, Vector3.ZERO, head.z],
		"chin": [BODY, Vector3(0, low + t * 0.3, front), head.z],
		"cheek": [BODY, Vector3(w * 0.3, low + t * 0.4, front), head.z],
		"neck": [BODY, Vector3(0, low + t * 0.5, front * 0.8), t],
		"back": [BODY, Vector3(0, low + t * 0.92, (front + rear) * 0.5), t * 1.3],
		"rump": [BODY, Vector3(0, low + t * 0.7, rear - t * 0.2), t],
		"span": [BODY, Vector3(w, 0, span), t],
		"claw": ["claws", Vector3(w * 0.86, 0, 0), w],
	}
	if not k.midpoly:
		_brick(k.on(BODY), Vector3(0, y, (front + rear) * 0.5), Vector3(w * 2.0, t, span), k.tones)
		for i in 4:
			var out := -1.0 if i % 2 == 0 else 1.0
			for j in (1 if k.far or i < 2 else 2):
				_brick(k.on(LEGS[i]), Vector3(out * w * 0.34, -hip * 0.42, float(j) * span * 0.26 - (0.0 if i < 2 else span * 0.02)),
					Vector3(w * 0.7, hip * 0.3, span * 0.12), [dark, dark, dark],
					Transform3D(Basis(Vector3.BACK, -out * 0.62), Vector3.ZERO))
		return
	_lathe_up(k.on(BODY), [[low, w * 0.62, span * 0.38], [low + t * 0.42, w, span * 0.52], [low + t * 0.7, w * 0.9, span * 0.47],
		[low + t, w * 0.5, span * 0.26]].slice(1 if k.far else 0), 6 if k.far else 8, (front + rear) * 0.5, k.tones)
	if not k.far:
		# Bouche et deux taches sur la carapace.
		_gem(k.on(BODY), Vector3(0, low + t * 0.4, (front + rear) * 0.5 - span * 0.49), Vector3.FORWARD, Vector2(w * 0.24, t * 0.1), span * 0.02, dark.darkened(0.3))
		for side: float in [-1.0, 1.0]:
			_gem(k.on(BODY), Vector3(side * w * 0.42, low + t * 0.93, span * 0.12), Vector3.UP, Vector2(w * 0.13, w * 0.1), t * 0.06, k.accent)
	for i in 4:
		var out := -1.0 if i % 2 == 0 else 1.0
		var st := k.on(LEGS[i])
		for j in (1 if i < 2 else 2):
			if k.far and j > 0:
				continue
			var lean := (-0.3 if i < 2 else 0.1 + 0.4 * j)
			var z := float(j) * span * 0.2
			var knee := Vector3(out * w * 0.42, hip * 0.3, z + lean * span * 0.3)
			var tip := Vector3(out * w * 0.62, -hip, z + lean * span * 0.5)
			_tube(st, [Vector3(0, 0, z), knee, tip], [Vector2(w * 0.13, w * 0.13), Vector2(w * 0.12, w * 0.12), Vector2(w * 0.03, w * 0.03)],
				3 if k.far else 4, [k.coat, k.coat, dark])


static func _swimmer(k: Kit) -> void:
	var m := k.m
	var w: float = m["half_width"]
	var t: float = m["trunk"]
	var y: float = float(m["belly_y"]) + t * 0.5
	var front: float = m["front"]
	var rear: float = m["rear"]
	var span := rear - front
	var tail: float = m["tail"]
	var h := t * 0.5
	var head: Vector3 = m["head"]
	var fin := k.accent
	k.anchors = {
		"crown": [BODY, Vector3(0, y + h * 0.7, front + head.z * 0.6), head.z],
		"brow": [BODY, Vector3(0, y + h * 0.2, front + head.z * 0.5), head.z],
		"chin": [BODY, Vector3(0, y - h * 0.6, front + head.z * 0.4), head.z],
		"cheek": [BODY, Vector3(w * 0.5, y - h * 0.2, front + head.z * 0.3), head.z],
		"neck": [BODY, Vector3(0, y, front + head.z), t],
		"back": [BODY, Vector3(0, y + h * 0.92, front + span * 0.62), t],
		"rump": [BODY, Vector3(0, y + h * 0.6, rear), t],
		"span": [BODY, Vector3(w, 0, span), t],
		"claw": [BODY, Vector3(w, y - h * 0.4, front + head.z), t],
	}
	if not k.midpoly:
		# Ventre clair, flanc, puis un dos plus étroit : en gradin, il s'arrondit.
		# La tête, plus basse et plus fine, prolonge le corps.
		var chest := front + head.z * 0.6
		var pale := [k.coat, k.belly, k.belly]
		_brick(k.on(BODY), Vector3(0, y - h * 0.68, (chest + rear) * 0.5), Vector3(w * 1.6, t * 0.26, (rear - chest) * 0.92), pale)
		_brick(k.on(BODY), Vector3(0, y - h * 0.02, (chest + rear) * 0.5), Vector3(w * 1.9, t * 0.5, rear - chest), k.tones)
		_brick(k.on(BODY), Vector3(0, y + h * 0.6, front + span * 0.58), Vector3(w * 1.2, t * 0.2, span * 0.74), k.tones)
		_brick(k.on(BODY), Vector3(0, y - h * 0.22, front + head.z * 0.4), Vector3(w * 1.3, t * 0.46, head.z * 0.8), k.head_tones)
		if not k.far:
			_brick(k.on(BODY), Vector3(0, y - h * 0.08, front + head.z * 0.52), Vector3(w * 1.36, h * 0.2, h * 0.2), [EYE_COLOR, EYE_COLOR, EYE_COLOR])
		for i in 2:
			var out := -1.0 if i == 0 else 1.0
			_brick(k.on(LEGS[i]), Vector3(out * w * 0.5, 0, w * 0.2), Vector3(w * 1.1, t * 0.08, w * 0.55), [fin, fin, fin],
				Transform3D(Basis(Vector3.UP, -out * 0.35) * Basis(Vector3.BACK, -out * 0.5), Vector3.ZERO))
		_brick(k.on("tail"), Vector3(0, 0, tail * 0.3), Vector3(w * 0.9, t * 0.36, tail * 0.8), k.tones)
		# La nageoire caudale, large et relevée : elle dépasse derrière lui.
		_brick(k.on("tail"), Vector3(0, 0, tail * 0.18), Vector3(w * 2.6, t * 0.12, tail * 0.38), [fin, fin, fin],
			Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, h * 0.1, tail * 0.64)))
		return
	var rings := [
		[rear, y + h * 0.06, w * 0.5, h * 0.52],
		[rear - span * 0.22, y + h * 0.02, w * 0.84, h * 0.86],
		[front + span * 0.5, y, w, h],
		[front + span * 0.3, y, w * 0.95, h * 0.94],
		[front + span * 0.15, y - h * 0.06, w * 0.74, h * 0.7],
		[front + span * 0.04, y - h * 0.14, w * 0.44, h * 0.4],
		[front, y - h * 0.18, w * 0.2, h * 0.18]]
	if k.far:
		rings = [rings[0], rings[2], rings[4], rings[6]]
	_hull(k.on(BODY), rings, 6 if k.far else 8, k.tones)
	if not k.far:
		for side: float in [-1.0, 1.0]:
			_eye(k.on(BODY), Vector3(side * w * 0.76, y + h * 0.04, front + span * 0.17), Vector3(side, 0.2, -0.45), h * 0.13, k.belly)
	for i in 2:
		var out := -1.0 if i == 0 else 1.0
		_leaf(k.on(LEGS[i]), Vector3.ZERO, Vector3(out, -0.62, 0.62), w * 1.15, w * 0.3, fin, Vector3.BACK)
	var st := k.on("tail")
	_hull(st, [
		[0.0, 0.0, w * 0.52, h * 0.54],
		[tail * 0.7, h * 0.02, w * 0.14, h * 0.2]], 5 if k.far else 6, k.tones)
	for side: float in [-1.0, 1.0]:
		_leaf(st, Vector3(0, 0, tail * 0.66), Vector3(side, 0, 0.5), w * 1.15, tail * 0.2, fin, Vector3.BACK)


# --- Éléments (« look.features ») --------------------------------------------------------

## Chaque élément pousse à un point d'attache que tout archétype fournit : un
## pack peut mettre une huppe à un quadrupède.
static func _add_features(k: Kit) -> void:
	for f: String in k.features:
		match f:
			"waystone:antlers":
				_antlers(k, f)
			"waystone:moss_tufts":
				_moss_tufts(k, f)
			"waystone:crest":
				_crest(k, f)
			"waystone:whiskers":
				_whiskers(k, f)
			"waystone:glow_spots":
				_spots(k, f)
			"waystone:throat_sac":
				_sac(k, f)
			"waystone:horns":
				_horns(k, f)
			"waystone:beard":
				_beard(k, f)
			"waystone:fleece_ruff":
				_ruff(k, f)
			"waystone:claws":
				_claws(k, f)
			"waystone:eyestalks":
				_eyestalks(k, f)
			"waystone:loose_shell":
				_shell(k, f)
			"waystone:plume":
				_plume(k, f)
			"waystone:dorsal_fin":
				_dorsal_fin(k, f)
			# « cap », « forked_tail » et « feather_feet » se dessinent avec la
			# tête, la queue et les pattes.


static func _antlers(k: Kit, f: String) -> void:
	var a: Array = k.anchors["crown"]
	var st := k.feature_tool(f, a[0])
	if st == null:
		return
	var o: Vector3 = a[1]
	var s: float = float(a[2]) * 1.2
	var wood := Color("c9b08a")
	for side: float in [-1.0, 1.0]:
		var base := o + Vector3(side * s * 0.12, -s * 0.02, 0)
		var fork := base + Vector3(side * s * 0.36, s * 0.42, s * 0.2)
		var tip := fork + Vector3(side * s * 0.06, s * 0.46, -s * 0.24)
		if not k.midpoly:
			_brick(st, Vector3(0, s * 0.42, 0), Vector3(s * 0.1, s * 0.9, s * 0.1), [k.accent, wood, wood],
				Transform3D(Basis(Vector3.BACK, -side * 0.5), base))
			continue
		_tube(st, [base, fork, tip], [Vector2(s * 0.06, s * 0.06), Vector2(s * 0.05, s * 0.05), Vector2.ZERO], 4,
			[wood.darkened(0.15), wood, wood.lightened(0.2)])
		_limb(st, base.lerp(fork, 0.35), base.lerp(fork, 0.35) + Vector3(side * s * 0.05, s * 0.26, -s * 0.22), Vector2(s * 0.04, s * 0.04),
			Vector2.ZERO, 4, wood, wood.lightened(0.2))
		_limb(st, fork, fork + Vector3(side * s * 0.24, s * 0.22, s * 0.08), Vector2(s * 0.045, s * 0.045), Vector2.ZERO, 4, wood, wood.lightened(0.2))
		# Un peu de mousse à la fourche.
		_gem(st, fork, Vector3(side * 0.2, 1, 0.2), Vector2(s * 0.09, s * 0.09), s * 0.08, k.accent)


## (En style blocs, c'est le dessus du dos qui en prend la couleur : Kit.)
static func _moss_tufts(k: Kit, f: String) -> void:
	if not k.midpoly:
		return
	var a: Array = k.anchors["back"]
	var st := k.feature_tool(f, a[0])
	if st == null:
		return
	var o: Vector3 = a[1]
	var s: float = a[2]
	var span: Vector3 = k.anchors["span"][1]
	var tufts := [Vector3(0.0, 0.0, -0.3), Vector3(0.24, -0.05, -0.08), Vector3(-0.22, -0.04, 0.12), Vector3(0.08, 0.0, 0.32)]
	for i in (1 if k.far else tufts.size()):
		var v: Vector3 = tufts[i]
		var at := o + Vector3(v.x * span.x * 1.4, v.y * s, v.z * span.z)
		var r := s * (0.26 if i % 2 == 0 else 0.2)
		if k.far:
			_gem(st, o, Vector3.UP, Vector2(span.x * 0.55, span.z * 0.34), s * 0.16, k.accent)
			continue
		_limb(st, at - Vector3(0, s * 0.06, 0), at + Vector3(0, s * 0.1, 0), Vector2(r * 1.1, r * 1.3), Vector2(r * 0.5, r * 0.6), 5,
			k.accent.darkened(0.15), k.accent.lightened(0.08), false, true)


static func _crest(k: Kit, f: String) -> void:
	var a: Array = k.anchors["crown"]
	var st := k.feature_tool(f, a[0])
	if st == null:
		return
	var o: Vector3 = a[1]
	var s: float = a[2]
	if not k.midpoly:
		_brick(st, o + Vector3(0, s * 0.3, s * 0.06), Vector3(s * 0.12, s * 0.72, s * 0.5), [k.accent.lightened(0.25), k.accent, k.accent])
		return
	for i in 3:
		var back := 0.1 + 0.42 * i
		_leaf(st, o + Vector3(0, -s * 0.05, s * 0.08 * i), Vector3(0, 1.0, back), s * (0.72 - 0.1 * i), s * 0.12,
			k.accent.lightened(0.12 * i), Vector3.BACK)
		_gem(st, o + Vector3(0, -s * 0.05, s * 0.08 * i) + Vector3(0, 1.0, back).normalized() * s * (0.66 - 0.1 * i), Vector3(0, 1.0, back),
			Vector2(s * 0.07, s * 0.07), s * 0.1, k.belly)


static func _whiskers(k: Kit, f: String) -> void:
	var a: Array = k.anchors["cheek"]
	var st := k.feature_tool(f, a[0])
	if st == null or k.far:
		return
	var o: Vector3 = a[1]
	var s: float = a[2]
	if not k.midpoly:
		_brick(st, Vector3(0, o.y - s * 0.14, o.z), Vector3(o.x * 3.4, s * 0.1, s * 0.12), [k.belly, k.belly, k.belly],
			Transform3D(Basis.IDENTITY, Vector3.ZERO))
		return
	for side: float in [-1.0, 1.0]:
		_limb(st, Vector3(side * o.x, o.y, o.z), Vector3(side * o.x * 2.6, o.y - s * 0.34, o.z + s * 0.44), Vector2(s * 0.05, s * 0.08), Vector2.ZERO, 4,
			k.belly, k.belly)


## Taches qui luisent : sur le dos et les flancs, plus claires que le pelage
## même de jour.
static func _spots(k: Kit, f: String) -> void:
	var a: Array = k.anchors["back"]
	var st := k.glow_tool(f, a[0])
	if st == null:
		return
	var o: Vector3 = a[1]
	var s: float = a[2]
	var span: Vector3 = k.anchors["span"][1]
	if not k.midpoly:
		_brick(st, o + Vector3(0, s * 0.14, span.z * 0.2), Vector3(span.x * 0.7, s * 0.24, span.x * 0.6), [k.accent, k.accent, k.accent])
		# Les flancs : elle luit de côté aussi.
		for side: float in ([] if k.far else [-1.0, 1.0]):
			_brick(st, o + Vector3(side * span.x * 0.84, -s * 0.2, -span.z * 0.12), Vector3(span.x * 0.42, s * 0.26, span.x * 0.5),
				[k.accent, k.accent, k.accent])
		return
	var list := [[Vector3(0.0, 0.04, 0.0), Vector3(0, 1, 0), 0.46], [Vector3(0.52, -0.05, -0.2), Vector3(0.55, 1, 0), 0.38],
		[Vector3(-0.52, -0.05, -0.2), Vector3(-0.55, 1, 0), 0.38], [Vector3(0.5, -0.12, 0.24), Vector3(0.6, 1, 0.2), 0.32],
		[Vector3(-0.5, -0.12, 0.24), Vector3(-0.6, 1, 0.2), 0.32], [Vector3(0.93, -0.38, 0.02), Vector3(1, 0.2, 0), 0.34],
		[Vector3(-0.93, -0.38, 0.02), Vector3(-1, 0.2, 0), 0.34]]
	for i in (1 if k.far else list.size()):
		var e: Array = list[i]
		var v: Vector3 = e[0]
		var r: float = span.x * (0.85 if k.far else float(e[2]))
		_gem(st, o + Vector3(v.x * span.x, v.y * s, v.z * span.z), e[1], Vector2(r, r), r * 0.35, k.accent)


## Poche sous la gorge : sa propre pièce si le corps en a la place, elle se
## gonfle (AnimalMotion). Chez une bête à « glow », elle luit aussi : on la
## voit de face.
static func _sac(k: Kit, f: String) -> void:
	var own: bool = (k.m["pivots"] as Dictionary).has("sac")
	var a: Array = k.anchors["chin"]
	var st := k.glow_tool(f, "sac" if own else a[0])
	if st == null or k.far:
		return
	var o: Vector3 = Vector3.ZERO if own else a[1]
	var s: float = a[2]
	if not k.midpoly:
		_brick(st, o, Vector3(s * 0.9, s * 0.5, s * 0.5), [k.belly, k.belly, k.belly])
		return
	_hull(st, [[o.z + s * 0.3, o.y, s * 0.3, s * 0.14], [o.z, o.y, s * 0.46, s * 0.28], [o.z - s * 0.26, o.y + s * 0.02, s * 0.2, s * 0.12]], 6,
		[k.belly, k.belly, k.belly.darkened(0.05)])


static func _horns(k: Kit, f: String) -> void:
	var a: Array = k.anchors["crown"]
	var st := k.feature_tool(f, a[0])
	if st == null:
		return
	var o: Vector3 = a[1]
	var s: float = a[2]
	for side: float in [-1.0, 1.0]:
		var base := o + Vector3(side * s * 0.13, -s * 0.03, -s * 0.12)
		if not k.midpoly:
			_brick(st, Vector3(0, s * 0.3, 0), Vector3(s * 0.14, s * 0.66, s * 0.17), [k.accent.lightened(0.2), k.accent, k.accent],
				Transform3D(Basis(Vector3.RIGHT, 0.75), base))
			continue
		var p1 := base + Vector3(side * s * 0.05, s * 0.36, s * 0.12)
		var p2 := base + Vector3(side * s * 0.14, s * 0.54, s * 0.42)
		var p3 := base + Vector3(side * s * 0.22, s * 0.42, s * 0.72)
		if k.far:
			_limb(st, base, p2, Vector2(s * 0.09, s * 0.1), Vector2.ZERO, 3, k.accent, k.accent)
			continue
		_tube(st, [base, p1, p2, p3], [Vector2(s * 0.085, s * 0.11), Vector2(s * 0.075, s * 0.09), Vector2(s * 0.055, s * 0.065), Vector2.ZERO], 5,
			[k.accent.darkened(0.1), k.accent, k.accent.lightened(0.1), k.accent.lightened(0.25)])


static func _beard(k: Kit, f: String) -> void:
	var a: Array = k.anchors["chin"]
	var st := k.feature_tool(f, a[0])
	if st == null or k.far:
		return
	var o: Vector3 = a[1]
	var s: float = a[2]
	if not k.midpoly:
		_brick(st, o + Vector3(0, -s * 0.14, 0), Vector3(s * 0.18, s * 0.36, s * 0.16), [k.belly, k.belly, k.belly])
		return
	_limb(st, o + Vector3(0, s * 0.05, 0), o + Vector3(0, -s * 0.42, s * 0.06), Vector2(s * 0.1, s * 0.12), Vector2.ZERO, 5, k.belly, k.belly.darkened(0.12))


## Collerette de laine sur les épaules et le poitrail.
static func _ruff(k: Kit, f: String) -> void:
	var a: Array = k.anchors["neck"]
	var st := k.feature_tool(f, a[0])
	if st == null:
		return
	var o: Vector3 = a[1]
	var s: float = a[2]
	var span: Vector3 = k.anchors["span"][1]
	var wool := k.belly.lightened(0.25)
	if not k.midpoly:
		_brick(st, o + Vector3(0, -s * 0.24, -s * 0.02), Vector3(span.x * 2.7, s * 0.96, s * 0.58), [wool, wool, wool.darkened(0.1)])
		return
	# Un bourrelet épais, bas dentelé en mèches.
	var xf := PasseurMesh._y_along(Vector3(0, 0.75, -0.65), Vector3(0, 0.65, 0.75), o)
	PasseurMesh._lathe(st, [PasseurMesh._ring(-s * 0.42, span.x * 0.98, s * 0.56), PasseurMesh._ring(-s * 0.14, span.x * 1.24, s * 0.7),
		PasseurMesh._ring(s * 0.14, span.x * 1.0, s * 0.56), PasseurMesh._ring(s * 0.3, span.x * 0.62, s * 0.36)], 9,
		[wool.darkened(0.12), wool.darkened(0.04), wool, wool], false, false, xf)
	for i in 7:
		var u := (float(i) - 3.0) / 3.0
		_leaf(st, o + Vector3(u * span.x * 0.95, -s * (0.32 - 0.12 * absf(u)), -s * (0.5 - 0.42 * absf(u))),
			Vector3(u * 0.4, -1.0, -0.12), s * 0.42, s * 0.16, wool.darkened(0.03 + 0.05 * (i % 2)))


static func _claws(k: Kit, f: String) -> void:
	var a: Array = k.anchors["claw"]
	var st := k.feature_tool(f, a[0])
	if st == null:
		return
	var o: Vector3 = a[1]
	var s: float = a[2]
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(side * o.x * 0.7, o.y, o.z)
		var wrist := Vector3(side * o.x * 1.25, o.y + s * 0.08, o.z - s * 0.42)
		var dir := Vector3(-side * 0.4, 0.05, -1.0).normalized()
		if not k.midpoly:
			_brick(st, Vector3(side * o.x * 1.05, o.y + s * 0.04, o.z - s * 0.5), Vector3(s * 0.44, s * 0.36, s * 0.72), k.tones)
			continue
		if k.far:
			_limb(st, shoulder, wrist + dir * s * 0.5, Vector2(s * 0.1, s * 0.1), Vector2(s * 0.24, s * 0.16), 4, k.coat, k.coat, false, true)
			continue
		_limb(st, shoulder, wrist, Vector2(s * 0.1, s * 0.1), Vector2(s * 0.12, s * 0.12), 4, k.coat, k.coat)
		_limb(st, wrist, wrist + dir * s * 0.4, Vector2(s * 0.13, s * 0.12), Vector2(s * 0.27, s * 0.2), 6, k.coat, k.coat.lightened(0.06), true, true)
		# Deux doigts, le gros au-dehors.
		var palm := wrist + dir * s * 0.36
		_limb(st, palm + Vector3(side * s * 0.13, 0, 0), palm + dir * s * 0.46 + Vector3(-side * s * 0.02, 0, 0), Vector2(s * 0.13, s * 0.15), Vector2.ZERO, 4,
			k.coat.lightened(0.06), k.belly)
		_limb(st, palm - Vector3(side * s * 0.14, 0, 0), palm + dir * s * 0.34 - Vector3(side * s * 0.12, 0, 0), Vector2(s * 0.09, s * 0.11), Vector2.ZERO, 4,
			k.coat.lightened(0.06), k.belly)


## Yeux au bout de deux tiges : ils remplacent ceux de la tête.
static func _eyestalks(k: Kit, f: String) -> void:
	var a: Array = k.anchors["crown"]
	var st := k.feature_tool(f, a[0])
	if st == null:
		return
	var o: Vector3 = a[1]
	var s: float = a[2]
	for side: float in [-1.0, 1.0]:
		var base := o + Vector3(side * s * 0.5, -s * 0.1, 0)
		var top := base + Vector3(side * s * 0.16, s * 0.9, -s * 0.1)
		var r := s * 0.26
		if not k.midpoly:
			_brick(st, base.lerp(top, 0.55), Vector3(s * 0.34, s * 1.2, s * 0.34), [EYE_COLOR, k.coat, k.coat])
			continue
		_limb(st, base, top, Vector2(s * 0.11, s * 0.11), Vector2(s * 0.1, s * 0.1), 3 if k.far else 4, k.coat, k.coat)
		if k.far:
			_gem(st, top, Vector3.UP, Vector2(r, r), r, EYE_COLOR)
			continue
		_limb(st, top - Vector3(0, r * 0.7, 0), top, Vector2(r * 0.5, r * 0.5), Vector2(r, r), 6, EYE_COLOR, EYE_COLOR, true)
		_limb(st, top, top + Vector3(0, r * 0.8, 0), Vector2(r, r), Vector2(r * 0.4, r * 0.4), 6, EYE_COLOR, EYE_COLOR, false, true)
		_gem(st, top + Vector3(side * r * 0.3, r * 0.34, -r * 0.72), Vector3(side * 0.2, 0.4, -1), Vector2(r * 0.26, r * 0.26), r * 0.1, EYE_LIGHT)


## Coquille posée de travers sur le dos : prête à tomber.
static func _shell(k: Kit, f: String) -> void:
	var a: Array = k.anchors["back"]
	var st := k.feature_tool(f, a[0])
	if st == null:
		return
	var o: Vector3 = a[1]
	var s: float = a[2]
	var light := k.belly.lightened(0.25)
	s *= 0.72
	var xf := Transform3D(Basis(Vector3.BACK, 0.3) * Basis(Vector3.RIGHT, -0.12), o + Vector3(-s * 0.1, -s * 0.12, s * 0.12))
	if not k.midpoly:
		_brick(st, Vector3(0, s * 0.42, 0), Vector3(s * 1.5, s * 0.84, s * 1.2), [light, light.darkened(0.08), k.accent], xf)
		return
	PasseurMesh._lathe(st, [PasseurMesh._ring(0.0, s * 0.95, s * 0.8), PasseurMesh._ring(s * 0.34, s * 0.84, s * 0.7),
		PasseurMesh._ring(s * 0.66, s * 0.5, s * 0.42), PasseurMesh._ring(s * 0.96, s * 0.12, s * 0.1)], 7,
		[k.accent, light, light.darkened(0.12), light], false, true, xf)


## Longue plume dressée sur la croupe.
static func _plume(k: Kit, f: String) -> void:
	var a: Array = k.anchors["rump"]
	var st := k.feature_tool(f, a[0])
	if st == null:
		return
	var o: Vector3 = a[1]
	var length := (k.m["size"] as Vector3).y * 0.62
	var color := k.accent.lerp(k.belly, 0.15)
	if not k.midpoly:
		# Fine et courbée vers l'arrière : une hampe, puis la pointe qui retombe.
		var hinge := o + Vector3(length * 0.06, length * 0.46, length * 0.24)
		var point := o + Vector3(length * 0.14, length * 0.66, length * 0.68)
		for e: Array in [[o, hinge, 0.09, color], [hinge, point, 0.13, k.accent.lerp(k.belly, 0.4)]]:
			var way: Vector3 = e[1] - e[0]
			_brick(st, Vector3(0, way.length() * 0.52, 0), Vector3(length * float(e[2]), way.length() * 1.08, length * 0.05), [e[3], e[3], e[3]],
				PasseurMesh._y_along(way, Vector3.UP, e[0]))
		return
	# Une seule plume, prête à tomber : penchée d'un côté, courbée vers
	# l'arrière (deux, droites, feraient des oreilles de lapin).
	var bend := o + Vector3(length * 0.14, length * 0.5, length * 0.34)
	_tube(st, [o, bend, o + Vector3(length * 0.36, length * 0.7, length * 0.95)],
		[Vector2(length * 0.04, length * 0.03), Vector2(length * 0.17, length * 0.04), Vector2.ZERO], 4, [k.belly, color, k.belly])


static func _dorsal_fin(k: Kit, f: String) -> void:
	var a: Array = k.anchors["back"]
	var st := k.feature_tool(f, a[0])
	if st == null:
		return
	var o: Vector3 = a[1]
	var s: float = a[2]
	if not k.midpoly:
		# Haut et couché vers l'arrière, en escalier : droit, il ferait un sous-marin.
		var tones := [k.accent, k.accent, k.accent]
		_brick(st, Vector3(0, s * 0.08, 0), Vector3(s * 0.14, s * 0.48, s * 0.54), tones, Transform3D(Basis(Vector3.RIGHT, 0.5), o))
		_brick(st, Vector3(0, s * 0.13, 0), Vector3(s * 0.1, s * 0.34, s * 0.3), tones,
			Transform3D(Basis(Vector3.RIGHT, 0.85), o + Vector3(0, s * 0.27, s * 0.2)))
		return
	var tip := o + Vector3(0, s * 0.5, s * 0.36)
	for side: float in [-1.0, 1.0]:
		var c := o + Vector3(-side * s, 0, 0)
		PasseurMesh._tri_out(st, o + Vector3(side * s * 0.02, -s * 0.06, -s * 0.36), o + Vector3(side * s * 0.09, -s * 0.06, s * 0.1), tip, k.accent, c)
		PasseurMesh._tri_out(st, o + Vector3(side * s * 0.09, -s * 0.06, s * 0.1), o + Vector3(0, -s * 0.02, s * 0.34), tip, k.accent.darkened(0.1), c)


# --- Aides ------------------------------------------------------------------------------

## Teinte d'une face selon son orientation : dos, flanc ou ventre.
static func _tone(ny: float, tones: Array) -> Color:
	if ny < -0.4:
		return tones[2]
	if ny > 0.9:
		return tones[0]
	return tones[3] if ny > 0.4 and tones.size() > 3 else tones[1]


static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, center: Vector3, tones: Array, xf: Transform3D) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-14:
		return
	n = n.normalized()
	if n.dot((a + b + c) / 3.0 - center) < 0.0:
		n = -n
	PasseurMesh._tri_out(st, xf * a, xf * b, xf * c, _tone(n.y, tones), xf * center)


## Corps allongé le long de z : anneaux [z, y du centre, demi-largeur,
## demi-hauteur], `sides` pans, bouts fermés. Teintes : dos, flanc, ventre.
static func _hull(st: SurfaceTool, rings: Array, sides: int, tones: Array, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var pts := []
	for r: Array in rings:
		var ring: Array[Vector3] = []
		for i in sides:
			var a := PI / sides + TAU * i / sides - PI / 2.0
			ring.append(Vector3(float(r[2]) * cos(a), float(r[1]) + float(r[3]) * sin(a), r[0]))
		pts.append(ring)
	for i in rings.size() - 1:
		var lo: Array[Vector3] = pts[i]
		var hi: Array[Vector3] = pts[i + 1]
		var c := Vector3(0, (float(rings[i][1]) + float(rings[i + 1][1])) * 0.5, (float(rings[i][0]) + float(rings[i + 1][0])) * 0.5)
		for j in sides:
			var j1 := (j + 1) % sides
			_face(st, lo[j], lo[j1], hi[j1], c, tones, xf)
			_face(st, lo[j], hi[j1], hi[j], c, tones, xf)
	var mid := Vector3(0, float(rings[0][1]) * 0.5 + float(rings[-1][1]) * 0.5, float(rings[0][0]) * 0.5 + float(rings[-1][0]) * 0.5)
	for ring: Array[Vector3] in [pts[0], pts[-1]]:
		for j in range(1, sides - 1):
			_face(st, ring[0], ring[j], ring[j + 1], mid, tones, xf)


## Carapace : anneaux [y, demi-largeur, demi-longueur] du bas vers le haut,
## autour de l'axe vertical passant par z = `z`.
static func _lathe_up(st: SurfaceTool, rings: Array, sides: int, z: float, tones: Array) -> void:
	var list := []
	var colors := []
	for i in rings.size():
		var r: Array = rings[i]
		list.append(PasseurMesh._ring(r[0], r[1], r[2], z))
		colors.append(tones[2] if i == 0 else tones[1] if i < rings.size() - 1 else tones[0])
	PasseurMesh._lathe(st, list, sides, colors, true, true, Transform3D.IDENTITY, PI / sides)


## Membre droit de `from` à `to`, de rayons r0 puis r1 (largeur, épaisseur ;
## nuls : une pointe).
static func _limb(st: SurfaceTool, from: Vector3, to: Vector3, r0: Vector2, r1: Vector2, sides: int, c0: Color, c1: Color,
		cap0: bool = false, cap1: bool = false) -> void:
	var dir := to - from
	# L'épaisseur est dans le plan vertical du membre, la largeur en travers.
	var thick := Vector3.UP if absf(dir.normalized().y) < 0.7 else Vector3.FORWARD
	PasseurMesh._lathe(st, [PasseurMesh._ring(0.0, r0.x, r0.y), PasseurMesh._ring(dir.length(), r1.x, r1.y)], sides, [c0, c1], cap0, cap1,
		PasseurMesh._y_along(dir, thick, from), PI / sides)


## Membre coudé, d'un seul tenant : un anneau par point (rayons `radii` : en
## travers du coude, puis dans son plan), partagé par les deux tronçons qui s'y
## rejoignent (deux _limb bout à bout laisseraient un coin ouvert).
static func _tube(st: SurfaceTool, points: Array[Vector3], radii: Array[Vector2], sides: int, colors: Array, cap0 := false, cap1 := false) -> void:
	var last := points.size() - 1
	var ways: Array[Vector3] = []
	for i in last:
		ways.append((points[i + 1] - points[i]).normalized())
	var across := Vector3.ZERO
	for i in range(1, last):
		across += ways[i - 1].cross(ways[i])
	if across.length() < 0.01: # presque droit : comme _limb
		across = ways[0].cross(Vector3.UP if absf(ways[0].y) < 0.7 else Vector3.FORWARD)
	var pts: Array = []
	for i in last + 1:
		var into := ways[maxi(i - 1, 0)]
		var way := (into + ways[mini(i, last - 1)]).normalized()
		var x := (across - way * across.dot(way)).normalized()
		var xf := Transform3D(Basis(x, way, x.cross(way)), points[i])
		# Au coude, l'anneau est en biais : un peu plus épais dans son plan.
		var ring := PasseurMesh._ring(0.0, radii[i].x, radii[i].y / maxf(into.dot(way), 0.75))
		var row: Array[Vector3] = []
		for j in sides:
			row.append(xf * PasseurMesh._ring_point(ring, PI / sides + TAU * j / sides))
		pts.append(row)
	for i in last:
		var lo: Array[Vector3] = pts[i]
		var hi: Array[Vector3] = pts[i + 1]
		for j in sides:
			var j1 := (j + 1) % sides
			PasseurMesh._quad_tri(st, lo[j], lo[j1], hi[j1], colors[i], colors[i], colors[i + 1])
			PasseurMesh._quad_tri(st, lo[j], hi[j1], hi[j], colors[i], colors[i + 1], colors[i + 1])
	for j in range(1, sides - 1):
		if cap0:
			PasseurMesh._quad_tri(st, pts[0][0], pts[0][j + 1], pts[0][j], colors[0], colors[0], colors[0])
		if cap1:
			PasseurMesh._quad_tri(st, pts[last][0], pts[last][j], pts[last][j + 1], colors[last], colors[last], colors[last])


## Feuille épaisse et pointue (oreille, nageoire, plume) : `wide` est le sens de
## sa largeur (par défaut en travers de `dir` et de la verticale).
static func _leaf(st: SurfaceTool, at: Vector3, dir: Vector3, length: float, half: float, color: Color, wide: Vector3 = Vector3.ZERO) -> void:
	var d := dir.normalized()
	var u := (wide - d * wide.dot(d)).normalized() if wide != Vector3.ZERO else d.cross(Vector3.BACK).normalized()
	var n := d.cross(u)
	var tip := at + d * length
	var mid := at + d * length * 0.4
	var thick := half * 0.35
	for side: float in [-1.0, 1.0]:
		var ridge := mid + n * thick * side
		var c := mid - n * side * length
		var tone := color if side > 0.0 else color.darkened(0.1)
		PasseurMesh._tri_out(st, at - u * half * 0.5, mid + u * half, ridge, tone, c)
		PasseurMesh._tri_out(st, mid + u * half, tip, ridge, tone, c)
		PasseurMesh._tri_out(st, mid - u * half, tip, ridge, tone, c)
		PasseurMesh._tri_out(st, at - u * half * 0.5, mid - u * half, ridge, tone, c)


## Petit relief en pointe de diamant posé sur une surface, tourné vers `dir`.
static func _gem(st: SurfaceTool, at: Vector3, dir: Vector3, r: Vector2, depth: float, color: Color, sides: int = 4) -> void:
	var n := dir.normalized()
	var u := (Vector3.UP.cross(n) if absf(n.y) < 0.95 else Vector3.RIGHT).normalized()
	var v := n.cross(u).normalized()
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		PasseurMesh._tri_out(st, at + u * r.x * cos(a) + v * r.y * sin(a), at + u * r.x * cos(b) + v * r.y * sin(b), at + n * depth,
			color, at - n * (depth + r.x))


## Œil : pourtour clair, pupille sombre, reflet : lisible sur tout pelage.
static func _eye(st: SurfaceTool, at: Vector3, dir: Vector3, r: float, white: Color) -> void:
	var n := dir.normalized()
	_gem(st, at, n, Vector2(r * 1.25, r * 1.3), r * 0.35, white.lightened(0.2), 6)
	_gem(st, at + n * r * 0.12, n, Vector2(r, r * 1.1), r * 0.5, EYE_COLOR, 6)
	_gem(st, at + n * r * 0.5 + Vector3(0, r * 0.36, 0), n, Vector2(r * 0.26, r * 0.26), r * 0.14, EYE_LIGHT)


static func _brick(st: SurfaceTool, center: Vector3, size: Vector3, tones: Array, xf: Transform3D = Transform3D.IDENTITY) -> void:
	PasseurMesh._box(st, center, size, tones[0], tones[1], tones[2], xf)


## Boîte sans ses faces `hidden` (sens : Vector3.UP…), cachées dans une autre
## pièce : leurs triangles servent à peindre des _plate, sans dépasser le budget.
static func _open_brick(st: SurfaceTool, center: Vector3, size: Vector3, tones: Array, hidden: Array,
		xf: Transform3D = Transform3D.IDENTITY) -> void:
	var h := size * 0.5
	for n: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		if hidden.has(n):
			continue
		var u := (Vector3.RIGHT if n.x == 0.0 else Vector3.BACK) * h
		var v := (Vector3.UP if n.y == 0.0 else Vector3.BACK) * h
		var at := center + n * h
		var color: Color = tones[0] if n.y > 0.0 else tones[2] if n.y < 0.0 else tones[1]
		PasseurMesh._tri_out(st, xf * (at - u - v), xf * (at + u - v), xf * (at + u + v), color, xf * center)
		PasseurMesh._tri_out(st, xf * (at - u - v), xf * (at + u + v), xf * (at - u + v), color, xf * center)


## Rectangle peint (largeur, hauteur) sur une face verticale tournée vers `n` :
## un œil, un nez, un museau, à PLATE_GAP de la boîte (elles ne clignotent pas).
static func _plate(st: SurfaceTool, at: Vector3, n: Vector3, size: Vector2, color: Color) -> void:
	var u := Vector3.UP.cross(n) * size.x * 0.5
	var v := Vector3.UP * size.y * 0.5
	PasseurMesh._tri_out(st, at - u - v, at + u - v, at + u + v, color, at - n)
	PasseurMesh._tri_out(st, at - u - v, at + u + v, at - u + v, color, at - n)


## Yeux du style blocs : un de chaque côté de la tête, assez saillant pour se
## voir de face (trois faces chacun : côté, avant, dessus ; une boîte à eux deux).
static func _box_eyes(k: Kit, at: Vector3, head: Vector3) -> void:
	if k.far:
		return
	var s := head.y * 0.32
	var out := head.x * 0.18
	for side: float in [-1.0, 1.0]:
		_open_brick(k.on(HEAD), at + Vector3(side * head.x * 0.5, 0, 0), Vector3(out * 2.0, s, s), [EYE_COLOR, EYE_COLOR, EYE_COLOR],
			[Vector3.DOWN, Vector3.BACK, Vector3(-side, 0, 0)])
