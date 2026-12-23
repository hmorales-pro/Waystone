extends SceneTree
## Écart entre le sol montré (relief sans cubes, ShownGround) et la grille, sur
## POINTS points de terre : règle WS.SHOWN_GAP. Puis ce qui dépasse du pont d'un
## radeau amené contre une rive, là où le serveur le laisse aller.
##   godot --headless --path . -s tools/ecart.gd

const POINTS := 5000
const RAFTS := 400


func _initialize() -> void:
	ShownGround.prepare_tables()
	var shape := WorldShape.new(123456789)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_gaps(shape, rng)
	_rafts(shape, rng)
	quit()


func _gaps(shape: WorldShape, rng: RandomNumberGenerator) -> void:
	var diff := []
	var slope := []
	while diff.size() < POINTS:
		var x := rng.randf_range(40.0, 2000.0)
		var z := rng.randf_range(40.0, 2000.0)
		var h := shape.surface_height(floori(x), floori(z))
		if h < WS.SEA_LEVEL:
			continue
		var y := ShownGround.surface_y(shape, x, z)
		diff.append(y - h)
		var gx := ShownGround.surface_y(shape, x + 0.5, z) - ShownGround.surface_y(shape, x - 0.5, z)
		var gz := ShownGround.surface_y(shape, x, z + 0.5) - ShownGround.surface_y(shape, x, z - 0.5)
		slope.append(rad_to_deg(atan(Vector2(gx, gz).length())))
	diff.sort()
	slope.sort()
	var at := func(list: Array, part: float) -> float: return list[int(part * (POINTS - 1))]
	print("sol montré moins face du bloc : 1 %% %.2f, médiane %.2f, 99 %% %.2f, extrêmes %.2f / %.2f"
		% [at.call(diff, 0.01), at.call(diff, 0.5), at.call(diff, 0.99), diff[0], diff[-1]])
	print("pente : médiane %.0f°, 90 %% %.0f°, 95 %% %.0f°, 99 %% %.0f° ; plus de %.0f° : %.1f %%" % [at.call(slope, 0.5),
		at.call(slope, 0.9), at.call(slope, 0.95), at.call(slope, 0.99), WS.RELIEF_FLOOR_ANGLE,
		100.0 * (POINTS - slope.bsearch(WS.RELIEF_FLOOR_ANGLE)) / POINTS])


## Radeaux contre une rive : hauteur du sol montré au-dessus du pont, sous lui.
func _rafts(shape: WorldShape, rng: RandomNumberGenerator) -> void:
	var deck := Raft.float_height() + WS.RAFT_DECK_HEIGHT
	var over := []
	while over.size() < RAFTS:
		var p := Vector3(rng.randf_range(40.0, 2000.0), 0.0, rng.randf_range(40.0, 2000.0))
		var yaw := rng.randf() * TAU
		var ahead := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var shore := p + ahead * 8.0
		if not WorldShape.is_inside(floori(shore.x), floori(shore.z)) \
				or shape.surface_height(floori(shore.x), floori(shore.z)) < WS.SEA_LEVEL or not _floats(shape, p, yaw):
			continue
		var n := 0
		while n < 60 and _floats(shape, p + ahead * 0.1, yaw):
			p += ahead * 0.1
			n += 1
		if n == 60:
			continue
		var top := -INF
		for q in Raft.footprint(p, yaw):
			top = maxf(top, ShownGround.surface_y(shape, q.x, q.y))
		over.append(top - deck)
	over.sort()
	var above := RAFTS - over.bsearch(0.0)
	print("radeau contre une rive : le sol montré dépasse du pont dans %.1f %% des cas ; médiane %.2f, 90 %% %.2f, 99 %% %.2f, au plus %.2f"
		% [100.0 * above / RAFTS, over[RAFTS / 2], over[int(RAFTS * 0.9)], over[int(RAFTS * 0.99)], over[-1]])


func _floats(shape: WorldShape, p: Vector3, yaw: float) -> bool:
	for q in Raft.footprint(p, yaw):
		if not WorldShape.is_inside(floori(q.x), floori(q.y)) \
				or shape.surface_height(floori(q.x), floori(q.y)) >= WS.SEA_LEVEL:
			return false
	return true
