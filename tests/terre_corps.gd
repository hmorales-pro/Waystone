extends RefCounted
## Le corps du Passeur (sa capsule, ses réglages, la vraie physique) contre le sol montré,
## dans un monde qu'on creuse et qu'on bâtit bloc par bloc : passe-t-il là où ses blocs le
## laissent passer, est-il arrêté là où ils l'arrêtent, et le serveur compte-t-il ses chutes
## comme il est tombé ? Employé par tests/terre_tests.gd (peu de lieux) et tools/passages.gd
## (tous). Chaque essai rend {n, bad, where} : combien, combien de fautes, et où.

const SIZE := 16 # colonnes du morceau de sol, le lieu en son milieu
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
## Là où une galerie de deux blocs arrêtait le corps, sur des essais : lieu, et blocs de
## toit au-dessus d'elle, un de plus.
const HARD := [[Vector3i(1560, 69, 1695), 3], [Vector3i(1560, 69, 1695), 2], [Vector3i(1769, 68, 837), 2], [Vector3i(1490, 70, 1561), 2]]
const HARD_MOST := 2 # arrêts tolérés là, sur les 48 essais de hard_spots (aucun aujourd'hui)
const LONG := 6 # blocs d'une galerie
const TOLD := 4 # lieux de fautes gardés
const SLOPE_AIR := 6 # images en l'air de plus avec les bottes, tolérées sur un versant, sur 70 (slopes)

var tree: SceneTree
var world: World
var body := CharacterBody3D.new()
var boots: Boots # ses bottes de marche, null : il n'en porte pas
var lifted := 0 # fois où un sol refait a relevé le corps, comme en jeu
var _ground := StaticBody3D.new()
var _faces := CollisionShape3D.new()
var _from := Vector3i.ZERO
var _dt := 1.0 / 60.0
var _changed := {}


## `p_world` : un monde sans relief affiché (shape et edits suffisent).
func _init(p_tree: SceneTree, p_world: World) -> void:
	tree = p_tree
	world = p_world
	ShownGround.prepare_tables()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = WS.PLAYER_RADIUS
	capsule.height = WS.PLAYER_HEIGHT
	shape.shape = capsule
	shape.position.y = WS.PLAYER_HEIGHT * 0.5
	body.add_child(shape)
	body.floor_max_angle = deg_to_rad(WS.RELIEF_FLOOR_ANGLE)
	body.floor_snap_length = WS.RELIEF_FLOOR_SNAP
	_ground.add_child(_faces)
	tree.root.add_child(body)
	tree.root.add_child(_ground)
	_dt = body.get_physics_process_delta_time()


func put_away() -> void:
	body.free()
	_ground.free()


## `n` lieux au sec, sans rien au-dessus du sol à quatre cases, toujours les mêmes, dont le
## sol monte de `drop_min` à `drop_max` blocs dans ces neuf cases.
static func places(shape: WorldShape, n: int, drop_min: int, drop_max: int) -> Array[Vector3i]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + drop_max
	var out: Array[Vector3i] = []
	for i in 60000:
		if out.size() >= n:
			break
		var x := rng.randi_range(80, WS.WORLD_SIZE - 80)
		var z := rng.randi_range(80, WS.WORLD_SIZE - 80)
		var h := shape.surface_height(x, z)
		if h < WS.SEA_LEVEL + 4:
			continue
		var low := h
		var high := h
		for k in 25:
			var q := shape.surface_height(x - 4 + 2 * (k % 5), z - 4 + 2 * (k / 5))
			low = mini(low, q)
			high = maxi(high, q)
		if high - low > drop_max or high - low < drop_min:
			continue
		var clear := true
		for k in 81:
			var c := Vector2i(x - 4 + k % 9, z - 4 + k / 9)
			clear = clear and shape.block_at(c.x, shape.surface_height(c.x, c.y), c.y) == Blocks.AIR
		if clear:
			out.append(Vector3i(x, h, z))
	return out


# --- Le lieu, le corps -----------------------------------------------------------------

func top(x: int, z: int) -> int:
	return world.shape.surface_height(x, z)


func put(p: Vector3i, id: int) -> void:
	_changed[p] = true
	world.apply_block_change(p, id)


func dig(cells: Array) -> void:
	for p: Vector3i in cells:
		put(p, Blocks.AIR)


## Remet les blocs d'origine.
func restore() -> void:
	for p: Vector3i in _changed:
		world.apply_block_change(p, world.shape.block_at(p.x, p.y, p.z))
	_changed.clear()


## Le sol montré autour de `c`, à toucher.
func build(c: Vector3i) -> void:
	_from = Vector3i(c.x - SIZE / 2, 0, c.z - SIZE / 2)
	var g := ShownGround.new()
	g.read(world.shape, world.edits, _from.x, _from.z, SIZE)
	g.build_faces()
	var faces := ConcavePolygonShape3D.new()
	faces.set_faces(g.pos)
	_faces.shape = faces
	await tree.physics_frame
	await tree.physics_frame


## Un bloc change sous les yeux du joueur : le sol se refait, et le porte s'il monte
## (Player._rise_to_ground).
func change(c: Vector3i, p: Vector3i, id: int) -> void:
	put(p, id)
	await build(c)
	var feet := here()
	var stand := world.nearest_stand(feet)
	if not is_nan(stand) and stand - feet.y > WS.SHOWN_TOUCH and stand - feet.y < 1.5 \
			and world.is_solid_seen(feet + Vector3(0, WS.SHOWN_TOUCH * 0.5, 0)) and world.is_solid_seen(feet + Vector3(0, (stand - feet.y) * 0.5, 0)):
		body.global_position.y += stand - feet.y
		lifted += 1


func here() -> Vector3:
	return body.global_position + Vector3(_from)


func step(way := Vector2.ZERO, jump := false) -> void:
	var up := body.velocity.y - WS.PLAYER_GRAVITY * _dt
	if jump and body.is_on_floor():
		up = WS.PLAYER_JUMP_VELOCITY
	elif boots != null and body.is_on_floor():
		up = maxf(body.velocity.y, boots.lift(body, Vector3(way.x, 0.0, way.y).normalized(), _dt)) # comme Player
	body.velocity = Vector3(way.x, up, way.y)
	body.move_and_slide()


func stand(p: Vector3, steps := 60) -> void:
	body.global_position = p - Vector3(_from)
	body.velocity = Vector3.ZERO
	for i in steps:
		step()


## Chemin fait depuis le milieu de `c`, vers `way`.
func _gone(c: Vector3i, way: Vector2i) -> float:
	return (here() - Vector3(c.x + 0.5, 0.0, c.z + 0.5)).dot(Vector3(way.x, 0, way.y))


static func _told(out: Dictionary, where: Variant) -> void:
	out["bad"] += 1
	if (out["where"] as Array).size() < TOLD:
		out["where"].append(where)


static func _new() -> Dictionary:
	return {"n": 0, "bad": 0, "where": []}


func _box(feet: Vector3) -> AABB:
	return AABB(feet - Vector3(WS.PLAYER_RADIUS, 0, WS.PLAYER_RADIUS), Vector3(WS.PLAYER_RADIUS * 2, WS.PLAYER_HEIGHT, WS.PLAYER_RADIUS * 2))


# --- Passer ------------------------------------------------------------------------------

## Un puits, puis une galerie de deux blocs de haut : combien arrêtent le corps.
func galleries(sites: Array, roofs: Array = [3, 2]) -> Dictionary:
	var out := _new()
	for i in sites.size():
		var c: Vector3i = sites[i]
		for roof: int in roofs:
			var way := WAYS[i % 4]
			dig(range(c.y - 4, c.y).map(func(y: int) -> Vector3i: return Vector3i(c.x, y, c.z)))
			for k in range(1, LONG + 1):
				for y in 2:
					put(Vector3i(c.x + way.x * k, c.y - 1 - roof + y, c.z + way.y * k), Blocks.AIR)
			await build(c)
			stand(Vector3(c) + Vector3(0.5, 0.5, 0.5))
			for k in 120:
				step(Vector2(way) * WS.PLAYER_WALK_SPEED, k % 30 == 0)
			out["n"] += 1
			if _gone(c, way) < LONG - 0.6:
				_told(out, [c, roof, snappedf(_gone(c, way), 0.01)])
			restore()
	return out


## La même galerie, qui tourne au bout de trois blocs.
func bends(sites: Array) -> Dictionary:
	var out := _new()
	for i in sites.size():
		var c: Vector3i = sites[i]
		var way := WAYS[i % 4]
		var then := WAYS[(i + 1) % 4]
		dig(range(c.y - 4, c.y).map(func(y: int) -> Vector3i: return Vector3i(c.x, y, c.z)))
		for k in range(1, 4):
			for y in 2:
				put(Vector3i(c.x + way.x * k, c.y - 4 + y, c.z + way.y * k), Blocks.AIR)
				put(Vector3i(c.x + way.x * 3 + then.x * k, c.y - 4 + y, c.z + way.y * 3 + then.y * k), Blocks.AIR)
		await build(c)
		stand(Vector3(c) + Vector3(0.5, 0.5, 0.5))
		for turn: Vector2i in [way, then]:
			for k in 70:
				step(Vector2(turn) * WS.PLAYER_WALK_SPEED)
		out["n"] += 1
		if _gone(c, then) < 2.4:
			_told(out, [c, snappedf(_gone(c, then), 0.01)])
		restore()
	return out


## Les lieux difficiles (HARD), dans les quatre sens, au milieu et à un dixième de bloc de
## chaque côté, sans sauter.
func hard_spots() -> Dictionary:
	var out := _new()
	for spot: Array in HARD:
		var c: Vector3i = spot[0]
		var floor_y: int = c.y - 1 - int(spot[1])
		for way in WAYS:
			dig(range(floor_y, c.y).map(func(y: int) -> Vector3i: return Vector3i(c.x, y, c.z)))
			for k in range(1, LONG + 1):
				for y in 2:
					put(Vector3i(c.x + way.x * k, floor_y + y, c.z + way.y * k), Blocks.AIR)
			await build(c)
			for side: float in [0.0, 0.1, -0.1]:
				stand(Vector3(c) + Vector3(0.5 + side, 0.5, 0.5 + side))
				for k in 120:
					step(Vector2(way) * WS.PLAYER_WALK_SPEED)
				out["n"] += 1
				if _gone(c, way) < LONG - 0.6:
					_told(out, [c, spot[1], way, side, snappedf(_gone(c, way), 0.01)])
			restore()
	return out


## Creuser devant soi, un bloc à la fois, en avançant entre deux coups.
func galleries_played(sites: Array) -> Dictionary:
	var out := _new()
	for i in sites.size():
		var c: Vector3i = sites[i]
		var way := WAYS[i % 4]
		dig(range(c.y - 4, c.y).map(func(y: int) -> Vector3i: return Vector3i(c.x, y, c.z)))
		await build(c)
		stand(Vector3(c) + Vector3(0.5, 0.5, 0.5))
		var astray := 0.0
		for k in range(1, LONG):
			for y: int in [c.y - 3, c.y - 4]:
				await change(c, Vector3i(c.x + way.x * k, y, c.z + way.y * k), Blocks.AIR)
				for q in 24:
					step(Vector2(way) * WS.PLAYER_WALK_SPEED)
				astray = maxf(astray, absf(_gone(c, Vector2i(way.y, way.x))))
		out["n"] += 1
		if _gone(c, way) < LONG - 1.6 or astray > 0.6 or here().y > c.y - 2 or here().y < c.y - 5:
			_told(out, [c, snappedf(_gone(c, way), 0.01), snappedf(astray, 0.01), snappedf(here().y - c.y + 4, 0.01)])
		restore()
	return out


## Creuser sept blocs sous soi, debout à un peu moins de deux dixièmes du milieu : perché ?
func wells_played(sites: Array) -> Dictionary:
	var out := _new()
	for c: Vector3i in sites:
		await build(c)
		stand(Vector3(c) + Vector3(0.65, 0.5, 0.4), 30)
		for k in range(1, 8):
			await change(c, c + Vector3i.DOWN * k, Blocks.AIR)
			for q in 50:
				step()
		out["n"] += 1
		if absf(here().y - (c.y - 7)) > 0.8:
			_told(out, [c, snappedf(here().y - (c.y - 7), 0.01)])
		restore()
	return out


## Sauter et poser le bloc `id` sous soi, six fois : jamais refusé, jamais tombé.
func piles_played(sites: Array, id: int) -> Dictionary:
	var out := _new()
	for c: Vector3i in sites:
		await build(c)
		stand(Vector3(c) + Vector3(0.65, 0.5, 0.4), 30)
		var good := true
		for k in 6:
			var cell := c + Vector3i.UP * k
			var done := false
			for q in 60:
				step(Vector2.ZERO, q % 30 == 0)
				if not done and not world.body_fills(_box(here()), here(), cell):
					done = true
					await change(c, cell, id)
			good = good and done
			if not done:
				break
		out["n"] += 1
		if not good or absf(here().y - c.y - 6) > 1.0:
			_told(out, [c, snappedf(here().y - c.y - 6, 0.01)])
		restore()
	return out


# --- Être arrêté ---------------------------------------------------------------------------

## Un mur de terre, haut de `high` blocs et épais de `thick` : combien de fois on le passe,
## en marchant ou en sautant (`jump`).
func walls(sites: Array, high: int, thick: int, jump: bool) -> Dictionary:
	var out := _new()
	for c: Vector3i in sites:
		for z in range(-6, 7):
			for x in thick:
				for y in range(top(c.x + 2 + x, c.z + z), c.y + high):
					put(Vector3i(c.x + 2 + x, y, c.z + z), Blocks.DIRT)
		await build(c)
		stand(Vector3(c) + Vector3(0.5, 0.6, 0.5))
		for k in 150:
			step(Vector2(WS.PLAYER_WALK_SPEED, 0), jump)
		out["n"] += 1
		if here().x > c.x + 3.0 + thick:
			_told(out, c)
		restore()
	return out


## Un muret d'un bloc au bord d'un vide de quatre : combien de fois on passe par-dessus en
## marchant.
func parapets(sites: Array) -> Dictionary:
	var out := _new()
	for c: Vector3i in sites:
		for z in range(-6, 7):
			put(Vector3i(c.x + 2, c.y, c.z + z), Blocks.DIRT)
			for x in range(3, 7):
				dig(range(c.y - 4, top(c.x + x, c.z + z)).map(func(y: int) -> Vector3i: return Vector3i(c.x + x, y, c.z + z)))
		await build(c)
		stand(Vector3(c) + Vector3(0.5, 0.6, 0.5))
		for k in 150:
			step(Vector2(WS.PLAYER_WALK_SPEED, 0))
		out["n"] += 1
		if here().x > c.x + 2.2:
			_told(out, [c, snappedf(here().x - c.x, 0.01)])
		restore()
	return out


## Une fosse de deux blocs de fond et de `side` de côté : combien de fois on en sort en
## sautant.
func pits(sites: Array, side: int, jump := true) -> Dictionary:
	var out := _new()
	for c: Vector3i in sites:
		_dig_pit(c, side, 2)
		await build(c)
		stand(Vector3(c) + Vector3(0.5, 0.5, 0.5))
		for k in 150:
			step(Vector2(WS.PLAYER_WALK_SPEED, 0), jump)
		out["n"] += 1
		if here().x > c.x + 1.5 + side / 2:
			_told(out, c)
		restore()
	return out


func _dig_pit(c: Vector3i, side: int, deep: int) -> void:
	for x in range(c.x - side / 2, c.x + side / 2 + 1):
		for z in range(c.z - side / 2, c.z + side / 2 + 1):
			dig(range(c.y - deep, top(x, z)).map(func(y: int) -> Vector3i: return Vector3i(x, y, z)))


## Des marches d'un bloc taillées dans le sol : combien de fois on ne les monte pas en sautant.
func stairs(sites: Array, jump := true) -> Dictionary:
	var out := _new()
	for c: Vector3i in sites:
		for k in range(-2, 6):
			for y in range(c.y - 5 + maxi(k, 0), c.y + 2):
				put(Vector3i(c.x + k - 1, y, c.z), Blocks.AIR)
		await build(c)
		stand(Vector3(c.x - 1.0, c.y - 3.5, c.z + 0.5))
		for k in 200:
			step(Vector2(WS.PLAYER_WALK_SPEED, 0), jump)
		out["n"] += 1
		if here().x <= c.x + 5.0:
			_told(out, [c, snappedf(here().x - c.x, 0.01)])
		restore()
	return out


## Un versant naturel de `sites`, monté tout droit, d'abord sans les bottes : combien de fois
## elles font sautiller là où l'on montait aussi bien au pas.
func slopes(sites: Array) -> Dictionary:
	var out := _new()
	var worn := boots
	for c: Vector3i in sites:
		for way in WAYS:
			var rise := top(c.x + way.x * 4, c.z + way.y * 4) - c.y
			if rise < 2 or rise > 5:
				continue
			await build(c)
			var air := [0, 0]
			var gone := [0.0, 0.0]
			for i in 2:
				boots = worn if i == 1 else null
				stand(Vector3(c) + Vector3(0.5, 0.6, 0.5))
				for k in 70:
					step(Vector2(way) * WS.PLAYER_WALK_SPEED)
					air[i] += int(not body.is_on_floor())
				gone[i] = _gone(c, way)
			out["n"] += 1
			if air[1] > air[0] + SLOPE_AIR and gone[1] < gone[0] + 0.5:
				_told(out, [c, way, rise, air, gone])
			break
	boots = worn
	return out


# --- Tomber --------------------------------------------------------------------------------

## Marcher dans une fosse de 3 × 3 de chaque fond `deeps` (`soft_rim` : ses bords abaissés
## d'un bloc), à chaque allure : ce que `server` compte, d'après des relevés dix fois par
## seconde, contre ce que la chute valait. `over` et `under` : comptée trop, trop peu ;
## `most` : le plus grand écart, en crans ; `slack` : de combien de blocs il aurait fallu
## tomber plus haut ou plus bas pour que ce soit le compte (une chute tombe pile sur un cran).
func falls(server: GameServer, sites: Array, deeps: Array, speeds: Array, soft_rim := false) -> Dictionary:
	var out := _new()
	out.merge({"over": 0, "under": 0, "most": 0, "slack": 0.0})
	for c: Vector3i in sites:
		for deep: int in deeps:
			_dig_pit(c, 3, deep)
			if soft_rim:
				for x in range(-2, 3):
					for z in range(-2, 3):
						if maxi(absi(x), absi(z)) == 2:
							put(Vector3i(c.x + x, top(c.x + x, c.z + z) - 1, c.z + z), Blocks.AIR)
			await build(c)
			for speed: float in speeds:
				_count_fall(server, c, speed, [c, deep, speed], out)
			restore()
	return out


func _count_fall(server: GameServer, c: Vector3i, speed: float, where: Array, out: Dictionary) -> void:
	const REPORTS := 46
	const PHASES := 6
	stand(Vector3(c) + Vector3(-3.0, 0.6, 0.5), 30)
	var path: Array[Vector3] = [here()]
	var highest := here().y
	var due := 0
	var drops := []
	for k in 280:
		var was_up := not body.is_on_floor()
		step(Vector2(speed, 0) if here().x < c.x + 0.5 else Vector2.ZERO)
		var p := here()
		path.append(p)
		if body.is_on_floor():
			if was_up:
				drops.append([highest - p.y, server._cushion_below(p)])
				due += Body.damage_for(highest - p.y, drops[-1][1])
			highest = p.y
		else:
			highest = maxf(highest, p.y)
	for phase in PHASES:
		var player := ServerPlayer.new(90, "Chute", "")
		player.body = Body.new()
		var counted := 0
		for k in REPORTS:
			player.position = path[mini(roundi((k * 0.1 + phase / 60.0) / _dt), path.size() - 1)]
			counted += maxi(server._sample_fall(player, k * 0.1), 0)
		out["n"] += 1
		if counted != due:
			out["over" if counted > due else "under"] += 1
			out["most"] = maxi(out["most"], absi(counted - due))
			for i in range(1, 40):
				var other := 0
				for d: Array in drops:
					other += Body.damage_for(d[0] + i * 0.05 * signi(counted - due), d[1])
				if (other - counted) * signi(counted - due) >= 0 or i == 39:
					out["slack"] = maxf(out["slack"], i * 0.05)
					break
			_told(out, where + [counted, due])
