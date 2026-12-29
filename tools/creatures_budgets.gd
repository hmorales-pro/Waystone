extends SceneTree
## Triangles et tailles des silhouettes retenues, contre les budgets du plan :
##   godot --headless --path . -s tools/creatures_budgets.gd
## Code 1 si un budget est dépassé ou si une qualité plus haute coûte moins.

const Retenues := preload("res://tools/creatures/retenues.gd")


func _init() -> void:
	var faux := 0
	for qui: String in Retenues.POSES:
		for pose: String in Retenues.POSES[qui]:
			for d: String in ["pres", "mi", "loin"]:
				var n := []
				var boite := AABB()
				for q in 3:
					var v := Retenues.fait(qui, pose, d, q)
					n.append(v.triangles())
					boite = v.maillage().get_aabb()
					if v.triangles() > Retenues.BUDGETS[qui][d][q] or (q > 0 and n[q] < n[q - 1]):
						faux += 1
						print("DÉPASSÉ : %s %s %s %s" % [qui, pose, d, Retenues.QUALITES[q]])
				print("%-7s %-9s %-5s %s sur %s ; %.1f × %.1f de haut × %.1f" % [qui, pose, d, n, Retenues.BUDGETS[qui][d], boite.size.x, boite.size.y, boite.size.z])
	print("BUDGETS %s" % ("tenus" if faux == 0 else "dépassés : %d" % faux))
	quit(1 if faux > 0 else 0)
