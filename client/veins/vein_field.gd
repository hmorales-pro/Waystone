class_name VeinField
extends Node3D
## Les rochers des filons affichés chez ce joueur, l'hôte compris. Le serveur
## envoie la liste entière avec le monde (Waystones.veins) ; ici, rien n'est
## calculé ni décidé : où ils sont, dans quel sens va la veine et quel aspect ils
## ont vient de lui, l'état se déduit de sa pierre et du sol.
##
## Un rocher dort, est éveillé (sa pierre est rallumée : il fleurit) ou ne se
## montre pas (sol modifié ou base : VeinRocks.shows, la même fonction que chez
## le serveur). Une pierre qui se rallume éveille ses rochers de proche en proche,
## à WS.VEIN_WAKE_SPEED blocs par seconde.
##
## Formes et matières viennent de l'allure (Allure.maillage_filon…). Un rocher
## arrête le joueur et sa visée (aim : on ne prend rien au travers), chez ce client
## seulement ; ni les bêtes, ni les radeaux, ni le serveur ne le connaissent. Il est
## posé sur le sol montré et n'existe que près du joueur (WS.VEIN_ROCK_VIEW), à la
## même distance dans les trois qualités. Effacé tout près du joueur, il dit
## pourquoi (rock_hidden).

## Le rocher `r` (Waystones.veins) est apparu ou s'est effacé : le décor qui
## l'évite se refait autour de lui.
signal rocks_changed(r: Dictionary)
## Un rocher vient de s'effacer sous les yeux du joueur : pourquoi (texte).
signal rock_hidden(text: String)

enum State { ASLEEP, AWAKE, HIDDEN }

## Couche des corps du terrain et du relief (ReliefView.LAYER).
const BODY_LAYER := 1
## Couche de la visée des rochers : à part, pour que ni le sol ni les murs n'y
## répondent (BlockInteraction._update_target).
const AIM_LAYER := 1 << 10
## Pourquoi un rocher s'efface.
const GROUND_CHANGED_TEXT := "Le rocher du filon s'efface : on a creusé ou bâti à sa place. Remets tout comme avant, il reviendra."
const IN_BASE_TEXT := "Le rocher du filon s'efface : il est dans une base."
## Enfoncement dans le sol montré, et part de la pente que le rocher suit.
const SINK := 0.06
const LEAN := 0.7
## Demi-longueur et demi-largeur où la pente se mesure (blocs).
const PROBE := Vector2(1.3, 0.8)
## Ce qu'il descend de plus au bord d'un trou (blocs, au plus : au-delà, sa veine ne se
## lirait plus), et de combien de blocs un sol changé à côté de lui le fait bouger.
const SINK_MOST := 0.45
const SETTLE_REACH := 4
## Rochers créés par image au plus ; blocs marchés avant de revoir la liste ;
## marge avant d'effacer un rocher au loin.
const BUILDS_PER_FRAME := 2
const MOVE_STEP := 8.0
const FAR_MARGIN := 24.0
## Secondes au bout desquelles un filon qui s'éveille l'est tout entier.
const WAKE_TIME_MAX := 40.0

var world: World
var player: Node3D
var waystones: Waystones
## Bases connues (celles de la partie) : id -> {totem, …}.
var bases := {}
var sky: SkyController
## Rochers posés : colonne (Vector2i) -> Node3D.
var nodes := {}
## Pierres en train d'éveiller leur filon : clé -> début (Time.get_ticks_msec).
var _waking := {}
var _todo: Array[Dictionary] = []
## Rochers affichés dont le sol voisin vient de changer : colonne -> vrai.
var _unsettled := {}
var _seen_from := Vector3.INF
var _night := -1.0


func _ready() -> void:
	if world != null:
		world.block_changed.connect(_on_block_changed)


## État du rocher `r` (Waystones.veins) de la pierre `key`.
func state_of(key: String, r: Dictionary) -> State:
	if not VeinRocks.shows(world.edits, _totems(), r):
		return State.HIDDEN
	return State.AWAKE if bloom_of(key, r["pos"]) > 0.0 else State.ASLEEP


func _totems() -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for id: int in bases:
		out.append(bases[id]["totem"])
	return out


## Distance (blocs) du premier rocher sur le rayon de visée, INF s'il n'y en a pas
## avant `length`. Debout dessus, on le vise encore ; de l'intérieur, non.
func aim(from: Vector3, dir: Vector3, length: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * length, AIM_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return INF if hit.is_empty() else from.distance_to(hit["position"])


## Rochers montrés dont l'herbe s'écarte dans le rectangle `area` (colonnes) :
## une liste à soi, à donner à un calcul en tâche de fond.
func rocks_near(area: Rect2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var around := area.grow(ceili(VeinRocks.BODY[0].x + WS.VEIN_CLEARING) + 1)
	for column: Vector2i in nodes:
		if around.has_point(column):
			out.append((nodes[column] as Node3D).get_meta("rock"))
	return out


## Vrai si un bloc posé en `cell` effacerait un rocher affiché.
func fills_rock(cell: Vector3i) -> bool:
	for z in range(-VeinRocks.BODY_REACH, VeinRocks.BODY_REACH + 1):
		for x in range(-VeinRocks.BODY_REACH, VeinRocks.BODY_REACH + 1):
			var node: Node3D = nodes.get(Vector2i(cell.x + x, cell.z + z))
			if node != null and VeinRocks.fills(node.get_meta("rock"), cell):
				return true
	return false


## Part ouverte des fleurs d'un rocher (0 : il dort, 1 : tout ouvert).
func bloom_of(key: String, pos: Vector3i) -> float:
	var s: Waystones.Stone = waystones.stones.get(key) if waystones != null else null
	if s == null or not s.lit:
		return 0.0
	if not _waking.has(key):
		return 1.0
	return bloom(float(Time.get_ticks_msec() - int(_waking[key])) / 1000.0, Vector3(pos - s.pos).length())


## Fleurs d'un rocher à `distance` blocs de sa pierre, `elapsed` secondes après
## qu'elle s'est rallumée (0 à 1). Fonction pure.
static func bloom(elapsed: float, distance: float) -> float:
	return clampf((elapsed - distance / WS.VEIN_WAKE_SPEED) / WS.VEIN_BLOOM_TIME, 0.0, 1.0)


## La pierre `key` vient de se rallumer : son filon s'éveille de proche en proche.
func wake(key: String) -> void:
	_waking[key] = Time.get_ticks_msec()


## Le monde, une base ou une pierre a changé : états revus à la prochaine image.
func refresh() -> void:
	_seen_from = Vector3.INF


func _on_block_changed(pos: Vector3i, _id: int) -> void:
	if waystones == null:
		return
	for column: Vector2i in nodes:
		if maxi(absi(pos.x - column.x), absi(pos.z - column.y)) <= SETTLE_REACH:
			_unsettled[column] = true
	if not waystones.is_by_vein(pos):
		return
	for key: String in waystones.veins:
		for r: Dictionary in waystones.veins[key]:
			if VeinRocks.depends_on(r, pos):
				refresh()
				return


func _process(_delta: float) -> void:
	if waystones == null or player == null or not is_instance_valid(player) or not world.is_ready_for_play():
		return
	if player.global_position.distance_to(_seen_from) >= MOVE_STEP:
		_seen_from = player.global_position
		_review()
	for column: Vector2i in _unsettled:
		if nodes.has(column):
			var r: Dictionary = (nodes[column] as Node3D).get_meta("rock")
			(nodes[column] as Node3D).transform = placement(world, r["pos"], r["heading"])
	_unsettled.clear()
	for i in mini(BUILDS_PER_FRAME, _todo.size()):
		_build(_todo.pop_front())
	if not _waking.is_empty():
		_open_flowers()
	_follow_night()


## Rochers à montrer près du joueur ; efface les autres.
func _review() -> void:
	_todo.clear()
	var lost := {} # un rocher effacé tout près
	for key: String in waystones.veins:
		for r: Dictionary in waystones.veins[key]:
			var pos: Vector3i = r["pos"]
			var column := Vector2i(pos.x, pos.z)
			var away := Vector2(_seen_from.x - pos.x, _seen_from.z - pos.z).length()
			var node: Node3D = nodes.get(column)
			var state := State.HIDDEN if away > WS.VEIN_ROCK_VIEW + FAR_MARGIN else state_of(key, r)
			if state == State.HIDDEN:
				if node != null:
					node.queue_free()
					nodes.erase(column)
					rocks_changed.emit(r)
					if away <= WS.VEIN_READ_DISTANCE and world.is_ready_for_play():
						lost = r
			elif node == null:
				_todo.append({"key": key, "rock": r, "away": away})
			else:
				_dress(node, bloom_of(key, pos))
	_todo.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["away"] < b["away"])
	if not lost.is_empty(): # d'une base, ou du sol : d'origine, il se montrerait
		rock_hidden.emit(IN_BASE_TEXT if VeinRocks.shows(world.edits, [] as Array[Vector3i], lost) else GROUND_CHANGED_TEXT)


func _build(what: Dictionary) -> void:
	var r: Dictionary = what["rock"]
	var pos: Vector3i = r["pos"]
	var form := VeinSites.form(r["rank"])
	var node := Node3D.new()
	node.name = "Rocher_%d_%d" % [pos.x, pos.z]
	node.transform = placement(world, pos, r["heading"])
	node.set_meta("key", what["key"])
	node.set_meta("rock", r)
	node.set_meta("pos", pos)
	node.set_meta("form", form)
	for part: String in ["Roche", "Fleurs"]:
		var mi := MeshInstance3D.new()
		mi.name = part
		mi.visibility_range_end = WS.VEIN_ROCK_VIEW
		node.add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = BODY_LAYER | AIM_LAYER
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = _hull(form)
	body.add_child(shape)
	node.add_child(body)
	_dress(node, bloom_of(what["key"], pos))
	add_child(node)
	nodes[Vector2i(pos.x, pos.z)] = node
	rocks_changed.emit(r)


## Maillages et matières du rocher `node`, ses fleurs ouvertes à `part`.
func _dress(node: Node3D, part: float) -> void:
	var allure := look()
	var awake := part > 0.0
	var form: int = node.get_meta("form")
	var mirror := VeinRocks.is_mirrored(node.get_meta("pos"))
	var stone := node.get_node("Roche") as MeshInstance3D
	stone.mesh = allure.maillage_filon(form, mirror, awake)
	stone.material_override = allure.matiere_filon(awake)
	var flowers := node.get_node("Fleurs") as MeshInstance3D
	flowers.visible = awake
	if awake:
		flowers.mesh = allure.maillage_fleurs_filon(form, mirror)
		flowers.material_override = allure.matiere_fleurs_filon()
		flowers.scale = Vector3(1.0, maxf(smoothstep(0.0, 1.0, part), 0.01), 1.0)


func _open_flowers() -> void:
	var open := {} # pierre -> toutes ses fleurs ouvertes
	for column: Vector2i in nodes:
		var node: Node3D = nodes[column]
		var key: String = node.get_meta("key")
		if not _waking.has(key):
			continue
		var part := bloom_of(key, node.get_meta("pos"))
		if part > 0.0:
			_dress(node, part)
		open[key] = open.get(key, true) and part >= 1.0
	for key: String in _waking.keys():
		# Un filon sans rocher affiché ici s'ouvre sans être vu.
		if open.get(key, Time.get_ticks_msec() - int(_waking[key]) > WAKE_TIME_MAX * 1000.0):
			_waking.erase(key)


static var _plain: Allure


## Allure des rochers : celle de la partie ; sans relief (cubes), aucune ne suit
## l'heure pour eux, ce sont les formes simples de l'allure de base.
static func look() -> Allure:
	if VisualSettings.relief():
		return VisualSettings.allure()
	if _plain == null:
		_plain = Allure.new()
	return _plain


## Le reflet d'un filon ne se voit que la nuit.
func _follow_night() -> void:
	var night := 1.0 - (sky.daylight if sky != null else 1.0)
	if absf(night - _night) < 0.01:
		return
	_night = night
	var allure := look()
	for mat: Material in [allure.matiere_filon(false), allure.matiere_filon(true), allure.matiere_fleurs_filon()]:
		if mat is ShaderMaterial:
			(mat as ShaderMaterial).set_shader_parameter("night", night)


static var _hulls := {}


static func _hull(form: int) -> ConvexPolygonShape3D:
	if not _hulls.has(form):
		var shape := ConvexPolygonShape3D.new()
		shape.points = VeinMesh.hull(form)
		_hulls[form] = shape
	return _hulls[form]


## Place d'un rocher sur le sol montré : au milieu de sa colonne, tourné vers la
## source (cap `heading`), couché sur une partie de la pente, enfoncé jusqu'au plus
## bas du sol que l'on a creusé sous lui. Rien que du dessin : qu'il se montre ou non ne
## se juge que par VeinRocks.shows.
static func placement(w: World, pos: Vector3i, heading: int) -> Transform3D:
	var at := Vector2(pos.x + 0.5, pos.z + 0.5)
	var forward := Vector2.from_angle(VeinSites.heading_angle(heading))
	var side := -forward.orthogonal() # repère direct : le même sens que sur la carte
	var ahead := _ground(w, at + forward * PROBE.x, pos.y) - _ground(w, at - forward * PROBE.x, pos.y)
	var across := _ground(w, at + side * PROBE.y, pos.y) - _ground(w, at - side * PROBE.y, pos.y)
	var x := Vector3(forward.x * PROBE.x * 2.0, ahead * LEAN, forward.y * PROBE.x * 2.0).normalized()
	var z := Vector3(side.x * PROBE.y * 2.0, across * LEAN, side.y * PROBE.y * 2.0).normalized()
	var y := z.cross(x).normalized()
	var out := Transform3D(Basis(x, y, x.cross(y).normalized()), Vector3(at.x, _ground(w, at, pos.y), at.y))
	out.origin.y -= SINK + _settling(w, out)
	return out


## Ce que descend un rocher posé en `t` pour que le sol le touche aussi aux deux bouts et
## des deux côtés, là où l'on a creusé. Sur un sol intact, et sur les cubes, rien : il y
## garde sa place.
static func _settling(w: World, t: Transform3D) -> float:
	var deep := 0.0
	if w.relief != null:
		for d: Vector3 in [Vector3(PROBE.x, 0, 0), Vector3(-PROBE.x, 0, 0), Vector3(0, 0, PROBE.y), Vector3(0, 0, -PROBE.y)]:
			var p := t * d
			if not _dug(w, floori(p.x), floori(p.z)):
				continue
			var c := Vector3i(floori(p.x), w.shape.surface_height(floori(p.x), floori(p.z)), floori(p.z))
			while c.y > t.origin.y - 3.0 and w.get_block(c + Vector3i.DOWN) == Blocks.AIR:
				c.y -= 1
			deep = maxf(deep, p.y - w.feet_y(p.x, p.z, c.y))
	return minf(deep, SINK_MOST)


## Vrai si l'on a creusé la colonne (x, z) ou l'une de ses voisines, dont la lèvre l'atteint.
static func _dug(w: World, x: int, z: int) -> bool:
	for k in 9:
		var c := Vector2i(x + k % 3 - 1, z + k / 3 - 1)
		if w.get_block(Vector3i(c.x, w.shape.surface_height(c.x, c.y) - 1, c.y)) == Blocks.AIR:
			return true
	return false


## Sol montré en `at`, près de la hauteur `y` ; celle d'à côté compte si une marche
## sépare les deux colonnes.
static func _ground(w: World, at: Vector2, y: int) -> float:
	var h := w.shape.surface_height(floori(at.x), floori(at.y))
	return w.feet_y(at.x, at.y, h) if absi(h - y) <= 2 else float(y)
