extends Allure
## Exemple d'allure (--allure=exemple), à copier dans un dossier à soi : une eau
## douce, une lumière un peu plus dorée, une prairie semée, un sentier discret
## vers la pierre la plus proche. Tout ce qui n'est pas redéfini vient d'Allure.


func matiere_eau() -> Material:
	return garde("eau", func() -> Material:
		return matiere(preload("res://client/allure/eau.gdshader"), {"bruit": MidPolyStyle.noise_texture()}))


func matiere_sentier() -> Material:
	return garde("sentier", func() -> Material:
		return matiere(preload("res://client/allure/sentier.gdshader"), {"bruit": MidPolyStyle.noise_texture()}))


## Chaque image, après le ciel du jeu : on ne fait qu'incliner ce qu'il a posé.
func appliquer_heure(ciel: SkyController, env: Environment) -> void:
	ciel.sun.light_color = ciel.sun.light_color.lerp(Color(1.0, 0.86, 0.66), 0.5)
	env.ambient_light_color = env.ambient_light_color.lerp(Color(0.66, 0.70, 0.95), 0.4)


func seme() -> bool:
	return true


func semer(_x: int, _z: int, col: Vector3i, pente: float, r: int) -> Array:
	if col.z != Blocks.GRASS or pente > 0.2:
		return []
	var out := []
	for i in 2:
		var h := WorldFeatures.hash2(r, i, 41)
		if h % 100 < 55:
			out.append({"kind": PropMeshes.Kind.GRASS, "dx": float((h >> 8) & 0xFF) / 255.0 - 0.5,
				"dz": float((h >> 16) & 0xFF) / 255.0 - 0.5, "angle": float((h >> 4) & 0xFF) / 255.0 * TAU,
				"echelle": 0.55 + float((h >> 12) & 0xFF) / 255.0 * 0.4, "couleur": Color(1, 1, 1, 1)})
	return out
