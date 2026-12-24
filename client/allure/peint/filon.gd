extends RefCounted
## Rochers des filons dans l'aventure peinte : des roches taillées, rayées d'or.
## Où ils sont, dans quel sens et dans quel état ne se décide pas ici : le serveur
## les envoie avec le monde et VeinField les pose (client/veins/vein_field.gd). Ce
## fichier n'en donne que la forme (Allure.maillage_filon, maillage_fleurs_filon),
## toujours avec les brins de VeinMarks : le dessin que montre la carte.
## La matière est roche.gdshader (réglage « eveille »).

const Roches := preload("res://client/allure/peint/roches.gd")
const Contact := preload("res://client/allure/peint/contact.gd")
const PIERRE_CLAIRE := Color("c6baac")
const PIERRE_GRISE := Color("b8ad9d")
const PIERRE_ROUSSE := Color("c2a994")

## Demi-axes avant la taille selon l'aspect (VeinSites.Form), milieu, et part
## gardée au moins par un coup de ciseau : une fois taillée, la roche tient dans
## celle qui arrête le joueur (VeinMesh.hull), à EXCES blocs près.
const AXES: Array[Vector3] = [Vector3(1.78, 1.0, 1.09), Vector3(1.59, 0.94, 1.0), Vector3(1.41, 0.89, 0.94)]
const MILIEU := 0.16
const TAILLE := 0.74
const EXCES := 0.18
const HAUT := 1.3 # hauteur où la roche est la plus claire
const LARGE := 0.85 # demi-largeur d'un brin, en part de celle de VeinMarks
const PAS := 7 # points entre deux points d'un brin
## Coupe d'un brin, d'un bord à l'autre : place en travers et hauteur (en
## demi-largeurs), crête (roche.gdshader : -1 la roche, 0 le bord de l'or, 1 la
## crête). BOSSE : la demi-largeur qui compte pour la hauteur, au plus.
const COUPES: Array[Vector3] = [Vector3(-2.7, 0.10, -1.0), Vector3(-1.0, 0.24, 0.0), Vector3(-0.62, 0.42, 0.62),
	Vector3(0.0, 0.50, 1.0), Vector3(0.62, 0.42, 0.62), Vector3(1.0, 0.24, 0.0), Vector3(2.7, 0.10, -1.0)]
const BOSSE := 0.20
## Petite pierre au pied d'un flanc : décalage depuis le bord, demi-axes.
const PETITE := Vector3(-0.7, 0.0, 0.15)
const PETITE_AXES := Vector3(0.36, 0.24, 0.30)


## Rocher d'aspect `forme` ; `miroir` : dessin retourné en travers, et l'autre
## pierre. Repère : x vers la source, y = 0 au sol.
static func rocher(forme: int, miroir: bool) -> ArrayMesh:
	var r := Roches.new(_graine(forme, miroir))
	r.haut = HAUT
	var b := _bloc(r, forme, miroir)
	for brin in VeinMarks.strands(forme, miroir):
		_brin(r, b, brin)
	r.bloc(PETITE + Vector3(0.0, 0.0, AXES[forme].z), PETITE_AXES, 9, 2, PIERRE_ROUSSE)
	return r.maillage()


## Fleurs du même rocher, plantées dans sa roche.
static func fleurs(forme: int, miroir: bool) -> ArrayMesh:
	var b := _bloc(Roches.new(_graine(forme, miroir)), forme, miroir)
	return VeinMesh.flowers(forme, miroir, func(d: Vector3) -> Vector3: return b.point(d) - b.normale(d) * 0.04)


static func _graine(forme: int, miroir: bool) -> int:
	return 300 + forme * 2 + int(miroir)


static func _bloc(r: Roches, forme: int, miroir: bool) -> Roches.Bloc:
	return r.bloc(Vector3(0.0, MILIEU, 0.0), AXES[forme], 13, 3, PIERRE_CLAIRE if miroir else PIERRE_GRISE, TAILLE)


## Un brin posé sur la roche ; un brin de flanc sort de terre, le tronc (qui
## atteint x = 1) y replonge.
static func _brin(r: Roches, b: Roches.Bloc, brin: PackedVector3Array) -> void:
	var dirs: Array[Vector3] = []
	var larges: Array[float] = []
	if absf(brin[0].y) > 0.9:
		var bas := Vector2(brin[0].x * 0.95, brin[0].y * 0.92).limit_length(0.97)
		for y: float in [-0.3, -0.1, 0.08]:
			dirs.append(Vector3(bas.x, y, bas.y).normalized())
			larges.append(brin[0].z * b.axes.x * LARGE)
	for i in range(1, brin.size()):
		for j in PAS:
			var q := brin[i - 1].lerp(brin[i], float(j) / PAS)
			dirs.append(VeinMesh._direction(q))
			larges.append(q.z * b.axes.x * LARGE)
	var bout := brin[-1]
	if bout.x > 0.99:
		for y: float in [0.24, 0.10, -0.05, -0.2, -0.35]:
			dirs.append(Vector3(1.0, y, 0.0).normalized())
			larges.append(bout.z * b.axes.x * LARGE)
	else: # il finit dans un autre brin, sans marche
		dirs.append(VeinMesh._direction(bout))
		larges.append(bout.z * b.axes.x * LARGE)
	_ruban(r, b, dirs, larges)


## Ruban bombé comme Roches.ruban, mais dont chaque point est ramené sur la
## roche : large et plat sur une forme ronde, il dépasserait en ailerons.
static func _ruban(r: Roches, b: Roches.Bloc, dirs: Array[Vector3], larges: Array[float]) -> void:
	var c := b.couleur.srgb_to_linear()
	c.a = 1.0
	var pts: Array[Vector3] = []
	for d in dirs:
		pts.append(b.point(d))
	var avant: Array = []
	var long_ := 0.0
	for i in pts.size():
		var axe := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var cote := axe.cross(b.normale(dirs[i])).normalized()
		if i > 0:
			long_ += pts[i].distance_to(pts[i - 1])
		var l := larges[i] * r.rng.randf_range(0.74, 1.28)
		var rang: Array = []
		for k in COUPES.size():
			var coupe := COUPES[k]
			var d := ((pts[i] + cote * l * coupe.x - b.centre) / b.axes).normalized()
			var n := b.normale(d)
			var haut := minf(l, BOSSE) * (coupe.y + (r.rng.randf_range(-0.07, 0.10) if absf(coupe.x) < 1.0 else 0.0))
			var penche := cote * coupe.x * 0.95 if absf(coupe.x) <= 1.0 else Vector3.ZERO
			rang.append([b.point(d) + n * haut, (n + penche).normalized(), Vector2(coupe.z, long_)])
		for k in COUPES.size() - 1 if i > 0 else 0:
			var a0: Array = avant[k]
			var a1: Array = avant[k + 1]
			var b0: Array = rang[k]
			var b1: Array = rang[k + 1]
			var g: Vector3 = (a1[0] - a0[0]).cross(b0[0] - a0[0])
			var sens: Array = [a0, a1, b1, a0, b1, b0] if g.dot(a0[1]) < 0.0 else [a0, b1, a1, a0, b0, b1]
			for v: Array in sens:
				r._s(v[0], v[1], c, v[2])
		avant = rang


# --- Pour les décors posés au sol (la grève) ----------------------------------------

## Vrai si rien n'a été pris ni posé à la surface, à `rayon` blocs de `p`.
static func intact(edits: ChunkEdits, shape: WorldShape, p: Vector3, rayon: float) -> bool:
	for z in range(floori(p.z - rayon), floori(p.z + rayon) + 1):
		for x in range(floori(p.x - rayon), floori(p.x + rayon) + 1):
			if Vector2(x + 0.5 - p.x, z + 0.5 - p.z).length() > rayon + 0.4:
				continue
			var h := shape.column(x, z).x
			if edits.get_block(Vector3i(x, h - 1, z)) >= 0 or edits.get_block(Vector3i(x, h, z)) >= 0:
				return false
	return true


## Dénivelé du sol montré à 1,6 bloc de `p`.
static func _pente(shape: WorldShape, p: Vector2) -> float:
	var h := ReliefMesh.surface_y(shape, p.x, p.y)
	var pente := 0.0
	for q: Vector2 in [Vector2(1.6, 0), Vector2(-1.6, 0), Vector2(0, 1.6), Vector2(0, -1.6)]:
		pente = maxf(pente, absf(ReliefMesh.surface_y(shape, p.x + q.x, p.y + q.y) - h))
	return pente


static func _ombre(shape: WorldShape, p: Vector2, axes: Vector2, tour: float) -> ArrayMesh:
	var c := Contact.new()
	c.nappe(p, axes, tour, func(x: float, z: float) -> float: return ReliefMesh.surface_y(shape, x, z))
	return c.maillage()
