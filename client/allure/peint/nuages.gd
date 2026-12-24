extends RefCounted
## Images de l'allure peinte, fabriquées par le code : le pinceau (bruits
## empaquetés) et les nuages (amas de boules : normale, hauteur, bord). Pas
## d'état : peut tourner dans un thread.

const LARGE := 2048
const HAUT := 310 # LARGE / TAU × (EL_HAUT − EL_BAS) : pixels carrés
const EL_BAS := -0.05
const EL_HAUT := 0.90
const PINCEAU := 512


static func pinceau() -> Image:
	var bandes: Array[PackedByteArray] = []
	for k in 4:
		var f := FastNoiseLite.new()
		f.seed = 40 + k
		match k:
			0:
				f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
				f.frequency = 0.008
				f.fractal_octaves = 3
			1: # coups larges : cellules arrondies, tordues
				f.noise_type = FastNoiseLite.TYPE_CELLULAR
				f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
				f.frequency = 0.022
				f.fractal_octaves = 2
				f.domain_warp_enabled = true
				f.domain_warp_amplitude = 34.0
				f.domain_warp_frequency = 0.012
			2: # éclats : cellules pleines, de tons différents
				f.noise_type = FastNoiseLite.TYPE_CELLULAR
				f.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
				f.frequency = 0.020
				f.fractal_type = FastNoiseLite.FRACTAL_NONE
				f.domain_warp_enabled = true
				f.domain_warp_amplitude = 18.0
				f.domain_warp_frequency = 0.02
			3:
				f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
				f.frequency = 0.045
				f.fractal_octaves = 3
		var im := f.get_seamless_image(PINCEAU, PINCEAU, false, false, 0.12, true)
		im.convert(Image.FORMAT_L8)
		bandes.append(im.get_data())
	var a := bandes[0]
	var b := bandes[1]
	var c := bandes[2]
	var d := bandes[3]
	var out := PackedByteArray()
	out.resize(PINCEAU * PINCEAU * 4)
	var j := 0
	for i in PINCEAU * PINCEAU:
		out[j] = a[i]
		out[j + 1] = b[i]
		out[j + 2] = c[i]
		out[j + 3] = d[i]
		j += 4
	var img := Image.create_from_data(PINCEAU, PINCEAU, false, Image.FORMAT_RGBA8, out)
	img.generate_mipmaps()
	return img


## Tour d'horizon de cumulus. Chaque nuage : un socle plat et des boules de
## plus en plus petites vers le haut.
static func nuages() -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5511
	var n := LARGE * HAUT
	var z := PackedFloat32Array()
	z.resize(n)
	z.fill(-1e9)
	var px := PackedByteArray()
	px.resize(n * 4)
	for i in n:
		px[i * 4] = 128
		px[i * 4 + 1] = 160
	var par_rad := LARGE / TAU
	# [azimut, bas (rad), demi-largeur (rad), hauteur (rad)]
	var liste: Array = []
	for k in 17: # bancs lointains, tout en bas
		liste.append([TAU * (k + rng.randf() * 0.7) / 17.0, rng.randf_range(0.015, 0.05), rng.randf_range(0.10, 0.24), rng.randf_range(0.035, 0.075)])
	for k in 11: # grands cumulus
		liste.append([TAU * (k + rng.randf() * 0.6) / 11.0 + 0.2, rng.randf_range(0.06, 0.17), rng.randf_range(0.15, 0.34), rng.randf_range(0.12, 0.27)])
	for k in 8: # quelques petits, hauts
		liste.append([TAU * (k + rng.randf() * 0.8) / 8.0, rng.randf_range(0.36, 0.62), rng.randf_range(0.07, 0.15), rng.randf_range(0.035, 0.07)])
	var rang := 0.0
	for e: Array in liste:
		rang += 1000.0
		_nuage(z, px, rng, float(e[0]) * par_rad, (EL_HAUT - float(e[1])) * par_rad, float(e[2]) * par_rad, float(e[3]) * par_rad, rang)
	return Image.create_from_data(LARGE, HAUT, false, Image.FORMAT_RGBA8, px)


static func _nuage(z: PackedFloat32Array, px: PackedByteArray, rng: RandomNumberGenerator, cx: float, bas: float,
		demi: float, haut: float, rang: float) -> void:
	var penche := rng.randf_range(-0.35, 0.35)
	var boules: Array = []
	var nb := clampi(int(demi / haut * 9.0) + 7, 12, 30)
	for k in nb:
		var u := -1.0 + 2.0 * (k + rng.randf()) / nb
		var dos := pow(maxf(0.0, 1.0 - pow(absf(u - penche * 0.5) / (1.0 + 0.3 * absf(penche)), 2.0)), 0.8)
		var cime := haut * (0.16 + 0.84 * dos * rng.randf_range(0.62, 1.0))
		var r := clampf(cime * rng.randf_range(0.34, 0.52), haut * 0.10, haut * 0.42)
		boules.append([cx + u * demi, bas - maxf(cime - r, r * 0.35), r, rng.randf_range(0.0, 0.5) * r])
		if cime > haut * 0.42: # corps, sous la cime
			var r2 := r * rng.randf_range(0.9, 1.2)
			boules.append([cx + u * demi + rng.randf_range(-0.6, 0.6) * r, bas - r2 * rng.randf_range(0.45, 0.9), r2, 0.25 * r2])
	for b: Array in boules:
		var bx: float = b[0]
		var by: float = b[1]
		var r: float = b[2]
		var bz: float = rang + float(b[3])
		var r2 := r * r
		var m := r + 4.0
		for y in range(maxi(0, floori(by - m)), mini(HAUT, ceili(by + m) + 1)):
			var dy := y - by
			# Socle : le nuage s'arrête net, un peu ondulé.
			var socle := clampf((bas + 2.0 - y) / 5.0, 0.0, 1.0)
			if socle <= 0.0:
				break
			var largeur := sqrt(maxf(m * m - dy * dy, 0.0))
			for x in range(floori(bx - largeur), ceili(bx + largeur) + 1):
				var dx := x - bx
				var d2 := dx * dx + dy * dy
				var i := y * LARGE + posmod(x, LARGE)
				var j := i * 4
				var bord := clampf(0.5 + (r - sqrt(d2)) / 9.0, 0.0, 1.0) * socle
				if d2 < r2:
					var h := bz + sqrt(r2 - d2)
					if h > z[i]:
						z[i] = h
						px[j] = int(128.0 + 127.0 * dx / r)
						px[j + 1] = int(128.0 - 127.0 * dy / r)
						px[j + 2] = int(255.0 * clampf((bas - y) / haut, 0.0, 1.0))
				elif z[i] < rang - 500.0 and bord * 255.0 > px[j + 3]:
					px[j] = int(128.0 + 110.0 * dx / m)
					px[j + 1] = int(128.0 - 110.0 * dy / m)
					px[j + 2] = int(255.0 * clampf((bas - y) / haut, 0.0, 1.0))
				var ab := int(bord * 255.0)
				if ab > px[j + 3]:
					px[j + 3] = ab
