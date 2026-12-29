extends "res://tools/vues.gd"
## Essai 4 (docs/plan_creatures.md §8), la moitié qui se mesure ici : voler à 12 blocs/s,
## 45 blocs au-dessus du sol, deux minutes en boucle ; le pays est-il toujours là devant ?
## La fluidité sur un vrai ordinateur ne se mesure pas ainsi. Rien n'est branché.
##   godot --headless --path . -s tools/creatures/essais/vol.gd -- [--vitesse=12] [--secondes=100]
## Tenu si aucun carré de sol ne manque jamais à moins de 96 blocs devant.

const DEVANT := 96.0


func _preparer() -> void:
	var vitesse := 12.0
	var secondes := 100.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vitesse="):
			vitesse = float(a.get_slice("=", 1))
		elif a.begins_with("--secondes="):
			secondes = float(a.get_slice("=", 1))
	voulues = ["aucune"]
	var centre := Vector2(WS.WORLD_SIZE, WS.WORLD_SIZE) * 0.5
	var rayon := vitesse * secondes / TAU
	var ou := func(t: float) -> Vector2: return centre + Vector2.from_angle(t * vitesse / rayon) * rayon
	var p: Vector2 = ou.call(0.0)
	player.global_position = Vector3(p.x, sol(p.x, p.y) + 45.0, p.y)
	var t0 := Time.get_ticks_msec()
	while (not world.relief.is_idle() or not game.forest.is_idle()) and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
	var t := 0.0
	var avant := Time.get_ticks_usec()
	var trous := 0
	var releves := 0
	var pire := INF
	var lent := 0.0
	var haut := player.global_position.y
	while t < secondes:
		await process_frame
		var ici := Time.get_ticks_usec()
		var dt := (ici - avant) / 1e6
		avant = ici
		lent = maxf(lent, dt)
		t += dt
		p = ou.call(t)
		haut = move_toward(haut, sol(p.x, p.y) + 45.0, 6.0 * dt)
		player.global_position = Vector3(p.x, haut, p.y)
		var cap := ((ou.call(t + 0.1) as Vector2) - p).normalized()
		player.rotation.y = atan2(-cap.x, -cap.y)
		releves += 1
		var manque := INF
		for k: float in range(0, 161, 16):
			for a: float in [-0.6, -0.3, 0.0, 0.3, 0.6]:
				var q := p + cap.rotated(a) * k
				if not world.relief._chunks.has(Vector2i(floori(q.x / ReliefMesh.SIZE), floori(q.y / ReliefMesh.SIZE))):
					manque = minf(manque, k)
		pire = minf(pire, manque)
		trous += int(manque < DEVANT)
	print("ESSAI 4 : %.0f s à %.0f blocs/s, %d relevés. Sol manquant le plus proche devant : %s ; relevés avec un trou à moins de %.0f blocs : %d ; image la plus longue : %.0f ms. %s" % [
		t, vitesse, releves, "aucun jusqu'à 160 blocs" if pire == INF else "%.0f blocs" % pire, DEVANT, trous, lent * 1000, "TENU ici" if trous == 0 else "PAS TENU"])
