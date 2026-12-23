extends SceneTree
## ESSAI : écart entre la surface montrée et la grille, sur 60 000 points de terre.
func _initialize() -> void:
	ReliefMesh.prepare()
	var shape := WorldShape.new(123456789)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := 0
	var below := []
	var none := 0
	var near := 0
	var diff := []
	var slope := []
	while n < 60000:
		var x := rng.randf_range(40.0, 2000.0)
		var z := rng.randf_range(40.0, 2000.0)
		var h := shape.surface_height(floori(x), floori(z))
		if h < WS.SEA_LEVEL:
			continue
		n += 1
		var y := ReliefMesh.surface_y(shape, x, z)
		diff.append(y - h)
		var gx := ReliefMesh.surface_y(shape, x + 0.5, z) - ReliefMesh.surface_y(shape, x - 0.5, z)
		var gz := ReliefMesh.surface_y(shape, x, z + 0.5) - ReliefMesh.surface_y(shape, x, z - 0.5)
		slope.append(rad_to_deg(atan(Vector2(gx, gz).length())))
		# Comme GameServer._support_at, sans eau ni modification.
		var best := -INF
		var top := floori(y + WS.BODY_EDGE_SINK)
		for d: Vector2 in [Vector2.ZERO, Vector2(0.27, 0), Vector2(-0.27, 0), Vector2(0, 0.27), Vector2(0, -0.27)]:
			best = maxf(best, minf(top, shape.surface_height(floori(x + d.x), floori(z + d.y))))
		var gap := y - best
		if gap > WS.BODY_NEAR_GROUND:
			none += 1
		if gap <= WS.BODY_GROUND_EPSILON:
			near += 1
	diff.sort()
	slope.sort()
	print("surface montrée - face du bloc : 1 %% %.2f, médiane %.2f, 99 %% %.2f, extrêmes %.2f / %.2f" % [diff[600], diff[30000], diff[59400], diff[0], diff[-1]])
	print("pente : médiane %.0f°, 90 %% %.0f°, 95 %% %.0f°, 99 %% %.0f° ; plus de 45° : %.1f %%, plus de 58° : %.1f %%" % [slope[30000], slope[54000], slope[57000], slope[59400], 100.0 * (60000 - slope.bsearch(45.0)) / 60000, 100.0 * (60000 - slope.bsearch(58.0)) / 60000])
	print("relevé des chutes tel quel : appui à 0,2 près %.1f %%, aucun appui à 1,5 : %.2f %%" % [100.0 * near / n, 100.0 * none / n])
	quit()
